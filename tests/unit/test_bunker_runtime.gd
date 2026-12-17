extends GutTest
## Scene adapter regression. Explicit upgrade fixtures do not prove purchase pacing.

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
	var original: Dictionary[StringName, Color] = {}
	for room_id: StringName in room.atmospheres:
		original[room_id] = room.atmospheres[room_id].lights[0].light_color
	room._lamp_choice = 1
	room._apply_lamp_theme()
	for room_id: StringName in room.atmospheres:
		assert_eq(room.atmospheres[room_id].lights[0].light_color, room.progression.upgrade_definition(&"lamps").levels[0].effect.color)
	room._lamp_choice = 0
	room._apply_lamp_theme()
	for room_id: StringName in room.atmospheres:
		assert_eq(room.atmospheres[room_id].lights[0].light_color, original[room_id])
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
	for mode: StringName in [&"tapes", &"logs"]:
		room.open_panel(mode)
		assert_true(room.panel.visible)
		assert_gt(room.panel._rows.get_child_count(), 0)
		room.close_panel()
	assert_false(get_tree().paused)
	await get_tree().process_frame
	await get_tree().process_frame
