extends SceneTree
## Boots the real main scene safely without reading/writing the player's save.
## Add -- --performance-log=res://captures/mobile/runtime.jsonl to exercise telemetry.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await main.world_ready
	await create_timer(2.0).timeout
	print("RUNTIME_PROBE ready, physics_hz=", Engine.physics_ticks_per_second)
	root.get_node("Game").request_quit()
