# Snake Engine Standalone

An independent, keyless Android recreation scaffold built from the user-provided recovery ZIP and reference APK.

## Source

The complete public-safe source bundle is [SnakeEngineStandalone_PublicSource.zip](./SnakeEngineStandalone_PublicSource.zip). It contains the Flutter app, Android project, app assets, tests, and documentation. Original APK binaries, extracted proprietary native/Dart code, and private signing material are intentionally excluded.

## Rebuilt local features

- Separate package ID: `com.snake.engine.standalone`
- Local dashboard and supported-game list (8 Ball Pool, Carrom Pool, Soccer Stars)
- Installed-app detection, launch handoff, Play Store handoff, and refresh
- Local settings and device information
- Help/community links
- No activation keys, seller login, subscriptions, remote licensing, or device locking

## Recovery limits

The reference APK contains compiled Dart/native code. The available files do not include the original Flutter source or proprietary native engine source, so this repository does not claim to reproduce that engine or its hidden behaviors.

## Build verification

[GitHub Actions](./actions) runs source validation, Flutter analysis, widget tests, an Android release build, Android signature verification, and an emulator install/launch check. The CI signing key is disposable and the test APK is not published. A final installable APK still requires a persistent signing identity and physical-device checks.


## Current CI source corrections

The automated build applies the checked-in files under `ci_overrides/` to the extracted ZIP before running Flutter. These corrections declare nested recovered asset folders and fix the Help screen context parameter and the Settings switch color API. The archive is preserved as the uploaded recovery baseline; the overrides are versioned separately so their changes remain reviewable.


## Final signed release

The manual workflow at `.github/workflows/final-release.yml` uses the persistent private signing key supplied through the single GitHub Actions repository secret `SNAKE_ENGINE_RELEASE_BUNDLE_B64`. Its base64 value represents a ZIP containing the PKCS12 keystore and Gradle signing properties. The keystore is never committed to this repository. After those secrets are configured, run **Build final signed Android APK** from the Actions tab. The workflow uploads an APK only after Flutter analysis, widget tests, Android release compilation, signer fingerprint verification, and Android emulator install/launch checks pass.
