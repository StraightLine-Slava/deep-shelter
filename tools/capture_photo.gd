extends Node
## Real menu and PNG capture with a scripted entitlement in a disposable profile.
var output: String

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var root: Window = get_tree().root
	var home: String = ProjectSettings.globalize_path("user://")
	if DisplayServer.get_name() == "headless" or not home.begins_with(ProjectSettings.globalize_path("res://.artifacts/photo/")):
		printerr("Graphics display and isolated XDG_DATA_HOME under .artifacts/photo/ required")
		get_tree().quit(1)
		return
	root.set_meta("automated_capture", true)
	root.size = Vector2i(1280, 800)
	var room: BunkerRoom = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
	add_child(room)
	room.set_physics_process(false)
	room.player.set_physics_process(false)
	var prefs: UserPreferences = Settings.snapshot()
	prefs.quality = "low"
	prefs.language = "ru" if "ru" in OS.get_cmdline_user_args() else "en"
	Settings.apply(prefs)
	output = "res://.artifacts/photo/" + RenderingServer.get_current_rendering_method() + "-" + prefs.language
	DirAccess.make_dir_recursive_absolute(output)
	for wing: BunkerRoomDef in room.bunker_definition.rooms:
		if wing.room.id == &"pantry":
			room.player.position = wing.origin + Vector3(0.6, 0, 2.3)
			room.player.camera.look_at(wing.origin + Vector3(0, 0.3, 0.7))
	room._update_room_context()
	room.progression.levels[&"photo"] = 1
	room.apply_upgrades()
	room.set_paused(true)
	await _frame("pause")
	room._photo_button.pressed.emit()
	var mode: PhotoMode = room.photo
	mode._travel(Vector3(0, -0.55, 0))
	mode._sliders["PHOTO_FOV"].value = 60.0
	await _frame("controls")
	await mode.shoot()
	if not _copy(mode, "natural"):
		return
	mode.filters.select(1)
	mode.filters.item_selected.emit(1)
	mode._sliders["PHOTO_EV"].value = 0.3
	if mode.lens != null:
		mode._sliders["PHOTO_FOCUS"].value = 1.6
		mode._sliders["PHOTO_BLUR"].value = 0.32
	await _frame("adjusted")
	mode.set_flying(true)
	await mode.shoot()
	if not _copy(mode, "amber"):
		return
	mode.close()
	room.set_paused(false)
	await _frame("resumed")
	print("PHOTO_OK ", output, " dof=", RenderingServer.get_current_rendering_method() == "forward_plus")
	room.queue_free()
	for index: int in range(5):
		await get_tree().process_frame
	get_tree().quit()

func _frame(label: String) -> void:
	for index: int in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var result: Error = get_viewport().get_texture().get_image().save_png(output.path_join(label + ".png"))
	if result != OK:
		get_tree().quit(1)
	print("FRAME ", label)

func _copy(mode: PhotoMode, label: String) -> bool:
	if mode._last_path.is_empty() or DirAccess.copy_absolute(mode._last_path, output.path_join(label + ".png")) != OK:
		printerr("Failed photo ", label)
		get_tree().quit(1)
		return false
	print("SAVED ", label)
	return true
