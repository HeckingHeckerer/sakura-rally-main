extends SceneTree
## Repeatable CPU-only initialization probe. Real rendering is required for GPU statistics.

var _last_usec := 0
var _max_frame_ms := 0.0
var _frames := 0


func _initialize() -> void:
	process_frame.connect(_frame)
	_run.call_deferred()


func _frame() -> void:
	var now := Time.get_ticks_usec()
	if _last_usec > 0:
		_max_frame_ms = maxf(_max_frame_ms, (now - _last_usec) / 1000.0)
	_last_usec = now
	_frames += 1


func _run() -> void:
	var map := MapWorld.new()
	root.add_child(map)
	await process_frame
	var start := Time.get_ticks_msec()
	await map.build(true)
	await process_frame
	print("WORLD_PROFILE ", JSON.stringify({
		"elapsed_ms": Time.get_ticks_msec() - start,
		"phase_stats": map.stats,
		"static_bytes": OS.get_static_memory_usage(),
		"static_peak_bytes": OS.get_static_memory_peak_usage(),
		"longest_frame_ms": _max_frame_ms, "frames": _frames,
		"routes": map.routes.keys(), "gates": map.gates.keys(),
		"headless": DisplayServer.get_name() == "headless",
	}))
	root.get_node("Game").request_quit()
