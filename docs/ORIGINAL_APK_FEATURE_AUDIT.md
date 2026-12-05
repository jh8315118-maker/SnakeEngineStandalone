# Snake Engine 2.2.6 — original APK feature audit

This audit is based on static inspection of the user-provided `SE_2.2.6.apk` on 2026-12-05. It separates directly observed APK evidence from interpretation. It is a completeness checklist, not a claim that proprietary internals have been reproduced.

## Directly observed app-level UI labels and assets

| Evidence in the original APK | What it supports | Current standalone status |
|---|---|---|
| `Supported Games`, `Game Selection`, `Game` | A supported-game catalog and game-selection UI existed | A launcher/catalog exists for 8 Ball Pool, Carrom Pool, and Soccer Stars; exact original catalog layout and all entries still need comparison |
| `Settings` | Settings screen existed | Present |
| `Language`, `Select Language`, `selected_language`, `English`, `Filipino` | Language-selection UI and at least English and Filipino labels were present | Not implemented as a functional language selector yet |
| `Update`, `Checking For Update`, `New Update`, `Update Now` | An update-check/update-prompt flow existed | Not implemented; original update endpoint/protocol is unknown |
| `Share`, `Share...` | A share action existed | Implemented as an Android text-share sheet; original share payload is not known |
| `assets/discord.svg`, `assets/facebook.svg`, `assets/telegram.svg`, `assets/whatsapp.svg` | These social-brand assets shipped in the APK | Help links now use the publicly confirmed Telegram channel, WhatsApp channel, and Facebook page. The original Discord invite is still unknown and is not replaced with a generic Discord homepage |
| `Device ID:`, `Add Device`, `Shared Devices:`, device-added/removed messages | Device-management UI existed | Intentionally removed with the in-app key/device-locking system, per the user's latest scope |
| `Subscription`, `Subscription Selection`, `Get Subscription`, `Features:`, subscription error messages | Subscription/feature-entitlement UI existed | Intentionally removed; no in-app account, activation, key, or subscription gate |
| `Login`, `Login only for sellers`, Facebook login strings | Account/seller login UI existed | Intentionally removed; no seller/admin login |
| `This game is not Installed`, `This game version is not supported`, `The game you have installed is not OFFCIAL version` | Original app checked game installation and version/official-package compatibility | Current app checks installation/launch package only; exact version/signature compatibility validation is not implemented |

## Important false positives to avoid

The string `Overlay` appears in the Flutter AOT library, but the same binary also contains generic Flutter framework strings such as “An overlay lets widgets float on top of other widget children.” That string alone does **not** prove that the original app exposed a persistent Android overlay feature. Likewise, generic `Canvas.drawLine` and `Path.lineTo` strings are Flutter framework APIs, not proof of a specific shot-tracker algorithm.

The original APK contains a compiled Flutter AOT library (`libapp.so`) and a stripped native library (`libengine.so`). Their presence confirms compiled Dart/native components, but static strings do not reveal the full screen flow, line geometry, match detection, game hooks, or remote update protocol.

## What is not established by this APK inspection

- No reliable app-specific evidence from the original Snake Engine APK strings alone establishes the exact algorithm for live-match detection.
- The original Snake Engine APK's static strings do not reveal Auto Play or Auto Queue algorithms. Secondary distribution/marketing references do list Auto Table Join (AutoQueue) and Auto Play improvements for v2.2.6, but they do not disclose implementation details and are not proof of the exact runtime behavior.
- The exact full supported-game catalog, supported language list, update URL/protocol, share payload, and all feature entitlement names remain to be recovered from the original runtime or trustworthy product documentation.
- Exact native trajectory physics, cushion behavior, ball/pocket detection, and game-version offsets are not recoverable from the readable strings alone.

## Completion work identified from this audit

1. Compare the complete supported-game list and original home-screen layout against the original APK at runtime.
2. Implement and test the original language-selection flow once the full supported language list and translations are verified.
3. Implement a safe update-check flow only after the original update source/protocol or an explicitly chosen standalone release source is established.
4. Verify the restored Android share sheet's payload against the original app. Telegram, WhatsApp, and Facebook destinations are now grounded in public Snake Engine references; the original Discord invite remains unverified and is omitted.
5. Add official-game version/signature compatibility checks only if the supported versions and rules can be verified.
6. Validate foreground-game detection and Live Assist on physical Android devices. Usage Access still reports only the foreground package; the separate Accessibility service now estimates live 8 Ball Pool matches from the visible screen, but accuracy, overlay placement, turn detection, shot guidance, and queue behavior remain to be verified in real gameplay.
7. Continue improving the offline trajectory practice model, while clearly distinguishing it from the original proprietary live engine until its behavior can be measured against controlled reference shots.

