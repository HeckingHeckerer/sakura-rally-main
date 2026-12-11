# Android optimization implementation plan

## Goal and constraints

Target stable 30 FPS on capable low-end phones and 60 FPS on mid-range phones, with the original cel art, desktop controls and vehicle behavior. These are targets pending device measurement.

Work on optimization/android-performance, based on the local original-project branch. The original folder had no Git history. Export credentials remain local.

## First implementation

- [x] Add Mobile Low, Mobile Medium and Mobile High through Quality.PRESETS. Retain desktop presets. Use 324p, 648p and 810p equivalent pixel budgets, bilinear on Mobile/Compatibility, short two-cascade shadows, explicit particle budgets and cheaper ink neighborhoods.
- [x] Initialize fresh mobile profiles to Mobile Low, 30 FPS and default render-scale multiplier. Load saved settings over platform defaults. Expose mobile quality, 30/60 FPS and render scale in the existing settings panel.
- [x] Configure Android Mobile renderer, landscape, ETC2/ASTC, ARM64 and explicit JSON/bin inclusion. Exclude development tools/docs and unnecessary Android permissions. Add Compatibility depth reconstruction branches, with visual acceptance pending rendered testing.
- [x] Add opt-in JSON-lines telemetry and a headless world-loading probe. Bound frame sampling memory. Report initialization phases, longest frame, memory, frame timing, draw counts and renderer timing where supported.
- [x] Run import, profile/settings regressions, world smoke, touch tests, keyboard/gamepad flow and targeted physics tests. Validate the exported package contains dynamic data and excludes development assets.
- [x] Update all five deliverables with actual results and stop at the verification checkpoint.

## Verification focus

Saved desktop and older Android settings, changing quality during a drive, resizing, screen cover/pause, manual shifts, fake mobile defaults in tests, packaging map.bin and policy JSON, actual renderer fallback, startup peak memory and warm-phone seven-car races.

Legacy Android low/medium/high values migrate to mobile_low/medium/high, preserving the selected tier. Explicit mobile quality, resolution and FPS preferences survive subsequent loads. Missing fields inherit platform defaults. Desktop settings keep the original row order and choices.

## Subsequent stages require checkpoint review

1. Measure pack parsing, mesh/collision registration and prop construction separately on Android. Test an incremental main-thread build first. Then isolate file parsing/array preparation in a single bounded worker with cancellation, join-on-exit and clear ownership. Scene/render/physics registration stays on the main thread.
2. Prototype streaming only for non-colliding decoration using the existing 160 m MultiMesh cells. Maintain load/unload hysteresis and a forward preload corridor. Track peak memory and p95 frame time before extending to terrain.
3. Terrain/road streaming requires collision residency for every car, teleport/reset protection, LOD seam coverage and prefetch barriers. Preserve route/checkpoint metadata globally and include menu/garage/cinematic camera occupancy.
4. Test physics at 60 Hz against the existing 120 Hz suspension, braking, skidpad, drift, crash and full-map scenarios for both cars before deciding. Profile AI decisions, inactive objects, replay recording and audio separately.
5. Tune LODs, culling, transparent vegetation, clouds/water and spectator pools from measured device hotspots. Avoid new dependencies.

## Acceptance

No FPS guarantee before sustained physical-device results. The first checkpoint improves configuration and supplies the measurement path, while startup work and streaming remain explicitly pending.
