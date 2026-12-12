extends GutTest

const ITEM: ItemDef = preload("res://data/items/peas.tres")

func test_spatial_hash_handles_negative_cells_moves_and_deletes() -> void:
	var indexer: SpatialHash = SpatialHash.new(1.0)
	indexer.put(1, Vector3(-0.1, 0, 0))
	indexer.put(2, Vector3(0.9, 0, 0))
	indexer.put(3, Vector3(40, 0, 0))
	assert_eq(indexer.cell(Vector3(-0.1, 0, 0)), Vector3i(-1, 0, 0))
	var found: Array[int] = indexer.query(Vector3.ZERO, 1.0)
	found.sort()
	assert_eq(found, [1, 2])
	indexer.put(1, Vector3(50, 0, 0))
	assert_eq(indexer.query(Vector3.ZERO, 1.0), [2])
	indexer.remove(2)
	indexer.remove(2)
	assert_true(indexer.query(Vector3.ZERO, 1.0).is_empty())
	assert_eq(indexer.locations.size(), 2)
	assert_eq(indexer.cells.size(), 2)

func test_bake_validation_rejects_bad_mix_and_duplicate_ids() -> void:
	var settings: PileBakeSettings = PileBakeSettings.new()
	settings.items = [ITEM]
	assert_true(settings.validate().is_empty())
	settings.weights = [-1.0]
	assert_false(settings.validate().is_empty())
	var data: PileData = PileData.new()
	data.pile_id = &"test"
	data.items = [ITEM]
	data.ids = [7, 7]
	data.types = [0, 0]
	data.poses = [Transform3D.IDENTITY, Transform3D.IDENTITY]
	assert_false(data.validate().is_empty())
	data.ids = [7, 8]
	assert_true(data.validate().is_empty())
	data.types = [0, 2]
	assert_false(data.validate().is_empty())

func test_static_render_baker_preserves_parts_and_rejects_dynamic_nodes() -> void:
	var data: ItemRenderData = ItemRenderBaker.extract(ITEM.scene)
	assert_not_null(data)
	assert_eq(data.surface_count(), 3)
	assert_eq(data.meshes.size(), ITEM.render_data.meshes.size())
	var root: Node3D = ITEM.scene.instantiate() as Node3D
	var viewport: SubViewport = SubViewport.new()
	root.add_child(viewport)
	viewport.owner = root
	var scene: PackedScene = PackedScene.new()
	assert_eq(scene.pack(root), OK)
	root.free()
	assert_null(ItemRenderBaker.extract(scene))

func test_incremental_nearest_scan_is_bounded_and_handles_changes_between_steps() -> void:
	var indexer: SpatialHash = SpatialHash.new(1.0)
	for id: int in range(200):
		indexer.put(id, Vector3(float(id) * 0.025, 0, 0))
	var scan: ProximityScan = ProximityScan.new()
	scan.begin(indexer, Vector3.ZERO, 5.0, 8)
	scan.step(10)
	assert_false(scan.complete)
	assert_eq(scan.matched, 10)
	indexer.put(0, Vector3(4, 0, 0))
	indexer.remove(50)
	var steps: int = 1
	while not scan.complete:
		scan.step(10)
		steps += 1
	assert_gte(steps, 19)
	var found: Array[int] = scan.nearest_ids()
	found.sort()
	assert_eq(found, [0, 1, 2, 3, 4, 5, 6, 7], "snapshot tolerates motion; next revision refreshes distances")
	assert_eq(scan.matched, 199)
	scan.begin(indexer, Vector3.ZERO, 5.0, 8)
	while not scan.complete:
		scan.step(10)
	found = scan.nearest_ids()
	found.sort()
	assert_eq(found, [1, 2, 3, 4, 5, 6, 7, 8])
