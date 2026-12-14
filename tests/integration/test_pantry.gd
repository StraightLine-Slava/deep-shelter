extends GutTest

func test_pantry_stage_interruption_and_debug_return_to_progress() -> void:
	var room: PantryRoom = (load("res://scenes/rooms/pantry_room.tscn") as PackedScene).instantiate() as PantryRoom
	add_child_autofree(room)
	assert_true(room.initialized)
	assert_eq(room.model.instances.size(), 30)
	var atmosphere: RoomAtmosphere = room.atmosphere
	atmosphere.set_process(false)
	atmosphere.update_progress(0.3)
	assert_eq(atmosphere.stage, 1)
	atmosphere.advance(1.5)
	var midway: float = atmosphere.lights[1].light_energy
	atmosphere.update_progress(0.7)
	assert_eq(atmosphere.stage, 2)
	assert_almost_eq(atmosphere.lights[1].light_energy, midway, 0.05, "interrupt starts from current light levels")
	atmosphere.advance(5.0)
	assert_almost_eq(atmosphere.lights[3].light_energy, atmosphere.profile.stages[2].light_energy[3], 0.001)
	atmosphere.force_stage(0, true)
	atmosphere.update_progress(1.0)
	assert_eq(atmosphere.stage, 0, "debug forcing does not mutate domain progress")
	atmosphere.force_stage(-1, true)
	assert_eq(atmosphere.stage, 3)
	assert_eq(room.model.placed_count, 0)
	assert_false(atmosphere.dust.emitting)
	assert_almost_eq(float(atmosphere.crt_material.get_shader_parameter("power")), 1.0, 0.001)
	room.set_scanner_preview(true)
	var record: PileRecord = room.items[0]
	var physical: ItemBatch = record.batch.shared_pool.memberships[0]
	var index: int = physical.indices[0]
	assert_eq(physical.custom[index].b, 1.0)
	room.piles.set_hovered(0)
	assert_eq(physical.custom[index].g, 1.0)
	assert_eq(physical.custom[index].b, 1.0, "hover preserves scanner channel")
	assert_not_null(physical.parts[0].material_overlay)
	room.piles.set_hovered(-1)
	assert_not_null(physical.parts[0].material_overlay, "active scanner retains its through-wall hull")
	room.set_scanner_preview(false)
	assert_eq(physical.custom[index].b, 0.0)
	assert_null(physical.parts[0].material_overlay, "no extra pass when hover and scanner are both off")

func test_pantry_completes_via_real_rays_and_reaches_restored_stage() -> void:
	var room: PantryRoom = (load("res://scenes/rooms/pantry_room.tscn") as PackedScene).instantiate() as PantryRoom
	add_child_autofree(room)
	room.player.set_physics_process(false)
	room.set_physics_process(false)
	var ids: Array[int] = room.items.keys()
	ids.reverse() # Clear exposed front rows before aiming through them.
	for id: int in ids:
		var point: Vector3 = room.items[id].global_position
		room.player.global_position = point + Vector3(0, 0.3, 0.65) - room.player.camera.position
		room.player.camera.look_at(point)
		room.piles.focus = room.player.global_position
		await wait_physics_frames(3)
		room._update_target(0.0)
		assert_not_null(room.piles.record_for(room._target), "authored item remains reachable")
		if room.piles.record_for(room._target) == null:
			return
		assert_eq(room.piles.record_for(room._target).instance_id, id)
		room._sweep_id = &""
		room.interact()
		for shelf: ShelfView in room.shelves.values():
			if shelf.definition.accepts(room.model.definitions[room.model.instances[id]]):
				room.place_into(shelf)
				break
	assert_eq(room.model.placed_count, 30)
	assert_eq(room.model.completed_sections, 3)
	assert_eq(room.atmosphere.stage, 3)
	assert_eq(room.model.inventory.size(), 0)
	assert_eq(room.piles.records.size(), 0)

func test_quality_switch_restores_authored_shadow_and_isolates_materials() -> void:
	var packed: PackedScene = load("res://scenes/rooms/pantry_room.tscn") as PackedScene
	var room: PantryRoom = packed.instantiate() as PantryRoom
	add_child_autofree(room)
	var second: PantryRoom = packed.instantiate() as PantryRoom
	add_child_autofree(second)
	assert_ne(room.atmosphere.dust_material, second.atmosphere.dust_material)
	assert_ne(room.atmosphere.crt_material, second.atmosphere.crt_material)
	assert_ne(room.atmosphere.environment, second.atmosphere.environment)
	assert_eq(room.atmosphere.environment.ambient_light_source, Environment.AMBIENT_SOURCE_COLOR)
	var preferences: UserPreferences = UserPreferences.new()
	QualityController.apply(room, room.atmosphere.environment, QualityController.load_profile("low"), preferences)
	for light: Light3D in room.atmosphere.lights:
		assert_false(light.shadow_enabled)
	QualityController.apply(room, room.atmosphere.environment, QualityController.load_profile("high"), preferences)
	var restored_shadow: bool = false
	for light: Light3D in room.atmosphere.lights:
		assert_eq(light.shadow_enabled, bool(light.get_meta("authored_shadows")))
		restored_shadow = restored_shadow or light.shadow_enabled
	assert_true(restored_shadow, "returning from Low restores the authored practical shadow")
	for child: Node in room.get_node("Kit").get_children():
		if child is Light3D and (child as Light3D).light_bake_mode == Light3D.BAKE_STATIC:
			assert_false((child as Light3D).visible, "static fill is already represented in the lightmap")
