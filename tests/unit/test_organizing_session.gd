extends GutTest

var _session: OrganizingSession
var _item: ItemDef
var _section: ShelfSectionDef

func before_each() -> void:
	_item = CatalogFixtureFactory.valid_catalog().items[0]
	_session = OrganizingSession.new(4)
	_section = ShelfSectionDef.new()
	_section.id = &"food"
	_section.accepted_category = _item.category
	_section.grid_size = Vector3i(2, 1, 1)
	assert_true(_session.register_section(_section))
	for id: int in range(4):
		assert_true(_session.register_item(id, _item))

func test_pickup_drop_and_repeated_commands_preserve_ownership() -> void:
	assert_true(_session.pickup(0).succeeded())
	assert_false(_session.pickup(0).succeeded())
	assert_false(_session.register_item(0, _item))
	assert_eq(_session.conserved_count(), 4)
	assert_eq(_session.drop_all(), [0])
	assert_true(_session.drop_all().is_empty())
	assert_true(_session.pickup(0).succeeded())
	assert_eq(_session.conserved_count(), 4)

func test_wrong_category_and_full_section_leave_inventory_unchanged() -> void:
	_session.pickup(0)
	_section.accepted_category = CategoryDef.new()
	assert_eq(_session.place_next(&"food").error, &"WRONG_CATEGORY")
	assert_eq(_session.inventory, [0])
	_section.accepted_category = _item.category
	assert_true(_session.place_next(&"food").succeeded())
	_session.pickup(1)
	var second: InteractionResult = _session.place_next(&"food")
	assert_true(second.section_completed)
	_session.pickup(2)
	assert_eq(_session.place_next(&"food").error, &"SHELF_FULL")
	assert_eq(_session.inventory, [2])
	assert_eq(_session.completed_sections, 1)
	assert_eq(_session.placed_count, 2)
	assert_eq(_session.conserved_count(), 4)

func test_capacity_and_identical_stack_rules_are_enforced() -> void:
	_session.carry_capacity = 1
	assert_true(_session.pickup(0).succeeded())
	assert_eq(_session.pickup(1).error, &"HANDS_FULL")
	_session.carry_capacity = 4
	var other: ItemDef = _item.duplicate() as ItemDef
	other.id = &"other"
	_session.register_item(4, other)
	assert_eq(_session.pickup(4).error, &"IDENTICAL_ONLY")
	assert_eq(_session.inventory, [0])

func test_preview_does_not_mutate_and_matches_committed_layout() -> void:
	_session.pickup(0)
	var preview: SlotPlacement = _session.preview(&"food")
	assert_not_null(preview)
	assert_eq(_session.placed_count, 0)
	assert_eq(_session.inventory, [0])
	_session.place_next(&"food")
	assert_eq(preview.transform, _session.sections[&"food"].layout.slots[0].transform)
