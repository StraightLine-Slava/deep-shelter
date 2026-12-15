extends GutTest

func _section(category: CategoryDef, pattern: ShelfSectionDef.FillPattern) -> ShelfSectionDef:
	var section: ShelfSectionDef = ShelfSectionDef.new()
	section.id = &"test"
	section.accepted_category = category
	section.grid_size = Vector3i(4, 1, 3)
	section.cell_size = Vector3(0.2, 0.3, 0.2)
	section.fill_pattern = pattern
	return section

func test_front_rows_fill_before_back_rows_and_capacity_is_geometric() -> void:
	var item: ItemDef = CatalogFixtureFactory.valid_catalog().items[0]
	var section: ShelfSectionDef = _section(item.category, ShelfSectionDef.FillPattern.FRONT_TO_BACK)
	var definitions: Dictionary[StringName, ItemDef] = {item.id: item}
	var counts: Dictionary[StringName, int] = {item.id: 12}
	var layout: SlotLayout = SlotAllocator.plan(section, counts, definitions)
	assert_true(layout.is_valid())
	assert_eq(section.capacity(), 12)
	assert_eq(layout.slots[0].cell, Vector3i.ZERO)
	assert_eq(layout.slots[3].cell, Vector3i(3, 0, 0))
	assert_eq(layout.slots[4].cell, Vector3i(0, 0, 1))
	assert_eq(layout.occupied_cells, 12)
	counts[item.id] = 13
	assert_false(SlotAllocator.plan(section, counts, definitions).is_valid())

func test_pyramid_rows_taper_and_leaning_books_reserve_rotated_bounds() -> void:
	var item: ItemDef = CatalogFixtureFactory.valid_catalog().items[0]
	var section: ShelfSectionDef = _section(item.category, ShelfSectionDef.FillPattern.STACKED)
	section.grid_size = Vector3i(4, 3, 1)
	section.cell_size.y = item.slot_footprint.y
	var definitions: Dictionary[StringName, ItemDef] = {item.id: item}
	var counts: Dictionary[StringName, int] = {item.id: 9}
	var layout: SlotLayout = SlotAllocator.plan(section, counts, definitions)
	assert_eq(section.capacity(), 9)
	assert_true(layout.is_valid())
	assert_eq(layout.slots[4].cell, Vector3i(0, 1, 0))
	assert_gt(layout.slots[4].transform.origin.x, layout.slots[0].transform.origin.x)
	_assert_contained_without_overlap(section, layout)
	section = _section(item.category, ShelfSectionDef.FillPattern.LEANING_BOOKS)
	counts[item.id] = 3
	layout = SlotAllocator.plan(section, counts, definitions)
	assert_true(layout.is_valid())
	assert_false(layout.slots[2].transform.basis.is_equal_approx(Basis.IDENTITY))
	_assert_contained_without_overlap(section, layout)

func test_mixed_footprints_use_multiple_cells_and_ignore_dictionary_order() -> void:
	var small: ItemDef = CatalogFixtureFactory.valid_catalog().items[0]
	small.id = &"z_small"
	var large: ItemDef = small.duplicate() as ItemDef
	large.id = &"a_large"
	large.slot_footprint.x = 0.35
	var section: ShelfSectionDef = _section(small.category, ShelfSectionDef.FillPattern.FRONT_TO_BACK)
	var definitions: Dictionary[StringName, ItemDef] = {small.id: small, large.id: large}
	var first: Dictionary[StringName, int] = {small.id: 3, large.id: 2}
	var second: Dictionary[StringName, int] = {large.id: 2, small.id: 3}
	var a: SlotLayout = SlotAllocator.plan(section, first, definitions)
	var b: SlotLayout = SlotAllocator.plan(section, second, definitions)
	assert_true(a.is_valid())
	assert_eq(a.occupied_cells, 7)
	for index: int in range(a.slots.size()):
		assert_eq(a.slots[index].item_id, b.slots[index].item_id)
		assert_eq(a.slots[index].transform, b.slots[index].transform)
	_assert_contained_without_overlap(section, a)

