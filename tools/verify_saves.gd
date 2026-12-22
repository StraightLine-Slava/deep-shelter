extends Node
## Exercise the actual slot picker and bunker in four independent Godot processes.
var room: BunkerRoom
var mode: String

func _ready() -> void:
	_run.call_deferred()

func _fail(message: String) -> void:
	printerr("SAVE_CHECK_FAILED ", message)
	get_tree().quit(1)

func _run() -> void:
	var home: String = ProjectSettings.globalize_path("user://")
	if not home.begins_with(ProjectSettings.globalize_path("res://.artifacts/m6/session.")) or OS.get_cmdline_user_args().is_empty():
		_fail("Use tools/check_saves.sh with an isolated profile")
		return
	mode = OS.get_cmdline_user_args()[0]
	# Keep this observer alive while the actual menu and bunker replace each other.
	get_tree().current_scene = null
	get_tree().change_scene_to_file("res://scenes/main/foundation.tscn")
	await get_tree().scene_changed
	var shell: FoundationShell = get_tree().current_scene as FoundationShell
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_G
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_LEFT_STICK
	if mode == "create":
		var prefs: UserPreferences = Settings.snapshot()
		if not GameplayBindings.reassign(prefs.bindings, &"drop", false, key) or not GameplayBindings.reassign(prefs.bindings, &"drop", true, pad):
			_fail("Bindings")
			return
		if not Settings.apply(prefs).is_empty() or Settings.persist() != OK:
			_fail("Settings write")
			return
	if not InputMap.event_is_action(key, &"drop") or not InputMap.event_is_action(pad, &"drop"):
		_fail("Controls did not survive restart")
		return
	print("CONTROLS_OK ", mode, " drop=G/L3")
	var path: String = SaveManager.slot_path(3)
	if mode == "create":
		if not SaveManager.is_available() or SaveFile.exists(path):
			_fail("Expected unused slot")
			return
		var partial: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
		if partial == null:
			_fail("Cannot seed interrupted save")
			return
		partial.store_string(SaveFile.MAGIC)
		partial.close()
	elif mode == "temp":
		# The preceding process recovered a complete bunker. Leave only its
		# unpromoted snapshot in the isolated profile, with no backup to mask it.
		if DirAccess.rename_absolute(path + ".bak", path + ".aside") != OK or DirAccess.rename_absolute(path, path + ".tmp") != OK:
			_fail("Cannot seed temporary-only recovery")
			return
	shell.pantry_button.pressed.emit()
	var buttons: Array[Node] = shell.get_node("SlotPicker").find_children("*", "Button", true, false)
	if buttons.size() != 4:
		_fail("Slot picker")
		return
	var selected: Button = buttons[2] as Button
	var expected: String = "SAVE_NEW" if mode == "create" else "SAVE_CONTINUE"
	if selected.text != shell.tr(expected) % 3:
		_fail("Wrong slot label: " + selected.text)
		return
	print("SLOT_LABEL_OK ", mode, " ", expected)
	selected.pressed.emit()
	await get_tree().scene_changed
	room = get_tree().current_scene as BunkerRoom
	if room == null or not room.initialized or room.saves == null or room.saves.slot != 3:
		_fail("Bunker slot selection")
		return
	room.set_physics_process(false)
	room.player.set_physics_process(false)
	if mode == "create":
		if SaveFile.exists(path) or room.saves.recovered:
			_fail("Expected fresh slot")
			return
		room.saves.elapsed = SaveManager.INTERVAL
		await get_tree().process_frame
		await get_tree().process_frame
		if SaveManager.writing():
			room.saves._complete()
		if SaveFile.read(path).is_empty():
			_fail("Timer did not save")
			return
		if not _populate():
			_fail("Populate")
			return
		await get_tree().process_frame
		await get_tree().process_frame
		if SaveManager.writing():
			room.saves._complete()
		if SaveFile.read(path).get("stars") != room.progression.stars:
			_fail("Room completion did not save")
			return
		for compressed: bool in [false, true]:
			var start: int = Time.get_ticks_usec()
			var snapshot: Dictionary = BunkerSnapshot.capture(room)
			var captured: int = Time.get_ticks_usec()
			var thread: Thread = Thread.new()
			var test_path: String = "user://sample.save"
			if thread.start(SaveFile.write.bind(test_path, snapshot, compressed)) != OK or thread.wait_to_finish() != OK:
				_fail("Worker")
				return
			var total: int = Time.get_ticks_usec() - start
			print("SAVE_SAMPLE compressed=", compressed, " capture_us=", captured-start, " total_us=", total, " bytes=", FileAccess.open(test_path, FileAccess.READ).get_length())
		room.set_paused(true)
		(room.get_node("%Return") as Button).pressed.emit()
		await get_tree().scene_changed
		if not get_tree().current_scene is FoundationShell or not FileAccess.file_exists(path + ".bak"):
			_fail("Save and return")
			return
	else:
		if not _check_state() or room.saves.recovered != (mode in ["recover", "temp"]):
			_fail("State after restart")
			return
		if mode == "resume":
			if not _finish():
				_fail("Final placements after load")
				return
			if not room.saves.flush() or not SaveFile.read(path).get("ended",false):
				_fail("Final save")
				return
			var complete: Dictionary = SaveFile.read(path)
			var fresh: BunkerRoom = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
			add_child(fresh)
			if not BunkerRestore.new().restore(fresh, complete) or not fresh.bunker.ended or not fresh._vault_open or fresh.progression.earned != 291:
				_fail("Ending reload")
				return
			fresh.queue_free()
			var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
			file.store_string("truncated")
			file.close()
		else:
			var source: String = path + (".tmp" if mode == "temp" else ".bak")
			var hash_before: String = FileAccess.get_sha256(source)
			if hash_before.is_empty() or not room.saves.flush() or hash_before != FileAccess.get_sha256(source) or SaveFile.read(path).is_empty() or room.saves.recovered:
				_fail("Recovery did not preserve " + source)
				return
	if SaveFile.exists(SaveManager.slot_path(1)) or SaveFile.exists(SaveManager.slot_path(2)):
		_fail("Slot isolation")
		return
	print("SAVE_CHECK_OK ", mode)
	get_tree().current_scene.queue_free()
	for frame: int in range(4):
		await get_tree().process_frame
	get_tree().quit()

