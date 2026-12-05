import assert from "node:assert/strict";
import test from "node:test";

import worker from "../src/index.ts";

type LicenseRow = {
  id: string;
  key_hash: string;
  masked_key: string;
  note: string;
  created_at: number;
  expires_at: number | null;
  status: "active" | "revoked";
  device_hash: string | null;
  activated_at: number | null;
};

class FakeStatement {
  private values: unknown[] = [];
  constructor(private readonly db: FakeD1, private readonly sql: string) {}
  bind(...values: unknown[]) { this.values = values; return this; }

  async run() {
    const v = this.values;
    if (this.sql.startsWith("INSERT INTO licenses")) {
      const [id, key_hash, masked_key, note, created_at, expires_at, device_hash] = v;
      this.db.rows.set(String(id), {
        id: String(id), key_hash: String(key_hash), masked_key: String(masked_key),
        note: String(note), created_at: Number(created_at),
        expires_at: expires_at == null ? null : Number(expires_at),
        status: "active", device_hash: device_hash == null ? null : String(device_hash), activated_at: null,
      });
      return { meta: { changes: 1 } };
    }
    if (this.sql.startsWith("UPDATE licenses SET device_hash=?")) {
      const [deviceHash, activatedAt, id, now, expectedDeviceHash] = v;
      const row = this.db.rows.get(String(id));
      const allowed = Boolean(row && row.status === "active" &&
        (row.expires_at == null || row.expires_at > Number(now)) &&
        (row.device_hash == null || row.device_hash === expectedDeviceHash));
      if (!allowed || !row) return { meta: { changes: 0 } };
      row.device_hash = String(deviceHash);
      row.activated_at ??= Number(activatedAt);
      return { meta: { changes: 1 } };
    }
    if (this.sql.startsWith("UPDATE licenses SET status='revoked'")) {
      const row = this.db.rows.get(String(v[0]));
      if (!row) return { meta: { changes: 0 } };
      row.status = "revoked";
      return { meta: { changes: 1 } };
    }
    if (this.sql.startsWith("UPDATE licenses SET device_hash=NULL")) {
      const row = this.db.rows.get(String(v[0]));
      if (!row || row.status !== "active") return { meta: { changes: 0 } };
      row.device_hash = null;
      row.activated_at = null;
      return { meta: { changes: 1 } };
    }
    throw new Error("Unexpected SQL run: " + this.sql);
  }

  async first<T>() {
    if (this.sql.includes("WHERE key_hash=?")) {
      const keyHash = String(this.values[0]);
      const row = [...this.db.rows.values()].find((item) => item.key_hash === keyHash);
      return (row ? { id: row.id, status: row.status, expires_at: row.expires_at, device_hash: row.device_hash } : null) as T | null;
    }
    if (this.sql.includes("WHERE id=?")) {
      const row = this.db.rows.get(String(this.values[0]));
      return (row ? { status: row.status, expires_at: row.expires_at, device_hash: row.device_hash } : null) as T | null;
    }
    throw new Error("Unexpected SQL first: " + this.sql);
  }

  async all<T>() {
    return { results: [...this.db.rows.values()].map((row) => ({
      id: row.id, masked_key: row.masked_key, note: row.note,
      created_at: row.created_at, expires_at: row.expires_at,
      status: row.status, device_hash: row.device_hash,
    })) as T[] };
  }
}

class FakeD1 {
  readonly rows = new Map<string, LicenseRow>();
  prepare(sql: string) { return new FakeStatement(this, sql); }
}

const adminToken = "test-admin-secret";
const env = () => ({
  DB: new FakeD1(),
  ADMIN_TOKEN: adminToken,
  KEY_PEPPER: "test-key-pepper",
  ENTITLEMENT_SECRET: "test-entitlement-secret",
});

