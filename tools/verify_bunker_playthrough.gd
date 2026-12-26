extends Node
## Scripted adapter playthrough: authored item IDs, production pickup/place,
## animations, archive and ending. Navigation has its own physical-input audit.
var room: BunkerRoom
var started: int

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	started = Time.get_ticks_msec()
	if DisplayServer.get_name() != "headless":
		get_tree().root.size = Vector2i(1280, 800)
		get_tree().root.set_meta("automated_capture", true)
	room = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
	add_child(room)
	if DisplayServer.get_name() != "headless":
		var preferences: UserPreferences = UserPreferences.new()
		preferences.quality = "low"
		preferences.language = "en"
		get_tree().root.get_node("Settings").call("apply", preferences)
	print("PLAYTHROUGH_READY quality=", room._preferences.quality)
	if not room.initialized:
		get_tree().quit(1)
		return
	room.player.controls_enabled = false
	room.player.set_physics_process(false)
	room.set_physics_process(false)
	# Skip intermediate rasterization only. Physics and gameplay still run each tick.
	RenderingServer.render_loop_enabled = false
	var ids: Array[int] = room.bunker.model.item_rooms.keys()
	for id: int in ids:
		if not room._pickup_record(room.piles.records[id]):
			_fail("Pickup " + str(id))
			return
		var destination: ShelfView = null
		for section: StringName in room.bunker.rooms[room.bunker.model.item_rooms[id]].sections:
			if room.model.preview(section) != null:
				destination = room.shelves[section]
				break
		if destination == null:
			_fail("Placement " + str(id))
			return
		room.place_into(destination)
		if room.model.placed_count % 64 == 0:
			# Flush flight/settle callbacks in production order without real-time waits.
			for tween: Tween in get_tree().get_processed_tweens():
				tween.custom_step(5.0)
			await get_tree().process_frame
			await get_tree().process_frame
		if room.model.placed_count % 960 == 0:
			print("PLAYTHROUGH placed=", room.model.placed_count)
	if not room.bunker.vault_unlocked() or not room.progression.collectibles.is_empty() or not room.progression.lore.is_empty():
		_fail("Required-only vault unlock")
		return
	room.set_physics_process(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not room._vault_open:
		_fail("Production vault trigger")
		return
	if room._idle_hint() != room.tr("VAULT_OPEN"):
		_fail("Missing vault prompt")
		return
	for tween: Tween in get_tree().get_processed_tweens():
		tween.custom_step(5.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(0, -3, -31), Vector3(0, -3, -33), 1)
	if not room.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		_fail("Vault collision did not open")
		return
	room.player.position = Vector3(0, -5, -29)
	room.player.rotation = Vector3.ZERO
	room.player.controls_enabled = true
	room.player.set_physics_process(true)
	room.set_physics_process(true)
	Input.action_press(&"move_forward")
	for frame: int in range(300):
		await get_tree().physics_frame
		if room.bunker.ended:
			break
	Input.action_release(&"move_forward")
	room.player.controls_enabled = false
	if not room.bunker.ended or not room._ending.visible or room.hud.visible:
		_fail("Physical walk to daylight did not end")
		return
	room.set_paused(true)
	if not room.pause_menu.is_visible_in_tree() or room._ending.visible:
		_fail("Pause hidden by ending")
		return
	room.set_paused(false)
	room.player.controls_enabled = false
	if not room._ending.visible or room.hud.visible or room.pause_menu.is_visible_in_tree():
		_fail("Ending missing on resume")
		return
	if DisplayServer.get_name() != "headless":
		RenderingServer.render_loop_enabled = true
		await _capture("daylight", Vector3(0, -5, -38), Vector3(0, -3.4, -46))
	room.player.position = Vector3(0, -5, -35)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if room._ending.visible or not room.hud.visible:
		_fail("HUD did not return on leaving the overlook")
		return
	if room.target_text.text != room.tr("GAME_ROOM_COMPLETE"):
		_fail("Incorrect hint after returning from daylight")
		return
	RenderingServer.render_loop_enabled = false
	for id: int in room.bunker.optional_ids:
		if not room._pickup_record(room.piles.records[id]):
			_fail("Optional pickup " + str(id))
			return
	for tween: Tween in get_tree().get_processed_tweens():
		tween.custom_step(5.0)
	await get_tree().process_frame
	await get_tree().process_frame
	if room.model.conserved_count() != room.model.instances.size() or room.model.completed_sections != room.model.sections.size() or not room.piles.records.is_empty() or room._displayed.size() != 48:
		_fail("Final ownership/render conservation")
		return
	var report: Dictionary = {"placed":room.model.placed_count,"sections":room.model.completed_sections,"conserved":room.model.conserved_count(),"robots":room._displayed.size(),"lore":room.progression.lore.size(),"ended_without_optional":true,"elapsed_ms":Time.get_ticks_msec()-started,"method":"scripted production adapters; final physical walk; not manual gameplay"}
	DirAccess.make_dir_recursive_absolute("res://.artifacts/m5")
	var file: FileAccess = FileAccess.open("res://.artifacts/m5/adapter-playthrough.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("BUNKER_PLAYTHROUGH_OK ", JSON.stringify(report))
	if DisplayServer.get_name() != "headless":
		room.set_physics_process(false)
		room.player.set_physics_process(false)
		RenderingServer.render_loop_enabled = true
		room._process(room.tuning.feedback_seconds + 0.1)
		if room.feedback.visible:
			_fail("Archive notification did not expire")
			return
		await _capture("cabinet", Vector3(18, 0, -22.5), Vector3(18, 1.7, -26.5))
		await _capture("pantry-restored", Vector3(-12.2, -5, 6.4), Vector3(-19, -3.5, -4))
		room.open_panel(&"tapes")
		await _capture("tapes", Vector3(18, 0, 6), Vector3(19, 1.1, 4))
		room.close_panel()
		room.open_panel(&"clipboard")
		await _capture("completed-clipboard", Vector3(18, 0, -22.5), Vector3(18, 1.7, -26.5))
		room.close_panel()
	room.queue_free()
	for frame: int in range(5):
		await get_tree().process_frame
	get_tree().quit()

func _fail(message: String) -> void:
	printerr("BUNKER_PLAYTHROUGH_FAILED ", message)
	Input.action_release(&"move_forward")
	get_tree().quit(1)

func _capture(label: String, position: Vector3, target: Vector3) -> void:
	room.player.position = position
	room.player.camera.look_at(target)
	room._update_room_context()
	await get_tree().physics_frame
	room._update_target(0.0)
	for frame: int in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.artifacts/m5-completed")
	if get_tree().root.get_texture().get_image().save_png("res://.artifacts/m5-completed/" + label + ".png") != OK:
		_fail("Capture " + label)
	print("CAPTURE_COMPLETED ", label)