func _place(id: int) -> bool:
	var session: BunkerSession = room.bunker
	for section: StringName in session.rooms[session.model.item_rooms[id]].sections:
		if room.model.place_next(section).succeeded():
			return session.record_placement(section, id)
	return false

func _populate() -> bool:
	var ids: Array[int] = room.bunker.model.item_rooms.keys()
	for index: int in range(ids.size() - 3):
		var id: int = ids[index]
		if not room.model.pickup(id).succeeded() or not room.bunker.record_pickup(id) or not _place(id):
			return false
		room.piles.remove_baked(id)
	for id: int in room.bunker.optional_ids:
		if not room.bunker.discover_optional(id):
			return false
		room.piles.remove_baked(id)
	for upgrade: StringName in [&"capacity", &"mixed", &"cart", &"chute", &"lamps", &"radio"]:
		if not room.progression.purchase(upgrade, 0).is_empty():
			return false
	room.apply_upgrades()
	room._command(&"build_room_chute:pantry")
	room._select_chute(&"pantry")
	for index: int in range(-3, 0):
		var id: int = ids[index]
		if not room._pickup_record(room.piles.records[id]):
			return false
		if index == -3:
			room._command(&"store_cart")
		if index == -2:
			room._command(&"store_chute")
	room.player.position = Vector3(0, 0, 11)
	GameState.session.playtime_seconds = 567.0
	return _check_state()

func _check_state() -> bool:
	var model: OrganizingSession = room.model
	print("STATE placed=", model.placed_count, " earned=", room.progression.earned, " stars=", room.progression.stars, " conserved=", model.conserved_count())
	return model.placed_count == 7677 and model.conserved_count() == 7752 and model.inventory.size() == 1 and model.storage[&"cart"].ids.size() == 1 and model.storage[&"chute_pantry"].ids.size() == 1 and room._chutes[&"pantry"].visible and room.progression.collectibles.size() == 48 and room.progression.lore.size() == 24 and room.progression.level(&"mixed") == 1 and room._lamp_choice == 1 and room._radio_choice == 1 and room.player.position.is_equal_approx(Vector3(0, 0, 11)) and GameState.session.playtime_seconds >= 567.0

func _finish() -> bool:
	if not _place(room.model.inventory[0]):
		return false
	for key: StringName in [&"cart", &"chute_pantry"]:
		if room.model.retrieve_storage(key) != 1 or not _place(room.model.inventory[0]):
			return false
	return room.bunker.enter_daylight() and room.model.conserved_count() == 7752