async function request(currentEnv: ReturnType<typeof env>, path: string, method = "GET", body?: unknown, token?: string, origin?: string) {
  const response = await worker.fetch(new Request("https://license.test" + path, {
    method,
    headers: {
      ...(body === undefined ? {} : { "content-type": "application/json" }),
      ...(token ? { authorization: "Bearer " + token } : {}),
      ...(origin ? { origin } : {}),
    },
    ...(body === undefined ? {} : { body: JSON.stringify(body) }),
  }), currentEnv as never);
  const data = await response.json() as Record<string, unknown>;
  return { response, data };
}

test("health is public and does not expose secrets", async () => {
  const { response, data } = await request(env(), "/health");
  assert.equal(response.status, 200);
  assert.equal(data.ok, true);
  assert.equal(data.service, "snake-engine-license-api");
});

test("admin endpoints reject requests without the administrator token", async () => {
  const { response } = await request(env(), "/admin/keys", "POST", { count: 1, days: 7 });
  assert.equal(response.status, 401);
});

test("key creation supports one-day validity and no expiry", async () => {
  const currentEnv = env();
  const oneDay = await request(currentEnv, "/admin/keys", "POST", { count: 1, days: 1, note: "one day" }, adminToken);
  assert.equal(oneDay.response.status, 200);
  const first = (oneDay.data.keys as Array<{ key: string; expires_at: number }>)[0];
  assert.match(first.key, /^SE-(?:[A-Z2-9]{5}-){3}[A-Z2-9]{5}$/);
  assert.ok(first.expires_at > Math.floor(Date.now() / 1000));

  const noExpiry = await request(currentEnv, "/admin/keys", "POST", { count: 1, days: 0 }, adminToken);
  assert.equal(noExpiry.response.status, 200);
  const second = (noExpiry.data.keys as Array<{ key: string; expires_at: number | null }>)[0];
  assert.equal(second.expires_at, null);
});

test("a key binds to its first installation and rejects a second device", async () => {
  const currentEnv = env();
  const created = await request(currentEnv, "/admin/keys", "POST", { count: 1, days: 7 }, adminToken);
  const key = (created.data.keys as Array<{ key: string }>)[0].key;

  const first = await request(currentEnv, "/v1/activate", "POST", {
    key, installation_id: "11111111-1111-4111-8111-111111111111",
  });
  assert.equal(first.response.status, 200);
  assert.equal(first.data.ok, true);

  const second = await request(currentEnv, "/v1/activate", "POST", {
    key, installation_id: "22222222-2222-4222-8222-222222222222",
  });
  assert.equal(second.response.status, 409);

  const valid = await request(currentEnv, "/v1/validate", "POST", {
    entitlement: first.data.entitlement,
    installation_id: "11111111-1111-4111-8111-111111111111",
  });
  assert.equal(valid.response.status, 200);
  assert.equal(valid.data.valid, true);

  const wrongDevice = await request(currentEnv, "/v1/validate", "POST", {
    entitlement: first.data.entitlement,
    installation_id: "22222222-2222-4222-8222-222222222222",
  });
  assert.equal(wrongDevice.response.status, 403);
  assert.equal(wrongDevice.data.valid, false);
});

test("administrator can reset a binding and revoke a key", async () => {
  const currentEnv = env();
  const created = await request(currentEnv, "/admin/keys", "POST", { count: 1, days: 30 }, adminToken);
  const item = (created.data.keys as Array<{ id: string; key: string }>)[0];

  const first = await request(currentEnv, "/v1/activate", "POST", {
    key: item.key, installation_id: "33333333-3333-4333-8333-333333333333",
  });
  assert.equal(first.response.status, 200);

  const reset = await request(currentEnv, "/admin/keys/" + item.id + "/reset-device", "POST", {}, adminToken);
  assert.equal(reset.response.status, 200);

  const second = await request(currentEnv, "/v1/activate", "POST", {
    key: item.key, installation_id: "44444444-4444-4444-8444-444444444444",
  });
  assert.equal(second.response.status, 200);

  const revoked = await request(currentEnv, "/admin/keys/" + item.id + "/revoke", "POST", {}, adminToken);
  assert.equal(revoked.response.status, 200);

  const validation = await request(currentEnv, "/v1/validate", "POST", {
    entitlement: second.data.entitlement,
    installation_id: "44444444-4444-4444-8444-444444444444",
  });
  assert.equal(validation.response.status, 403);
  assert.equal(validation.data.valid, false);
});

