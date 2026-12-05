# Game and live-match detection

## Background foreground-game detection

The Game Detection screen requests Android Usage Access. After the user grants that access, the app starts a user-visible Android foreground service. The service checks usage events and reports when one of these supported packages is foregrounded:

- `com.miniclip.eightballpool` — 8 Ball Pool
- `com.miniclip.carrom` — Carrom Pool
- `com.miniclip.soccerstars` — Soccer Stars

This package monitor works independently of the Live Assist feature. It can identify the foreground app; it cannot distinguish a lobby, table, queue, or match by itself.

## Live 8 Ball Pool recognition and trajectory overlay

Live Assist is a separate, opt-in Android Accessibility service. The user must enable Snake Engine Live Assist in Android Accessibility settings and then turn on Live trajectory lines inside the app. When 8 Ball Pool is the foreground app, the service captures the visible screen locally, runs on-device text recognition, estimates the table bounds, pockets, cue ball, and object balls, and draws predicted paths in a non-touchable accessibility overlay.

The current match detector requires table geometry, cue/object-ball evidence, multiple pocket openings, and corroborating HUD or on-screen control evidence. Its result is a visual estimate with a confidence value. It does not inspect game-process memory or receive authoritative match state from the game. Lobby/profile/shop screens should not be reported as live matches, but false positives and false negatives remain possible until tested against real game screens on the target device.

The live trajectory estimate uses image-derived ball centers and a clean-room collision approximation. It is not the original Snake Engine algorithm and does not fully model spin, throw, cloth friction, all cushions, called shots, team ownership, or every game rule.

## Auto Play (experimental)

Auto Play is separately enabled by the user. It selects a geometry-based clear pocket path, attempts to align the visible cue direction, then uses a gesture to release the selected power-bar position. It will not release unless a match, readable aim line, cue/power geometry, and a positive OCR indicator such as "Your turn", "Your shot", or "Your move" are all detected. An explicit opponent-turn indicator overrides a positive match and causes it to wait. Missing, contradictory, or unclear OCR fails closed.

The shot selector does not reliably know solids/stripes ownership, called-shot requirements, ball-in-hand state, spin, throw, or all end-game rules. An apparently clear path is not proof of a legal or optimal shot. Keep Auto Play off until tested in a free/low-stakes practice setting.

## Auto Queue (experimental)

Auto Queue supports 8 Ball Pool and Carrom Pool. It uses visible Accessibility controls when available and on-device OCR as a fallback. It only considers explicit matchmaking/mode labels such as Find Match, Find Opponent, Quick Play, Join Table, and Carrom mode-entry labels. Generic standalone Play / Join labels and Play Again are intentionally ignored.

Before tapping a candidate, it checks nearby visible text for currency, fees, purchase, or paid-entry wording. When such context is detected, it pauses instead of tapping. This is a conservative visual safeguard, not a guarantee against every paid-entry flow; game UI, language, and OCR changes can defeat it. Do not treat Auto Queue as safe for paid tables without device-specific verification.

## Permissions, privacy, and Android behavior

- Usage Access is required for package-level background monitoring.
- Android Accessibility permission is separately required for Live Assist screen capture and touch gestures.
- The user must explicitly enable Live Assist, Auto Play, or Auto Queue in the app. Disabling them stops the corresponding analysis/automation behavior.
- Screen capture, OCR, visual analysis, trajectory calculation, and gesture decisions run locally on the device; this implementation does not send captured frames to a remote service.
- Android 11 or later is required for the current full-display screenshot API path. On Android 14 or later, window capture is used for Live Assist when an active accessibility window can be resolved.
- Android, OEM battery policies, protected game surfaces, device orientation, screen scaling, game UI updates, and OCR language can affect operation.

## Verification boundaries

Flutter analysis and widget tests cover the app UI and channel contract. GitHub Actions also builds the Android native code, verifies the APK signature, installs the app into an Android emulator, and launches it. That emulator does not contain an authenticated 8 Ball Pool or Carrom Pool session and therefore cannot prove live-match detection accuracy, overlay placement, Auto Play turn recognition, shot correctness, Auto Queue text detection, or purchase-screen blocking. Those behaviors require physical-device tests with the supported games installed. Use the [Android device validation checklist](DEVICE_TEST_CHECKLIST.md) and record the game version, Android version, screen orientation, and exact screen when testing.
