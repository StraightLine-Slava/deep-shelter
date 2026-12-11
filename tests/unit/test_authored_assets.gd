extends GutTest

func test_ten_authored_types_have_meshes_contained_by_declared_footprints() -> void:
	var catalog: ContentCatalog = load("res://data/catalog.tres") as ContentCatalog
	assert_eq(catalog.items.size(), 10)
	assert_eq(catalog.categories.size(), 3)
	for item: ItemDef in catalog.items:
		var visual: Node3D = item.scene.instantiate() as Node3D
		var footprint: AABB = AABB(-item.slot_footprint * 0.5, item.slot_footprint).grow(0.0001)
		_check_meshes(visual, Transform3D.IDENTITY, footprint)
		visual.free()

func test_material_banks_have_four_pickup_and_place_variants() -> void:
	var palette: AudioPalette = load("res://data/tuning/audio_palette.tres") as AudioPalette
	assert_eq(palette.banks.size(), ItemDef.MaterialSound.size())
	for bank: MaterialSoundBank in palette.banks:
		assert_eq(bank.pickup.size(), 4)
		assert_eq(bank.place.size(), 4)
		for stream: AudioStream in bank.pickup + bank.place:
			assert_gt(stream.get_length(), 0.0)

func _check_meshes(node: Node, parent_pose: Transform3D, footprint: AABB) -> void:
	var pose: Transform3D = parent_pose
	if node is Node3D:
		pose = parent_pose * (node as Node3D).transform
	if node is MeshInstance3D:
		var bounds: AABB = pose * (node as MeshInstance3D).get_aabb()
		assert_true(footprint.encloses(bounds), "visual geometry fits footprint: %s" % node.name)
	for child: Node in node.get_children():
		_check_meshes(child, pose, footprint)
