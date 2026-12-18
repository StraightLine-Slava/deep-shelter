extends GutTest
var _created: PackedStringArray = []
var _directories: PackedStringArray = []

func after_each() -> void:
	for path: String in _created:
		DirAccess.remove_absolute(path)
	for path: String in _directories:
		DirAccess.remove_absolute(path)
	_created.clear()
	_directories.clear()

func test_imported_gltf_is_centered_scaled_and_does_not_change_source() -> void:
	var source: String = "res://tests/fixtures/import/offset_case.gltf"
	var before: String = FileAccess.get_sha256(source)
	var importer: ItemImporter = ItemImporter.new()
	var folder: String = "test_%d" % Time.get_ticks_usec()
	var output: String = "res://data/items/imported/" + folder
	var mapping: Dictionary = {"id":"fixture_case", "name_key":"ITEM_PEAS", "subcategory":"imported", "category":"res://data/categories/food.tres", "meters_per_unit":0.08}
	var item: ItemDef = importer.import_model(source, mapping, output)
	assert_not_null(item, importer.error)
	if item == null:
		return
	_created = [output.path_join("fixture_case.tres"), output.path_join("fixture_case_render.res"), "res://scenes/props/imported/" + folder + "/fixture_case.tscn"]
	_directories = [output, "res://scenes/props/imported/" + folder]
	var bounds: AABB = ItemValidator.visual_bounds(item.render_data)
	assert_true(bounds.get_center().is_equal_approx(Vector3.ZERO))
	assert_almost_eq(bounds.size.x, 0.16, 0.0001)
	assert_true(item.slot_footprint.is_equal_approx(Vector3.ONE * 0.164))
	assert_false(item.atlas_enabled, "import preserves materials until explicit catalog atlas bake")
	assert_eq(FileAccess.get_sha256(source), before)
	assert_null(importer.import_model(source, mapping, output), "existing output must never be silently overwritten")
	assert_string_contains(importer.error, "overwrite")

func test_import_outputs_cannot_alias_another_catalog() -> void:
	var importer: ItemImporter = ItemImporter.new()
	var output: String = "res://data/items/imported/workshop"
	var source: String = "res://tests/fixtures/import/offset_case.gltf"
	assert_null(importer.import_model(source, {"id":"catalog"}, output))
	assert_string_contains(importer.error, "reserved")
	assert_null(importer.import_model(source, {"id":"fixture_case"}, output + "/../../other"))
	assert_string_contains(importer.error, "output directory")
	assert_eq(ItemImporter.icon_path(output + "/pipeline_case.tres"), output + "/icons/pipeline_case.png")
	assert_ne(ItemImporter.icon_path(output + "/pipeline_case.tres"), ItemImporter.icon_path("res://data/items/imported/example/pipeline_case.tres"))

func test_explicit_pile_sequence_rejects_bad_length_and_indices() -> void:
	var settings: PileBakeSettings = PileBakeSettings.new()
	settings.items = [load("res://data/items/peas.tres") as ItemDef]
	settings.count = 3
	settings.type_sequence = [0, 0]
	assert_false(settings.validate().is_empty())
	settings.type_sequence = [0, 0, 1]
	assert_false(settings.validate().is_empty())
	settings.type_sequence = [0, 0, 0]
	assert_true(settings.validate().is_empty())

func test_validator_rejects_visual_footprint_and_duplicate_cabinet_slots() -> void:
	var catalog: ContentCatalog = CatalogFixtureFactory.valid_catalog().duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as ContentCatalog
	var item: ItemDef = catalog.items[0]
	item.slot_footprint = Vector3.ONE * 0.001
	assert_string_contains("\n".join(ItemValidator.validate(catalog, CatalogFixtureFactory.KEYS)), "exceeds")
	item.is_collectible = true
	item.collection_index = 0
	var second: ItemDef = item.duplicate() as ItemDef
	second.id = &"other_robot"
	catalog.items.append(second)
	assert_string_contains("\n".join(ItemValidator.validate(catalog, CatalogFixtureFactory.KEYS)), "cabinet index")
