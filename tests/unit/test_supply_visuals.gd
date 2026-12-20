extends GutTest

func test_pickup_scenes_and_rebaked_pile_models_agree() -> void:
	var catalog: ContentCatalog = load("res://data/bunker_catalog.tres") as ContentCatalog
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
	assert_eq(types, 128)
	assert_gte(shapes.size(), 60, "Physical designs independent of printed labels")
	assert_gte(paints.size(), 12, "Avoid one uniform tint per category")
