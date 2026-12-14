extends GutTest

const CATALOG: ProgressionCatalog = preload("res://data/progression/catalog.tres")
const ROOM: RoomDef = preload("res://data/rooms/pantry.tres")

func _room() -> OrganizingSession:
	var model: OrganizingSession = OrganizingSession.new(4)
	for section: ShelfSectionDef in ROOM.sections:
		assert_true(model.register_section(section))
	for spawn: ItemSpawnDef in ROOM.spawns:
		assert_true(model.register_item(spawn.instance_id, spawn.item))
	return model

func _state(model: OrganizingSession) -> ProgressionState:
	var state: ProgressionState = ProgressionState.new(CATALOG)
	var groups: Dictionary[String, PackedStringArray] = {}
	for section: ShelfSectionDef in ROOM.sections:
		groups[String(section.id)] = PackedStringArray([String(section.id)])
	assert_true(state.register_room(ROOM.id, model, groups))
	return state

func _sort(id: int, model: OrganizingSession, state: ProgressionState) -> StringName:
	assert_true(model.pickup(id).succeeded())
	assert_true(state.record_pickup(ROOM.id, id))
	for section: StringName in model.sections:
		if model.sections[section].definition.accepts(model.definitions[model.instances[id]]):
			assert_true(model.place_next(section).succeeded())
			assert_true(state.record_placement(ROOM.id, section, id))
			return section
	fail_test("Missing matching section")
	return &""

func test_rewards_are_verified_idempotent_and_include_shelves_and_room() -> void:
	var model: OrganizingSession = _room()
	var state: ProgressionState = _state(model)
	assert_false(state.record_pickup(ROOM.id, 0), "cannot discover an item that was not picked up")
	assert_false(state.record_placement(ROOM.id, ROOM.sections[0].id, 0))
	for id: int in model.instances:
		var section: StringName = _sort(id, model, state)
		var earned: int = state.earned
		assert_false(state.record_placement(ROOM.id, section, id), "replayed receipt is rejected")
		assert_eq(state.earned, earned)
	assert_eq(state.earned, 17, "3 discoveries + 3 sections + 6 shelf stars + 5 room stars")
	assert_eq(state.stats[&"rooms"], 1)
	assert_eq(state.stats[&"shelves"], 3)
	assert_eq(state.completed_categories.size(), 3)
	assert_true(state.achievements.has(&"room"))
	assert_eq(model.conserved_count(), 30)

func test_tier_boundaries_and_purchase_replay_are_transactional() -> void:
	var model: OrganizingSession = _room()
	var state: ProgressionState = _state(model)
	state.grant_test_budget(100)
	state.grant_test_budget(100)
	assert_eq(state.stars, 100)
	assert_eq(state.earned, 0, "test money is not earned progression")
	assert_eq(state.purchase(&"magnet", 0), &"UPGRADE_TIER")
	for id: int in range(18):
		_sort(id, model, state)
		if id == 6:
			assert_eq(state.tier(), 1)
		if id == 7 or id == 16:
			assert_eq(state.tier(), 2)
	assert_eq(state.tier(), 3, "float32 60% threshold works at exactly 18/30")
	assert_eq(state.purchase(&"magnet", 0), &"UPGRADE_PREREQUISITE")
	assert_eq(state.purchase(&"sweep", 0), &"")
	assert_eq(state.purchase(&"magnet", 0), &"")
	var remaining: int = state.stars
	assert_eq(state.purchase(&"magnet", 0), &"UPGRADE_CHANGED")
	assert_eq(state.stars, remaining)
	assert_eq(state.level(&"magnet"), 1)
	assert_eq(state.purchase(&"missing", 0), &"UPGRADE_UNKNOWN")
	assert_eq(state.stars + state.spent, state.earned + state.test_grant)

func test_storage_preserves_ownership_on_capacity_and_wrong_section() -> void:
	var model: OrganizingSession = _room()
	assert_true(model.register_storage(&"cart", 2))
	assert_false(model.register_storage(&"cart", 2))
	var identical: Array[int] = []
	for id: int in model.instances:
		if model.instances[id] == model.instances[0]:
			identical.append(id)
	for id: int in identical:
		assert_true(model.pickup(id).succeeded())
	assert_eq(model.store_inventory(&"cart"), 2)
	assert_eq(model.inventory.size(), 1)
	assert_eq(model.store_inventory(&"cart"), 0)
	var wrong: StringName = &""
	var correct: StringName = &""
	for section: ShelfSectionDef in ROOM.sections:
		if section.accepts(model.definitions[model.instances[0]]):
			correct = section.id
		else:
			wrong = section.id
	assert_false(model.place_stored(&"cart", wrong, 0).succeeded())
	assert_eq(model.storage[&"cart"].ids, [identical[0], identical[1]])
	assert_eq(model.conserved_count(), 30)
	assert_true(model.place_stored(&"cart", correct, 0).succeeded())
	assert_false(model.place_stored(&"cart", correct, 0).succeeded())
	assert_eq(model.retrieve_storage(&"cart"), 1)
	assert_eq(model.conserved_count(), 30)

