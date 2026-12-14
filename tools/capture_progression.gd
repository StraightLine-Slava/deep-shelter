extends SceneTree
## Scripted real renderer evidence; test credits are visibly marked in the UI.
var room: Node3D
var player: CharacterBody3D
var camera: Camera3D
var model: RefCounted
var state: RefCounted
var output: String = "res://.artifacts/m4-visual"
var preset: String = "low"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Progression capture needs a graphics display")
		quit(1)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
		if argument.begins_with("--preset="):
			preset = argument.trim_prefix("--preset=")
	root.size = Vector2i(1280, 800)
	root.set_meta("automated_capture", true)
	DirAccess.make_dir_recursive_absolute(output)
	room = (load("res://scenes/rooms/progression_room.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(room)
	assert(bool(room.get("initialized")))
	model = room.get("model") as RefCounted
	state = room.get("progression") as RefCounted
	player = room.get_node("Player") as CharacterBody3D
	player.set("controls_enabled", false)
	player.set_physics_process(false)
	room.set_physics_process(false)
	camera = player.get_node("Camera") as Camera3D
	var preferences: UserPreferences = UserPreferences.new()
	preferences.quality = preset
	preferences.language = "en"
	root.get_node("Settings").call("apply", preferences)
	_pose(Vector3(2.4, 0, 3.2), Vector3(-0.3, 1.4, -1.2))
	await _capture("start")
	_pose(Vector3(3.15, 0, -0.7), Vector3(3.22, 1.22, -2.14))
	await process_frame
	room.call("_update_target", 0.0)
	room.call("interact")
	assert((room.get("panel") as Control).visible, "real CRT ray opens terminal")
	await _capture("terminal-locked")
	room.call("close_panel")
	room.call("grant_test_stars")
	for id: int in range(42):
		_place(id)
	for upgrade: UpgradeDef in (state.get("catalog") as ProgressionCatalog).upgrades:
		for level: int in range(upgrade.levels.size()):
			room.call("purchase_upgrade", upgrade.id, level)
	room.call("_command", &"build_chute")
	_pose(Vector3(2.4, 0, 3.2), Vector3(-0.3, 1.4, -1.2))
	await _capture("unlocked-room", 8)
	room.call("open_panel", &"terminal")
	await _capture("terminal-owned")
	room.call("close_panel")
	room.call("open_panel", &"clipboard")
	await _capture("clipboard-en")
	room.call("close_panel")
	preferences.language = "ru"
	root.get_node("Settings").call("apply", preferences)
	room.call("open_panel", &"clipboard")
	await _capture("clipboard-ru")
	room.call("close_panel")
	preferences.language = "en"
	root.get_node("Settings").call("apply", preferences)
	_pose(Vector3(0, 0, 3.0), Vector3(0, 1.3, -3))
	var records: Dictionary = room.get("items")
	assert(bool(room.call("_pickup_record", records[42])))
	room.call("_update_compass")
	_pose(Vector3(0, 0, 4.8), Vector3(0, 1.3, -3))
	await _capture("compass-through-wall")
	_pose(Vector3(0, 0, 3.0), Vector3(0, 1.0, 0.7))
	assert(bool(room.call("activate_scanner")))
	_pose(Vector3(0, 0, 4.8), Vector3(0, 1.0, 0.7))
	await _capture("scanner-through-wall")
	room.call("_clear_scanner")
	room.call("set_compass_preview", false)
	room.call("_command", &"store_cart")
	_pose(Vector3(-2.7, 0, 3.5), Vector3(-2.7, 0.65, 2))
	await _capture("cart-loaded")
	room.call("open_panel", &"cart")
	await _capture("cart-menu")
	room.call("close_panel")
	room.call("_command", &"retrieve_cart")
	room.call("_command", &"store_chute")
	assert(bool(room.call("advance_chute")))
	for tween: Tween in get_processed_tweens():
		if tween.has_meta("chute_flight"):
			tween.pause()
			tween.custom_step(0.5)
	_pose(Vector3(1.5, 0, 3.4), Vector3(1.0, 2.4, -1.0))
	await _capture("chute-flight")
	var props: Node3D = room.get("props") as Node3D
	var cat: Node3D = props.get("cat") as Node3D
	_pose(cat.global_position + Vector3(0, 0, 1.1), cat.global_position + Vector3.UP * 0.3)
	await _capture("cat")
	assert(int(model.call("conserved_count")) == 60)
	print("PROGRESSION_GRAPHICS_OK renderer=", RenderingServer.get_current_rendering_method(), " preset=", preset, " conserved=60")
	room.queue_free()
	for frame: int in range(5):
		await process_frame
	quit()

func _place(id: int) -> void:
	var records: Dictionary = room.get("items")
	assert(bool(room.call("_pickup_record", records[id])))
	var shelves: Dictionary = room.get("shelves")
	for shelf: Node3D in shelves.values():
		var definition: ShelfSectionDef = shelf.get("definition") as ShelfSectionDef
		if model.call("preview", definition.id) != null:
			room.call("place_into", shelf)
			return
	assert(false, "No matching free section")

func _pose(position: Vector3, target: Vector3) -> void:
	player.position = position
	camera.look_at(target)

func _capture(name: String, frames: int = 3) -> void:
	for frame: int in range(frames):
		await process_frame
	if not (room.get("panel") as Control).visible:
		room.call("_update_target", 0.0)
		room.call("_update_compass")
		await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(output.path_join(name + ".png")) == OK)
	var panel: Control = room.get("panel") as Control
	if panel.visible:
		assert(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(panel.get_global_rect()), "Panel fits viewport")
	print("Captured ", name)
