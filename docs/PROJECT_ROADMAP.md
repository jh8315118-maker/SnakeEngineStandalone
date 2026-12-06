# Standalone rebuild status

This is an independent, clean-room Android implementation informed by static inspection of the user-provided recovery source, the reference APK, and public product descriptions. It is not a recovered copy of Snake Engine's proprietary source or internal game algorithms.

## Implemented in the current source

1. **App shell** — Flutter dashboard, supported-game list, local settings, device information, Help/support screens, installed-game detection, and game launch / Play Store handoff.
2. **Background game detection** — Android Usage Access plus a user-visible foreground service that continues monitoring supported game packages after Snake Engine is left.
3. **Live 8 Ball Pool assist** — a user-enabled Android Accessibility service captures the visible game screen locally, uses on-device text recognition and image geometry to detect a pool table, cue ball, object balls, pockets, and match HUD/control evidence, then draws a non-touchable trajectory overlay.
4. **Live shot guidance** — current aim-line detection plus a clean-room clear-path guide for cue-ball contact, object-ball travel, and pocket direction. The offline practice predictor remains available separately.
5. **Auto Play (experimental)** — user-enabled gesture automation. It compares the visible cue direction with the best-shot guide, attempts to move the aim line toward that guide, waits for the updated screen, and releases the selected power-bar gesture after alignment. Three clean-room selection modes are available: Pro Fast (Balanced), Pro Player (Advanced tactics), and Fast Mode (Quick matches).
6. **No in-app licensing** — user-facing activation keys, account gates, subscriptions, licensing services, seller/admin login, key conversion/locking, and device binding have been removed. The Android release-signing certificate is retained only to sign APK builds and preserve Android update compatibility.
7. **Android release pipeline** — source validation, Flutter analysis, widget tests, Android native compilation, release APK signing verification, emulator install/launch, checksum generation, and artifact upload.

## Important feature boundaries

- **Match recognition is a visual estimate, not proprietary game-state access.** It uses table geometry, ball/pocket shape evidence, OCR text, and control-rail evidence. It can still miss a valid match or misclassify a visually similar screen. The on-device test must determine its accuracy in the real game.
- **Auto Play modes are clean-room scoring strategies, not the original engine's recovered algorithms.** The player/team group, called-shot requirements, spin, throw, cloth friction, game-specific rules, and every edge case are not fully understood. The current guidance can choose a poor or illegal shot. It must be observed and calibrated in actual games before treating Auto Play as reliable.
- **Auto Play requires a readable current aiming line, power-bar geometry, and positive OCR evidence that it is the player's turn ("Your turn", "Your shot", or "Your move").** When any signal is missing, ambiguous, or the game screen cannot be captured, it does not fire. This fail-closed turn gate reduces accidental shots but depends on the game's visible HUD text and OCR quality. It does not bypass anti-cheat, inspect game memory, inject into the game process, or call a remote game backend.
- **Android permissions are explicit.** Users must grant Usage Access for package monitoring and enable Snake Engine Live Assist in Android Accessibility settings for screen capture and gestures. Screen analysis and gesture execution stay on the device.
- **The offline trajectory practice model is still an approximation.** It does not model spin, throw, cloth friction, multiple object-ball collisions, or exact game-specific table rules. Its power preview does not calculate game shot speed or distance.
- **Physical-device validation is still required.** The CI emulator can verify app compilation, installation, and launch, but it does not include a logged-in 8 Ball Pool / Carrom game session or prove live visual recognition and gesture behavior on an OEM phone.

## Evidence boundaries



## Other known incomplete items

- A functional language selector (the reference strings show English and Filipino).
- A verified update-check/update prompt source and protocol.
- Official game version/signature compatibility rules.
- A complete verified original game catalog and game-specific feature set.
- Physical-device and real-game checks for Accessibility settings, screen coordinates, match recognition, cue alignment, power gestures, queue button OCR, battery behavior, and Android/OEM differences.

## Test status



## Scope exclusions retained by user request

Do not reintroduce account login, seller login, subscriptions, activation keys, key conversion/locking, device binding, or licensing gates. APK signing is only the Android package authenticity / update-compatibility mechanism.
