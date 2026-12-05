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
1. From the `server` directory, run `npx wrangler d1 create snake-engine-licenses`. Copy the returned `database_id` into `database_id` in `server/wrangler.toml`.
2. Still in the `server` directory, create the tables with `npx wrangler d1 execute snake-engine-licenses --remote --file=schema.sql`.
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

## Deploy from GitHub Actions

A manual deployment workflow is available at **Actions → Deploy licensing Worker → Run workflow**. Before running it, add these repository Actions secrets under **Settings → Secrets and variables → Actions**:

- \`CLOUDFLARE_API_TOKEN\` — Cloudflare API token with Workers Scripts:Edit and D1:Edit permissions for the target account.
- \`CLOUDFLARE_ACCOUNT_ID\` — the Cloudflare account ID.
- \`CLOUDFLARE_D1_DATABASE_ID\` — the ID of the D1 database named \`snake-engine-licenses\`.
- \`SNAKE_LICENSE_ADMIN_TOKEN\` — a long random administrator bearer token for the browser key console.
- \`SNAKE_LICENSE_KEY_PEPPER\` — a separate long random secret used to HMAC activation keys and installation IDs.
- \`SNAKE_LICENSE_ENTITLEMENT_SECRET\` — another separate long random secret used to sign activation entitlements.

Do not commit these values or paste them into chat. The workflow validates and tests the Worker, applies \`schema.sql\` to the remote D1 database, deploys the Worker, and sets its three runtime secrets. After it succeeds, copy the \`workers.dev\` URL from the deploy output into the app's Licensing API URL field and the admin console's API URL field. Open \`/health\` on that URL to confirm the service responds.

The deployment workflow does not create a Cloudflare account or database and cannot run until the required secrets have been added by an account owner.
