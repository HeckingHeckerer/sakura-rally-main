extends Control
## Multitouch overlay for the driving actions registered by Game.

signal clearance_changed(offset: Vector2)

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const EDGE := Vector2(56, 52)
const GAP := 20.0
const DRIVE_SIZE := Vector2(174, 168)
const UTILITY_SIZE := Vector2(174, 124)
const UPPER_ROW := DRIVE_SIZE.y + 26.0

var clearance := Vector2.ZERO

var _left := HBoxContainer.new()
var _right := HBoxContainer.new()
var _shifts := HBoxContainer.new()
var _utilities := HBoxContainer.new()
var _buttons: Dictionary[StringName, PanelContainer] = {}
var _fingers: Dictionary[int, StringName] = {}
var _steering_fingers: Dictionary[int, bool] = {}
var _idle_style: StyleBoxFlat
var _pedal_style: StyleBoxFlat
var _pressed_style: StyleBoxFlat


static func is_available() -> bool:
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available() or Input.emulate_touch_from_mouse


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_idle_style = _style(Color(UITheme.INK, 0.72), Color(UITheme.PAPER, 0.46))
	_pedal_style = _style(Color(UITheme.PAPER, 0.9), Color(UITheme.PAPER, 0.85))
	_pressed_style = _style(UITheme.SAKURA_PALE, UITheme.SAKURA)

	for row: HBoxContainer in [_left, _right, _shifts, _utilities]:
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", int(GAP))
		add_child(row)
	_add_button(_left, &"steer_left", "←", DRIVE_SIZE, 74)
	_add_button(_left, &"steer_right", "→", DRIVE_SIZE, 74)
	_add_button(_right, &"handbrake", "Handbrake", DRIVE_SIZE)
	_add_button(_right, &"brake", "Brake\nReverse", DRIVE_SIZE)
	_add_button(_right, &"throttle", "Throttle", DRIVE_SIZE)
	_add_button(_shifts, &"shift_down", "Shift −", UTILITY_SIZE)
	_add_button(_shifts, &"shift_up", "Shift +", UTILITY_SIZE)
	_add_button(_utilities, &"camera_next", "Camera", UTILITY_SIZE)
	_add_button(_utilities, &"reset_car", "Reset", UTILITY_SIZE)
	_add_button(_utilities, &"pause", "Pause", UTILITY_SIZE)

	get_window().focus_exited.connect(_release_all)
	visibility_changed.connect(_on_visibility_changed)
	resized.connect(_layout)
	_layout()


func set_manual_shifts(manual: bool) -> void:
	if not manual and _shifts.visible:
		for finger: int in _fingers.keys():
			if _fingers[finger] in [&"shift_down", &"shift_up"]:
				_set_finger_action(finger, &"")
	_shifts.visible = manual


func _add_button(row: HBoxContainer, action: StringName, caption: String, dimensions: Vector2, font_size := 28) -> void:
	var button := PanelContainer.new()
	button.name = action
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.custom_minimum_size = dimensions
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", UITheme.FONT_UI_BLACK)
	label.add_theme_font_size_override("font_size", font_size)
	button.add_child(label)
	row.add_child(button)
	_buttons[action] = button
	_style_button(action, false)


func _style(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(3)
	box.set_corner_radius_all(28)
	box.shadow_color = Color(UITheme.INK, 0.3)
	box.shadow_size = 8
	box.shadow_offset = Vector2(0, 5)
	return box


func _style_button(action: StringName, down: bool) -> void:
	var button := _buttons[action]
	var pedal := action == &"throttle" or action == &"brake"
	var box := _pressed_style if down else (_pedal_style if pedal else _idle_style)
	button.add_theme_stylebox_override("panel", box)
	var label := button.get_child(0) as Label
	label.add_theme_color_override("font_color", UITheme.INK if down or pedal else UITheme.PAPER)


func _layout() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	if OS.has_feature("mobile"):
		bounds = _safe_bounds(Rect2(DisplayServer.get_display_safe_area()),
				Vector2(DisplayServer.window_get_size()))
	var left := bounds.position.x + EDGE.x
	var right := bounds.end.x - EDGE.x - (DRIVE_SIZE.x * 3.0 + GAP * 2.0)
	var bottom := bounds.end.y - EDGE.y
	_left.position = Vector2(left, bottom - DRIVE_SIZE.y)
	_right.position = Vector2(right, bottom - DRIVE_SIZE.y)
	_shifts.position = Vector2(left, bottom - UPPER_ROW - UTILITY_SIZE.y)
	_utilities.position = Vector2(right, bottom - UPPER_ROW - UTILITY_SIZE.y)
	clearance = size - bounds.end + Vector2(0.0, UPPER_ROW + UTILITY_SIZE.y + 22.0)
	clearance_changed.emit(clearance)


func _safe_bounds(safe_pixels: Rect2, window_pixels: Vector2) -> Rect2:
	var bounds := Rect2(Vector2.ZERO, size)
	if window_pixels.x <= 0.0 or window_pixels.y <= 0.0:
		return bounds
	# Android reports physical pixels; canvas_items stretches the UI in logical units.
	var pixels_to_ui := size / window_pixels
	var safe := Rect2(safe_pixels.position * pixels_to_ui, safe_pixels.size * pixels_to_ui)
	var usable := bounds.intersection(safe)
	return usable if usable.has_area() else bounds


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var finger := (event as InputEventScreenTouch).index
		if event.canceled or not event.pressed:
			if _fingers.has(finger) or _steering_fingers.has(finger):
				_set_finger_action(finger, &"")
				_steering_fingers.erase(finger)
				get_viewport().set_input_as_handled()
			return
		var action := _action_at(event.position)
		if action != &"":
			if action in [&"steer_left", &"steer_right"]:
				_steering_fingers[finger] = true
			_set_finger_action(finger, action)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if _steering_fingers.has(event.index):
			var action := _action_at(event.position)
			_set_finger_action(event.index, action if action in [&"steer_left", &"steer_right"] else &"")
			get_viewport().set_input_as_handled()
		elif _fingers.has(event.index):
			get_viewport().set_input_as_handled()


func _action_at(point: Vector2) -> StringName:
	for action: StringName in _buttons:
		var button := _buttons[action]
		var local_point := button.get_global_transform_with_canvas().affine_inverse() * point
		if button.is_visible_in_tree() and Rect2(Vector2.ZERO, button.size).has_point(local_point):
			return action
	return &""


func _set_finger_action(finger: int, action: StringName) -> void:
	var previous: StringName = _fingers.get(finger, &"")
	if previous == action:
		return
	_fingers.erase(finger)
	if previous != &"" and not _fingers.values().has(previous):
		_send_action(previous, false)
	if action != &"":
		var already_held := _fingers.values().has(action)
		_fingers[finger] = action
		if not already_held:
			_send_action(action, true)


func _send_action(action: StringName, down: bool) -> void:
	_style_button(action, down)
	# Parsed actions leave other sources of the same action (keyboard and pad) intact.
	var event := InputEventAction.new()
	event.action = action
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.pressed = down
	event.strength = 1.0 if down else 0.0
	Input.parse_input_event(event)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_release_all()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_release_all()


func _exit_tree() -> void:
	_release_all()


func _release_all() -> void:
	for finger: int in _fingers.keys():
		_set_finger_action(finger, &"")
	_steering_fingers.clear()
