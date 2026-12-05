# Snake Engine licensing API (Cloudflare Workers + D1)

This is the server-authoritative service for one-device activation. The Worker also hosts the browser key-administration console as a static asset at its root URL.

## Security model

- Raw activation keys are generated with Web Crypto and shown once; only HMAC-SHA-256 hashes are stored in D1.
- First activation atomically binds the key to an HMAC of a random per-installation UUID.
- A second installation is rejected until an administrator resets the binding.
- Expiry is stored as an absolute Unix timestamp from key creation; \`days: 0\` means no expiry.
- Revocation and expiry are checked server-side. The app stores its installation UUID and entitlement in Android Keystore-backed storage.
- Keep all three runtime secrets in Cloudflare Worker secrets, never in source control or the Android app.
- Browser CORS is restricted to the Worker’s own origin; the hosted admin console uses same-origin requests.

## Deploy from GitHub Actions

A manual deployment workflow is available at **Actions → Deploy licensing Worker → Run workflow**. Before running it, create a Cloudflare D1 database named \`snake-engine-licenses\` and add these repository Actions secrets under **Settings → Secrets and variables → Actions**:

- \`CLOUDFLARE_API_TOKEN\` — Cloudflare API token with Account:Read, Workers Scripts:Edit, and D1:Edit permissions for the target account.
- \`CLOUDFLARE_ACCOUNT_ID\` — the Cloudflare account ID.
- \`CLOUDFLARE_D1_DATABASE_ID\` — the D1 database ID.
- \`SNAKE_LICENSE_ADMIN_TOKEN\` — a long random administrator bearer token for the browser key console.
- \`SNAKE_LICENSE_KEY_PEPPER\` — a separate random secret of at least 32 bytes used to HMAC activation keys and installation IDs.
- \`SNAKE_LICENSE_ENTITLEMENT_SECRET\` — another separate random secret of at least 32 bytes used to sign activation entitlements.

Do not commit these values or paste them into chat. The workflow validates and tests the Worker, configures the D1 binding, applies \`schema.sql\`, builds the admin page into the static-assets directory, deploys the Worker, and sets its three runtime secrets.

After deployment:

1. Open the Worker URL shown in the deploy log. The key-admin console is hosted at the root URL and works in a browser on a phone, tablet, or computer.
2. The console's API URL field defaults to that same Worker origin. Enter the administrator token from \`SNAKE_LICENSE_ADMIN_TOKEN\`.
3. Enter that Worker HTTPS URL into the app's **Licensing API HTTPS URL** field.
4. Open \`/health\` on the Worker URL to confirm the public health endpoint responds.

The workflow cannot create a Cloudflare account or D1 database and cannot run until an account owner adds the required secrets.

## Manual deployment

From the \`server\` directory:

1. Run \`npx wrangler d1 create snake-engine-licenses\` and copy the returned database ID into \`database_id\` in \`wrangler.toml\`.
2. Run \`npx wrangler d1 execute snake-engine-licenses --remote --file=schema.sql\`.
3. Set Worker secrets with \`npx wrangler secret put ADMIN_TOKEN\`, \`KEY_PEPPER\`, and \`ENTITLEMENT_SECRET\`.
4. Run \`npm run build:admin\` to copy the browser console into \`server/public\`.
5. Run \`npx wrangler deploy\`.

## API

- \`POST /admin/keys\` with \`{count,days,note}\` (administrator bearer token)
- \`GET /admin/keys\` (administrator bearer token)
- \`POST /admin/keys/:id/revoke\` (administrator bearer token)
- \`POST /admin/keys/:id/reset-device\` (administrator bearer token)
- \`POST /v1/activate\` with \`{key,installation_id,app_version}\`
- \`POST /v1/validate\` with \`{entitlement,installation_id}\`

Validity supports 1, 3, 7, 14, 30, 60, 90, 180, 365, and 730-day presets, custom whole-day durations from 1 to 3,650, and 0 for no expiry. Apply Cloudflare edge rate limiting before public distribution. Protect administrative access with Cloudflare Access/MFA in addition to the high-entropy bearer token.

## Tests

Run \`npm run check\` from \`server\`. This executes seven API tests against an in-memory D1 test double and TypeScript type-checking. The tests cover authorization, key creation, no-expiry, first-device binding, second-device rejection, validation, reset, revocation, expiry, and masked-only admin listing. A live D1 integration test remains a deployment-time check.
