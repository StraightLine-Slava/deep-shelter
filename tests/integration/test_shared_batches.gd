extends GutTest

func test_two_types_share_gpu_batch_without_losing_identity_on_swap_and_growth() -> void:
	var pool: AtlasBatchPool = AtlasBatchPool.new()
	pool.reserve = 2
	add_child_autofree(pool)
	var peas: ItemRenderData = (load("res://data/items/peas.tres") as ItemDef).render_data
	var beans: ItemRenderData = (load("res://data/items/beans.tres") as ItemDef).render_data
	var a: ItemBatch = ItemBatch.new()
	var b: ItemBatch = ItemBatch.new()
	add_child_autofree(a)
	add_child_autofree(b)
	a.configure(peas, 2, pool)
	b.configure(beans, 2, pool)
	a.insert(100, Transform3D(Basis.IDENTITY, Vector3(1, 0, 0)))
	b.insert(200, Transform3D(Basis.IDENTITY, Vector3(2, 0, 0)))
	assert_eq(pool.draw_count(), 1)
	assert_same(pool.memberships[100], pool.memberships[200])
	assert_false(b.insert(100, Transform3D.IDENTITY), "duplicate across logical types must reject atomically")
	assert_eq(b.ids, [200])
	assert_eq(pool.rows[100], peas.atlas_row)
	b.set_flag(200, 1.0)
	b.set_pose(200, Transform3D(Basis.IDENTITY, Vector3(2, 1, 0)), true)
	a.insert(101, Transform3D.IDENTITY)
	a.remove(100)
	var physical: ItemBatch = pool.memberships[200]
	assert_eq(physical.ids.size(), 2)
	assert_eq(physical.custom[physical.indices[200]], Color(float(beans.atlas_row), 1, 0, 0))
	assert_true(physical.hidden_ids.has(200))
	assert_eq(physical.poses[physical.indices[200]].origin, Vector3(2, 1, 0))
	assert_false(pool.memberships.has(100))
	b.set_pose(200, Transform3D.IDENTITY)
	assert_false(physical.hidden_ids.has(200))
	b.remove(200)
	a.remove(101)
	assert_eq(pool.draw_count(), 0)
	assert_true(pool.memberships.is_empty())

func test_explicit_legacy_material_still_works_without_atlas() -> void:
	var pool: AtlasBatchPool = AtlasBatchPool.new()
	add_child_autofree(pool)
	var data: ItemRenderData = ItemRenderBaker.extract((load("res://data/items/peas.tres") as ItemDef).scene)
	var batch: ItemBatch = ItemBatch.new()
	add_child_autofree(batch)
	batch.configure(data, 2, pool)
	assert_null(batch.shared_pool)
	assert_eq(batch.parts.size(), 3)
	assert_true(batch.insert(1, Transform3D.IDENTITY))
	assert_eq(pool.draw_count(), 0)

func test_room_can_opt_out_of_atlas_without_rebaking_assets() -> void:
	var catalog: ContentCatalog = load("res://data/catalog.tres") as ContentCatalog
	for item: ItemDef in catalog.items:
		item.atlas_enabled = false
	var room: TrainingRoom = (load("res://scenes/rooms/training_room.tscn") as PackedScene).instantiate() as TrainingRoom
	add_child_autofree(room)
	for item: ItemDef in catalog.items:
		item.atlas_enabled = true
	assert_true(room.initialized)
	assert_eq(room.piles.item_surface_count(), 24)
	assert_null(room.piles.batches["training/peas"].shared_pool)
