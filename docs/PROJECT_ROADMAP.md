# Standalone rebuild status

This is an independent implementation informed by static inspection of the user-supplied recovery source and reference APKs. It is not a recovered copy of proprietary Snake Engine source.

## Implemented in the current build source

1. **App shell** — recovered Flutter dashboard, supported-game list, local settings, device information, help/support screens, and game launch/store handoff.
2. **Foreground game detection** — Android Usage Access permission flow and a MethodChannel bridge that reads foreground/background activity events for the supported package allowlist. It detects the foreground app only; it does not establish whether a live match/table is active.
3. **Trajectory practice** — clean-room aspect-aware rectangular-table ray tracing with ball-radius inset, first object-ball collision, ghost-ball contact point, idealized cue/object-ball collision paths, cushion reflections, and six circular pocket openings.
4. **No in-app licensing** — user-facing activation keys, account gates, subscriptions, licensing services, and key-admin pages have been removed. The Android release-signing certificate is retained only to sign APK builds and preserve update compatibility.
5. **Android release pipeline** — Flutter analysis, widget tests, release APK compilation, signature verification, emulator install/launch, SHA-256 generation, and artifact upload.

## Known incomplete or unavailable behavior

- The offline trajectory preview does not model spin, throw, cloth friction, multiple object-ball collisions, or exact game-specific table rules. Its power slider is a visual guide only and does not change simulated speed or travel distance.
- Foreground detection refreshes while its diagnostic screen is open; there is no always-on in-game overlay.
- Foreground-app detection cannot determine whether a live match/table is active. Exact live-match detection cannot be recovered from the reference APK's compiled/stripped Flutter and native libraries without original source or a controlled instrumented reference build.
- The reference APK's proprietary game-process hooks, memory reading/injection, and automatic live competitive gameplay are not part of this clean-room implementation.
- Emulator checks do not replace real-device tests for Usage Access, game package IDs, OEM behavior, and lifecycle behavior.

## Forensic evidence boundaries

The King MC shader assets establish line/ball rendering concepts; class names in King MC and AKLoader establish that rebound and auto-queue components exist, but do not disclose their full implementation. Ninja's endpoint strings do not provide API schemas or server behavior. Static APK inspection does not prove runtime semantics. No proprietary source, credentials, or private service calls are copied into this project.

## Latest completeness audit (2026-12-05)

- Added `docs/ORIGINAL_APK_FEATURE_AUDIT.md` to distinguish original APK evidence from assumptions. The audit records the observed language selector (English/Filipino), update-check prompts, share action, social SVG assets, game/version compatibility messages, and the user-requested removals.
- Fixed the installed-only game-list setting, refreshed installed-game status when returning from games/settings, and restored the Android share sheet. Added aspect-aware offline billiards geometry, pocket-entry detection, and regression tests for pocket precedence and tangent contacts. The original share payload remains unknown.
- Still missing from the source-backed UI inventory: a working language selector, update-check flow, verified original social destinations, and official game version/signature compatibility checks. These must be implemented only after their supported languages, update source, destinations, and version rules are established.
- Exact original live-match detection and native trajectory behavior remain unverified; foreground package detection is not equivalent to match detection.

## Additional feature gaps from public product descriptions

The public product pages describe 8 Ball Pool aim lines, power indicators, trajectory prediction and Auto Play; Carrom Pool rebound lines, Auto Aim and Safe Mode; and Soccer Stars kick prediction, positioning guides and power control. The current standalone app does not reproduce these as live in-game features. It currently has an offline billiards practice predictor and foreground-package diagnostic only. Public product descriptions are secondary evidence, not proof of every feature in APK 2.2.6. See `docs/ORIGINAL_APK_FEATURE_AUDIT.md`.

No Auto Queue behavior has been verified for Snake Engine 2.2.6. It remains out of scope unless supported by direct evidence from the original app.

## Latest verified build

The no-key release build at commit `b6bad40ff2607acf4728f77b7b566098a5b283f3` completed successfully in GitHub Actions on 2026-12-05. Flutter analysis and widget tests passed; the APK was built, verified with APK Signature Scheme v2 using the persistent standalone release certificate, installed and launched on an Android 15 emulator, checksummed, and uploaded as artifact `snake-engine-standalone-2.2.6-final-apk`.

APK SHA-256: `806aae160798d3a889bc8e49d56d124286d7ab513ea3fe533bec7fc59b3140a3`.

The emulator test verifies installation and launch only. It does not test every screen, real-game integration, live match detection, or physical-device/OEM behavior. The physical-device checklist remains outstanding.
