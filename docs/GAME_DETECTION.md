# Background game detection

## Implemented behavior

The Game Detection screen requests Android Usage Access. After the user grants that access, the app starts a user-visible Android foreground service. The service continues checking recent Android usage events after the user leaves Snake Engine and updates an ongoing notification when one of these packages becomes the foreground app:

- `com.miniclip.eightballpool` — 8 Ball Pool
- `com.miniclip.carrom` — Carrom Pool
- `com.miniclip.soccerstars` — Soccer Stars

The service can be stopped from the Game Detection screen. Android may restrict or stop foreground services according to battery/OEM policies; the ongoing notification is intended to make the monitoring visible.

## What it detects—and what it does not

This is automatic foreground-package detection, not live-match detection. It can tell that a supported game app is open. It cannot tell whether the user is in a lobby, match, table, result screen, or queue. It does not capture game frames, read game memory, draw lines over another app, or send gameplay input.

The trajectory screen remains an offline practice model. It is not connected to the live game state.

## Permissions and Android behavior

- `android.permission.PACKAGE_USAGE_STATS` is a special app-op permission granted by the user in Android Settings.
- `FOREGROUND_SERVICE` and `FOREGROUND_SERVICE_SPECIAL_USE` support the visible background monitor on recent Android releases.
- The app starts the monitor only after the user has granted Usage Access from the visible app.
- Android notification settings and OEM battery policies may affect notification visibility and service lifetime. On Android 13 and later, the app requests notification permission when starting the monitor; denying it can hide the notification from the shade even though Android may still show the foreground service in system task management.
- The app does not request Accessibility access, overlay permission, or game-process access for this feature.

## Verification still required

Automated tests cover the Flutter channel contract and UI state transitions. CI must also compile the Kotlin service, install the app on the Android emulator, start/stop the service, and verify that the foreground service does not crash. Physical-device testing is still required for each target Android/OEM release.

## Remaining functionality

- Detecting a live match/table requires a separately verified game-state recognition method.
- Live trajectory lines require actual board/ball recognition and validated game-specific physics.
- Auto Play and Auto Queue behavior have not been reconstructed or verified; package detection alone cannot implement them.
