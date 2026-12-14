# LAN multiplayer implementation

## Scope and implementation plan

Two trusted LAN players, ENet UDP 7000, one Hanami lap. Each participant simulates its own car. The host coordinates session membership, both-loaded readiness, countdown, ordered checkpoint progression and results. Movement snapshots use unreliable ordered delivery at approximately 20 Hz. Remote cars interpolate visual state and do not simulate full vehicle physics.

1. Implement the connection lifecycle, validation, handshake and timeout in a Lan autoload.
2. Integrate a fixed Hanami race with Main and RaceSession, separate grid slots, passive remote vehicle and multiplayer result reporting.
3. Add the Multiplayer menu, connection/lobby controls and both-player results through the existing UI theme.
4. Run two-process loopback tests, single-player regressions, import/export checks and document remaining physical-device checks.

All four implementation steps are complete. Physical-device acceptance remains outstanding.

The user explicitly requested implementation through completion. Work is on feature/lan-multiplayer, branching from the Android optimization work. Pre-existing local edits to project.godot and scenes/main.tscn are carried forward.

## Integration boundaries

The Lan singleton exposes changed, error and results_received signals, session status, players, readiness and hosting state. The multiplayer panel calls host_game, join_game, leave, start_race and return_to_lobby. Main handles world/car construction and camera/HUD ownership. RaceSession supplies existing checkpoint and lap crossing behavior.

Single-player AI, records, replays and course behavior remain separate from LAN sessions. LAN races disable player collisions, course destruction and replay capture. Graphics quality and local input remain governed by the existing mobile and desktop systems.

## Session and race behavior

The host accepts one ENet client, exchanges a versioned reliable roster and validates car IDs through the garage catalogue. Both peers automatically become lobby-ready after the handshake. Host Start remains disabled until that completes. IPv4/IPv6 literals and ports 1–65535 are validated. Connect attempts have a ten-second timeout and loading has a 120-second timeout.

Both peers select the resident Hanami route and create their own player car in separate grid slots. Each acknowledges its checkpoint count after world/car loading. A reliable clock probe estimates half the LAN round-trip delay, then schedules the same three-second countdown. The local car leaves launch hold at GO.

Main constructs a passive remote Car visual from the selected existing scene. It is frozen, has processing and collisions disabled, and belongs to the ghost group before insertion. Its vehicle physics and local input never run. Its transform and wheel visuals interpolate between 20 Hz unreliable ordered snapshots on a separate channel. The local car's collision mask excludes other cars.

Reliable checkpoint events include a race-generation token, sequential index and local elapsed time. The host rejects stale/out-of-order progress and publishes both elapsed times and their sorted classification when both drivers finish. Results use each trusted peer's local lap timing rather than anti-cheat validation. A driver who finishes waits for the other driver or may leave the race.

Generation tokens cancel stale asynchronous scene flows. Returning to lobby keeps the connection and unloads race actors. Disconnecting closes the session as appropriate and returns to menu/lobby with a message. Leaving mid-race stops the old session before the transition and retains a per-session replay exclusion, preventing accidental single-player records or replay files.

Pause opens a race menu while network processing and the other driver continue. Backgrounding does not globally pause the LAN simulation. Mobile suspension and Wi-Fi loss can still disconnect a peer and require device testing.

## Modified files

- project.godot registers Lan. export_presets.cfg enables Android INTERNET permission.
- scripts/multiplayer/lan.gd owns ENet, RPCs, membership, countdown, progress and classification.
- scripts/main.gd owns LAN car construction, 20 Hz snapshots, remote interpolation and cleanup.
- scripts/game/race_session.gd adds checkpoint events and an opt-out from single-player results.
- scripts/autoload/game.gd guards global pause while LAN is active.
- scripts/autoload/replays.gd excludes LAN sessions through cancellation transitions.
- scripts/ai/auto_drive.gd prevents debug AI/ghost activation during LAN.
- scripts/ui/screens/multiplayer_panel.gd adds form, lobby, race menu and results.
- scripts/ui/screens/title_screen.gd and scripts/ui/ui_root.gd connect the menu and mobile touch visibility.
- tools/multiplayer/integration.gd, failures.gd, ui.gd and run_tests.ps1 provide bounded tests.

## Limits

The first version has two players, one fixed Hanami lap, and no AI or cross-player collisions. Course destruction is disabled for the LAN race. The full single-player world remains locally loaded once per device.

Snapshot interpolation assumes a typical LAN with low latency. There is no rollback, anti-cheat, remote engine audio, discovery broadcast or host migration. Players enter an IP manually. Busy/full sessions may show the combined connection-refused/timeout explanation because ENet can reject the third peer before application RPCs run.

Compatibility of exported Windows templates and Android radios requires physical validation. Only Android export templates are installed on this development PC, so Windows tests run through the official Godot executable.

## Verification

Results and exact commands are recorded in MULTIPLAYER_TEST_RESULTS.md. Physical Android-to-Windows and phone-to-phone behavior must be verified on the target devices.

## References

- [Godot high-level multiplayer](https://docs.godotengine.org/en/4.7/tutorials/networking/high_level_multiplayer.html)
- [ENetMultiplayerPeer](https://docs.godotengine.org/en/4.7/classes/class_enetmultiplayerpeer.html)
