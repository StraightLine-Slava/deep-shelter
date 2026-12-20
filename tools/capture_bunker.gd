extends Node
## Scripted viewpoints; captures are not a manual playthrough or target-GPU benchmark.
var room: BunkerRoom
var output: String = "res://.artifacts/m5-visual"

var root: Window

func _ready() -> void:
	root = get_tree().root
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Bunker capture requires a graphics display")
		get_tree().quit(1)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	root.size = Vector2i(1280, 800)
	if "--no-occlusion" in OS.get_cmdline_user_args():
		root.use_occlusion_culling = false
	print("CAPTURE_INIT occlusion=", root.use_occlusion_culling)
	root.set_meta("automated_capture", true)
	DirAccess.make_dir_recursive_absolute(output)
	room = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
	print("CAPTURE_LOADED")
	root.add_child(room)
	print("CAPTURE_READY")
	if not room.initialized:
		get_tree().quit(1)
		return
	room.player.controls_enabled = false
	room.player.set_physics_process(false)
	room.set_physics_process(false)
	var preferences: UserPreferences = UserPreferences.new()
	preferences.quality = "low"
	preferences.language = "en"
	root.get_node("Settings").call("apply", preferences)
	if "--art-review" in OS.get_cmdline_user_args():
		room.hud.hide()
		for data: BunkerRoomDef in room.bunker_definition.rooms:
			var origin: Vector3 = data.origin
			if data.room.id in [&"pantry", &"workshop"]:
				await _capture(String(data.room.id) + "-detail", origin + Vector3(0.6, 0, 2.3), origin + Vector3(0, 0.3, 0.7))
			if data.room.id == &"pantry":
				await _capture("pantry", origin + Vector3(5.8, 0, 6.4), origin + Vector3(-1, 1.3, -4))
				room.atmospheres[data.room.id].set_stage(3, true)
				await _capture("pantry-restored", origin + Vector3(5.8, 0, 6.4), origin + Vector3(-1, 1.3, -4))
			if data.room.id == &"airlock":
				await _capture("airlock", origin + Vector3(0.1, 0, 5.8), origin + Vector3(-1, 0.6, -4))
	else:
		await _capture("hub", Vector3(3.5, 0, 12), Vector3(0, -1.5, -8))
		for data: BunkerRoomDef in room.bunker_definition.rooms:
			await _capture(String(data.room.id), data.origin + Vector3(5.8, 0, 6.4), data.origin + Vector3(-1, 1.3, -4))
		await _capture("stairs", Vector3(0, -5, -15), Vector3(0, -1, 3))
		await _capture("vault-locked", Vector3(0, -5, -28), Vector3(0, -3, -32))
	print("BUNKER_CAPTURE_OK renderer=", RenderingServer.get_current_rendering_method())
	room.queue_free()
	for frame: int in range(5):
		await get_tree().process_frame
	get_tree().quit()

func _capture(label: String, position: Vector3, target: Vector3) -> void:
	room.player.position = position
	room.player.camera.look_at(target)
	room._update_room_context()
	for frame: int in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var saved: Error = root.get_texture().get_image().save_png(output.path_join(label + ".png"))
	if saved != OK:
		printerr("Capture save failed: ", label)
		get_tree().quit(1)
	print("CAPTURE ", label, " draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
