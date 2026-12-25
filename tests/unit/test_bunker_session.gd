extends GutTest

func _fixture() -> BunkerSession:
	var model: BunkerOrganizingSession = BunkerOrganizingSession.new(8)
	var definitions: Array[BunkerRoomDef] = []
	var item: ItemDef = CatalogFixtureFactory.valid_catalog().items[0]
	for index: int in range(2):
		var definition: BunkerRoomDef = BunkerRoomDef.new()
		definition.room = RoomDef.new()
		definition.room.id = StringName("room_%d" % index)
		var section: ShelfSectionDef = ShelfSectionDef.new()
		section.id = StringName("shelf_%d" % index)
		section.accepted_category = item.category
		section.grid_size = Vector3i(2, 1, 1)
		definition.room.sections.append(section)
		definition.shelf_poses.append(Transform3D.IDENTITY)
		definition.shelf_groups["unit"] = PackedStringArray([String(section.id)])
		assert_true(model.register_section(section))
		for local: int in range(2):
			var spawn: ItemSpawnDef = ItemSpawnDef.new()
			spawn.instance_id = index * 2 + local
			spawn.item = item
			definition.room.spawns.append(spawn)
			assert_true(model.register_item(spawn.instance_id, item))
		definitions.append(definition)
	var robot: ItemDef = item.duplicate() as ItemDef
	robot.id = &"robot"
	robot.is_collectible = true
	robot.collection_index = 0
	var note: ItemDef = item.duplicate() as ItemDef
	note.id = &"note"
	note.lore = LoreEntry.new()
	note.lore.id = &"family_note"
	for index: int in range(2):
		var spawn: ItemSpawnDef = ItemSpawnDef.new()
		spawn.instance_id = 99 + index
		spawn.item = robot if index == 0 else note
		definitions[index].room.spawns.append(spawn)
		assert_true(model.register_item(spawn.instance_id, spawn.item))
	var session: BunkerSession = BunkerSession.new()
	assert_eq(session.configure(model, definitions, load("res://data/progression/catalog.tres") as ProgressionCatalog).size(), 0)
	return session

func test_global_hands_cross_room_boundaries_without_losing_ownership_or_rewards() -> void:
	var bunker: BunkerSession = _fixture()
	assert_eq(bunker.progression.total_items, 4)
	assert_true(bunker.model.pickup(0).succeeded())
	assert_true(bunker.record_pickup(0))
	assert_true(bunker.rooms[&"room_1"].inventory.has(0), "one shared inventory in every room projection")
	assert_false(bunker.model.place_next(&"shelf_1").succeeded(), "same category in another room cannot steal required capacity")
	assert_eq(bunker.model.inventory, [0])
	assert_true(bunker.model.place_next(&"shelf_0").succeeded())
	assert_true(bunker.record_placement(&"shelf_0", 0))
	assert_false(bunker.record_placement(&"shelf_0", 0))
	assert_eq(bunker.rooms[&"room_0"].placed_count, 1)
	assert_eq(bunker.rooms[&"room_1"].placed_count, 0)
	assert_eq(bunker.model.conserved_count(), 6)

func test_ending_requires_all_required_placements_but_neither_optional_find() -> void:
	var bunker: BunkerSession = _fixture()
	assert_false(bunker.enter_daylight())
	for id: int in range(4):
		assert_true(bunker.model.pickup(id).succeeded())
		assert_true(bunker.record_pickup(id))
		var section: StringName = &"shelf_0" if id < 2 else &"shelf_1"
		assert_true(bunker.model.place_next(section).succeeded())
		assert_true(bunker.record_placement(section, id))
	assert_true(bunker.vault_unlocked())
	assert_eq(bunker.progression.stats[&"rooms"], 2)
	assert_eq(bunker.progression.earned, 17, "discovery + two section/shelf/room rewards")
	assert_eq(bunker.model.world.size(), 2)
	assert_true(bunker.enter_daylight())
	assert_false(bunker.enter_daylight(), "ending is idempotent")
	assert_true(bunker.discover_optional(99))
	assert_false(bunker.discover_optional(99))
	assert_true(bunker.discover_optional(100))
	assert_eq(bunker.progression.collectibles.size(), 1)
	assert_eq(bunker.progression.lore.size(), 1)
	assert_eq(bunker.progression.stats[&"collectibles"], 1)
	assert_eq(bunker.progression.stats[&"lore"], 1)
	assert_eq(bunker.progression.placements.size(), 4)
	assert_eq(bunker.model.conserved_count(), 6)

func test_archive_does_not_consume_carried_required_items_and_storage_cannot_misroute() -> void:
	var bunker: BunkerSession = _fixture()
	assert_true(bunker.model.pickup(0).succeeded())
	assert_true(bunker.discover_optional(99))
	assert_eq(bunker.model.inventory, [0])
	assert_false(bunker.discover_optional(1))
	assert_true(bunker.model.register_storage(&"chute", 8))
	assert_eq(bunker.model.store_inventory(&"chute"), 1)
	assert_false(bunker.model.place_stored(&"chute", &"shelf_1", 0).succeeded())
	assert_eq(bunker.model.storage[&"chute"].ids, [0])
	assert_true(bunker.model.place_stored(&"chute", &"shelf_0", 0).succeeded())
	assert_true(bunker.record_placement(&"shelf_0", 0))
	assert_eq(bunker.model.conserved_count(), 6)

func test_mixed_preview_selects_the_item_from_the_shelfs_room() -> void:
	var bunker: BunkerSession = _fixture()
	var model: BunkerOrganizingSession = bunker.model
	model.mixed_carry = true
	assert_true(model.pickup(0).succeeded())
	assert_null(model.preview(&"shelf_1"))
	assert_true(model.pickup(2).succeeded())
	assert_not_null(model.preview(&"shelf_1"))
	assert_eq(model.next_for_section(&"shelf_1"), 2)
	assert_eq(model.inventory, [0, 2])
	assert_eq(model.place_next(&"shelf_1").instance_id, 2)
	assert_eq(model.inventory, [0])
	assert_eq(model.conserved_count(), 6)
