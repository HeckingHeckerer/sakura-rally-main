# Mobile test results

2026-12-11, Windows host, Godot 4.7.2 official, Jolt 120 Hz.

## Baseline

- World smoke passed, 5,364 ms build time, all three routes and two gates.
- Android ADB devices list is empty. No physical-device performance measurements are available.
- Headless rendering does not measure GPU performance, visible objects, visual correctness or sustained phone thermals.

## Checkpoint results

| Check | Result |
|---|---|
| Godot headless import | Passed, no script/parse errors |
| tools/game/mobile_profile.gd | Passed profiles, limits, legacy migration, saved preferences and mobile settings-panel fit |
| tools/game/touch_input.gd | Zero failures |
| tools/game/ui_input.gd | Zero failures, including desktop menus, race restart, results, campaign liaison and new-journey confirmation |
| tools/physics/run_tests.gd -- car=all only=accel,panic | 18/18 passed at 120 Hz |
| tools/game/world_profile.gd | All routes/gates, 4,428 ms internal build, 2,611 ms longest frame |
| tools/game/mobile_runtime.gd with telemetry | Main scene booted, 120 Hz retained, clean exit after ambience fix |
| Runtime telemetry output | Four sample windows, loading events, wall-frame spikes captured; headless GPU timings marked -1 |
| Android debug APK | Exported and inspected for world JSON/bin, prop manifest, AI pace/driver data, ARM64 libraries and tool/docs/preview exclusions |
| Independent code review | No substantive correctness findings; static review only |
| Physical Android test | Unavailable, ADB devices list empty |
| Release APK installation | Pending owner release signing key and connected device |

Logs and the debug APK are in captures/mobile, which is excluded from Git and Android exports. Headless rendering counters are zero and cannot stand in for GPU measurements.

Static memory means Godot-tracked allocations rather than Android process RSS or total GPU memory. GPU timers and video-memory counters require driver support. Sample percentiles use at most the first 600 frame intervals in each reporting window; FPS and maximum frame duration use all frames. Logging is opt-in and synchronous once per second, so compare profiling and normal builds when diagnosing storage-related spikes.

The 4,428 ms world-only run is not directly comparable to the original smoke's 5,364 ms. Neither result establishes an optimization speedup. The full application still shows multi-second startup frames. Streaming, worker loading and memory bounds remain unimplemented at this checkpoint.

## Device acceptance checklist

Measure cold/warm launch, title and garage, time trial, seven-car race, both stages, liaison, free roam, high-speed turns, collisions, pause/resume and app backgrounding. Run at least 10 minutes per profile on a warm device. Record Android version, phone/GPU, renderer, preset, FPS cap, render multiplier, p50/p95/p99 frame time and memory trend.

30 FPS budget is 33.3 ms. 60 FPS budget is 16.7 ms. Average FPS alone does not establish consistency. Validate ink/water/season transitions and touch hitboxes across screen aspect ratios. Compatibility requires a separate rendered comparison.
