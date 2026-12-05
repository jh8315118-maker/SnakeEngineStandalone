# Standalone rebuild status

This is an independent implementation informed by static inspection of user-supplied APKs. It is not a recovered copy of proprietary Snake Engine source.

## Implemented in the current build source

1. **App shell** — recovered Flutter dashboard, supported-game list, local settings, device information, help/support screens, and game launch/store handoff.
2. **One-device licensing** — server-authoritative key creation, 1/3/7-day and custom expiry support, no-expiry keys, first-installation binding, activation validation, admin revoke, and device reset. The Worker and browser admin page are source-complete but still require a Cloudflare D1 database, secrets, and deployment.
3. **Foreground game detection** — Android Usage Access permission flow and a MethodChannel bridge that reads foreground/background activity events for the supported package allowlist. This detects the foreground app only; it does not establish whether a live match/table is active.
4. **Trajectory preview** — clean-room rectangular-table ray tracing with ball-radius inset and cushion reflections, plus an offline practice screen for angle, origin, power preview, and rebound count.
5. **Quality pipeline** — Flutter analysis, widget tests, Android release build, signature verification, and emulator install/launch checks through GitHub Actions.

## Known incomplete or unavailable behavior

- The trajectory preview does not yet model ball-to-ball collision, pockets, spin, throw, or game-specific table rules.
- Foreground detection is not an always-on monitor; the current build does not use a background polling service or an overlay. A screen in Snake Engine cannot remain visible over a full-screen game, so this is not equivalent to the original engine's live in-game detection.
- Exact live-match detection cannot be recovered from the reference APK's compiled/stripped Flutter and native libraries without original source or a controlled instrumented reference build.
- Proprietary game-process hooks, memory reading/injection, anti-cheat bypass, and automatic competitive gameplay are not part of this independent build.
- The licensing service is not live until the Cloudflare D1 database ID, Worker secrets, deployment, and HTTPS endpoint are configured. The app must be given that endpoint before activation can succeed.
- Emulator checks do not replace real-device tests for Usage Access, supported game package IDs, OEM behavior, and overlay/lifecycle behavior.

## Forensic evidence boundaries

The King MC shader assets establish line/ball rendering concepts; class names in King MC and AKLoader establish that rebound and auto-queue components exist, but do not disclose their full implementation. Ninja's endpoint strings do not provide API schemas or server behavior. Static APK inspection does not prove runtime semantics. No proprietary source, credentials, or private service calls are copied into this project.
