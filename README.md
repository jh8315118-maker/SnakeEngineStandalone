# Snake Engine Standalone

An independent Android recreation based on the user-provided recovery source and reference APK.

## Included features

- Separate Android package: `com.snake.engine.standalone`
- Recovered-style home dashboard and supported-game list
- Installed-game detection, launch handoff, Play Store handoff, installed-only filtering, and local settings
- Background foreground-app detection for supported game packages through Android Usage Access, using a visible Android foreground service and ongoing notification
- Optional on-device 8 Ball Pool Live Assist using Android Accessibility screen capture, OCR, visual table/ball detection, and a non-touchable trajectory overlay
- Experimental Auto Play with geometry-based shot selection and a fail-closed OCR turn gate; experimental Auto Queue for 8 Ball Pool and Carrom Pool with explicit matchmaking labels and nearby fee/purchase-text blocking
- Offline billiards trajectory practice with aspect-aware table geometry, first object-ball contact, ghost-ball contact point, cushion reflections, and six pocket openings
- Android system share sheet, recovered help and community links
- No user-facing key, account, activation, subscription, or licensing system

## Detection boundary

Background detection identifies when one of the supported Android game packages is foregrounded, even after Snake Engine is left. It requires Usage Access and the Android foreground-service notification. That package monitor alone does not establish whether a live match is active. Separately, the user-enabled Live Assist Accessibility service analyzes the visible 8 Ball Pool screen locally and estimates whether a match is active; this visual estimate is not authoritative game-state access and still needs real-device accuracy testing.

## Trajectory boundary

The practice model is clean-room geometry for an offline practice screen. It includes first object-ball collision, ghost-ball contact, ideal equal-mass collision paths, rectangular cushion reflections, and circular pocket entry detection. The power control is a visual preview only; it does not calculate speed or travel distance. Spin, throw, cloth friction, and game-specific table rules remain unmodeled. It does not read or control another app.

## Physical-device release checks

Use the [Android device validation checklist](docs/DEVICE_TEST_CHECKLIST.md) after the emulator checks pass. Usage Access, foreground-game behavior, and OEM lifecycle behavior still need validation on a real phone.

## Original APK feature audit

See [the evidence-based feature audit](docs/ORIGINAL_APK_FEATURE_AUDIT.md) for the original APK's observed UI labels/assets, features intentionally removed at your request, and remaining items that still need verified implementation.

## Live assist limitations

Live match recognition, trajectories, Auto Play, and Auto Queue are clean-room visual/gesture heuristics, not recovered Snake Engine internals. Match detection can misclassify similar screens; shot guidance does not fully model game rules, spin, throw, cloth friction, or all collisions. Auto Play requires clear table recognition, an aim line, power-bar geometry, and OCR evidence of the player's turn; unclear signals cause it to wait. Auto Queue relies on visible/accessibility labels and pauses near fee or purchase text, but this visual safeguard is not a guarantee. Test in low-stakes/free environments before enabling automation.

## Original engine limitations

The reference APK contains compiled/stripped Flutter and native libraries, not the original readable source. Static APK inspection and other engines' metadata do not reveal the exact proprietary live-match detection or trajectory algorithms. The project does not claim those internals have been reproduced.

## Build and signing

[GitHub Actions](./actions) runs source validation, Flutter analysis, widget tests, Android release compilation, APK signature verification, and Android emulator install/launch checks.

The app has no activation-key system. The persistent Android release-signing certificate remains in GitHub Actions solely to sign the APK so Android can verify the publisher and allow updates to install over the same app. It is not an in-app key, license, or activation feature. The signing keystore is never committed to the repository.