test("expired keys cannot be activated", async () => {
  const currentEnv = env();
  const created = await request(currentEnv, "/admin/keys", "POST", { count: 1, days: 1 }, adminToken);
  const item = (created.data.keys as Array<{ id: string; key: string }>)[0];
  currentEnv.DB.rows.get(item.id)!.expires_at = Math.floor(Date.now() / 1000) - 1;

  const activation = await request(currentEnv, "/v1/activate", "POST", {
    key: item.key, installation_id: "55555555-5555-4555-8555-555555555555",
  });
  assert.equal(activation.response.status, 403);
  assert.match(String(activation.data.error), /expired/i);
});

test("admin listing exposes masked metadata and never returns raw keys or device hashes", async () => {
  const currentEnv = env();
  const created = await request(currentEnv, "/admin/keys", "POST", { count: 1, days: 7 }, adminToken);
  const item = (created.data.keys as Array<{ key: string }>)[0];
  await request(currentEnv, "/v1/activate", "POST", {
    key: item.key, installation_id: "66666666-6666-4666-8666-666666666666",
  });

  const listed = await request(currentEnv, "/admin/keys", "GET", undefined, adminToken);
  assert.equal(listed.response.status, 200);
  const row = (listed.data.keys as Array<Record<string, unknown>>)[0];
  assert.equal(row.device_bound, true);
  assert.equal("device_hash" in row, false);
  assert.equal("key" in row, false);
});


test("CORS permits the hosted same-origin admin page but rejects arbitrary origins", async () => {
  const currentEnv = env();
  const sameOrigin = await request(currentEnv, "/health", "GET", undefined, undefined, "https://license.test");
  assert.equal(sameOrigin.response.headers.get("access-control-allow-origin"), "https://license.test");

  const otherOrigin = await request(currentEnv, "/health", "GET", undefined, undefined, "https://attacker.invalid");
  assert.equal(otherOrigin.response.headers.get("access-control-allow-origin"), null);
});

test("activation rejects malformed installation identifiers", async () => {
  const created = await request(env(), "/admin/keys", "POST", { count: 1, days: 7 }, adminToken);
  const key = (created.data.keys as Array<{ key: string }>)[0].key;
  const invalid = await request(env(), "/v1/activate", "POST", {
    key, installation_id: "not-a-uuid-0000-000000000000",
  });
  assert.equal(invalid.response.status, 400);
});


test("administrator can pre-bind a key to a displayed Device ID", async () => {
  const currentEnv = env();
  const deviceId = "77777777-7777-4777-8777-777777777777";
  const created = await request(currentEnv, "/admin/keys", "POST", {
    count: 1, days: 7, device_id: deviceId,
  }, adminToken);
  assert.equal(created.response.status, 200);
  const item = (created.data.keys as Array<{ id: string; key: string; device_bound: boolean }>)[0];
  assert.equal(item.device_bound, true);

  const sameDevice = await request(currentEnv, "/v1/activate", "POST", {
    key: item.key, installation_id: deviceId,
  });
  assert.equal(sameDevice.response.status, 200);

  const otherDevice = await request(currentEnv, "/v1/activate", "POST", {
    key: item.key, installation_id: "88888888-8888-4888-8888-888888888888",
  });
  assert.equal(otherDevice.response.status, 409);
});

test("administrator cannot pre-bind a key to a malformed Device ID", async () => {
  const result = await request(env(), "/admin/keys", "POST", {
    count: 1, days: 7, device_id: "not-a-device-id",
  }, adminToken);
  assert.equal(result.response.status, 400);
});
