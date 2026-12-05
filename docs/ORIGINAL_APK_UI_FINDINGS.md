# Original Snake Engine 2.2.6 — device and subscription UI strings

This note records strings recovered directly from the user-supplied `SE_2.2.6.apk` on 2026-12-05. The most relevant user-facing strings were found in the compiled Flutter AOT library `lib/arm64-v8a/libapp.so`. They are evidence of UI concepts and message paths, not decompiled implementation logic.

## Device identity and key binding

Observed strings (English text as stored in the binary):

- `Device ID:`
- `Your device ID was copied successfully`
- `Please Enter the full device id.`
- `Enter device id`
- `Enter Other device id`
- `Activate For (*)`
- `Key was activated successfully for`
- `Attention, Lock the key will make it only work for this device id (*) and not others.`
- `Attention, convert to key will generate a CODE that will only work for this device ID (*) and not others.`
- `The target device already has an active subscription, please use another device ID`
- `This device subscription is linked from other device (*)`
- `Device was not found`
- `The Device ID was not found, please check it`
- `This device is already added`
- `You reached the limit of devices that you can add`
- `NOTE: ALL OTHER DEVICES WILL BE REMOVED`

These strings strongly suggest that the original UI exposed a copyable device identifier, allowed a key/code to be locked to a target device ID, and rejected a target already linked to another active subscription. The exact device identifier source, key format, and server-side matching rules are not exposed by these strings.

## One-device removal / renewal behavior

Observed strings:

- `This subscription is for a single device only`
- `Attention, if you remove this device, you will not be able to replace it with any other devices until you renew your subscription`

This is stronger than merely limiting simultaneous activations to one device. It implies that removing a device does not immediately free a transferable slot; replacement is gated by renewal. A clean-room implementation should preserve the single-device lock and make any administrator reset/reassignment an explicit controlled operation rather than treating removal as an ordinary logout.

## Subscription and game entitlement messages

Observed strings:

- `You don't have any active subscription for this game.`
- `No Features are listed for this subscription`
- `This game is not Installed on your device . please install it from Google Play first .`
- `This game version is not supported. please install other version . from * to #`
- `You are not connected to the internet, Snake Engine needs an active internet connection`
- `Please restart the app to load the subscription`
- `You can't activate. Tier is not the same`
- `The device you try to activate is BANNED`
- `You don't have enough balance to activate`
- `This device can have access to seller login. Please login to your account.`
- `https://www.snakeengine.com/topup/`

These messages indicate that the original product UI had game-specific subscription/feature availability, supported-game version checks, device/account status handling, and online subscription dependencies. They do not reveal the exact entitlement schema or the internal game-detection algorithm.

## Engineering implications for this independent project

1. Show the app's own stable installation/device ID to the user, with a copy action.
2. Let an administrator optionally pre-bind a newly generated key to that device ID; otherwise, first activation binds it.
3. Reject activation from any different device once a key is bound.
4. Make device reassignment a deliberate administrator/renewal action, with clear warning that removing a device does not automatically make the key transferable.
5. Track per-game entitlements and supported game versions only if those tiers/version rules are explicitly implemented and tested; do not invent hidden tier semantics.
6. Keep the network requirement visible because authoritative validation and revocation require a server.

## Limits of this evidence

All entries above are printable strings extracted from compiled AOT code. They reveal user-facing messages and possible navigation states. They do not prove which methods are called, how the original device ID is computed, what the original key code looks like, or how the app detects an active match. Those details remain unavailable without the original source or controlled runtime instrumentation.
