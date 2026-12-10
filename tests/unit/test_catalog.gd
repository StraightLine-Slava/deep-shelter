extends GutTest

func test_valid_catalog_and_intentionally_empty_foundation() -> void:
	assert_true(CatalogFixtureFactory.valid_catalog().validate(CatalogFixtureFactory.KEYS).is_empty())
	assert_true(ContentCatalog.new().validate([]).is_empty())

func test_duplicate_ids_and_null_references_are_rejected() -> void:
	var catalog: ContentCatalog = CatalogFixtureFactory.valid_catalog()
	catalog.categories.append(catalog.categories[0])
	catalog.items.append(catalog.items[0])
	catalog.items.append(null)
	var issues: PackedStringArray = catalog.validate(CatalogFixtureFactory.KEYS)
	assert_eq(issues.size(), 3)
	assert_string_contains("\n".join(issues), "duplicate category")
	assert_string_contains("\n".join(issues), "duplicate item")
	assert_string_contains("\n".join(issues), "null item")

func test_category_identity_and_localization_are_checked() -> void:
	var catalog: ContentCatalog = CatalogFixtureFactory.valid_catalog()
	catalog.items[0].category = catalog.categories[0].duplicate() as CategoryDef
	var issues: PackedStringArray = catalog.validate([])
	assert_eq(issues.size(), 3)
	assert_string_contains("\n".join(issues), "registered definition")

func test_invalid_geometry_and_missing_assets_are_rejected() -> void:
	var catalog: ContentCatalog = CatalogFixtureFactory.valid_catalog()
	var item: ItemDef = catalog.items[0]
	item.slot_footprint = Vector3(NAN, 1.0, 1.0)
	item.max_stack = 0
	item.scene = null
	item.icon = null
	item.collision_shape = null
	assert_eq(catalog.validate(CatalogFixtureFactory.KEYS).size(), 5)
	item.slot_footprint = Vector3(0.0, 1.0, 1.0)
	assert_string_contains("\n".join(catalog.validate(CatalogFixtureFactory.KEYS)), "footprint")

func test_database_sorts_ids_and_fails_closed_on_invalid_reload() -> void:
	var database: ItemDatabase = ItemDatabase.new()
	add_child_autofree(database)
	var catalog: ContentCatalog = CatalogFixtureFactory.valid_catalog()
	var second: ItemDef = catalog.items[0].duplicate() as ItemDef
	second.id = &"apple"
	catalog.items.append(second)
	assert_true(database.initialize(catalog, CatalogFixtureFactory.KEYS).is_empty())
	assert_eq(database.item_ids(), [&"apple", &"can"])
	assert_same(database.find_item(&"apple"), second)
	assert_null(database.find_item(&"absent"))
	catalog.items[0].max_stack = 0
	assert_false(database.initialize(catalog, CatalogFixtureFactory.KEYS).is_empty())
	assert_false(database.initialized)
	assert_true(database.item_ids().is_empty())
