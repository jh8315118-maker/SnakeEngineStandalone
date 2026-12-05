# Foreground game detection — implementation specification

## What "the game is open" means

The standalone app can detect whether a supported game package is the current foreground app (or was most recently resumed) only after the Android user explicitly grants Usage Access. This is the appropriate Android-supported mechanism for a normal third-party app. It does not inspect game memory, inject code, hook the game process, or infer internal game states.

## Android API and permission

- Declare `android.permission.PACKAGE_USAGE_STATS` in the Android manifest.
- Explain why access is needed and provide a button that opens `Settings.ACTION_USAGE_ACCESS_SETTINGS`.
- Check the app-op/usage access grant before querying.
- Query `UsageStatsManager.queryEvents(now - shortWindow, now)` and inspect the latest `ACTIVITY_RESUMED` / `MOVE_TO_FOREGROUND` and `ACTIVITY_PAUSED` / `MOVE_TO_BACKGROUND` events, with API-level-aware handling.
- Do not rely on `queryUsageStats` aggregate totals as a real-time foreground signal. Android documents those as aggregated usage intervals.
- Handle null/empty event streams, locked user, OEM variations, permission revocation, and app process restarts.
- Poll only while a user-enabled detection feature is active; use a modest interval and stop when disabled. Do not run a persistent background service solely to poll.

## Supported game catalog

Keep package IDs in a maintained allowlist with a display name and game-specific feature support. Do not guess package IDs from app labels. The user should be able to select which installed supported game to watch. Package visibility and Android version restrictions must be handled explicitly.

## UI state

Expose four honest states:
1. Usage access required.
2. Waiting for a supported game.
3. Supported game is foreground.
4. Detection unavailable (permission removed, unsupported Android behavior, or no supported package configured).

When a supported game leaves foreground, stop showing its active state immediately on the next reliable event/check. Never claim "in match", "at table", or "in game session" based solely on foreground detection.

## Boundary: what this does not reproduce

The original Snake Engine's exact proprietary detection logic cannot be derived from its APK name or from unrelated engines' class names. Static inspection can reveal package strings and API usage, but exact runtime behavior requires its source or a controlled test build and instrumentation. This clean-room implementation intentionally provides foreground-app detection only. It does not use accessibility to read game UI, process-memory inspection, anti-cheat evasion, or game input automation.

## Test plan

- Permission absent: show setup state, no crash.
- Permission granted, home screen foreground: waiting state.
- Supported game foreground: show correct game name.
- Switch back to standalone app: clear active-game state.
- Switch to unsupported app: waiting state.
- Revoke Usage Access while running: recover to setup state.
- Test Android 10, 11, 13, 14, 15/16 and representative OEM battery/background behavior.
- Confirm polling stops when the feature is switched off.

## Official Android references

- UsageStatsManager and event queries: https://developer.android.com/reference/android/app/usage/UsageStatsManager
- UsageStats foreground duration: https://developer.android.com/reference/android/app/usage/UsageStats
- PACKAGE_USAGE_STATS permission: https://developer.android.com/reference/android/Manifest.permission#PACKAGE_USAGE_STATS
