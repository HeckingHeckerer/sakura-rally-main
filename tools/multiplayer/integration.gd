extends SceneTree
## Two real ENet processes and the production Main/RaceSession path.
var role := "host"
var port := 17000
var lan: Node
var game: Node
var main: Node
var snapshots := 0
var results: Array = []
var initial_records: Dictionary

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("role="):
			role = arg.trim_prefix("role=")
		if arg.begins_with("port="):
			port = int(arg.trim_prefix("port="))
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("LAN FAIL [%s] %s" % [role, label])
		quit(1)
	else:
		print("LAN PASS [%s] %s" % [role, label])

func until(condition: Callable, seconds: float = 45.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()

func _run() -> void:
	lan = root.get_node("Lan")
	game = root.get_node("Game")
	initial_records = game.records.duplicate(true)
	root.get_node("Replays").record_to("user://lan-test-replays")
	lan.snapshot_received.connect(func(_state: Dictionary) -> void: snapshots += 1)
	lan.results_received.connect(func(rows: Array) -> void: results = rows)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	check(await until(func() -> bool: return game.state == game.State.MENU), "main world loaded")
	check(lan.join_game("invalid address", port) == ERR_INVALID_PARAMETER, "invalid IP rejected")
	if role == "host":
		check(lan.host_game(port) == OK, "host socket")
	else:
		check(lan.join_game("127.0.0.1", port) == OK, "join socket")
	check(await until(func() -> bool: return lan.players.size() == 2), "two-player handshake")
	if role == "host":
		check(lan.can_start, "ready gate")
		lan.start_race()
	check(await until(func() -> bool: return lan.phase == "racing"), "both loaded and synchronized countdown")
	check(game.player_car == main.car and main.car.controlled_by_player, "local player owns controls")
	check(main.rivals.is_empty() and main.race == null, "no AI opponents")
	check(main._lan_remote != null and main._lan_remote.collision_mask == 0 and main._lan_remote.process_mode == Node.PROCESS_MODE_DISABLED, "passive remote spawn")
	game.set_paused(true)
	check(not paused, "LAN pause does not freeze tree")
	check(not main.session.report_results, "single-player record optout")
	check(not root.get_node("Replays").is_recording(), "LAN replay recording disabled")
	check(await until(func() -> bool: return snapshots > 5, 5.0), "movement snapshots received")
	var remote_start: Vector3 = main._lan_remote.global_position
	main.car.global_position += Vector3(12, 0, 0)
	check(await until(func() -> bool: return main._lan_remote.global_position.distance_to(remote_start) > 5.0, 5.0), "remote visual interpolates movement")
	lan.checkpoint(99, 1.0)
	await create_timer(0.2).timeout
	check(int(lan.players[lan.multiplayer.get_unique_id()]["checkpoint"]) == 0, "out-of-order checkpoint rejected")
	# Deterministic crossing stimulus through the production RaceSession method.
	# This tests real checkpoint/finish signals without requiring an AI lap.
	main.session.set_physics_process(false)
	var previous := -1.0
	for cp: Dictionary in main.map.checkpoints:
		var crossing: float = cp["progress"]
		main.session.elapsed = 30.0 if role == "host" else 31.0
		main.session._check_crossings(previous, crossing + 0.01, 0.01)
		previous = crossing + 0.01
		await process_frame
	check(await until(func() -> bool: return lan.phase == "results", 5.0), "host publishes results")
	check(results.size() == 2 and results[0]["peer_id"] == 1, "winner and both race times")
	check(game.records == initial_records and Engine.time_scale == 1.0, "records and time scale unchanged")
	check(not root.get_node("Replays").is_recording(), "results do not open a replay")
	if role == "host":
		await create_timer(0.5).timeout
		lan.return_to_lobby()
	check(await until(func() -> bool: return lan.phase == "lobby" and game.state == game.State.MENU), "return to lobby and menu")
	check(main.map.soft_course.process_mode == Node.PROCESS_MODE_INHERIT, "single-player course interactions restored")
	if role == "host":
		await create_timer(2.0).timeout
		lan.start_race()
	check(await until(func() -> bool: return lan.phase == "loading"), "rematch starts")
	if role == "host":
		await create_timer(0.1).timeout
		lan.return_to_lobby()
	check(await until(func() -> bool: return lan.phase == "lobby" and game.state == game.State.MENU), "loading cancelled without stale race")
	await create_timer(1.5).timeout
	check(game.state == game.State.MENU, "cancelled generation remains menu")
	# Leave during an actual running race, with replay recording explicitly enabled.
	if role == "host":
		await create_timer(0.5).timeout
		lan.start_race()
	check(await until(func() -> bool: return lan.phase == "racing"), "disconnect scenario enters race")
	var replays: Node = root.get_node("Replays")
	var saved_before: String = replays.last_path
	if role == "client":
		lan.leave()
		# Even a late checkpoint callback after leave must not RPC to the offline peer.
		lan.checkpoint(1, 1.0)
	else:
		check(await until(func() -> bool: return lan.players.size() == 1, 5.0), "client disconnect removes peer")
	var replay_during_exit := false
	var exit_deadline := Time.get_ticks_msec() + 5000
	while game.state != game.State.MENU and Time.get_ticks_msec() < exit_deadline:
		replay_during_exit = replay_during_exit or replays.is_recording()
		await process_frame
	check(game.state == game.State.MENU and not replay_during_exit and replays.last_path == saved_before, "midrace disconnect transition creates no replay")
	if role == "host":
		lan.leave()
		check(lan.host_game(port) == OK, "host again after disconnect")
		lan.leave()
	print("LAN INTEGRATION COMPLETE ", role)
	game.request_quit()
