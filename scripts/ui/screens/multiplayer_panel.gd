extends Control
## LAN sheets share the title's paper and ink styling. Opening the race menu never
## pauses the tree: peers and the other driver must keep running.

signal closed

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const UIApi := preload("res://scripts/ui/ui_api.gd")
const PaperCard := preload("res://scripts/ui/widgets/paper_card.gd")
const InkButton := preload("res://scripts/ui/widgets/ink_button.gd")

var _lan: Node
var _heading: Label
var _status: Label
var _error: Label
var _details: Label
var _form := VBoxContainer.new()
var _address := LineEdit.new()
var _port := LineEdit.new()
var _host: Button
var _join: Button
var _start: Button
var _lobby: Button
var _resume: Button
var _back: Button
var _was_active := false
var _mode := "form"
var _session_port := 7000


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(UITheme.INK, 0.4)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var card := PaperCard.new()
	card.padding = Vector4(40, 28, 40, 28)
	card.paper_alpha = 0.96
	card.custom_minimum_size = Vector2(620, 0)
	center.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	_heading = UITheme.make_label("Multiplayer", UITheme.FONT_TITLE, 36, UITheme.INK)
	col.add_child(_heading)
	var note := _label("HANAMI PASS  /  1 vs 1  /  SAME WI-FI OR HOTSPOT", 16)
	col.add_child(note)
	col.add_child(_form)
	_form.add_theme_constant_override("separation", 8)
	_form.add_child(_label("Host IP address (for Join Game)", 18))
	_address.placeholder_text = "e.g. 192.168.1.10"
	_address.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	_address.custom_minimum_size = Vector2(0, 48)
	_form.add_child(_address)
	_form.add_child(_label("UDP port", 18))
	_port.text = "7000"
	_port.max_length = 5
	_port.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_port.custom_minimum_size = Vector2(0, 48)
	_form.add_child(_port)
	_status = _label("", 19)
	col.add_child(_status)
	_details = _label("", 18)
	col.add_child(_details)
	_error = _label("", 18)
	_error.label_settings.font_color = UITheme.VERMILION
	col.add_child(_error)
	_host = _button(col, "Host Game", _host_game)
	_join = _button(col, "Join Game", _join_game)
	_start = _button(col, "Start Race", func() -> void: _lan.start_race())
	_start.theme_type_variation = &"PrimaryButton"
	_lobby = _button(col, "Return to lobby", func() -> void: _lan.return_to_lobby())
	_resume = _button(col, "Resume race", close)
	_back = _button(col, "Back", _on_back)
	_back.theme_type_variation = &"QuietButton"
	_lan = get_node_or_null("/root/Lan")
	if _lan != null:
		_lan.changed.connect(sync_session)
		_lan.error.connect(_on_error)
		_lan.results_received.connect(_show_results)
	hide()


func _label(text: String, font_size: int) -> Label:
	var label := UITheme.make_label(text, UITheme.FONT_UI_BOLD, font_size, UITheme.INK)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 540
	return label


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := InkButton.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 48)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func open() -> void:
	_error.text = ""
	_mode = "form"
	show()
	sync_session()
	_host.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func open_race_menu() -> void:
	_mode = "race_menu"
	show()
	_refresh()
	_resume.grab_focus()


func sync_session() -> void:
	if _lan == null:
		return
	var active := bool(_lan.active)
	var phase := str(_lan.phase)
	if active and phase == "lobby":
		var entering := _mode != "lobby" or not visible
		_mode = "lobby"
		show()
		_refresh()
		if entering:
			_back.grab_focus()
	elif active and phase in ["loading", "countdown", "racing"]:
		if _mode != "race_menu" or phase == "loading":
			hide()
	elif not active and _was_active:
		_mode = "form"
		show()
		_refresh()
		_host.grab_focus()
	_was_active = active
	if visible and _mode != "results":
		_refresh()


