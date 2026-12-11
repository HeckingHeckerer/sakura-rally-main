extends SceneTree
## Headless regression for platform defaults, preset switching and render budgets.

var failures := 0


class MobileSettings:
	extends "res://scripts/ui/screens/settings_panel.gd"

	func _choices(_mobile := true) -> Array:
		return super._choices(true)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var quality := load("res://scripts/game/quality.gd") as GDScript
	if not quality.has_method("platform_defaults"):
		_check(false, "mobile platform defaults exist")
		root.get_node("Game").request_quit(1)
		return
	var mobile: Dictionary = quality.call("platform_defaults", true)
	var desktop: Dictionary = quality.call("platform_defaults", false)
	_check(mobile["quality"] == "mobile_low" and mobile["fps_limit"] == 30, "fresh mobile uses conservative settings")
	_check(desktop["quality"] == "high" and desktop["fps_limit"] == 0, "desktop defaults are preserved")
	root.size = Vector2i(1920, 1080)
	for q: String in ["mobile_low", "mobile_medium", "mobile_high"]:
		quality.call("apply", q, root, null)
		_check(root.msaa_3d == Viewport.MSAA_DISABLED, q + " disables MSAA")
		_check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR, q + " uses bilinear")
	quality.call("apply_render_scale", "mobile_low", root, 1.0)
	_check(is_equal_approx(root.scaling_3d_scale, 0.3), "Mobile Low uses 30 percent 3D resolution")
	quality.call("apply_render_scale", "mobile_low", root, 0.75)
	_check(is_equal_approx(root.scaling_3d_scale, 0.25), "user render scale respects the minimum resolution")
	root.size = Vector2i(3840, 2160)
	quality.call("apply_render_scale", "mobile_low", root, 1.0)
	_check(is_equal_approx(root.scaling_3d_scale, 0.25), "high resolution displays retain the pixel budget")
	quality.call("apply", "high", root, null)
	_check(root.msaa_3d == Viewport.MSAA_4X, "switching back restores desktop MSAA")
	var game := root.get_node("Game")
	game.set_setting("fps_limit", 30)
	_check(Engine.max_fps == 30, "FPS cap applies at runtime")
	game.set_setting("fps_limit", 60)
	_check(Engine.max_fps == 60, "FPS cap can change to 60")
	game.set_setting("fps_limit", 0)
	var panel: Control = load("res://scripts/ui/screens/settings_panel.gd").new()
	root.add_child(panel)
	var choices: Array = panel._choices(true)
	_check(choices[0][2] == ["mobile_low", "mobile_medium", "mobile_high"], "mobile settings expose all three profiles")
	_check(choices[-2][2] == [30, 60] and choices[-1][2] == [0.75, 1.0, 1.15], "mobile settings expose frame and resolution limits")
	_check(panel._choices(false)[0][2] == ["low", "medium", "high"], "desktop settings retain their quality choices")
	panel.free()
	var previous: Dictionary = game.settings.duplicate(true)
	game.settings.merge(mobile, true)
	var cfg := ConfigFile.new()
	game._load_settings(cfg, true)
	_check(game.settings["quality"] == "mobile_low" and game.settings["fps_limit"] == 30,
			"missing saved fields retain mobile defaults")
	cfg.set_value("settings", "quality", "medium")
	cfg.set_value("settings", "fps_limit", 60)
	game._load_settings(cfg, true)
	_check(game.settings["quality"] == "mobile_medium" and game.settings["fps_limit"] == 60,
			"legacy quality migrates while saved frame limit survives")
	cfg.set_value("settings", "quality", "mobile_high")
	cfg.set_value("settings", "render_scale", 0.75)
	game._load_settings(cfg, true)
	_check(game.settings["quality"] == "mobile_high" and game.settings["render_scale"] == 0.75,
			"saved mobile preferences survive loading")
	root.size = Vector2i(1920, 1080)
	var mobile_panel := MobileSettings.new()
	root.add_child(mobile_panel)
	mobile_panel.open()
	await process_frame
	await process_frame
	_check(Rect2(Vector2.ZERO, Vector2(1920, 1080)).encloses(mobile_panel._card.get_global_rect()),
			"mobile settings fit the landscape design viewport")
	mobile_panel.free()
	game.settings = previous
	print("SUMMARY: %d failures" % failures)
	game.request_quit(1 if failures else 0)


func _check(passed: bool, message: String) -> void:
	print("CHECK %s %s" % ["PASS" if passed else "FAIL", message])
	if not passed:
		failures += 1
