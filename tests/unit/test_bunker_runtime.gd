extends GutTest
## Scene adapter regression. Explicit upgrade fixtures do not prove purchase pacing.

func test_service_lights_survive_low_quality_and_stay_on_their_floor() -> void:
	var room: BunkerRoom = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
	add_child_autofree(room)
	assert_true(room.initialized)
	var hub: Environment = room._hub_environment
	assert_almost_eq(hub.volumetric_fog_density, hub.fog_density * 0.5, 0.00001)
	assert_eq(hub.volumetric_fog_albedo, hub.fog_light_color)
	var fixtures: ServiceLights = room.get_node("Kit").find_child("ServiceLights", true, false) as ServiceLights
	assert_not_null(fixtures)
	if fixtures == null:
		return
	QualityController.configure_batch(fixtures, QualityController.load_profile("low"))
	assert_eq(fixtures.visibility_range_end, 0.0, "A near lamp must not vanish when the batch center is distant")
	assert_gt(fixtures.multimesh.instance_count, 0)
	var upper: MeshInstance3D = room.get_node("Kit/Hub/UpperFront") as MeshInstance3D
	var lower: MeshInstance3D = room.get_node("Kit/Hub/LowerFloor") as MeshInstance3D
	var flights: MeshInstance3D = room.get_node("Kit/Hub/StepMark0") as MeshInstance3D
	assert_true((flights.material_override as StandardMaterial3D).emission_enabled)
	var count: int = 0
	for node: Node in fixtures.get_children():
		var lamp: OmniLight3D = node as OmniLight3D
		if lamp == null:
			continue
		count += 1
		assert_eq(lamp.light_bake_mode, Light3D.BAKE_DISABLED)
		assert_false(lamp.shadow_enabled)
		assert_true(lamp.distance_fade_enabled)
		assert_gt(lamp.light_energy, 0.0)
		assert_gt(lamp.omni_range, 0.0)
		assert_eq((lamp.light_cull_mask & upper.layers) != 0, lamp.position.y > 0.0)
		assert_eq((lamp.light_cull_mask & lower.layers) != 0, lamp.position.y < 0.0)
	assert_eq(count, 12 + room.bunker_definition.rooms.size())
	var shelf: ShelfView = room.get_node("Shelves").get_child(0) as ShelfView
	var depth: float = shelf.definition.grid_size.z * shelf.definition.cell_size.z
	var liners: int = 0
	for child: Node in shelf.get_children():
		var panel: MeshInstance3D = child as MeshInstance3D
		if panel != null and panel.position.z < -depth:
			assert_eq(panel.material_override, preload("res://data/rendering/shelf_enamel.tres"))
			assert_lt(panel.position.z + panel.get_aabb().end.z, -depth)
			liners += 1
	assert_eq(liners, 1)
	for shape: CollisionShape3D in shelf._frame_body.get_children():
		assert_gte(shape.position.z, -depth, "The backing must not add a collider")

