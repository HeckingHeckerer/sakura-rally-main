extends SceneTree
## Focused LAN UI smoke test, using the real UI and ENet host without loading a world.
## godot --headless --path . -s res://tools/multiplayer/ui.gd

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var game := root.get_node("Game")
	var lan := root.get_node("Lan")
	var ui: Node = load("res://scenes/ui/ui_root.tscn").instantiate()
	root.add_child(ui)
	game.set_state(game.State.MENU)
	await process_frame
	var panel: Control = ui.multiplayer_panel
	ui.title._multiplayer_item.pressed.emit()
	_check(panel.visible and panel._port.text == "7000", "menu opens LAN form with default port")
	_check(ui.title._time_attack_item.focus_neighbor_bottom == ui.title._garage_item.get_path(), "title Down to Garage focus chain preserved")
	_check(ui.title._settings_item.focus_neighbor_right == ui.title._quit_item.get_path(), "title Settings to Quit focus chain preserved")
	panel._port.text = "0"
	panel._host_game()
	_check(not lan.active and panel._error.text.contains("65535"), "invalid port is explained without opening ENet")
	panel._port.text = "17091"
	panel._address.text = "invalid-address"
	panel._join_game()
	_check(not lan.active and panel._error.text.contains("valid host IP"), "invalid IP remains on connection form with error")
	panel._host_game()
	_check(lan.active and panel.visible and panel._start.disabled, "one-player host lobby disables Start")
	_check(panel._details.text.contains("Players: 1 / 2") and panel._details.text.contains("Port: 17091"), "host lobby displays player count and selected port")
	lan.players[2] = {"car_id": "", "ready": false}
	lan.changed.emit()
	_check(panel._start.disabled, "connected driver must be ready before Start")
	lan.players[2]["ready"] = true
	lan.changed.emit()
	_check(not panel._start.disabled, "two ready drivers enable host Start")
	lan.hosting = false
	lan.changed.emit()
	_check(not panel._start.visible and panel._details.text.contains("Waiting for the host"), "guest waits for host after both drivers ready")
	lan.hosting = true
	lan.phase = "loading"
	lan.changed.emit()
	_check(not panel.visible, "lobby hides during race load")
	lan.phase = "racing"
	game.set_state(game.State.RACING)
	Input.emulate_touch_from_mouse = true
	ui._sync_touch_controls()
	var touch: Control = ui.get_node("TouchControls")
	_check(touch.visible, "LAN retains mobile driving controls")
	var pause := InputEventAction.new()
	pause.action = &"pause"
	pause.pressed = true
	ui._unhandled_input(pause)
	_check(panel.visible and panel._resume.visible and not paused and not game.paused, "LAN pause action opens menu while networking and race run")
	_check(not touch.visible, "race menu hides touch driving buttons")
	panel.close()
	_check(touch.visible, "resume restores touch controls")
	lan.phase = "results"
	lan.results_received.emit([
		{"peer_id": 1, "name": "Host", "time": 65.123, "position": 1},
		{"peer_id": 2, "name": "Guest", "time": 67.456, "position": 2},
	])
	_check(panel.visible and panel._details.text.contains("01:05.123") and panel._details.text.contains("01:07.456"), "LAN results show both race times")
	_check(panel._lobby.visible and panel._back.text == "Main menu", "results offer lobby and main menu")
	lan.players.erase(2)
	panel._on_back()
	_check(not lan.active and not panel.visible, "Main menu closes LAN connection and sheet")
	panel.open()
	panel._host_game()
	_check(lan.active and panel._mode == "lobby", "hosting works again after leaving")
	panel._on_back()
	ui.queue_free()
	await process_frame
	var preview_session := Node.new()
	game.session = preview_session
	_check(not root.get_node("Replays")._sync(0.0), "replay guard accepts preview sessions without LAN properties")
	game.session = null
	preview_session.free()
	print("LAN_UI failures=%d" % failures)
	game.request_quit(0 if failures == 0 else 1)


func _check(passed: bool, message: String) -> void:
	print("LAN_UI %s %s" % ["PASS" if passed else "FAIL", message])
	if not passed:
		failures += 1
