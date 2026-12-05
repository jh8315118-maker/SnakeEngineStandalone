# Standalone rebuild roadmap

This is an independent implementation informed by static inspection of user-supplied APKs. It is not a recovered copy of proprietary Snake Engine source.

## Work areas

1. **App shell** — restore a coherent home/game-selection/profile/settings/help layout using the recovered assets and independently authored widgets.
2. **Licensing** — one-device server-authoritative keys with browser-based administration; see `LICENSING_AND_DEVICE_BINDING.md`.
3. **Trajectory engine** — clean-room 2D table geometry, ball collision model, cushion rebounds, spin approximation, target-ball/ghost-ball visualization, configurable line styles.
4. **Overlay integration** — only through documented/consented Android APIs and user-controlled practice workflows; no process-memory hooks or bypassing game protections.
5. **Game support** — 8 Ball Pool first, then Carrom Pool and Soccer Stars as separate physics/rules modules. Do not assume one game's geometry applies to another.
6. **Quality** — deterministic unit tests, device smoke tests, release signing, accessibility, and documented limitations.

## Current concrete implementation

`lib/engine/trajectory.dart` now contains a dependency-free rectangular-table ray tracer with ball-radius inset and cushion reflections. `test/trajectory_test.dart` covers straight paths, a side rebound, and invalid direction. This is a foundation for a local practice visualizer, not a complete pool solver and not a live-game automation bot.

## Forensic evidence boundaries

See `recovered_reference/THIRD_PARTY_APK_FORENSIC_AUDIT.md`. The King MC shader assets establish line/ball rendering concepts; the class names in King MC and AKLoader establish that rebound and auto-queue components exist, but do not disclose their full implementation. Ninja's endpoint strings do not provide API schemas or server behavior. No credentials or private service calls are included.
