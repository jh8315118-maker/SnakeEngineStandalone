# One-device activation and cross-device key administration

## Product behavior

- A customer receives a human-copyable activation key.
- The app displays a copyable Device ID (a random app-installation UUID stored in Android secure storage; it is not an IMEI or hardware serial).
- An administrator may pre-bind a key to a supplied Device ID at generation time; if no Device ID is supplied, the first successful activation binds the key.
- A pre-bound key only activates on the matching installation identity.
- Reinstalling the app or clearing its data may require an administrator reset; do not promise Android identifiers survive those operations.
- A second installation is rejected unless the administrator explicitly resets the binding.
- Keys support 1, 3, 7, 14, 30, 60, 90, 180, 365, and 730-day presets, custom whole-day validity from 1 to 3,650 days, or no expiry.
- The browser admin page is responsive and can be opened from a phone, tablet, or computer.

## Implemented source

- Cloudflare Worker API: `server/src/index.ts`
- D1 schema: `server/schema.sql`
- Browser admin UI: `web/admin/index.html`
- Flutter activation client and secure installation identity: `ci_overrides/lib/services/license_service.dart`
- App gate revalidates on startup, resume, and once per minute while foregrounded.
- Admin endpoints support create/list/revoke/reset-device. Customer endpoints support activate/validate.
- Raw keys are returned only at creation; D1 stores HMAC-SHA-256 key hashes and masked values.

## Security architecture

The app must not contain the admin secret or key-signing secret. Key creation and activation are server-authoritative. The app stores a random installation UUID in Android Keystore-backed secure storage rather than using IMEI, phone number, advertising ID, or other invasive hardware identifiers. The Worker uses HTTPS, HMAC-protected key hashes and signed entitlements. Before public production use, add Cloudflare edge rate limits, protect the admin page with Cloudflare Access/MFA, and maintain an audit trail for administrative actions.

## Admin console

1. Enter the deployed HTTPS API URL and administrator bearer token.
2. Generate one key or a batch; choose preset/custom expiry or no expiry, an optional Device ID to pre-bind, and an optional note.
3. Copy newly generated raw keys; they are not retrievable from the database later.
4. Refresh the key list to view masked key, status, expiry, note, and device-bound state.
5. Revoke a key or reset its device binding after confirmation.
6. Export a CSV of masked metadata only; raw keys are not included.

## API

- `POST /admin/keys` — create key(s), expiry, optional Device ID lock, note; admin-only.
- `GET /admin/keys` — list metadata, masked keys only.
- `POST /admin/keys/{id}/revoke` — revoke.
- `POST /admin/keys/{id}/reset-device` — clear binding after admin confirmation.
- `POST /v1/activate` — atomically bind an unbound key to the supplied installation identity, accept the same installation, reject another installation, expired, or revoked key.
- `POST /v1/validate` — verify the signed entitlement and current server-side key status.

## Deployment and release status

The API and app client are implemented in source, but the service is not live yet. Deployment requires a Cloudflare D1 database ID in `server/wrangler.toml`, Worker secrets `ADMIN_TOKEN`, `KEY_PEPPER`, and `ENTITLEMENT_SECRET`, a deployed Worker HTTPS URL, and that URL entered into the app and admin page. No production admin secret or signing secret is committed. The CI pipeline runs seven Worker API tests against an in-memory D1 test double and type-checks the Worker. These tests cover public health, administrator authorization, 1-day and no-expiry key creation, one-installation binding, rejection of a second installation, entitlement validation, device reset, revocation, expiry, and masked-only key listing. A live D1 integration test and production deployment remain outstanding.
