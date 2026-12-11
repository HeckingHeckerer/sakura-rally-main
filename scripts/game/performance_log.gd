extends Node
## Opt-in telemetry. Enable with -- --performance-log=user://mobile_performance.jsonl.
## At most 600 frame samples are retained between one-second reports.

var world: MapWorld
var _file: FileAccess
var _elapsed := 0.0
var _frames := 0
var _samples := PackedFloat32Array()
var _started := Time.get_ticks_msec()
var _viewport: RID
var _gpu_available := false
var _last_usec := Time.get_ticks_usec()
var _max_frame_ms := 0.0


func start(path: String) -> void:
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		push_error("Cannot open performance log %s (error %s)" % [path, FileAccess.get_open_error()])
		queue_free()
		return
	_viewport = get_viewport().get_viewport_rid()
	_gpu_available = DisplayServer.get_name() != "headless"
	if _gpu_available:
		RenderingServer.viewport_set_measure_render_time(_viewport, true)
	_write({"type": "environment", "engine": Engine.get_version_info().string,
			"os": OS.get_name(), "renderer": RenderingServer.get_current_rendering_method(),
			"headless": not _gpu_available, "physics_hz": Engine.physics_ticks_per_second})


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	if _file == null:
		return
	var now := Time.get_ticks_usec()
	var frame_seconds := (now - _last_usec) / 1000000.0
	_last_usec = now
	_elapsed += frame_seconds
	_frames += 1
	_max_frame_ms = maxf(_max_frame_ms, frame_seconds * 1000.0)
	if _samples.size() < 600:
		_samples.append(frame_seconds * 1000.0)
	if _elapsed < 1.0:
		return
	_samples.sort()
	var game := get_node("/root/Game")
	_write({
		"type": "frame_window", "seconds": _elapsed, "fps": _frames / _elapsed,
		"frame_ms_p50": _percentile(0.5), "frame_ms_p95": _percentile(0.95),
		"frame_ms_p99": _percentile(0.99), "frame_ms_max": _max_frame_ms,
		"process_cpu_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		"physics_cpu_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		"render_cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(_viewport) if _gpu_available else -1.0,
		"render_gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(_viewport) if _gpu_available else -1.0,
		"static_bytes": OS.get_static_memory_usage(), "static_peak_bytes": OS.get_static_memory_peak_usage(),
		"video_bytes": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"rendered_objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"state": game.state, "paused": game.paused, "quality": game.get_setting("quality"),
		"fps_limit": Engine.max_fps, "render_scale": get_window().scaling_3d_scale,
		"world_ready": is_instance_valid(world) and world.is_built,
	})
	_samples.clear()
	_elapsed = 0.0
	_frames = 0
	_max_frame_ms = 0.0


func _percentile(fraction: float) -> float:
	return _samples[clampi(ceili(_samples.size() * fraction) - 1, 0, _samples.size() - 1)]


func record_loading(fraction: float, label: String) -> void:
	_write({"type": "loading", "fraction": fraction, "phase": label,
			"static_bytes": OS.get_static_memory_usage(), "static_peak_bytes": OS.get_static_memory_peak_usage()})


func _write(row: Dictionary) -> void:
	if _file == null:
		return
	row["elapsed_ms"] = Time.get_ticks_msec() - _started
	_file.store_line(JSON.stringify(row))
	_file.flush()


func _exit_tree() -> void:
	if _gpu_available and _viewport.is_valid():
		RenderingServer.viewport_set_measure_render_time(_viewport, false)
	if _file != null:
		_file.close()
