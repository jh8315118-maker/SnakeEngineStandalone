# Physical Android validation checklist

The GitHub Actions emulator smoke test verifies app installation and launch only. It does not prove actual 8 Ball Pool / Carrom recognition, live trajectory accuracy, Auto Play, or Auto Queue. Run these checks on the target Android phone with the actual games installed.

## Install and launch

- [ ] Install the latest signed APK after the final-release workflow succeeds.
- [ ] Confirm the package is `com.snake.engine.standalone`.
- [ ] Launch the app; confirm the home screen renders without a crash.
- [ ] Close and reopen the app.
- [ ] Confirm there is no activation-key, account, subscription, seller-login, or device-binding gate.

## Supported-game list

- [ ] Confirm 8 Ball Pool, Carrom Pool, and Soccer Stars appear.
- [ ] Turn on **Show installed games only** and confirm uninstalled games disappear.
- [ ] Turn the filter off and confirm the full list returns.
- [ ] Refresh after installing or uninstalling a supported game.
- [ ] Launch each installed supported game from its game card.
- [ ] For an uninstalled game, confirm the Play Store handoff opens the correct listing.

## Background game detection

- [ ] Open Game Detection and follow the Usage Access settings handoff.
- [ ] Grant Usage Access to Snake Engine Standalone.
- [ ] On Android 13+, allow notifications so the ongoing monitor status can appear.
- [ ] Leave Snake Engine, open each supported game, and confirm the foreground-package notification changes to the right game.
- [ ] Return to Snake Engine and confirm it reports the correct foreground package.
- [ ] Stop monitoring and confirm the notification is removed.
- [ ] Reboot and repeat; record any OEM battery-management behavior.

## Live Assist permission and screen overlay

- [ ] Open Game Detection and choose **Open Accessibility settings**.
- [ ] Enable Snake Engine Live Assist. Review the Android accessibility disclosure before enabling it.
- [ ] Return to Snake Engine and confirm the service is reported as enabled.
- [ ] Enable **Live trajectory lines**.
- [ ] Open 8 Ball Pool. Confirm the overlay appears only while that game is foregrounded.
- [ ] Switch to a lobby, profile, shop, or other non-match screen. Confirm the app does not label it as a live match.
- [ ] Enter a live table and confirm the status changes to match detected.
- [ ] Confirm the overlay shows the cue ball marker, cue path, object-ball path, and pocket guide.
- [ ] Manually rotate the aim wheel. Confirm the observed aim line and prediction refresh as the cue changes.
- [ ] Check that the overlay does not block game taps, menus, or the cue controls.
- [ ] Leave 8 Ball Pool. Confirm the overlay disappears and match status resets.
- [ ] Disable Live Assist and confirm screen analysis / overlay stops.
- [ ] Repeat with different table backgrounds, lighting, screen resolutions, and orientations.

## Auto Play

Test this first in an unranked / low-stakes practice environment. Start with Auto Play disabled.

- [ ] Confirm the three modes appear: **Pro Fast**, **Pro Player**, and **Fast Mode**.
- [ ] Change the mode, leave and reopen Game Detection, and confirm the selected mode persists.
- [ ] Set a conservative power value and confirm it persists.
- [ ] Enable Live Assist and Auto Play.
- [ ] On your turn, confirm the current aiming line is recognized.
- [ ] Confirm Auto Play remains idle on the opponent's turn even if an aiming line is visible.
- [ ] Confirm Auto Play requires visible OCR text indicating "Your turn", "Your shot", or "Your move" before making any aim/release gesture; if the text is absent or unclear, it must wait.
- [ ] Confirm Auto Play attempts to align the cue to the best-shot guide and waits for a new screen frame before releasing.
- [ ] Confirm the selected power gesture is applied only after the aiming line is within tolerance.
- [ ] On an opponent turn, confirm Auto Play does not release a shot.
- [ ] During a lobby, loading screen, or unclear table state, confirm Auto Play does not fire.
- [ ] Confirm it does not repeatedly fire more than once during a single turn.
- [ ] Manually correct a shot and confirm the assist does not fight your input unexpectedly.
- [ ] Test misses, blocked paths, ball-in-hand, break shots, solids/stripes, and end-game 8-ball situations. Record any incorrect target or unsafe release.

**Important:** Auto Play is a clean-room aiming heuristic. It does not yet verify every game rule, group assignment, called-shot requirement, spin, or edge case. Do not use it in a match where an incorrect gesture would matter until these checks are satisfactory.

## Auto Queue

- [ ] Enable Auto Queue while the Live Assist Accessibility service is enabled.
- [ ] In 8 Ball Pool, verify it detects a visible Find Match / Find Opponent / Quick Play / Join Table control.
- [ ] In Carrom Pool, verify it detects the intended Auto Table Join / Quick Play / Join Table control.
- [ ] Confirm it reacts only to the visible intended queue control and does not tap unrelated menus.
- [ ] Display a paid-table or purchase screen with a visible coin/fee label near the queue control; confirm Auto Queue pauses instead of tapping.
- [ ] Confirm it does not trigger a purchase, coin top-up, paid-table entry, or payment confirmation.
- [ ] Confirm generic standalone Play / Join labels and Play Again controls are ignored.
- [ ] Confirm it does not tap the same button repeatedly while the game is loading or matchmaking.
- [ ] Disable Auto Queue and confirm tapping stops.
- [ ] Test with different language settings and screen resolutions; record any button text not recognized by OCR.

## Settings, sharing, and offline practice

- [ ] Change the installed-only preference and confirm it persists.
- [ ] Tap Share and confirm Android's system share sheet appears.
- [ ] Cancel the share sheet and confirm the app remains usable.
- [ ] Reset local settings and confirm defaults are restored.
- [ ] Open About Us and verify app name/version.
- [ ] Open Trajectory Practice; change angle, cue position, and rebound count.
- [ ] Confirm first object-ball contact, ghost-ball location, and pocket stopping behave as expected.
- [ ] Test grazing shots and confirm the preview remains responsive.

## Report results

For any failure, record Android version, device manufacturer/model, game version, screen orientation, exact screen, steps to reproduce, and whether Usage Access / Live Assist were enabled. Capture screenshots or a short screen recording when it helps reproduce an issue. Do not send game-account passwords, purchase details, or private identifiers.