func _refresh() -> void:
	var active := _lan != null and bool(_lan.active)
	var lobby := _mode == "lobby"
	var form := _mode == "form"
	_form.visible = form and not active
	_host.visible = form
	_join.visible = form
	_host.disabled = active or _lan == null
	_join.disabled = active or _lan == null
	_start.visible = lobby and bool(_lan.hosting)
	_start.disabled = not lobby or not bool(_lan.can_start)
	_lobby.visible = _mode == "results"
	_resume.visible = _mode == "race_menu"
	_heading.text = "Race results" if _mode == "results" else ("Race continues" if _mode == "race_menu" else "Multiplayer")
	_back.text = "Main menu" if _mode == "results" else ("Leave race" if _mode == "race_menu" else ("Cancel" if active else "Back"))
	_status.text = str(_lan.status) if _lan != null else "LAN multiplayer is unavailable."
	if lobby:
		var lines := "Players: %d / 2\n" % _lan.players.size()
		if bool(_lan.hosting):
			var addresses: PackedStringArray = _lan.local_addresses()
			lines += "Host IP: %s\nPort: %d\n" % [", ".join(addresses) if not addresses.is_empty() else "No Wi-Fi address found", _session_port]
		else:
			lines += "Host: %s:%d\n" % [_address.text.strip_edges(), _session_port]
		var ready: bool = _lan.players.size() == 2
		for player: Dictionary in _lan.players.values():
			ready = ready and bool(player.get("ready", false))
		if ready:
			lines += "Both drivers ready. Host can start." if bool(_lan.hosting) else "Both drivers ready. Waiting for the host to start."
		else:
			lines += "Waiting for both drivers to connect and be ready."
		_details.text = lines
	elif form:
		_details.text = "Use the host's Wi-Fi IP on the other device. Each driver uses their selected garage car."
	elif _mode == "race_menu":
		_details.text = "The race keeps running while this menu is open."
	_link_focus()


func _link_focus() -> void:
	var controls: Array[Control] = []
	if _form.visible:
		controls.append_array([_address, _port])
	for button: Button in [_host, _join, _start, _lobby, _resume, _back]:
		if button.visible and not button.disabled:
			controls.append(button)
	for i in controls.size():
		controls[i].focus_neighbor_top = controls[(i - 1 + controls.size()) % controls.size()].get_path()
		controls[i].focus_neighbor_bottom = controls[(i + 1) % controls.size()].get_path()
		controls[i].focus_next = controls[(i + 1) % controls.size()].get_path()
		controls[i].focus_previous = controls[(i - 1 + controls.size()) % controls.size()].get_path()


func _valid_port() -> bool:
	var value := _port.text.strip_edges()
	if not value.is_valid_int() or int(value) < 1 or int(value) > 65535:
		_on_error("Enter a port between 1 and 65535.")
		return false
	_session_port = int(value)
	return true


func _host_game() -> void:
	if not _valid_port():
		return
	_error.text = ""
	_lan.host_game(_session_port)
	sync_session()


func _join_game() -> void:
	if not _valid_port():
		return
	_error.text = ""
	_lan.join_game(_address.text.strip_edges(), _session_port)
	sync_session()


func _on_error(message: String) -> void:
	_error.text = message
	if not bool(_lan.active):
		_mode = "form"
		show()
		_refresh()


func _on_back() -> void:
	if _lan != null and bool(_lan.active):
		_lan.leave()
	close()


func _show_results(rows: Array) -> void:
	_mode = "results"
	show()
	_refresh()
	var lines := PackedStringArray()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var time := float(row.get("time", 0.0))
		var finished := bool(row.get("finished", time > 0.0))
		var timing := "%02d:%06.3f" % [int(time) / 60, fmod(time, 60.0)] if finished else "Did not finish"
		lines.append("%d. %s   %s" % [i + 1, str(row.get("name", "Driver %s" % row.get("peer_id", i + 1))), timing])
	_details.text = "\n".join(lines)
	_lobby.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		if _mode == "race_menu":
			close()
		else:
			_on_back()
		get_viewport().set_input_as_handled()