func test_room_chutes_optional_archive_and_readers_share_authoritative_state() -> void:
	var room: BunkerRoom = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
	add_child_autofree(room)
	assert_true(room.initialized)
	if not room.initialized:
		return
	room.set_physics_process(false)
	room.player.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var contacts: PileContacts = room.piles.contacts
	assert_eq(contacts.get_child_count(), room.bunker_definition.rooms.size())
	for wing: BunkerRoomDef in room.bunker_definition.rooms:
		var pile_id: int = wing.room.piles[0].data.ids[0]
		var batch: ItemBatch = contacts._batches[pile_id]
		assert_almost_eq(batch.poses[batch.indices[pile_id]].origin.y, wing.origin.y + 0.003, 0.0001)
		var item: PileRecord = room.piles.records[pile_id]
		var baked_pose: Transform3D = item.pose
		var lifted: Transform3D = baked_pose.translated(Vector3(0.1, 0.4, 0))
		room.piles._move(lifted, pile_id)
		assert_eq(contacts.visual_pose(item), lifted, "Do not ground items supported above the floor")
		var contact: Transform3D = batch.poses[batch.indices[pile_id]]
		assert_almost_eq(contact.origin.x, contacts._model_bounds(item).get_center().x, 0.0001)
		room.piles._move(baked_pose, pile_id)
		assert_eq(item.pose, baked_pose, "Visual alignment must preserve the saved pose")
		assert_eq(item.batch.poses[item.batch.indices[pile_id]], contacts.visual_pose(item))
	var sounds: Dictionary[String, bool] = {}
	for zone: RoomAtmosphere in room.atmospheres.values():
		assert_ne(zone.lights[0].light_color, zone.lights[1].light_color)
		assert_eq(zone.environment.ambient_light_source, Environment.AMBIENT_SOURCE_COLOR)
		var loop: AudioStreamWAV = zone._hum.stream as AudioStreamWAV
		assert_eq(loop.loop_mode, AudioStreamWAV.LOOP_FORWARD)
		sounds[loop.resource_path] = true
		assert_eq(zone._hum.process_mode, Node.PROCESS_MODE_ALWAYS)
		zone.set_stage(0, true)
		var before: float = zone._hum.volume_db
		zone.set_stage(1, true)
		assert_lt(zone._hum.volume_db, before)
		zone.set_stage(0, true)
	assert_eq(sounds.size(), 4)
	var start: Vector3 = room.player.global_position
	room.player.global_position = room._receiver.global_position
	room._update_radio_mix()
	assert_eq(room._receiver.panning_strength, 1.0)
	room.player.global_position = start
	room._update_radio_mix()
	assert_eq(room._receiver.panning_strength, 0.0)
	var original: Dictionary[StringName, Color] = {}
	for room_id: StringName in room.atmospheres:
		original[room_id] = room.atmospheres[room_id].lights[0].light_color
	room._lamp_choice = 1
	room._apply_lamp_theme()
	for room_id: StringName in room.atmospheres:
		var bulb: StandardMaterial3D = room.atmospheres[room_id].bulbs[0].material_override as StandardMaterial3D
		assert_eq(bulb.emission, room.atmospheres[room_id].lights[0].light_color)
		assert_eq(room.atmospheres[room_id].lights[0].light_color, room.progression.upgrade_definition(&"lamps").levels[0].effect.color)
	room._lamp_choice = 0
	room._apply_lamp_theme()
	for room_id: StringName in room.atmospheres:
		assert_eq(room.atmospheres[room_id].lights[0].light_color, original[room_id])
		var bulb: StandardMaterial3D = room.atmospheres[room_id].bulbs[0].material_override as StandardMaterial3D
		assert_eq(bulb.emission, original[room_id])
		assert_almost_eq(bulb.emission_energy_multiplier, room.atmospheres[room_id].lights[0].light_energy, 0.001)
	room.progression.levels[&"chute"] = 1
	room.apply_upgrades()
	room.open_panel(&"terminal")
	assert_eq(room.panel.room_chutes.size(), 9, "terminal exposes every room")
	room.close_panel()
	for data: BunkerRoomDef in room.bunker_definition.rooms:
		var room_id: StringName = data.room.id
		room._command(StringName("build_room_chute:" + room_id))
		var chute: Node3D = room._chutes[room_id]
		assert_true(chute.visible, "clear authored chute location: " + room_id)
		assert_true(chute.has_node("Body"))
		var count: int = chute.get_child_count()
		room._command(StringName("build_room_chute:" + room_id))
		assert_eq(chute.get_child_count(), count, "repeat build is idempotent")
		for child: Node in chute.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).mesh is CylinderMesh:
				assert_lt((child as Node3D).global_position.y, data.origin.y + data.size.y, "pipe stays on its floor")
		room._select_chute(room_id)
		assert_eq(room._chute_shelves().size(), data.room.sections.size())
		var chosen: int = -1
		for id: int in room.bunker.model.item_rooms:
			if room.bunker.model.item_rooms[id] == room_id:
				chosen = id
				break
		var item: ItemDef = room.model.definitions[room.model.instances[chosen]]
		room.progression.completed_categories[item.category.id] = true
		assert_true(room._pickup_record(room.piles.records[chosen]))
		assert_false(contacts._batches.has(chosen), "Pickup clears its floor shadow")
		room._command(&"store_chute")
		assert_true(room.advance_chute(), "room routes its own queue")
		assert_eq(room.bunker.rooms[room_id].placed_count, 1)
		assert_eq(room.model.storage[StringName("chute_" + room_id)].ids.size(), 0)
	assert_eq(room.model.placed_count, 9)
	assert_false(room.enter_daylight(), "partial bunker cannot finish")
	var held: int = room.bunker.model.item_rooms.keys()[1]
	if not room.model.world.has(held):
		for candidate: int in room.model.world:
			if room.bunker.model.item_rooms.has(candidate):
				held = candidate
				break
	assert_true(room._pickup_record(room.piles.records[held]))
	for id: int in room.bunker.optional_ids:
		assert_true(room._pickup_record(room.piles.records[id]))
		assert_false(room.bunker.discover_optional(id), "optional cannot be collected twice")
	assert_true(room.model.inventory.has(held), "finds leave supplies in hands")
	assert_eq(room._displayed.size(), 48)
	assert_eq(room.progression.lore.size(), 24)
	assert_eq(room.model.storage[&"archive"].ids.size(), 72)
	assert_eq(room.model.conserved_count(), 7752)
	var saved: UserPreferences = Settings.snapshot()
	var changed: UserPreferences = Settings.snapshot()
	changed.music_volume = 0.4
	changed.ambience_volume = 0.0
	var music: int = AudioServer.get_bus_index(&"Music")
	var ambient: int = AudioServer.get_bus_index(&"Ambience")
	room.open_panel(&"tapes")
	var recording: Button = room.panel._rows.find_children("*", "Button", true, false)[0] as Button
	recording.pressed.emit()
	assert_true(AudioDirector.tape_active)
	assert_eq(room._lore_audio.bus, &"SFX")
	assert_almost_eq(AudioServer.get_bus_volume_linear(ambient), saved.ambience_volume * 0.25, 0.001)
	Settings.apply(changed)
	assert_almost_eq(AudioServer.get_bus_volume_linear(music), 0.1, 0.001)
	room._lore_audio.finished.emit()
	assert_false(AudioDirector.tape_active)
	assert_almost_eq(AudioServer.get_bus_volume_linear(music), 0.4, 0.001)
	assert_true(AudioServer.is_bus_mute(ambient))
	recording.pressed.emit()
	recording.pressed.emit()
	assert_true(AudioDirector.tape_active)
	room.open_panel(&"logs")
	assert_false(AudioDirector.tape_active)
	room.close_panel()
	Settings.apply(saved)
	for mode: StringName in [&"tapes", &"logs"]:
		room.open_panel(mode)
		assert_true(room.panel.visible)
		assert_gt(room.panel._rows.get_child_count(), 0)
		if mode == &"tapes":
			(room.panel._rows.find_children("*", "Button", true, false)[0] as Button).pressed.emit()
			assert_true(AudioDirector.tape_active)
		room.close_panel()
		assert_false(AudioDirector.tape_active)
	assert_false(get_tree().paused)
	await get_tree().process_frame
	await get_tree().process_frame
