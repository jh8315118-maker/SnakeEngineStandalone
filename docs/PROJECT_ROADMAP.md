# Standalone rebuild status

This is an independent implementation informed by static inspection of user-supplied APKs. It is not a recovered copy of proprietary Snake Engine source.

## Implemented in the current build source

1. **App shell** — recovered Flutter dashboard, supported-game list, local settings, device information, help/support screens, and game launch/store handoff.
2. **One-device licensing source** — server-authoritative key creation, 1/3/7/14/30/60/90/180/365/730-day presets, custom 1–3,650-day expiry, no-expiry keys, first-installation binding, activation validation, admin revoke, and device reset. The Worker, browser admin page, and manual GitHub Actions deployment workflow are implemented; the Worker will host the admin console at its root URL after deployment. Production service deployment still requires Cloudflare account secrets and a D1 database.
3. **Foreground game detection** — Android Usage Access permission flow and a MethodChannel bridge that reads foreground/background activity events for the supported package allowlist. It detects the foreground app only; it does not establish whether a live match/table is active.
4. **Trajectory preview** — clean-room rectangular-table ray tracing with ball-radius inset and cushion reflections, plus an offline practice screen for angle, origin, power preview, and rebound count.
5. **Verified Android release pipeline** — Flutter analysis, widget tests, release APK compilation, APK v2 signature verification against the configured release certificate, emulator install/launch, SHA-256 generation, and artifact upload.

## Latest verified build

- Source commit: \`898aad4454022bf38400dfaa6e7ec012bf51d5b6\`
- Release workflow: [GitHub Actions run 47530354447](https://github.com/jh8315118-maker/SnakeEngineStandalone/actions/runs/47530354447)
- Flutter/widget tests: 20 passed
- Android emulator: package \`com.snake.engine.standalone\` installed and launched successfully, version 2.2.6
- APK signature: Android APK Signature Scheme v2 verified against the configured standalone release certificate
- APK SHA-256: \`1fd3b83adc4b57e66f995a6caf580e96fcc59fddafaa1e9e81f1946748a3483c\`
- Licensing Worker: 7 API tests passed and TypeScript check passed in the subsequent CI run

## Known incomplete or unavailable behavior

- The offline trajectory preview now identifies the first object-ball collision, draws the ghost-ball contact point, and predicts ideal equal-mass cue/object-ball paths with cushion reflections. It still does not model pockets, spin, throw, cloth friction, or game-specific table rules.
- Foreground detection is currently refreshed while the detection screen is open; there is no background monitor or live in-game overlay.
- Foreground-app detection cannot determine whether a live match/table is active. Exact live-match detection cannot be recovered from the reference APK's compiled/stripped Flutter and native libraries without original source or a controlled instrumented reference build.
- Proprietary game-process hooks, memory reading/injection, anti-cheat bypass, and automatic competitive gameplay are not part of this independent build.
- The licensing service is not live until the Cloudflare D1 database, Worker secrets, deployment, and HTTPS endpoint are configured. The repository now includes a manual deployment workflow; an account owner must add the required Cloudflare and license secrets before it can run. The app needs the deployed endpoint before customer activation can succeed.
- Emulator checks do not replace real-device tests for Usage Access, supported game package IDs, OEM behavior, and lifecycle behavior.

## Forensic evidence boundaries

The King MC shader assets establish line/ball rendering concepts; class names in King MC and AKLoader establish that rebound and auto-queue components exist, but do not disclose their full implementation. Ninja's endpoint strings do not provide API schemas or server behavior. Static APK inspection does not prove runtime semantics. No proprietary source, credentials, or private service calls are copied into this project.
