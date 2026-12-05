# Foreground game detection

## Implemented behavior

The Android build includes a clean-room foreground-app detector for the supported package IDs declared in the app manifest:

- \`com.miniclip.eightballpool\` — 8 Ball Pool
- \`com.miniclip.carrom\` — Carrom Pool
- \`com.miniclip.soccerstars\` — Soccer Stars

The Game Detection screen asks the user to grant Android Usage Access, opens the system Usage Access settings page, and checks the most recent foreground/background activity events through \`UsageStatsManager.queryEvents\`. The screen refreshes every two seconds while it is open and stops polling when the app is paused or the screen is disposed.

The Android implementation uses a Flutter MethodChannel in the app's MainActivity. It checks \`AppOpsManager.OPSTR_GET_USAGE_STATS\` before reading usage events. No accessibility service, game-process hook, memory inspection, input automation, or anti-cheat bypass is used.

## What the status means

The detector can identify a supported app package from Android activity events. It cannot determine whether the user is inside a live match, table, lobby, or game session. A package being foregrounded is not proof of a match being active.

This is a foreground-detection diagnostic screen, not a persistent background monitor. While Snake Engine itself is on screen, Android reports Snake Engine as the foreground app. The current build does not run a background polling service or an always-on overlay. Therefore it does not claim to keep showing a live game status while the user is actively playing another full-screen app.

## Permission and platform behavior

- \`android.permission.PACKAGE_USAGE_STATS\` is a special app-op permission. The user grants it in Android Settings; it is not a normal runtime permission dialog.
- Usage event history may be unavailable while the user profile is locked, after permission revocation, or on some OEM-modified builds.
- The implementation replays the latest \`ACTIVITY_RESUMED\` / \`MOVE_TO_FOREGROUND\` and \`ACTIVITY_PAUSED\` / \`MOVE_TO_BACKGROUND\` events from a 24-hour query window.
- Polling runs only while the Game Detection screen is open. It stops when the app is paused or the screen is disposed.
- The supported-game allowlist is currently fixed in the app; there is no user-editable game catalog.

## Verification still required

The Android CI build must compile the Kotlin bridge and Dart screen, pass Flutter analysis and widget tests, and pass emulator install/launch smoke checks. Those checks do not replace physical-device validation. On a real device, grant Usage Access, launch each supported game, return to Snake Engine, revoke permission, and repeat on the Android versions and OEM devices the release will support.

## Why exact Snake Engine behavior is not claimed

The original reference APK contains compiled Dart/native code, not the original Flutter/native source. Static inspection cannot establish its complete runtime detection algorithm or determine how it distinguishes a live match from a lobby. Exact proprietary match-detection behavior cannot be reconstructed from package names, strings, or unrelated APK class names. This project implements only the documented Android foreground-app capability and states its limits honestly.

## Official Android references

- UsageStatsManager event queries: https://developer.android.com/reference/android/app/usage/UsageStatsManager
- UsageStats foreground duration: https://developer.android.com/reference/android/app/usage/UsageStats
- PACKAGE_USAGE_STATS permission: https://developer.android.com/reference/android/Manifest.permission#PACKAGE_USAGE_STATS