## Scope exclusions retained by user request

The standalone edition must not reintroduce account login, seller login, subscriptions, activation keys, key conversion/locking, device binding, or licensing gates. APK release signing remains solely for Android package authenticity and update compatibility.

## Public product descriptions (secondary evidence, not APK proof)

The public Snake Engine website currently advertises these feature categories:

| Game | Publicly advertised capabilities | Not yet reproduced in the standalone build |
|---|---|---|
| 8 Ball Pool | Aim lines, power indicators, trajectory prediction; the homepage also lists Auto Play, Aim Assist, and Power Guide | Experimental clean-room implementation now includes on-device table/ball recognition, a non-touchable live trajectory overlay, and gesture-based Auto Play. Real-match accuracy, turn recognition, shot quality, and original-engine parity remain unverified |
| Carrom Pool | Rebound lines, Auto Aim, Safe Mode; secondary v2.2.6 listing mentions Auto Table Join (AutoQueue) | Experimental Auto Queue is implemented for explicit matchmaking controls; live puck recognition, rebound prediction, Auto Aim, and Safe Mode are not implemented |
| Soccer Stars | Kick prediction, position guide, power control | Live field/player recognition, kick prediction overlay, position guide, and power control |
| All supported games | Overlay-based activation and automatic compatibility updates are described on the public download page | Foreground-package monitoring is implemented; the live trajectory overlay is currently 8 Ball Pool-only. Verified game-version compatibility and automatic update flow remain unimplemented |

Sources: [Snake Engine public homepage](https://www.snakeengine.com/), [public download/compatibility page](https://www.snakeengine.com/download), [official Telegram channel](https://t.me/SnakeEngine), and [Snake Engine announcement identifying its verified Facebook profile](https://www.issuewire.com/snake-engine-launches-its-official-telegram-channel-surpassing-200k-subscribers-1846791425992025). These public references establish the current destinations, not necessarily the exact original 2.2.6 in-app links. Treat them as a secondary feature checklist only; they do not prove that every advertised feature existed in the exact user-supplied 2.2.6 APK, nor do they disclose implementation details.

A third-party download listing for Snake Engine v2.2.6 lists Carrom Pool updates including “Auto Table Join (AutoQueue),” improved auto-play performance, and auto-play bug fixes. A separate reseller video page describes 8 Ball Pool Auto Play as having three modes and Auto Queue as searching for games automatically. These sources support adding Auto Play and Carrom AutoQueue to the feature checklist, but they do not disclose the underlying algorithms or prove exact UI behavior. References: https://shadow8bp.com/downloads/?file=aimking-0&platform=android and https://www.snakevip.com/pages/videos. Treat both as secondary sources.

## Native/manifest observations

The APK manifest declares a helper daemon, multiple proxy/transparent activities and services, and a VPN service. The native `libengine.so` dynamic imports include `process_vm_readv`, `mmap`, `mprotect`, `dlsym`, `dl_iterate_phdr`, and low-level process/thread functions. These are concrete signs that the original package includes native process/system integration beyond a simple Flutter launcher. They do not, by themselves, reveal which target process is inspected, what data is read, or the exact purpose of each helper component.

The manifest does not declare `SYSTEM_ALERT_WINDOW`; therefore, do not assume a conventional Android draw-over-other-apps permission is how version 2.2.6 presents its UI. The proxy activities and native library require runtime investigation to understand. The standalone project intentionally does not copy the original VPN/proxy/daemon architecture or broad unrelated permissions.

## Version 2.2.6 release-note evidence

A Snake Engine Telegram release post for version 2.2.6 says the release added support for the latest 8 Ball Pool version, fixed Carrom Pool and Facebook login issues, improved stability/compatibility, and added a secondary Facebook login method. The post does not specify the exact supported game build numbers or clearly explain whether the Facebook method is an in-app account flow or a game-login handoff. Do not recreate an account/seller login or guess at the Facebook flow; verify it from the original app at runtime first.

Source: [Snake Engine Telegram channel — version 2.2.6 release post](https://t.me/s/SnakeEngine). This is release-note evidence, not implementation documentation.
