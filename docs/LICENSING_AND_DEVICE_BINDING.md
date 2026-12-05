# One-device activation and cross-device key administration

## Product behavior

- A customer receives a human-copyable activation key.
- The first successful activation binds that key to one installation/device identity.
- Reinstalling the app or clearing its data may require an administrator reset; do not promise that Android identifiers survive those operations.
- A second device is rejected unless the administrator explicitly resets the binding.
- Keys can have expiry dates, labels/customer notes, status (active/revoked), and optional activation limits (default one).
- The key generator/admin console must work in a browser on Android, iOS, Windows, macOS, or Linux.

## Security architecture (required before production)

The app must not contain the admin secret or key-signing private key. Key creation and activation are server-authoritative. Use HTTPS, an admin login with MFA, rate limits, audit logs, and hashed key storage. Generate keys with a cryptographically secure random source; display the raw key once, store only a keyed hash server-side. Bind the first activation to a random app-installation UUID stored in Android Keystore-backed storage, not IMEI, phone number, advertising ID, or other invasive hardware identifiers. Send a signed activation response with expiry and product entitlements. Provide an admin-only reset/revoke operation. Add a recovery flow for device replacement.

## Admin console requirements

1. Sign in as administrator.
2. Generate one key or a batch; choose expiry and optional note.
3. Show each raw key only once with copy/export actions.
4. Search keys by status/note/creation date (never reveal previously generated raw keys).
5. Revoke a key or reset its device binding with confirmation.
6. Export a CSV containing key label, masked key, created/expiry dates, status, and bound-device status; never export raw keys by default.

## API contract to implement

- `POST /admin/keys` — create key(s), expiry, note; admin-only.
- `GET /admin/keys` — list metadata, masked keys only.
- `POST /admin/keys/{id}/revoke` — revoke.
- `POST /admin/keys/{id}/reset-device` — clear binding after admin confirmation.
- `POST /v1/activate` — `{key, installation_id, app_version}`; atomically bind if unbound, accept same installation, reject different installation, expired, or revoked key.
- `POST /v1/validate` — check current activation and refresh signed entitlement.

## Important implementation status

This document is the agreed product/security design, not a deployed licensing service. Do not ship an activation screen that claims a key is valid until the server and Android secure-storage integration are implemented and tested. A client-only key generator is not secure because users can inspect or patch an APK.
