extends SceneTree
## Exercises touch through the real UI, using Godot's input pipeline and the existing action map.
## godot --headless --disable-crash-handler --path . -s res://tools/game/touch_input.gd

var game: Node
var ui: Node
var failures := 0
var started_time_trial := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	game = root.get_node("Game")
	ui = load("res://scenes/ui/ui_root.tscn").instantiate()
	root.add_child(ui)
	game.set_state(game.State.COUNTDOWN)
	var controls := ui.get_node_or_null("TouchControls") as Control
	_check(controls == null or not controls.visible, "desktop starts without a touch overlay")
	Input.emulate_touch_from_mouse = true
	if controls == null:
		_check(false, "the driving UI supplies touch controls")
		game.request_quit(1)
		return
	game.set_state(game.State.INTRO)
	game.set_state(game.State.COUNTDOWN)
	await process_frame
	await process_frame
	_check(controls.has_method("_safe_bounds"), "touch layout converts physical safe areas to UI coordinates")
	if controls.has_method("_safe_bounds"):
		var usable: Rect2 = controls._safe_bounds(Rect2(0, 0, 1650, 720), Vector2(1650, 720))
		_check(usable.is_equal_approx(Rect2(Vector2.ZERO, controls.size)),
				"full phone safe area reaches the viewport's bottom and right edges")

	var steer := _point(controls.find_child("steer_left", true, false))
	var right := _point(controls.find_child("steer_right", true, false))
	var gas := _point(controls.find_child("throttle", true, false))
	var brake := _point(controls.find_child("brake", true, false))
	var handbrake := _point(controls.find_child("handbrake", true, false))
	_touch(0, gas, true)
	_touch(1, steer, true)
	var driver := CarInput.new()
	driver.read(0.2, 0.0)
	_check(controls.visible and driver.throttle == 1.0 and driver.steer == -1.0,
			"two fingers can steer and launch from the countdown")
	_touch(2, handbrake, true)
	_check(Input.is_action_pressed("handbrake"), "a third finger can hold the handbrake")
	_touch(2, handbrake, false)
	_check(not Input.is_action_pressed("handbrake") and Input.is_action_pressed("throttle"),
			"lifting the handbrake finger leaves the throttle held")
	_drag(1, right)
	_check(Input.get_axis("steer_left", "steer_right") == 1.0, "one thumb can slide across the steering buttons")
	_touch(1, right, false)
	_touch(2, brake, true)
	_check(Input.is_action_pressed("brake"), "Brake / Reverse holds the existing brake action")
	_touch(2, brake, false, true)
	_check(not Input.is_action_pressed("brake"), "touch cancellation releases the brake")
	_key(KEY_W, true)
	_touch(0, gas, false)
	_check(Input.is_action_pressed("throttle"), "releasing touch preserves a concurrently held keyboard key")
	_key(KEY_W, false)
	_check(not Input.is_action_pressed("throttle"), "lifting both inputs releases throttle")

	_check(not controls.find_child("shift_up", true, false).is_visible_in_tree(), "automatic gearbox hides the shift buttons")
	game.set_setting("transmission", "manual")
	await process_frame
	for action: String in ["shift_down", "shift_up", "camera_next", "reset_car"]:
		var button := controls.find_child(action, true, false) as Control
		var pos := _point(button)
		_touch(0, pos, true)
		_check(button.visible and Input.is_action_just_pressed(action), "touch triggers " + action)
		_touch(0, pos, false)

	_touch(0, gas, true)
	await ui.transition_out()
	_check(not controls.visible and not Input.is_action_pressed("throttle"), "covering the screen clears held touch actions")
	await ui.transition_in()
	_check(controls.visible and not Input.is_action_pressed("throttle"), "revealing requires a fresh press")
	_touch(0, gas, false)
	_touch(0, gas, true)
	var pause_pos := _point(controls.find_child("pause", true, false))
	_touch(1, pause_pos, true)
	_check(game.paused and not controls.visible and not Input.is_action_pressed("throttle"),
			"touch pause opens the real menu and releases the pedals")
	_touch(1, pause_pos, false)
	_touch(0, gas, false)
	await create_timer(0.8).timeout
	_tap(ui.pause_menu._resume)
	_check(not game.paused and controls.visible, "Resume can be tapped")

	game.set_state(game.State.FREE_ROAM)
	root.size = Vector2i(1170, 540)
	await process_frame
	await process_frame
	var gas_button := controls.find_child("throttle", true, false) as Control
	gas = _point(gas_button)
	var viewport_rect := root.get_visible_rect()
	_check(viewport_rect.encloses(gas_button.get_global_rect()) and not ui.hud._tach.get_global_rect().intersects(gas_button.get_global_rect()),
			"the pedal row fits a wide phone viewport beneath the gauge")
	_touch(0, gas, true)
	_check(Input.is_action_pressed("throttle"), "touch hitboxes follow the viewport stretch")
	_touch(0, gas, false)
	_touch(0, gas, true)
	root.focus_exited.emit()
	Input.flush_buffered_events()
	_check(not Input.is_action_pressed("throttle"), "losing window focus clears held actions")
	_touch(0, gas, false)
	ui.set_ui_visible(false)
	_check(not controls.visible, "hide UI also hides driving buttons")
	ui.set_ui_visible(true)
	game.set_state(game.State.LIAISON)
	_check(controls.visible, "the campaign liaison has driving buttons")
	_touch(0, gas, true)
	game.set_state(game.State.ARRIVED)
	Input.flush_buffered_events()
	_check(not controls.visible and not Input.is_action_pressed("throttle"), "arrival clears held touch actions")
	_touch(0, gas, false)
	game.set_state(game.State.MENU)
	await create_timer(2.1).timeout
	_tap(ui.title._settings_item)
	_check(ui.settings.is_open, "title menu buttons respond to taps")
	await create_timer(1.0).timeout
	var slider := ui.settings._controls["master_volume"] as Control
	var slider_pos := _point(slider)
	_touch(0, slider_pos, true)
	var volume_after_tap: float = game.get_setting("master_volume")
	_drag(0, slider_pos + Vector2(100, 0))
	_touch(0, slider_pos + Vector2(100, 0), false)
	_check(game.get_setting("master_volume") > volume_after_tap, "settings sliders respond to a touch drag")
	_tap(ui.settings._done)
	_check(not ui.settings.is_open, "settings can be closed by tapping Done")
	await create_timer(0.4).timeout
	_tap(ui.title._garage_item)
	await create_timer(1.6).timeout
	var garage: Control = ui.title._garage
	_tap(garage.car_selector._cards[1])
	_check(game.get_setting("car_id") == "hayate", "garage car cards can be tapped")
	_tap(garage.livery_picker._chips[1])
	_check(game.get_setting("car_color") == 1, "garage livery swatches can be tapped")
	_tap(garage.back_button)
	await create_timer(1.6).timeout
	_tap(ui.title._time_attack_item)
	await create_timer(1.6).timeout
	var time_attack: Control = ui.title._time_attack
	game.start_requested.connect(func(map_id: String, mode: String) -> void:
		started_time_trial = map_id == "hanami" and mode == game.MODE_TIME_TRIAL)
	_tap(time_attack.cards[0])
	_check(started_time_trial, "tapping a Time Attack map requests the drive")
	print("SUMMARY: %d failures" % failures)
	game.request_quit(1 if failures > 0 else 0)


func _point(control: Control) -> Vector2:
	return control.get_viewport_transform() * (control.get_global_transform() * (control.size * 0.5))


func _tap(control: Control) -> void:
	var pos := _point(control)
	_touch(0, pos, true)
	_touch(0, pos, false)


func _touch(index: int, pos: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = pos
	event.pressed = down
	event.canceled = canceled
	_send(event)


func _drag(index: int, pos: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = pos
	_send(event)


func _key(keycode: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = down
	_send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _check(passed: bool, description: String) -> void:
	print("CHECK %s %s" % ["PASS" if passed else "FAIL", description])
	if not passed:
		failures += 1
