# Snake Engine licensing API (Cloudflare Workers + D1)

This is the server-authoritative service for one-device activation. The admin website can be hosted separately and connected to this API from any browser/device.

## Security model
- Raw activation keys are generated with Web Crypto and shown once; only HMAC-SHA-256 hashes are stored in D1.
- First activation atomically binds the key to an HMAC of a random per-installation UUID.
- A second installation is rejected until an administrator resets the binding.
- Expiry is stored as an absolute Unix timestamp from key creation; `days: 0` means no expiry.
- Revocation and expiry are checked server-side. The app must keep its installation UUID and entitlement in Android Keystore-backed storage.
- Keep all three secrets in Worker secrets, never in source control or the Android app.

## Deploy
1. Create a Cloudflare D1 database named `snake-engine-licenses`.
2. Put the D1 database ID into `server/wrangler.toml`, then run from the repository root: `cd server && npx wrangler d1 execute snake-engine-licenses --remote --file=schema.sql`.
3. Put the returned database ID in `server/wrangler.toml`.
4. From the `server` directory, set secrets:
   - `npx wrangler secret put ADMIN_TOKEN` (use a long random password; this is the admin bearer token)
   - `npx wrangler secret put KEY_PEPPER` (random secret, at least 32 bytes)
   - `npx wrangler secret put ENTITLEMENT_SECRET` (different random secret, at least 32 bytes)
5. Deploy with `npx wrangler deploy`; set the resulting HTTPS Worker URL in the admin page and app configuration.
6. Open `web/admin/index.html` using a static host such as Cloudflare Pages. Do not publish the admin token in the page or repository; enter it into the form at runtime.

## API
- `POST /admin/keys` with `{count,days,note}` (admin bearer token)
- `GET /admin/keys` (admin bearer token)
- `POST /admin/keys/:id/revoke` (admin bearer token)
- `POST /admin/keys/:id/reset-device` (admin bearer token)
- `POST /v1/activate` with `{key,installation_id,app_version}`
- `POST /v1/validate` with `{entitlement,installation_id}`

Validity supports 1, 3, 7 days, other whole-day durations up to 3650, and 0 for no expiry. Apply rate limiting at the Cloudflare edge before production distribution. Admin access should be protected with Cloudflare Access/MFA in addition to the high-entropy token.
