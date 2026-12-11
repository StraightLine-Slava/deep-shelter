extends SceneTree

## Graphics-backed M1 capture and software-renderer timing; no target-hardware claim.
var _room: Node3D
var _player: CharacterBody3D
var _camera: Camera3D

func _initialize() -> void:
	_capture.call_deferred()

func _capture() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Capture needs a graphics display.")
		quit(1)
		return
	root.size = Vector2i(1280, 800)
	var packed: PackedScene = load("res://scenes/rooms/training_room.tscn")
	_room = packed.instantiate() as Node3D
	root.add_child(_room)
	_player = _room.get_node("Player") as CharacterBody3D
	_camera = _player.get_node("Camera") as Camera3D
	_player.set("controls_enabled", false)
	var error: Error = DirAccess.make_dir_recursive_absolute("res://.artifacts/m1-visual")
	if error != OK:
		quit(1)
		return
	await _frame("room-start.png")
	var items: Dictionary = _room.get("items")
	var first: RefCounted = items[0] as RefCounted
	await _aim(first.get("global_position"))
	await _frame("item-hover.png")
	_room.call("interact")
	await create_timer(0.25).timeout
	_player.position = Vector3(0, 0, -1.4)
	_player.rotation = Vector3.ZERO
	_camera.rotation = Vector3(-0.1, 0, 0)
	await _frame("item-carried.png")
	_player.set("inspecting", true)
	_room.call("_rebuild_held")
	await _frame("item-inspect.png")
	_player.set("inspecting", false)
	_room.call("_rebuild_held")
	var shelves: Dictionary = _room.get("shelves")
	_room.call("place_into", shelves[&"pantry"])
	var model: OrganizingSession = _room.get("model") as OrganizingSession
	for id: int in model.instances:
		if id == 0:
			continue
		items = _room.get("items")
		await _aim((items[id] as RefCounted).get("global_position"))
		_room.call("interact")
		var definition: ItemDef = model.definitions[model.instances[id]]
		for candidate: Variant in shelves.values():
			var shelf: Node3D = candidate as Node3D
			var section: ShelfSectionDef = shelf.get("definition") as ShelfSectionDef
			if section.accepts(definition):
				_room.call("place_into", shelf)
				break
	_player.position = Vector3(-1.8, 0, -0.9)
	_player.rotation = Vector3.ZERO
	_camera.look_at(Vector3(-2.7, 1.3, -2.6))
	await create_timer(0.5).timeout
	await _frame("shelf-complete.png")
	assert(model.placed_count == model.instances.size())
	var frame_times: Array[float] = []
	for frame: int in range(120):
		var started: int = Time.get_ticks_usec()
		await process_frame
		frame_times.append(float(Time.get_ticks_usec() - started) / 1000.0)
	frame_times.sort()
	var timing: Dictionary = {"renderer": RenderingServer.get_current_rendering_method(), "device": RenderingServer.get_video_adapter_name(), "viewport": "1280x800", "samples": frame_times.size(), "median_ms": frame_times[60], "p95_ms": frame_times[114], "max_ms": frame_times[-1], "draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "placed": model.placed_count}
	var report: FileAccess = FileAccess.open("res://.artifacts/m1-visual/timing.json", FileAccess.WRITE)
	report.store_string(JSON.stringify(timing, "\t"))
	report.close()
	_room.call("set_paused", true)
	await _frame("pause-settings.png")
	_room.call("set_paused", false)
	quit()

func _aim(point: Vector3) -> void:
	_player.global_position = point + Vector3(0, 0.3, 0.65) - _camera.position
	_camera.look_at(point)
	await physics_frame
	await physics_frame

func _frame(filename: String) -> void:
	for frame: int in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var error: Error = image.save_png("res://.artifacts/m1-visual/" + filename)
	if error != OK:
		push_error("Capture failed: " + filename)
	print("Captured ", filename)
