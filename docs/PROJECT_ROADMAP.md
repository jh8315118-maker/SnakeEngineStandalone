# Standalone rebuild status

This is an independent implementation informed by static inspection of the user-supplied recovery source and reference APKs. It is not a recovered copy of proprietary Snake Engine source.

## Implemented in the current build source

1. **App shell** — recovered Flutter dashboard, supported-game list, local settings, device information, help/support screens, and game launch/store handoff.
2. **Foreground game detection** — Android Usage Access permission flow and a MethodChannel bridge that reads foreground/background activity events for the supported package allowlist. It detects the foreground app only; it does not establish whether a live match/table is active.
3. **Trajectory practice** — clean-room rectangular-table ray tracing with ball-radius inset, first object-ball collision, ghost-ball contact point, idealized cue/object-ball collision paths, and cushion reflections.
4. **No in-app licensing** — user-facing activation keys, account gates, subscriptions, licensing services, and key-admin pages have been removed. The Android release-signing certificate is retained only to sign APK builds and preserve update compatibility.
5. **Android release pipeline** — Flutter analysis, widget tests, release APK compilation, signature verification, emulator install/launch, SHA-256 generation, and artifact upload.

## Known incomplete or unavailable behavior

- The offline trajectory preview does not yet model pockets, spin, throw, cloth friction, or exact game-specific table rules.
- Foreground detection refreshes while its diagnostic screen is open; there is no always-on in-game overlay.
- Foreground-app detection cannot determine whether a live match/table is active. Exact live-match detection cannot be recovered from the reference APK's compiled/stripped Flutter and native libraries without original source or a controlled instrumented reference build.
- The reference APK's proprietary game-process hooks, memory reading/injection, and automatic live competitive gameplay are not part of this clean-room implementation.
- Emulator checks do not replace real-device tests for Usage Access, game package IDs, OEM behavior, and lifecycle behavior.

## Forensic evidence boundaries

The King MC shader assets establish line/ball rendering concepts; class names in King MC and AKLoader establish that rebound and auto-queue components exist, but do not disclose their full implementation. Ninja's endpoint strings do not provide API schemas or server behavior. Static APK inspection does not prove runtime semantics. No proprietary source, credentials, or private service calls are copied into this project.