func test_trickle_and_grouped_shelf_rewards_use_actual_placements() -> void:
	var model: OrganizingSession = OrganizingSession.new(4)
	var item: ItemDef = ROOM.spawns[0].item
	for index: int in range(2):
		var section: ShelfSectionDef = ShelfSectionDef.new()
		section.id = StringName("s%d" % index)
		section.accepted_category = item.category
		section.grid_size = Vector3i(10, 1, 10)
		assert_true(model.register_section(section))
	for id: int in range(200):
		model.register_item(id, item)
	var state: ProgressionState = ProgressionState.new(CATALOG)
	assert_true(state.register_room(&"test", model, {"unit": PackedStringArray(["s0", "s1"])}))
	for id: int in range(200):
		model.pickup(id)
		state.record_pickup(&"test", id)
		var section: StringName = &"s0" if id < 100 else &"s1"
		model.place_next(section)
		state.record_placement(&"test", section, id)
		if id == 98:
			assert_eq(state.earned, 1)
		if id == 99:
			assert_eq(state.earned, 3, "discovery, section and 100-item trickle; shelf still incomplete")
	assert_eq(state.earned, 12)
	assert_eq(state.stats[&"shelves"], 1)
	assert_eq(model.conserved_count(), 200)

func test_catalog_rejects_cycles_duplicates_and_nonfinite_effects() -> void:
	assert_true(CATALOG.validate().is_empty())
	assert_eq(CATALOG.achievements.size(), 20)
	var data: ProgressionCatalog = CATALOG.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as ProgressionCatalog
	data.upgrades[0].prerequisites = [data.upgrades[1].id]
	data.upgrades[1].prerequisites = [data.upgrades[0].id]
	assert_false(data.validate().is_empty())
	data = CATALOG.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as ProgressionCatalog
	data.upgrades[0].levels[0].effect.amount = NAN
	assert_false(data.validate().is_empty())
	data = CATALOG.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as ProgressionCatalog
	data.achievements.append(data.achievements[0])
	assert_false(data.validate().is_empty())

func test_mixed_capacity_counts_each_type_stack_separately() -> void:
	var model: OrganizingSession = OrganizingSession.new(4)
	model.mixed_carry = true
	var first: ItemDef = ROOM.spawns[0].item.duplicate() as ItemDef
	var second: ItemDef = ROOM.spawns[1].item.duplicate() as ItemDef
	first.max_stack = 1
	second.max_stack = 1
	model.register_item(0, first)
	model.register_item(1, first)
	model.register_item(2, second)
	assert_true(model.pickup(0).succeeded())
	assert_true(model.pickup(2).succeeded(), "different type does not consume the first type's stack limit")
	assert_eq(model.pickup(1).error, &"HANDS_FULL")
	assert_true(model.register_storage(&"cart", 4))
	assert_eq(model.store_inventory(&"cart"), 2)
	assert_eq(model.retrieve_storage(&"cart"), 2)
	assert_eq(model.conserved_count(), 3)

func test_pacing_meets_targets_with_real_rewards_in_both_scenarios() -> void:
	for id: String in ["typical", "conservative"]:
		var scenario: PacingScenario = load("res://data/progression/pacing_%s.tres" % id) as PacingScenario
		var report: Dictionary = PacingSimulator.run(CATALOG, scenario)
		assert_gte(float(report.first_purchase_minute), 5.0, id)
		assert_lt(float(report.first_purchase_minute), 7.0, id)
		assert_lte(float(report.max_gap_until_90_minutes), 15.0, id)
		assert_true(bool(report.all_purchases), id)
		assert_eq(int(report.earned), 290, "80 sections + 40 shelves + 8 rooms + 80 trickles + 10 discoveries")
		assert_eq(int(report.remaining) + int(report.spent), int(report.earned))

func test_mixed_placement_selects_matching_type_without_reordering_failure() -> void:
	var model: OrganizingSession = _room()
	model.mixed_carry = true
	assert_true(model.pickup(0).succeeded())
	assert_true(model.pickup(7).succeeded())
	var target: StringName = &""
	for section: ShelfSectionDef in ROOM.sections:
		if section.accepts(model.definitions[model.instances[7]]):
			target = section.id
	assert_eq(model.next_for_section(target), 7)
	assert_not_null(model.preview(target))
	assert_eq(model.place_next(target).instance_id, 7)
	assert_eq(model.inventory, [0])
	assert_eq(model.conserved_count(), 30)

func test_clipboard_archives_discovered_collectible_and_lore_only_once() -> void:
	var model: OrganizingSession = _room()
	var item: ItemDef = model.definitions[model.instances[0]].duplicate() as ItemDef
	item.is_collectible = true
	item.lore = LoreEntry.new()
	item.lore.id = &"test_note"
	model.definitions[item.id] = item
	var state: ProgressionState = _state(model)
	assert_true(model.pickup(0).succeeded())
	state.record_pickup(ROOM.id, 0)
	state.record_pickup(ROOM.id, 0)
	assert_eq(state.collectibles.size(), 1)
	assert_eq(state.lore.size(), 1)
	assert_eq(state.earned, 1)

func test_playable_tuning_rejects_invalid_cooldown_and_missing_radio() -> void:
	var tuning: ProgressionTuning = (load("res://data/tuning/progression.tres") as ProgressionTuning).duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as ProgressionTuning
	assert_eq(tuning.validate().size(), 0)
	tuning.scanner_cooldown = tuning.scanner_duration - 1.0
	assert_gt(tuning.validate().size(), 0)
	tuning.scanner_cooldown = 10.0
	tuning.radio_tracks.clear()
	assert_gt(tuning.validate().size(), 0)
