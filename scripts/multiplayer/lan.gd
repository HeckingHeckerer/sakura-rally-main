extends Node
## Two-player trusted LAN session. Only this persistent node owns RPCs.
signal changed
signal error(message: String)
signal results_received(rows: Array)
signal race_requested
signal race_cancelled
signal countdown_tick(value: int)
signal race_started
signal snapshot_received(state: Dictionary)

const VERSION := 1
const CONNECT_TIMEOUT := 10.0
const LOAD_TIMEOUT := 120.0
var active := false
var hosting := false
var status := "Offline"
var phase := "idle"
var players: Dictionary = {}
var can_start: bool:
	get:
		return active and hosting and phase == "lobby" and players.size() == 2 and players.values().all(func(p: Dictionary) -> bool: return p.get("ready", false))
var generation := 0
var checkpoint_total := 0
var _loaded: Dictionary = {}
var _wait := 0.0
var _deadline := 0
var _last_tick := 4
var _ping_at := 0
var _results: Array = []
var _sent := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(func() -> void: _fail("Could not connect. Check the address, port, Wi-Fi and firewall."))
	multiplayer.server_disconnected.connect(func() -> void: _fail("The host disconnected."))
	multiplayer.peer_disconnected.connect(_disconnected)

func host_game(port: int = 7000) -> Error:
	leave()
	if port < 1 or port > 65535:
		return _invalid("Port must be between 1 and 65535.")
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_server(port, 1)
	if result != OK:
		return _invalid("Cannot host on UDP port %d. It may already be in use." % port, result)
	multiplayer.multiplayer_peer = peer
	active = true
	hosting = true
	phase = "lobby"
	players = {1: _profile()}
	status = "Waiting for another player · UDP %d" % port
	changed.emit()
	return OK

func join_game(address: String, port: int = 7000) -> Error:
	leave()
	address = address.strip_edges()
	if not address.is_valid_ip_address():
		return _invalid("Enter a valid host IP address, such as 192.168.1.10.")
	if port < 1 or port > 65535:
		return _invalid("Port must be between 1 and 65535.")
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_client(address, port)
	if result != OK:
		return _invalid("Could not open the LAN connection.", result)
	multiplayer.multiplayer_peer = peer
	active = true
	phase = "lobby"
	status = "Connecting to %s:%d…" % [address, port]
	_wait = CONNECT_TIMEOUT
	changed.emit()
	return OK

func _invalid(message: String, code: Error = ERR_INVALID_PARAMETER) -> Error:
	status = message
	error.emit(message)
	changed.emit()
	return code

func _profile() -> Dictionary:
	return {"car_id": str(Game.current_car()["id"]), "ready": true, "checkpoint": 0, "time": -1.0}

func local_addresses() -> PackedStringArray:
	var addresses := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.contains(":") or address.begins_with("127.") or address.begins_with("169.254."):
			continue
		addresses.append(address)
	return addresses

func leave() -> void:
	var was_racing := phase in ["loading", "countdown", "racing", "results"]
	active = false
	hosting = false
	phase = "idle"
	status = "Offline"
	generation += 1
	_wait = 0.0
	_deadline = 0
	players.clear()
	_loaded.clear()
	_results.clear()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if was_racing:
		race_cancelled.emit()
	changed.emit()

func _fail(message: String) -> void:
	leave()
	status = message
	error.emit(message)
	changed.emit()

func _connected() -> void:
	_hello.rpc_id(1, VERSION, str(Game.current_car()["id"]))

@rpc("any_peer", "call_remote", "reliable")
func _hello(version: int, car_id: String) -> void:
	if not hosting:
		return
	var sender := multiplayer.get_remote_sender_id()
	if version != VERSION or phase != "lobby" or players.size() >= 2:
		_rejected.rpc_id(sender, "This session is full, already racing, or uses a different game version.")
		return
	players[sender] = _profile()
	players[sender]["car_id"] = str(Game.get_car(car_id)["id"])
	status = "Both players ready"
	_roster.rpc(players, status)
	changed.emit()

@rpc("authority", "call_remote", "reliable")
func _rejected(message: String) -> void:
	_fail(message)

@rpc("authority", "call_remote", "reliable")
func _roster(roster: Dictionary, message: String) -> void:
	players = roster
	status = message
	_wait = 0.0
	changed.emit()

func start_race() -> void:
	if can_start:
		_begin.rpc(generation + 1)

@rpc("authority", "call_local", "reliable")
func _begin(token: int) -> void:
	generation = token
	phase = "loading"
	status = "Loading Hanami Pass…"
	_wait = LOAD_TIMEOUT
	_loaded.clear()
	_results.clear()
	for id in players:
		players[id]["checkpoint"] = 0
		players[id]["time"] = -1.0
	changed.emit()
	race_requested.emit()

func loaded(total: int) -> void:
	if phase != "loading":
		return
	checkpoint_total = total
	if hosting:
		_accept_loaded(1, generation, total)
	else:
		_ready_for_race.rpc_id(1, generation, total)

