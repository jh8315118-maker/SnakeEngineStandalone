export interface Env {
  DB: D1Database;
  ADMIN_TOKEN: string;
  KEY_PEPPER: string;
  ENTITLEMENT_SECRET: string;
}

const json = (data: unknown, status = 200) =>
  new Response(JSON.stringify(data), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store" },
  });

const hex = (bytes: ArrayBuffer) =>
  [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, "0")).join("");

async function hmac(secret: string, value: string): Promise<string> {
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  return hex(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(value)));
}

async function digest(value: string): Promise<string> {
  return hex(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value)));
}

function randomKey(): string {
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  const bytes = crypto.getRandomValues(new Uint8Array(20));
  const chars = [...bytes].map((b) => alphabet[b % alphabet.length]);
  return "SE-" + [0, 1, 2, 3].map((g) => chars.slice(g * 5, g * 5 + 5).join("")).join("-");
}

function mask(key: string): string {
  return key.slice(0, 7) + "-•••••-•••••-•••••";
}

function cors(request: Request, response: Response): Response {
  const origin = request.headers.get("Origin");
  const sameOrigin = Boolean(origin) && origin === new URL(request.url).origin;
  const headers = new Headers(response.headers);
  if (origin) headers.set("vary", "Origin");
  if (sameOrigin) {
    headers.set("access-control-allow-origin", origin!);
    headers.set("access-control-allow-methods", "GET,POST,OPTIONS");
    headers.set("access-control-allow-headers", "Authorization,Content-Type");
    headers.set("access-control-max-age", "86400");
  }
  return new Response(response.body, { status: response.status, headers });
}

function constantTimeEqual(a: string, b: string): boolean {
  let diff = a.length ^ b.length;
  const length = Math.max(a.length, b.length);
  for (let i = 0; i < length; i++) {
    diff |= (a.charCodeAt(i) || 0) ^ (b.charCodeAt(i) || 0);
  }
  return diff === 0;
}

async function admin(request: Request, env: Env): Promise<boolean> {
  const supplied = request.headers.get("Authorization")?.replace(/^Bearer\s+/i, "") ?? "";
  if (!supplied || !env.ADMIN_TOKEN) return false;
  const [a, b] = await Promise.all([digest(supplied), digest(env.ADMIN_TOKEN)]);
  return constantTimeEqual(a, b);
}

async function signedEntitlement(env: Env, payload: Record<string, unknown>): Promise<string> {
  const body = btoa(String.fromCharCode(...new TextEncoder().encode(JSON.stringify(payload))))
    .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
  return body + "." + await hmac(env.ENTITLEMENT_SECRET, body);
}

async function verifyEntitlement(env: Env, token: string): Promise<Record<string, unknown> | null> {
  const parts = token.split(".");
  if (parts.length !== 2) return null;
  if (!constantTimeEqual(await hmac(env.ENTITLEMENT_SECRET, parts[0]), parts[1])) return null;
  try {
    const decoded = atob(parts[0].replace(/-/g, "+").replace(/_/g, "/"));
    return JSON.parse(new TextDecoder().decode(Uint8Array.from(decoded, (c) => c.charCodeAt(0))));
  } catch { return null; }
}

