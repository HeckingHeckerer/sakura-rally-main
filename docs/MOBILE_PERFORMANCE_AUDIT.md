# Android performance audit

Audit date 2026-12-11. Engine Godot 4.7.2 official on Windows. Baseline commit b433d6e preserves the supplied folder, including the previously added touch controls. No Android device is connected during this audit.

## Measured baseline

The existing headless smoke tool built the full world in 5,364 ms. Routes, six checkpoints on each stage, liaison and both gates loaded successfully. This measures CPU initialization with the dummy renderer, and provides no GPU or Android frame-rate evidence.

The world pack contains 460 mesh descriptors, 729,852 vertices and 1,160,340 stored triangles across all LODs. There are 375 terrain descriptors, 52 road descriptors and 67,107 prop placements. These are resident-source counts, not simultaneously visible draw counts. map.bin is 45,174,072 bytes and map.json is 2,551,302 bytes.

The new world-only probe measured pack parsing at 97 ms, meshes at 1,406 ms, props at 2,591 ms and details at 281 ms. Total internal build time was 4,428 ms, with a 2,611 ms longest frame and about 437 MB of engine-tracked static allocations. The full main-scene probe tracked about 480 MB at peak. These separate runs are diagnostic samples, not evidence of a startup improvement over the initial smoke run. There are 25,982 prop collision shapes registered by construction. Prop registration and terrain/collision creation are the next measured targets.

## Findings and priorities

1. High risk of startup stalls. MapWorld.build(true) yields between terrain, props and details, but each phase creates many resources synchronously. JSON parsing, mesh-array copies, trimesh construction, imported model loading and physics registration happen on the main thread. Track phase durations and longest frame before moving work.
2. GPU cost is unmeasured. Quality defaults to desktop High, with an 8192 shadow atlas, four shadow cascades, long draw distances and MSAA 4x. The current Low profile still targets roughly 810p within a 1080p budget. Mobile profiles should cap pixel count independently of phone display resolution.
3. Scaling selects FSR below native scale even on Mobile and Compatibility. FSR is supported by Forward+ only. Use bilinear on the other renderers.
4. World data remains resident. map.json describes mesh offsets into map.bin, raw grids, routes and prop transforms. Mesh arrays are sliced and copied into ArrayMesh surfaces and collision shapes. The 45 MB binary remains available for signs and route/grid construction. Dropping it before all consumers finish would break construction.
5. Prop batching already exists. Placements are grouped by prop type and 160 m cells into MultiMeshes. Category visibility distances cull rendering, but do not unload meshes, collision bodies, crowd pools or soft-course data. Terrain already has distance LOD descriptors. Streaming must preserve these seams, gates, AI occupancy and free-roam travel.
6. Shader audit. Cel shaders, grain, terrain, roads, sky, clouds, particles and UI use supported shader stages. No compute or normal/roughness buffer requirement was found. Water and full-screen ink reconstruct depth assuming Vulkan/Metal NDC. Compatibility needs an explicit OpenGL depth conversion. Ink has seven neighborhood depth reads plus a screen read. A mobile variant can omit diagonal samples while keeping cel lighting and outlines. UI paper/backdrop blur uses mipmapped screen reads and still needs device profiling.
7. Vehicle cost scales with active cars. Jolt runs at 120 Hz. Custom suspension, tyre forces and contact queries execute each physics tick. Seven-car races must be measured separately from free roam. No evidence yet supports changing the tick rate or distant-car simulation.
8. AI already uses calibrated route speed tables and reusable sensing. RaceBot, DriveSense and AutoDrive require race-specific timing measurements before reducing update frequency. Crowd and soft-course collisions use spatial cells, with pooled recovery actors. Retain this infrastructure.
9. FX. Dust is already quality dependent, but the old high/medium/low string comparisons do not understand mobile names. Sky particles are season weighted. Skid marks use a fixed MultiMesh ring. Reduce mobile dust budgets explicitly, then profile particles and transparent cloud/water overdraw on device.
10. Replays collect per-physics-tick data and already use a controlled worker writer. Audio mixes car engines, tyres, world ambience and music with loops and pooled one-shots. Neither subsystem has measured device cost yet. Optional replay capture is a later independent change.
11. Import and export are separate from runtime stalls. ETC2/ASTC import is enabled. First import and shader compilation can be slow without proving gameplay is slow. Export currently includes all resources and does not explicitly include runtime JSON/bin files. AI also loads policy and pace JSON dynamically.
12. Input. Existing touch overlay supports independent fingers, camera/reset/pause/manual shifts and releases on hidden screens and focus loss. It requires on-device safe-area, background/resume and aspect-ratio verification. Keyboard/gamepad flow has an existing regression tool.

The runtime probe also reproduced a shutdown leak with telemetry disabled. World ambience updates restarted a stopped player during Game.request_quit's 100 ms wait. Stopping the ambience and music fade controllers before stopping the players removes the retained Ogg playback on the subsequent probe. This addresses a measured lifecycle issue.

## First checkpoint scope

Implement mobile presets, first-launch defaults with saved preference preservation, explicit scaling and FPS controls, reduced shadow/particle/post-processing budgets, renderer-aware depth and export resource filters. Add opt-in bounded runtime telemetry and repeatable loading instrumentation. Keep 120 Hz and the resident world until the requested verification checkpoint.

## Sources

- [Godot renderer support](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html)
- [Resolution scaling](https://docs.godotengine.org/en/4.7/tutorials/3d/resolution_scaling.html)
- [Thread safety](https://docs.godotengine.org/en/4.7/tutorials/performance/thread_safe_apis.html)
- [Android export](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html)