@rpc("any_peer", "call_remote", "reliable")
func _ready_for_race(token: int, total: int) -> void:
	if hosting:
		_accept_loaded(multiplayer.get_remote_sender_id(), token, total)

func _accept_loaded(id: int, token: int, total: int) -> void:
	if phase != "loading" or token != generation or not players.has(id):
		return
	_loaded[id] = total
	if _loaded.size() == 2:
		if _loaded.values()[0] != _loaded.values()[1] or total <= 0:
			_fail("Players loaded incompatible track checkpoints.")
			return
		_ping_at = Time.get_ticks_msec()
		_clock_probe.rpc()

@rpc("authority", "call_remote", "reliable")
func _clock_probe() -> void:
	_clock_reply.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func _clock_reply() -> void:
	if not hosting or phase != "loading" or not players.has(multiplayer.get_remote_sender_id()):
		return
	var half_rtt := mini((Time.get_ticks_msec() - _ping_at) / 2, 500)
	_schedule.rpc(generation, 3000 - half_rtt)
	_schedule(generation, 3000)

@rpc("authority", "call_remote", "reliable")
func _schedule(token: int, delay_ms: int) -> void:
	if token != generation or phase != "loading":
		return
	phase = "countdown"
	_wait = 0.0
	_deadline = Time.get_ticks_msec() + delay_ms
	_last_tick = 4
	status = "Race starting"
	changed.emit()

func _process(delta: float) -> void:
	if not active:
		return
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_fail("Connection timed out. The session may be full, unavailable or blocked by a firewall." if phase == "lobby" else "Race loading timed out.")
			return
	if phase == "countdown":
		var left := _deadline - Time.get_ticks_msec()
		var tick := clampi(ceili(left / 1000.0), 0, 3)
		if tick != _last_tick:
			_last_tick = tick
			countdown_tick.emit(tick)
		if left <= 0:
			phase = "racing"
			status = "Racing"
			race_started.emit()
			changed.emit()

func send_snapshot(state: Dictionary, delta: float) -> void:
	if phase not in ["countdown", "racing"]:
		return
	_sent += delta
	if _sent < 0.05:
		return
	_sent = fmod(_sent, 0.05)
	_snapshot.rpc(generation, state)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _snapshot(token: int, state: Dictionary) -> void:
	if token == generation and phase in ["countdown", "racing"] and players.has(multiplayer.get_remote_sender_id()):
		snapshot_received.emit(state)

func checkpoint(index: int, elapsed: float) -> void:
	if not active or phase != "racing":
		return
	if hosting:
		_accept_checkpoint(1, generation, index, elapsed)
	else:
		_progress.rpc_id(1, generation, index, elapsed)

@rpc("any_peer", "call_remote", "reliable")
func _progress(token: int, index: int, elapsed: float) -> void:
	if hosting:
		_accept_checkpoint(multiplayer.get_remote_sender_id(), token, index, elapsed)

func _accept_checkpoint(id: int, token: int, index: int, elapsed: float) -> void:
	if phase != "racing" or token != generation or not players.has(id) or not is_finite(elapsed) or elapsed < 0.0:
		return
	if index != int(players[id]["checkpoint"]) + 1 or index > checkpoint_total:
		return
	players[id]["checkpoint"] = index
	if index == checkpoint_total:
		players[id]["time"] = elapsed
	_roster.rpc(players, "Racing")
	changed.emit()
	if players.values().all(func(p: Dictionary) -> bool: return float(p["time"]) >= 0.0):
		var rows: Array = []
		for peer_id in players:
			rows.append({"peer_id": peer_id, "name": "Host" if peer_id == 1 else "Guest", "car_id": players[peer_id]["car_id"], "time": players[peer_id]["time"]})
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["time"] < b["time"])
		for i in rows.size():
			rows[i]["position"] = i + 1
		_finish.rpc(generation, rows)

@rpc("authority", "call_local", "reliable")
func _finish(token: int, rows: Array) -> void:
	if token != generation:
		return
	phase = "results"
	status = "Race complete"
	_results = rows
	changed.emit()
	results_received.emit(rows)

func return_to_lobby() -> void:
	if hosting and active:
		_lobby.rpc()
	elif active:
		_request_lobby.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func _request_lobby() -> void:
	if hosting and players.has(multiplayer.get_remote_sender_id()):
		_lobby.rpc()

@rpc("authority", "call_local", "reliable")
func _lobby() -> void:
	generation += 1
	phase = "lobby"
	_wait = 0.0
	status = "Both players ready" if players.size() == 2 else "Waiting for another player"
	race_cancelled.emit()
	changed.emit()

func _disconnected(id: int) -> void:
	if not active or not hosting:
		return
	players.erase(id)
	_lobby()
	status = "Player disconnected. Waiting for another player."
	error.emit(status)
	changed.emit()
