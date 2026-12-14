extends SceneTree
var role := "host"
var port := 17001
var lan: Node
var message := ""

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

func until(condition: Callable, seconds: float = 15.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return condition.call()

func _run() -> void:
	lan = root.get_node("Lan")
	lan.error.connect(func(text: String) -> void: message = text)
	if role == "host":
		check(lan.host_game(0) == ERR_INVALID_PARAMETER, "invalid port rejected")
		var blocker := ENetMultiplayerPeer.new()
		check(blocker.create_server(port, 1) == OK, "occupy test port")
		check(lan.host_game(port) != OK, "occupied port rejected")
		blocker.close()
		check(lan.host_game(port) == OK, "host after occupied port released")
		check(not lan.can_start, "host alone cannot start")
		check(await until(func() -> bool: return lan.players.size() == 2), "client admitted")
		await create_timer(13).timeout
		check(lan.players.size() == 2, "third peer cannot enter session")
		lan.leave()
	elif role == "client":
		check(lan.join_game("127.0.0.1", port) == OK, "join")
		check(await until(func() -> bool: return lan.players.size() == 2), "ready handshake")
		check(await until(func() -> bool: return not lan.active, 18), "host disconnection cleans session")
		check(message.contains("host disconnected"), "host disconnect message")
		check(lan.host_game(port) == OK, "former client can host")
		lan.leave()
	elif role == "extra":
		await create_timer(2).timeout
		check(lan.join_game("127.0.0.1", port) == OK, "third connection attempt")
		check(await until(func() -> bool: return not lan.active), "full session times out or refuses")
		check(not message.is_empty(), "full session error is visible")
	elif role == "timeout":
		check(lan.join_game("127.0.0.1", port) == OK, "unavailable connection attempt")
		check(await until(func() -> bool: return not lan.active), "connection timeout bounded")
		check(not message.is_empty(), "timeout error is visible")
	print("LAN FAILURE TESTS COMPLETE ", role)
	root.get_node("Game").request_quit()
