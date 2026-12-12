extends GutTest

func test_10000_baked_instances_use_bounded_nodes_and_distinct_stable_ids() -> void:
	var scene: PackedScene = load("res://scenes/rooms/stress_room.tscn") as PackedScene
	var room: TrainingRoom = scene.instantiate() as TrainingRoom
	add_child_autofree(room)
	room.player.controls_enabled = false
	assert_true(room.initialized)
	assert_eq(room.model.instances.size(), 10000)
	assert_eq(room.model.definitions.size(), 10)
	assert_eq(room.model.conserved_count(), 10000)
	assert_eq(room.piles.batches.size(), 40)
	assert_eq(room.piles.item_surface_count(), 8)
	assert_lt(room.find_children("*", "", true, false).size(), 900)
	assert_eq(room.piles.loose_age.size(), 0)
	assert_eq(room.piles.colliders.size(), 256)
	var seen: Dictionary[int, bool] = {}
	for placement: PilePlacement in room.definition.piles:
		assert_true(placement.data.all_sleeping)
		assert_gt(placement.data.simulated_frames, 30)
		assert_eq(placement.data.ids.size(), 2500)
		assert_true(placement.data.validate().is_empty())
		for id: int in placement.data.ids:
			if seen.has(id):
				fail_test("Cross-pile identity collision")
			seen[id] = true
	assert_eq(seen.size(), 10000)
	assert_false(room.piles.add_pile(room.definition.piles[0].data))
	assert_eq(room.piles.records.size(), 10000, "duplicate pile rejection is atomic")
	# Transfer from separate piles through the same domain and renderer adapters.
	for placement: PilePlacement in room.definition.piles:
		var id: int = placement.data.ids[0]
		assert_true(room.model.pickup(id).succeeded())
		room.piles.take(id).queue_free()
		var item: ItemDef = room.model.definitions[room.model.instances[id]]
		for shelf: ShelfView in room.shelves.values():
			if shelf.definition.accepts(item):
				room.place_into(shelf)
				break
	assert_eq(room.model.placed_count, 4)
	assert_eq(room.piles.records.size(), 9996)
	assert_eq(room.model.conserved_count(), 10000)
	await wait_seconds(0.3)

func test_full_section_rebuild_is_canonical_and_has_no_per_item_visuals() -> void:
	var definition: ShelfSectionDef = load("res://data/shelves/stress_food.tres") as ShelfSectionDef
	var item: ItemDef = load("res://data/items/peas.tres") as ItemDef
	var model: OrganizingSession = OrganizingSession.new(4)
	assert_true(model.register_section(definition))
	for id: int in range(120):
		model.register_item(id, item)
	for id: int in range(119, -1, -1):
		assert_true(model.pickup(id).succeeded())
		assert_true(model.place_next(definition.id).succeeded())
	var shelf: ShelfView = ShelfView.new()
	shelf.definition = definition
	shelf.tuning = load("res://data/tuning/interaction.tres") as InteractionTuning
	add_child_autofree(shelf)
	shelf.refresh(model.sections[definition.id], model)
	assert_eq(shelf.batches.size(), 1)
	assert_eq(shelf.batches[item.id].ids.size(), 120)
	assert_eq(shelf.batches[item.id].get_child_count(), 0)
	assert_eq(shelf.render_pool.draw_count(), 1)
	assert_lt(shelf.find_children("*", "", true, false).size(), 40)
	assert_eq(shelf.pose_for(0), model.sections[definition.id].layout.slots[0].transform)
	assert_eq(shelf.pose_for(119), model.sections[definition.id].layout.slots[119].transform)
	shelf.refresh(model.sections[definition.id], model)
	assert_eq(shelf.batches[item.id].ids.size(), 120)

func test_pool_exhaustion_keeps_carried_ownership_and_exit_cancels_flights() -> void:
	var room: TrainingRoom = (load("res://scenes/rooms/training_room.tscn") as PackedScene).instantiate() as TrainingRoom
	add_child(room)
	room.player.controls_enabled = false
	assert_true(room.model.pickup(0).succeeded())
	room.piles.take(0).queue_free()
	room.piles.tuning = room.piles.tuning.duplicate() as PileTuning
	room.piles.tuning.loose_capacity = 0
	room.drop_held()
	assert_eq(room.model.inventory, [0])
	assert_eq(room.model.conserved_count(), 30)
	room.place_into(room.shelves[&"pantry"])
	var model: OrganizingSession = room.model
	room.queue_free()
	await wait_seconds(0.3)
	assert_eq(model.placed_count, 1)
	assert_eq(model.conserved_count(), 30)
	assert_true(model.inventory.is_empty())
