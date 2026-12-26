extends GutTest

func _fresh_room() -> BunkerRoom:
	var room: BunkerRoom = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
	room.bunker_definition = load("res://data/bunker/dispatch.res") as BunkerDef
	add_child_autofree(room)
	room.set_physics_process(false)
	room.player.set_physics_process(false)
	assert_true(room.initialized)
	return room

func test_foreign_supplies_use_their_own_racks_and_survive_restore() -> void:
	var room: BunkerRoom = _fresh_room()
	assert_eq(room.model.instances.size(), 8904)
	assert_eq(room.model.sections.size(), 98)
	assert_eq(room.progression.total_items, 8832)
	assert_false(BunkerRestore.new().validate(room, SaveFile.read("res://tests/fixtures/saves/v1.json")))
	var model: BunkerOrganizingSession = room.bunker.model
	var types: Dictionary[StringName, int] = {}
	for id: int in room.bunker.room_defs[&"airlock"].instance_definitions():
		if model.item_rooms.get(id) == &"pantry":
			types[model.instances[id]] = id
	assert_gt(types.size(), 1)
	var first: int = types.values()[0]
	var other: int = types.values()[1]
	var wrong: StringName = &"dispatch_airlock_0"
	var right: StringName = &"dispatch_pantry_0"
	assert_true(room._pickup_record(room.items[first]))
	assert_true(room._pickup_record(room.items[other]))
	assert_eq(model.pickup_error(room.bunker.rooms[&"living"].instances.keys()[0]), &"DISPATCH_SAME")
	assert_null(model.preview(wrong))
	assert_false(model.place_next(wrong).succeeded())
	assert_eq(model.inventory.size(), 2)
	assert_string_contains(room.overlay._destination.text, tr("DISPATCH_FLOOR_DOWN"))
	room.player.inspecting = true
	room._describe_target()
	assert_string_contains(room.overlay._detail.text, tr("ROOM_PANTRY"))
	room.player.inspecting = false
	var bytes: PackedByteArray = SaveFile.encode(BunkerSnapshot.capture(room), true)
	var data: Dictionary = SaveFile.decode(bytes)
	assert_eq(data.content, SaveFile.DISPATCH)
	room.queue_free()
	await wait_process_frames(2)
	room = _fresh_room()
	assert_true(BunkerRestore.new().restore(room, data))
	assert_eq(room.model.inventory, [first, other])
	assert_true(room.model.category_carry)
	room.place_into(room.shelves[right])
	assert_eq(room.bunker.rooms[&"pantry"].placed_count, 1)
	assert_eq(room.bunker.rooms[&"airlock"].placed_count, 0)
	assert_eq(room.model.conserved_count(), 8904)
	assert_eq(room.model.inventory.size(), 1)
	data = SaveFile.decode(SaveFile.encode(BunkerSnapshot.capture(room), false))
	room.queue_free()
	await wait_process_frames(2)
	room = _fresh_room()
	assert_true(BunkerRestore.new().restore(room, data))
	assert_eq(room.bunker.rooms[&"pantry"].placed_count, 1)
	assert_eq(room.model.conserved_count(), 8904)

func test_every_wing_has_shipments_for_both_floors_and_every_room() -> void:
	var world: BunkerDef = load("res://data/bunker/dispatch.res") as BunkerDef
	for wing: BunkerRoomDef in world.rooms:
		var targets: Dictionary[StringName, bool] = {}
		for item: ItemDef in wing.instance_definitions().values():
			if not item.is_collectible and item.lore == null:
				targets[world.destinations[item.category.id]] = true
		assert_eq(targets.size(), world.rooms.size(), wing.room.id)