func test_wrong_category_invalid_geometry_and_oversized_items_are_rejected() -> void:
	var item: ItemDef = CatalogFixtureFactory.valid_catalog().items[0]
	var section: ShelfSectionDef = _section(item.category, ShelfSectionDef.FillPattern.FRONT_TO_BACK)
	var definitions: Dictionary[StringName, ItemDef] = {item.id: item}
	var counts: Dictionary[StringName, int] = {item.id: 1}
	item.slot_footprint.x = 50.0
	assert_eq(SlotAllocator.plan(section, counts, definitions).error, &"SHELF_FULL")
	item.slot_footprint.x = NAN
	assert_eq(SlotAllocator.plan(section, counts, definitions).error, &"INVALID_FOOTPRINT")
	item.category = CategoryDef.new()
	assert_eq(SlotAllocator.plan(section, counts, definitions).error, &"WRONG_CATEGORY")
	section.grid_size.x = 0
	assert_eq(SlotAllocator.plan(section, counts, definitions).error, &"INVALID_SECTION")

func _assert_contained_without_overlap(section: ShelfSectionDef, layout: SlotLayout) -> void:
	var volume: Vector3 = Vector3(section.grid_size) * section.cell_size
	var bounds: AABB = AABB(Vector3(0, 0, -volume.z), volume).grow(0.0001)
	for i: int in range(layout.slots.size()):
		assert_true(bounds.encloses(layout.slots[i].bounds), "slot inside section")
		for j: int in range(i):
			assert_false(layout.slots[i].bounds.grow(-0.00001).intersects(layout.slots[j].bounds), "slots cannot overlap")

func test_hooks_hang_from_cell_top_and_reject_hidden_depth_rows() -> void:
	var item: ItemDef = CatalogFixtureFactory.valid_catalog().items[0]
	var section: ShelfSectionDef = _section(item.category, ShelfSectionDef.FillPattern.HANGING_HOOKS)
	section.grid_size = Vector3i(4, 2, 1)
	var layout: SlotLayout = SlotAllocator.plan(section, {item.id: 8}, {item.id: item})
	assert_true(layout.is_valid())
	assert_almost_eq(layout.slots[0].bounds.end.y, section.cell_size.y, 0.0001)
	assert_almost_eq(layout.slots[4].bounds.end.y, section.cell_size.y * 2.0, 0.0001)
	_assert_contained_without_overlap(section, layout)
	section.grid_size.z = 2
	assert_false(section.validate().is_empty())

func test_crate_fills_columns_with_deterministic_nonoverlapping_bounds() -> void:
	var item: ItemDef = CatalogFixtureFactory.valid_catalog().items[0]
	var section: ShelfSectionDef = _section(item.category, ShelfSectionDef.FillPattern.CRATE_BIN)
	section.grid_size = Vector3i(3, 2, 2)
	var large: ItemDef = item.duplicate() as ItemDef
	large.id = &"large"
	large.slot_footprint.x = 0.35
	var definitions: Dictionary[StringName, ItemDef] = {item.id: item, large.id: large}
	var full: SlotLayout = SlotAllocator.plan(section, {item.id: 12}, definitions)
	assert_true(full.is_valid())
	assert_eq(full.slots[1].cell, Vector3i(0, 1, 0))
	assert_eq(full.slots[2].cell, Vector3i(1, 0, 0))
	_assert_contained_without_overlap(section, full)
	var a: SlotLayout = SlotAllocator.plan(section, {item.id: 4, large.id: 2}, definitions)
	var b: SlotLayout = SlotAllocator.plan(section, {large.id: 2, item.id: 4}, definitions)
	assert_true(a.is_valid())
	assert_true(b.is_valid())
	for index: int in range(a.slots.size()):
		assert_eq(a.slots[index].transform, b.slots[index].transform)
	_assert_contained_without_overlap(section, a)
