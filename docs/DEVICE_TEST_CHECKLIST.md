# Physical Android validation checklist

The GitHub Actions emulator smoke test is not a substitute for this device test. Use the release APK only after its release workflow has passed and an APK artifact is uploaded.

## Install and launch

- [ ] Install the signed APK on the Android phone.
- [ ] Confirm the package is `com.snake.engine.standalone`.
- [ ] Launch the app and confirm the home screen renders without a crash.
- [ ] Confirm the app can be closed and reopened.

## Supported-game list

- [ ] Confirm 8 Ball Pool, Carrom Pool, and Soccer Stars appear.
- [ ] Turn on **Show installed games only** and confirm uninstalled games disappear.
- [ ] Turn the filter off and confirm the full supported list returns.
- [ ] Refresh the list after installing/uninstalling a supported game.
- [ ] Launch each installed supported game from its game card.
- [ ] For an uninstalled game, confirm the Play Store handoff opens the correct listing.

## Game detection

- [ ] Open Game Detection and follow the Usage Access settings handoff.
- [ ] Grant Usage Access to Snake Engine Standalone.
- [ ] Return to the app and confirm the permission state changes.
- [ ] On Android 13+, allow the notification permission so the monitor status can appear in the notification shade.
- [ ] Launch each supported game and verify the ongoing notification names the detected foreground package without reopening Snake Engine.
- [ ] Return to Snake Engine and confirm the correct foreground package is reported.
- [ ] Confirm the Game Detection screen automatically starts the foreground monitor after Usage Access is granted.
- [ ] Leave Snake Engine, open each supported game, and verify the ongoing notification changes to the detected game.
- [ ] Return to Snake Engine and stop the monitor; confirm the notification is removed.
- [ ] Return to Snake Engine and confirm it no longer reports the game as foreground.
- [ ] Revoke Usage Access and confirm the screen returns to the permission-required state.
- [ ] Repeat after reboot and on the Android/OEM versions intended for release.

**Expected limitation:** the background monitor reports the foreground app package only. It does not detect a live match/table, display an in-game overlay, draw trajectory lines, or automate gameplay.

## Settings and sharing

- [ ] Open Settings and change the installed-only preference.
- [ ] Tap Share and confirm Android's system share sheet appears.
- [ ] Cancel the share sheet and confirm the app remains usable.
- [ ] Reset local settings and confirm defaults are restored.
- [ ] Open About Us and verify app name/version.

## Offline trajectory practice

- [ ] Open Trajectory Practice.
- [ ] Change the angle and confirm the predicted cue path changes.
- [ ] Move the cue ball position and confirm the path updates.
- [ ] Confirm a first object-ball collision displays the ghost-ball contact and object path.
- [ ] Change rebound count and confirm cushion reflections update.
- [ ] Aim a path through a pocket opening and confirm the path stops at the pocket.
- [ ] Check a grazing shot and confirm the preview remains responsive.
- [ ] Rotate the phone only if the intended release supports it; otherwise confirm portrait lock.

## Report results

For any failure, record the Android version, device manufacturer/model, exact screen, steps to reproduce, and whether Usage Access was granted. Do not send account passwords, private game data, or personal identifiers.
