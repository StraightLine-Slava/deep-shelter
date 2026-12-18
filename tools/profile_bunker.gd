extends Node
## Graphics-backed representative views. Software-host samples are not target budgets.
var room: BunkerRoom
var samples: Array[Dictionary] = []

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Bunker profiling requires graphics")
		get_tree().quit(1)
		return
	for folder: String in ["res://.artifacts/m5", "res://.artifacts/m5-profile"]:
		if DirAccess.make_dir_recursive_absolute(folder) != OK:
			printerr("Cannot create ", folder)
			get_tree().quit(1)
			return
	get_tree().root.size = Vector2i(1280, 800)
	get_tree().root.set_meta("automated_capture", true)
	var preferences: UserPreferences = UserPreferences.new()
	preferences.quality = "low"
	preferences.language = "en"
	room = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
	add_child(room)
	get_tree().root.get_node("Settings").call("apply", preferences)
	print("PROFILE_READY quality=", room._preferences.quality)
	if not room.initialized:
		get_tree().quit(1)
		return
	room.player.set_physics_process(false)
	room.set_physics_process(false)
	await _measure("hub", Vector3(3.5, 0, 12), Vector3(0, -1.5, -8))
	await _measure("workshop", Vector3(-12.2, 0, 6.4), Vector3(-19, 1.3, -4))
	await _measure("pantry", Vector3(-12.2, -5, 6.4), Vector3(-19, -3.7, -4))
	if samples.size() != 3:
		get_tree().quit(1)
		return
	var report: Dictionary = {"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"preset":"low","viewport":[1280,800],"render_scale":0.75,"world_items":7752,"types":200,"views":samples,"method":"12 warmup frames; 20 wall-frame intervals; rendered draw difference with world piles hidden; no other benchmarks running"}
	var file: FileAccess = FileAccess.open("res://.artifacts/m5/performance.json", FileAccess.WRITE)
	if file == null:
		printerr("Cannot open performance report")
		get_tree().quit(1)
		return
	file.store_string(JSON.stringify(report,"\t"))
	file.flush()
	if file.get_error() != OK:
		printerr("Cannot write performance report")
		get_tree().quit(1)
		return
	file.close()
	print("BUNKER_PROFILE_OK ", JSON.stringify(report))
	room.queue_free()
	for frame: int in range(5):
		await get_tree().process_frame
	get_tree().quit()

func _measure(label: String, position: Vector3, target: Vector3) -> void:
	room.player.position = position
	room.player.camera.look_at(target)
	room._update_room_context()
	for frame: int in range(12):
		await get_tree().process_frame
	var intervals: Array[float] = []
	var draws: Array[int] = []
	await RenderingServer.frame_post_draw
	var started: int = Time.get_ticks_usec()
	for frame: int in range(20):
		await RenderingServer.frame_post_draw
		var now: int = Time.get_ticks_usec()
		intervals.append(float(now-started)/1000.0)
		started = now
		draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	intervals.sort()
	draws.sort()
	var middle: int = draws.size() >> 1
	var baseline: float = (draws[middle - 1] + draws[middle]) * 0.5
	var median_ms: float = (intervals[middle - 1] + intervals[middle]) * 0.5
	if baseline <= 0.0 or get_tree().root.get_texture().get_image().save_png("res://.artifacts/m5-profile/" + label + ".png") != OK:
		printerr("Missing draw calls or screenshot for ", label)
		return
	room.piles.hide()
	for frame: int in range(5):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var without_items: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	room.piles.show()
	var row: Dictionary = {"view":label,"samples":intervals.size(),"frame_ms_median":median_ms,"frame_ms_max":intervals[-1],"draws_median":baseline,"draws_max":draws[-1],"draws_without_piles":without_items,"item_draw_difference":baseline-without_items}
	samples.append(row)
	print("PROFILE_VIEW ", JSON.stringify(row))
