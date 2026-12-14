extends SceneTree
## Captures actual renderer output. Software-renderer timings are not Deck results.
var room: Node3D
var atmosphere: Node3D
var output: String = "res://.artifacts/m3-visual"
var samples: int = 30
var selected_stage: int = -1
var camera: Camera3D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Pantry capture requires a graphics display")
		quit(1)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--stage="):
			selected_stage = clampi(argument.trim_prefix("--stage=").to_int(), 0, 3)
		if argument.begins_with("--samples="):
			samples = maxi(10, argument.trim_prefix("--samples=").to_int())
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	root.size = Vector2i(1280, 800)
	root.set_meta("automated_capture", true)
	room = (load("res://scenes/rooms/pantry_room.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(room)
	assert(bool(room.get("initialized")))
	print("Pantry instantiated")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--preset="):
			var chosen: UserPreferences = UserPreferences.new()
			chosen.quality = argument.trim_prefix("--preset=")
			root.get_node("Settings").call("apply", chosen)
	var player: CharacterBody3D = room.get_node("Player") as CharacterBody3D
	player.set("controls_enabled", false)
	player.set_physics_process(false)
	room.set_physics_process(false)
	camera = player.get_node("Camera") as Camera3D
	player.position = Vector3(2.4, 0, 3.2)
	camera.look_at(Vector3(-0.3, 1.4, -1.2))
	atmosphere = room.get_node("Atmosphere") as Node3D
	(room.get_node("HUD") as CanvasLayer).hide()
	DirAccess.make_dir_recursive_absolute(output)
	for stage: int in range(4):
		if selected_stage >= 0 and stage != selected_stage:
			continue
		atmosphere.call("force_stage", stage, true)
		await _capture("stage-%d" % stage, 8)
	if "--quick" in OS.get_cmdline_user_args():
		await _finish()
		return
	var results: Array[Dictionary] = []
	var profiles: Array[String] = ["low", "medium", "high", "ultra", "deck"]
	if "--proof-only" in OS.get_cmdline_user_args():
		profiles.clear()
	for id: String in profiles:
		var preferences: UserPreferences = UserPreferences.new()
		preferences.quality = id
		# Call through the room to retain autoload-independent entry-point compilation.
		var settings: Node = root.get_node("Settings")
		settings.call("apply", preferences)
		await _capture("quality-" + id, 12)
		var times: Array[float] = []
		for frame: int in range(samples):
			var start: int = Time.get_ticks_usec()
			await process_frame
			times.append(float(Time.get_ticks_usec() - start) / 1000.0)
		times.sort()
		results.append({"preset": id, "samples": times.size(), "median_ms": times[floori(float(samples) * 0.5)], "p95_ms": times[mini(samples - 1, floori(float(samples) * 0.95))], "max_ms": times[-1], "draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)})
	var report: Dictionary = {"device": RenderingServer.get_video_adapter_name(), "renderer": RenderingServer.get_current_rendering_method(), "viewport": "1280x800", "engine": Engine.get_version_info().string, "hardware_verification": "not asserted by this tool", "steam_deck_environment": OS.get_environment("SteamDeck"), "presets": results}
	var file: FileAccess = FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	# Exercise actual MultiMesh flag overlay from a close camera.
	var records: Dictionary = room.get("items")
	var record: RefCounted = records[0]
	var point: Vector3 = record.get("global_position")
	player.global_position = point + Vector3(0, 0.25, 0.65) - camera.position
	camera.look_at(point)
	(room.get("piles") as Node3D).call("set_hovered", 0)
	await _capture("multimesh-hover", 4)
	room.call("set_scanner_preview", true)
	await _capture("scanner", 4)
	room.call("set_scanner_preview", false)
	# Inspect the powered CRT at reading distance as a distinct shader check.
	player.position = Vector3(3.15, 0, -0.7)
	camera.look_at(Vector3(3.22, 1.22, -2.14))
	await _capture("crt-powered", 4)
	room.call("set_compass_preview", true)
	player.position = Vector3(0, 0, 4.8)
	camera.look_at(Vector3(0, 1.3, -3))
	await _capture("compass", 4)
	room.call("set_compass_preview", false)
	player.position = Vector3(0, 0, 3.1)
	camera.look_at(Vector3(0, 1.3, -3))
	(room.get_node("HUD") as CanvasLayer).show()
	room.call("set_paused", true)
	await _capture("pause", 2)
	(room.get("_normal_options") as Control).hide()
	var graphics_menu: Control = room.get("_graphics") as Control
	graphics_menu.show()
	await _capture("graphics-menu", 2)
	for child: Node in graphics_menu.get_children():
		if child is Control:
			assert(Rect2(Vector2.ZERO, Vector2(root.size)).encloses((child as Control).get_global_rect()), "Graphics control must fit the viewport")
	room.call("set_paused", false)
	await _finish()

func _finish() -> void:
	room.queue_free()
	for frame: int in range(5):
		await process_frame
	quit()

func _capture(name: String, frames: int) -> void:
	for frame: int in range(frames):
		await process_frame
	print("Frames ready ", name)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(output.path_join("%s.png" % name)) == OK)
	print("Captured ", name)
