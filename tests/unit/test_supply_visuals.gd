extends GutTest

func test_pickup_scenes_and_rebaked_pile_models_agree() -> void:
	_check_models(load("res://data/bunker_catalog.tres") as ContentCatalog, 128, 60)

func test_scattered_supply_designs_and_bounds() -> void:
	_check_models(load("res://data/dispatch_catalog.tres") as ContentCatalog, 36, 28)

func _check_models(catalog: ContentCatalog, expected: int, unique: int) -> void:
	var shapes: Dictionary[String, bool] = {}
	var paints: Dictionary[Color, bool] = {}
	var types: int = 0
	for item: ItemDef in catalog.items:
		if item.is_collectible or item.lore != null:
			continue
		types += 1
		var live: ItemRenderData = ItemRenderBaker.extract(item.scene)
		var baked: ItemRenderData = item.render_data
		assert_not_null(live, item.id)
		assert_true(baked.valid(), item.id)
		assert_eq(live.transforms, baked.transforms, item.id)
		assert_eq(live.meshes.size(), baked.meshes.size(), item.id)
		var shape: PackedStringArray = []
		for i: int in live.meshes.size():
			shape.append("%s %s %s" % [live.meshes[i].get_class(), live.meshes[i].get_aabb(), live.transforms[i]])
		shapes["|".join(shape)] = true
		var paint: StandardMaterial3D = live.materials[0] as StandardMaterial3D
		if paint != null:
			paints[paint.albedo_color] = true
		assert_true(AABB(-item.slot_footprint * 0.5, item.slot_footprint).grow(0.002).encloses(ItemValidator.visual_bounds(live)), item.id)
		assert_true(baked.atlas != null and baked.atlas.valid(), item.id)
		assert_eq(item.icon.get_size(), Vector2(256, 256))
	assert_eq(types, expected)
	assert_gte(shapes.size(), unique, "Physical designs independent of printed labels")
	assert_gte(paints.size(), 12, "Avoid one uniform tint per category")
