extends GutTest

const ITEM: ItemDef = preload("res://data/items/peas.tres")
var _world: PileWorld

func before_each() -> void:
	_world = PileWorld.new()
	_world.tuning = PileTuning.new()
	_world.tuning.collider_capacity = 8
	_world.tuning.binds_per_frame = 2
	_world.tuning.loose_capacity = 2
	add_child_autofree(_world)

func test_swap_removal_growth_and_custom_data_keep_stable_identity() -> void:
	var batch: ItemBatch = ItemBatch.new()
	add_child_autofree(batch)
	batch.configure(ITEM.render_data, 2)
	for id: int in range(19):
		assert_true(batch.insert(id, Transform3D(Basis.IDENTITY, Vector3(id, 0, 0))))
	batch.set_flag(18, 1.0)
	assert_true(batch.remove(3))
	assert_false(batch.remove(3))
	assert_eq(batch.ids[3], 18)
	assert_eq(batch.indices[18], 3)
	for part: MultiMeshInstance3D in batch.parts:
		assert_eq(part.multimesh.visible_instance_count, 18)
	assert_eq(batch.flags[3], 1.0)
	for id: int in batch.ids:
		assert_eq(batch.poses[batch.indices[id]].origin.x, float(id))
	batch.set_pose(18, Transform3D.IDENTITY, true)
	assert_true(batch.hidden_ids.has(18))
	batch.set_pose(18, Transform3D.IDENTITY)
	assert_false(batch.hidden_ids.has(18))

func test_pool_is_bounded_amortized_and_rebinds_after_removal() -> void:
	for id: int in range(24):
		_world.add_static(id, ITEM, Transform3D(Basis.IDENTITY, Vector3(float(id) * 0.2, 0, 0)))
	await wait_physics_frames(1)
	assert_lte(_world.bound.size(), 2)
	await wait_physics_frames(10)
	assert_eq(_world.bound.size(), 8)
	assert_eq(_world.colliders.size(), 8)
	assert_true(_world.saturated)
	var first: int = _world.bound.keys()[0]
	var freed: Node3D = _world.take(first)
	freed.queue_free()
	assert_false(_world.bound.has(first))
	assert_false(_world.spatial.locations.has(first))
	assert_false(_world.records.has(first))
	_world.focus = Vector3(4.6, 0, 0)
	await wait_physics_frames(15)
	assert_true(_world.bound.has(23))
	assert_eq(_world.records.size(), 23)

func test_saturated_ray_waits_for_occluders_instead_of_picking_through() -> void:
	for id: int in range(12):
		_world.add_static(id, ITEM, Transform3D(Basis.IDENTITY, Vector3(0, 0, -float(id) * 0.2)))
	await wait_physics_frames(8)
	assert_false(_world.prepare_ray(Vector3(0, 0, 1), Vector3(0, 0, -3)))
	assert_lte(_world.bound.size(), 8)

func test_drop_pool_exhaustion_and_sleep_recycle_keep_identity() -> void:
	assert_true(_world.drop(20, ITEM, Transform3D(Basis.IDENTITY, Vector3(0, 2, 0))))
	assert_true(_world.drop(21, ITEM, Transform3D(Basis.IDENTITY, Vector3(1, 2, 0))))
	assert_false(_world.drop(22, ITEM, Transform3D.IDENTITY))
	assert_eq(_world.available_loose(), 0)
	_world.records[20].body.sleeping = true
	await wait_physics_frames(2)
	assert_eq(_world.available_loose(), 1)
	assert_null(_world.records[20].body)
	assert_true(_world.spatial.locations.has(20))
	var visual: Node3D = _world.take(21)
	visual.queue_free()
	assert_eq(_world.available_loose(), 2)
	assert_false(_world.records.has(21))
	assert_true(_world.drop(22, ITEM, Transform3D.IDENTITY))
	assert_eq(_world.loose_pool.size(), 2)

func test_settle_interruption_does_not_resurrect_removed_item() -> void:
	_world.add_static(1, ITEM, Transform3D(Basis.IDENTITY, Vector3(0, 1, 0)))
	_world.add_static(2, ITEM, Transform3D(Basis.IDENTITY, Vector3(0, 1.22, 0)))
	await wait_physics_frames(4)
	_world.take(1).queue_free()
	await wait_seconds(0.08)
	assert_lt(_world.records[2].pose.origin.y, 1.22)
	assert_eq(_world.spatial.positions[2], _world.records[2].pose.origin)
	_world.take(2).queue_free()
	await wait_seconds(0.3)
	assert_true(_world.records.is_empty())
	assert_true(_world.spatial.positions.is_empty())
	assert_true(_world.bound.is_empty())

func test_baker_waits_for_real_sleep_and_preserves_valid_transforms() -> void:
	var settings: PileBakeSettings = PileBakeSettings.new()
	settings.items = [ITEM]
	settings.count = 8
	settings.first_instance_id = 500
	settings.area = Vector3(1, 2, 1)
	var baker: PileBaker = PileBaker.new()
	var data: PileData = await baker.bake(self, settings)
	assert_not_null(data)
	if data != null:
		assert_true(data.all_sleeping)
		assert_true(data.validate().is_empty())
		assert_eq(data.ids[0], 500)
		assert_eq(data.ids.size(), 8)
		assert_gt(data.simulated_frames, settings.sleep_confirmation_frames)
		for pose: Transform3D in data.poses:
			assert_gt(pose.origin.y, 0.0)
			assert_lt(pose.origin.y, 0.5)

func test_baker_cancellation_and_timeout_return_no_partial_data() -> void:
	var settings: PileBakeSettings = PileBakeSettings.new()
	settings.items = [ITEM]
	settings.count = 2
	settings.maximum_frames = 1
	var baker: PileBaker = PileBaker.new()
	assert_null(await baker.bake(self, settings))
	assert_true(baker.error.begins_with("Bake timed out"))
	baker.cancelled = true
	assert_null(await baker.bake(self, settings))
	assert_eq(baker.error, "Bake cancelled")

func test_real_ray_resolves_swap_survivor_and_natural_sleep_recycles() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(6, 0.2, 6)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	floor_body.position.y = -0.1
	_world.add_static(1, ITEM, Transform3D(Basis.IDENTITY, Vector3(-1, 0.1, 0)))
	_world.add_static(2, ITEM, Transform3D(Basis.IDENTITY, Vector3(1, 0.1, 0)))
	await wait_physics_frames(5)
	_world.take(1).queue_free()
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(1, 1, 0), Vector3(1, 0, 0), 2)
	var hit: Dictionary = _world.get_world_3d().direct_space_state.intersect_ray(ray)
	assert_false(hit.is_empty())
	assert_eq(_world.record_for(hit.collider).instance_id, 2)
	_world.take(2).queue_free()
	assert_true(_world.drop(2, ITEM, Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0))))
	await wait_seconds(2.0)
	assert_null(_world.records[2].body, "sleeping body returned to pool naturally")
	assert_eq(_world.available_loose(), 2)
	assert_gt(_world.records[2].pose.origin.y, 0.05)
	assert_lt(_world.records[2].pose.origin.y, 0.15)
