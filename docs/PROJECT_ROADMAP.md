# Standalone rebuild status

This is an independent implementation informed by static inspection of the user-supplied recovery source and reference APKs. It is not a recovered copy of proprietary Snake Engine source.

## Implemented in the current build source

1. **App shell** — recovered Flutter dashboard, supported-game list, local settings, device information, help/support screens, and game launch/store handoff.
2. **Background game detection** — Android Usage Access plus a user-visible foreground service that continues monitoring supported game packages after Snake Engine is left. It reports package detection in an ongoing notification; it does not establish whether a live match/table is active.
3. **Trajectory practice** — clean-room aspect-aware rectangular-table ray tracing with ball-radius inset, first object-ball collision, ghost-ball contact point, idealized cue/object-ball collision paths, cushion reflections, and six circular pocket openings.
4. **No in-app licensing** — user-facing activation keys, account gates, subscriptions, licensing services, and key-admin pages have been removed. The Android release-signing certificate is retained only to sign APK builds and preserve update compatibility.
5. **Android release pipeline** — Flutter analysis, widget tests, release APK compilation, signature verification, emulator install/launch, SHA-256 generation, and artifact upload.

## Known incomplete or unavailable behavior

- The offline trajectory preview does not model spin, throw, cloth friction, multiple object-ball collisions, or exact game-specific table rules. Its power slider is a visual guide only and does not change simulated speed or travel distance.
- Background package detection now runs in a visible Android foreground service after Usage Access is granted. It is not an always-on in-game overlay and does not identify live match state.
- Foreground-app detection cannot determine whether a live match/table is active. Exact live-match detection cannot be recovered from the reference APK's compiled/stripped Flutter and native libraries without original source or a controlled instrumented reference build.
- The reference APK's proprietary game-process hooks, memory reading/injection, and automatic live competitive gameplay are not part of this clean-room implementation.
- Emulator checks do not replace real-device tests for Usage Access, game package IDs, OEM behavior, and lifecycle behavior.

## Forensic evidence boundaries

The King MC shader assets establish line/ball rendering concepts; class names in King MC and AKLoader establish that rebound and auto-queue components exist, but do not disclose their full implementation. Ninja's endpoint strings do not provide API schemas or server behavior. Static APK inspection does not prove runtime semantics. No proprietary source, credentials, or private service calls are copied into this project.

## Background detection implementation update (2026-12-05)

- Added a Kotlin foreground service that checks Android Usage Access events after the user grants access. The service keeps monitoring after the Game Detection screen is left and updates an ongoing notification when a supported game package is foregrounded. Start/stop state is surfaced in the screen. CI is being used to compile and exercise this change.
- This closes the earlier limitation where polling stopped as soon as the Game Detection screen was paused. It still detects app/package foreground state only, not an actual match, board, or queue.

## Latest completeness audit (2026-12-05)

- Added `docs/ORIGINAL_APK_FEATURE_AUDIT.md` to distinguish original APK evidence from assumptions. The audit records the observed language selector (English/Filipino), update-check prompts, share action, social SVG assets, game/version compatibility messages, and the user-requested removals.
- Fixed the installed-only game-list setting, refreshed installed-game status when returning from games/settings, and restored the Android share sheet. Added aspect-aware offline billiards geometry, pocket-entry detection, and regression tests for pocket precedence and tangent contacts. The original share payload remains unknown.
- Still missing from the source-backed UI inventory: a working language selector, update-check flow, the original Discord invite, and official game version/signature compatibility checks. The Help screen now uses publicly confirmed Snake Engine Telegram, WhatsApp, and Facebook destinations; it no longer sends users to the generic Discord or Facebook homepages. These remaining items require verified language coverage, update source, Discord invite, and game-version rules.
- Exact original live-match detection and native trajectory behavior remain unverified; foreground package detection is not equivalent to match detection.

## Additional feature gaps from public product descriptions

The public product pages describe 8 Ball Pool aim lines, power indicators, trajectory prediction and Auto Play; Carrom Pool rebound lines, Auto Aim and Safe Mode; and Soccer Stars kick prediction, positioning guides and power control. The current standalone app does not reproduce these as live in-game features. It currently has an offline billiards practice predictor and foreground-package diagnostic only. Public product descriptions are secondary evidence, not proof of every feature in APK 2.2.6. See `docs/ORIGINAL_APK_FEATURE_AUDIT.md`.

A third-party version 2.2.6 download listing identifies Carrom Pool “Auto Table Join (AutoQueue)” and fixes/improvements to auto-play. A reseller feature page also describes three 8 Ball Pool Auto Play modes and game-search Auto Queue. These are secondary references, not source code or implementation specifications. Auto Play and Carrom AutoQueue are required feature gaps, but they must be reconstructed and verified rather than represented by non-functional controls.

## Latest verified build

The no-key release at commit `f31815ae2efe067ef4d3185cf654efd16fe05e46` completed successfully in GitHub Actions on 2026-12-05.

- Flutter analysis: passed with no issues.
- Automated Flutter/widget/math tests: 27 passed.
- Release APK: built and verified with APK Signature Scheme v2.
- Release signer: `CN=Snake Engine Standalone, OU=Android Release, O=Independent App Build, C=US`.
- Release certificate SHA-256: `8a8049cc51c79d1d7a40ba3e9aecc53589ac4cb5bf94672cec19afeb3861aef7`.
- Android 15 emulator: package `com.snake.engine.standalone` installed and launched successfully.
- Emulator smoke test: resolves the launcher activity, checks the running process, and records app logs on failure.
- Release artifact: `snake-engine-standalone-2.2.6-final-apk` (GitHub Actions run `47553479454`).

APK SHA-256: `d0edc3abb6388a6bd7a38ec78426be1a0fffaa7f11d559d72e9eb25b2b38ab4b`.

The emulator test verifies installation and launch only. It does not test every screen, real-game integration, live-match detection, or physical-device/OEM behavior. The physical-device checklist remains outstanding.
