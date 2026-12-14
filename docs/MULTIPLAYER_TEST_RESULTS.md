# LAN multiplayer test results

Tested on Windows with official Godot 4.7.2, using separate headless processes and real ENet UDP loopback sockets. No cross-device or Android multiplayer success is claimed.

The Windows host has Godot 4.7.2 and Android export tooling. Headless loopback tests can verify protocol, session transitions, vehicle spawning and result exchange. They cannot establish visual interpolation quality, phone Wi-Fi behavior or thermal performance.

## Automated results

- The bounded tools/multiplayer/run_tests.ps1 suite passed all six processes and 71 checks.
- Integration host/client tests loaded two real Main scenes and worlds. Verified ready gating, separate local/remote cars, disabled remote physics/collisions, no AI, received snapshots, changing remote transforms, synchronized countdown, sequential checkpoint acceptance and out-of-order rejection, host classification with both times, and preserved single-player records/time scale.
- Results, rematch, cancellation during loading, disconnect during racing and hosting again passed. Enabled the real replay writer for these tests and checked that LAN racing, results and exit transitions create no replay.
- Failure host/client/extra/timeout processes passed invalid port/IP, occupied port, host-alone start gate, maximum two players, host disconnect, former client hosting and unavailable-server timeout.
- Focused tools/multiplayer/ui.gd passed 20 checks for form/lobby/errors/start/results, mobile touch visibility and pause-menu behavior, preserved title focus order, rehosting and replay compatibility with preview sessions.
- Existing tools/game/touch_input.gd passed with zero failures.
- Existing tools/game/mobile_profile.gd passed with zero failures.
- Existing tools/game/ui_input.gd passed the single-player menu, time-trial and campaign flow with zero failures. An initial run exposed Settings-to-Quit focus moving to Multiplayer. The menu ordering was corrected and the complete tool rerun passed.
- Headless editor import and Android debug export passed. The APK signature, runtime map/AI files, LAN scripts, Android INTERNET permission, ARM64 libraries and development-content exclusions were inspected.

The occupied-port test deliberately triggers the exact engine diagnostic ERROR: Couldn't create an ENet host. The test checks the returned error and visible status. The runner permits only that expected line in the occupied-port host scenario and rejects unexpected errors or leak diagnostics.

Checkpoint crossings in integration tests use deterministic stimuli through production RaceSession._check_crossings. They exercise real reliable progress/finish/result handling without driving a full lap. Remote motion is verified by transform changes, with visual smoothness still pending.

## Artifacts and reproducibility

Run powershell -NoProfile -ExecutionPolicy Bypass -File tools/multiplayer/run_tests.ps1 from the project directory. Default engine path is D:/Game Development/Godot_v4.7.2-stable_win64_console.exe and can be overridden with -Godot.

Logs are captures/lan/integration_host.log, integration_client.log, failures_*.log and matching stderr files, suite.log, ui.log, singleplayer_ui.log, touch.log, mobile_profiles.log, import.log and export.log. The APK is captures/lan/SakuraRally-LAN.apk. Capture artifacts are excluded from Git and game exports.

Only Android templates are installed on this PC. Windows peers ran with the official Windows Godot executable, and a standalone Windows export has not been tested.

## Remaining manual validation

Test Windows host/Android guest, Android host/Windows guest, two phones, and two Windows laptops on the same Wi-Fi and hotspot. Run a complete driven Hanami lap, verify both finish times and rematches, check wheel/vehicle interpolation under ordinary packet loss, and verify local IP selection with VPN/virtual adapters disabled.

Check mobile text input for host IP and port, touch steering/throttle/handbrake/reset/camera, safe areas, app background/foreground, host disappearance and network loss. Check private-network Windows Firewall prompts on actual LAN connections. ADB lists no connected physical device during this implementation.

No mobile FPS/thermal, Wi-Fi interoperability, release signing or cross-device success claims follow from these headless tests.