async function handle(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  const path = url.pathname;
  if (request.method === "OPTIONS") return new Response(null, { status: 204 });
  if (path === "/health" && request.method === "GET") return json({ ok: true, service: "snake-engine-license-api" });

  if (path.startsWith("/admin/")) {
    if (!(await admin(request, env))) return json({ error: "Unauthorized" }, 401);
    if (path === "/admin/keys" && request.method === "POST") {
      const body = await request.json() as { count?: number; days?: number; note?: string; device_id?: string };
      const count = Number(body.count ?? 1), days = Number(body.days ?? 7);
      if (!Number.isInteger(count) || count < 1 || count > 100) return json({ error: "Count must be 1–100." }, 400);
      if (!Number.isInteger(days) || days < 0 || days > 3650) return json({ error: "Validity must be 0 (no expiry) or 1–3650 days." }, 400);
      const note = String(body.note ?? "").trim().slice(0, 100);
      const deviceId = String(body.device_id ?? "").trim().toLowerCase();
      if (deviceId && !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(deviceId)) {
        return json({ error: "Device ID must be a valid app-installation UUID." }, 400);
      }
      const preboundDeviceHash = deviceId ? await hmac(env.KEY_PEPPER, "device:" + deviceId) : null;
      const keys: Array<{ id: string; key: string; expires_at: number | null; device_bound: boolean }> = [];
      for (let i = 0; i < count; i++) {
        const key = randomKey(), id = crypto.randomUUID(), now = Math.floor(Date.now() / 1000);
        const expires = days === 0 ? null : now + days * 86400;
        const keyHash = await hmac(env.KEY_PEPPER, key);
        await env.DB.prepare("INSERT INTO licenses (id,key_hash,masked_key,note,created_at,expires_at,device_hash) VALUES (?,?,?,?,?,?,?)")
          .bind(id, keyHash, mask(key), note, now, expires, preboundDeviceHash).run();
        keys.push({ id, key, expires_at: expires, device_bound: Boolean(preboundDeviceHash) });
      }
      return json({ keys });
    }
    if (path === "/admin/keys" && request.method === "GET") {
      const result = await env.DB.prepare("SELECT id,masked_key,note,created_at,expires_at,status,device_hash FROM licenses ORDER BY created_at DESC LIMIT 500").all();
      return json({ keys: result.results.map((row: Record<string, unknown>) => ({ ...row, device_bound: Boolean(row.device_hash), device_hash: undefined })) });
    }
    const match = path.match(/^\/admin\/keys\/([0-9a-f-]+)\/(revoke|reset-device)$/i);
    if (match && request.method === "POST") {
      const [, id, action] = match;
      const result = action === "revoke"
        ? await env.DB.prepare("UPDATE licenses SET status='revoked' WHERE id=?").bind(id).run()
        : await env.DB.prepare("UPDATE licenses SET device_hash=NULL, activated_at=NULL WHERE id=? AND status='active'").bind(id).run();
      if (!result.meta.changes) return json({ error: "Key not found or cannot be changed." }, 404);
      return json({ ok: true });
    }
    return json({ error: "Not found" }, 404);
  }

  if (path === "/v1/activate" && request.method === "POST") {
    const body = await request.json() as { key?: string; installation_id?: string; app_version?: string };
    const key = String(body.key ?? "").trim().toUpperCase();
    const install = String(body.installation_id ?? "");
    if (!/^SE-(?:[A-Z2-9]{5}-){3}[A-Z2-9]{5}$/.test(key) || !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(install)) {
      return json({ error: "Enter a valid activation key and installation identity." }, 400);
    }
    const keyHash = await hmac(env.KEY_PEPPER, key);
    const row = await env.DB.prepare("SELECT id,status,expires_at,device_hash FROM licenses WHERE key_hash=?").bind(keyHash).first<Record<string, unknown>>();
    const now = Math.floor(Date.now() / 1000);
    if (!row || row.status !== "active") return json({ error: "This key is invalid or revoked." }, 403);
    if (row.expires_at && Number(row.expires_at) <= now) return json({ error: "This key has expired." }, 403);
    const deviceHash = await hmac(env.KEY_PEPPER, "device:" + install);
    const claim = await env.DB.prepare("UPDATE licenses SET device_hash=?,activated_at=COALESCE(activated_at,?) WHERE id=? AND status='active' AND (expires_at IS NULL OR expires_at>?) AND (device_hash IS NULL OR device_hash=?)")
      .bind(deviceHash, now, row.id, now, deviceHash).run();
    if (!claim.meta.changes) return json({ error: "This key is already activated on another device. Contact the administrator for a device reset." }, 409);
    const entitlement = await signedEntitlement(env, { license_id: row.id, device_hash: deviceHash, exp: row.expires_at ?? null, iat: now });
    return json({ ok: true, entitlement, expires_at: row.expires_at ?? null });
  }

  if (path === "/v1/validate" && request.method === "POST") {
    const body = await request.json() as { entitlement?: string; installation_id?: string };
    const payload = await verifyEntitlement(env, String(body.entitlement ?? ""));
    if (!payload || !body.installation_id) return json({ valid: false }, 401);
    const deviceHash = await hmac(env.KEY_PEPPER, "device:" + body.installation_id);
    if (payload.device_hash !== deviceHash || (payload.exp && Number(payload.exp) <= Math.floor(Date.now() / 1000))) return json({ valid: false }, 403);
    const row = await env.DB.prepare("SELECT status,expires_at,device_hash FROM licenses WHERE id=?").bind(payload.license_id).first<Record<string, unknown>>();
    const valid = Boolean(row && row.status === "active" && row.device_hash === deviceHash && (!row.expires_at || Number(row.expires_at) > Math.floor(Date.now() / 1000)));
    return json({ valid }, valid ? 200 : 403);
  }
  return json({ error: "Not found" }, 404);
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    try { return cors(request, await handle(request, env)); }
    catch { return cors(request, json({ error: "Unexpected server error." }, 500)); }
  },
};
