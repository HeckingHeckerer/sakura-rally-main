# Mobile optimization progress

2026-12-11. Working branch optimization/android-performance. Baseline b433d6e is on original-project.

Phase 1 audit completed. Initial headless world construction took 5,364 ms. Android device unavailable. See MOBILE_PERFORMANCE_AUDIT.md for measured pack counts and prioritized risks.

## Phase 2 implementation

Changed scripts/game/quality.gd, scripts/autoload/game.gd, scripts/main.gd, scripts/ui/screens/settings_panel.gd, scripts/fx/car_fx.gd, scripts/fx/post_fx.gd, shaders/post_ink.gdshader and shaders/water.gdshader.

Three mobile tiers constrain pixel count, shadows, prop range and dust without changing cel materials. Low/Medium omit two diagonal ink depth samples. Mobile uses bilinear scaling. Compatibility has explicit depth-NDC reconstruction and disables unsupported FXAA. Fresh mobile settings use Low and 30 FPS, with adjustable 75/100/115% resolution multiplier and 30/60 FPS. Settings persistence includes old-profile migration. Existing desktop preset values and menu order are retained.

Automated profile/settings, migration and landscape settings-panel fit checks passed. Visual renderer comparison and device FPS validation remain pending. Rendering changes alone do not solve the measured build stalls.

## Phases 3–6 investigation

Changed scripts/world/map_world.gd only to record timings. Added scripts/game/performance_log.gd and tools/game/world_profile.gd plus tools/game/mobile_runtime.gd. No streaming or worker-based world construction has been implemented. No change to 120 Hz, AI update frequency, terrain collision geometry or driving mechanics.

Measured a 2.61-second prop phase frame and 25,982 prop collision shapes. World-only tracked allocation peak is about 437 MB. These justify a focused incremental-construction/decoration-streaming prototype after review. Existing checkpoint and route/gate metadata remain fully resident. Optional replays, background pack parsing, chunk residency budgets, terrain LOD revisions and simplified distant AI are still pending.

Fixed a reproduced ambience shutdown lifecycle bug in scripts/autoload/game.gd. The probe previously leaked Ogg playback even without telemetry. Stopping fade controllers before the audio shutdown wait resolved the probe's exit diagnostics.

## Phase 7 touch regression

Existing controls pass the headless multitouch/menu test, including simultaneous steering/throttle/handbrake, manual shifts, slider dragging, pause, focus loss and wide viewport layout. Added automatic pause when Android backgrounds the application. Physical background/resume and safe-area checks remain pending.

## Phase 8 export

Changed project.godot and export_presets.cfg for explicit Mobile renderer, landscape orientation, reduced mobile anisotropy, ETC2/ASTC import, ARM64, explicit JSON/bin inclusion and tool/docs/preview/capture exclusions. Removed the Wi-Fi state permission. Debug APK exported and package contents were inspected. Release signing requires the owner's keystore. Dynamically loaded runtime asset families remain included; further unused-asset pruning requires a dependency inventory.

## Phase 9 available verification

Profile/settings and touch tools pass, keyboard/gamepad campaign flow reports zero failures, targeted acceleration and panic-steering tests pass 18/18 for both cars, and the full main scene boots with telemetry and exits without leak diagnostics. Headless runs cannot establish GPU or device frame rates. See MOBILE_TEST_RESULTS.md.

## Verification checkpoint

Stopped before full world streaming or substantial vehicle physics changes, as requested. Next decision is approval of an independently testable incremental-build and non-colliding decoration streaming prototype, informed by on-device telemetry. There is no connected Android device for sustained measurements.

The remaining device acceptance tests, release signing and streaming/physics experiments are explicitly outstanding.
