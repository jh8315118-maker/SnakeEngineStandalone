# Snake Engine Standalone

An independent Android recreation built from the user-provided recovery ZIP and reference APK, with a server-authoritative one-device activation flow.

## Source

The complete public-safe source bundle is [SnakeEngineStandalone_PublicSource.zip](./SnakeEngineStandalone_PublicSource.zip). It contains the Flutter app, Android project, app assets, tests, and documentation. Original APK binaries, extracted proprietary native/Dart code, and private signing material are intentionally excluded.

## Rebuilt local features

- Separate package ID: \`com.snake.engine.standalone\`
- Local dashboard and supported-game list (8 Ball Pool, Carrom Pool, Soccer Stars)
- Installed-app detection, launch handoff, Play Store handoff, and refresh
- Foreground-app detection for supported games through Android Usage Access
- Local settings, device information, and help/community links
- One-device activation UI and Android Keystore-backed installation identity

## Detection boundary

Foreground-app detection confirms that a supported game package is currently foregrounded. It does not prove that a live match/table is open. The reference APK contains compiled Dart/native code, and the available files do not include the original Flutter source or proprietary native engine source; hidden match-detection behavior cannot be claimed as reproduced.

## Build verification

[GitHub Actions](./actions) runs source validation, Flutter analysis, widget tests, an Android release build, Android signature verification, and an emulator install/launch check. The CI signing key is disposable and the test APK is not published. A final installable APK requires the persistent signing identity and physical-device checks.

## Final signed release

The workflow at \`.github/workflows/final-release.yml\` uses the persistent private signing key supplied through the GitHub Actions repository secret \`SNAKE_ENGINE_RELEASE_BUNDLE_B64\`. Its base64 value represents a ZIP containing the PKCS12 keystore and Gradle signing properties. The keystore is never committed to this repository. The workflow uploads an APK only after Flutter analysis, widget tests, Android release compilation, signer fingerprint verification, and Android emulator install/launch checks pass.

## One-device licensing service

The Cloudflare Workers + D1 implementation is in \`server/\`. It generates keys on the server, stores keyed hashes, supports expiry durations from 1 day to 3,650 days (or no expiry), binds first activation to one installation, and provides admin revoke/reset actions. See [server deployment instructions](./server/README.md). The service is source code only until a Cloudflare D1 database and Worker secrets are configured and deployed. The app requires a working HTTPS API URL; it does not contain an embedded admin secret or default production endpoint.

The app's main screen is gated by server validation and revalidates when it returns to the foreground. If the licensing server is unavailable, the app fails closed rather than trusting an unverified local key.
