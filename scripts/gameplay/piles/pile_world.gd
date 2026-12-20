class_name PileWorld
extends Node3D
## Presentation/query adapter. OrganizingSession remains the ownership authority.

@export var tuning: PileTuning = preload("res://data/tuning/piles.tres")
var contacts: PileContacts
var records: Dictionary[int, PileRecord] = {}
var spatial: SpatialHash
var batches: Dictionary[String, ItemBatch] = {}
var render_pools: Dictionary[StringName, AtlasBatchPool] = {}
var colliders: Array[PileCollider] = []
var bound: Dictionary[int, PileCollider] = {}
var loose_pool: Array[WorldItem] = []
var loose_age: Dictionary[int, float] = {}
var focus: Vector3 = Vector3.ZERO
var saturated: bool = false
var maximum_radius: float = 0.0
var last_update_usec: int = 0
var peak_update_usec: int = 0
var profiling: bool = false
var last_phases_usec: Dictionary[String, int] = {}
var _scan_left: float = 0.0
var _desired: Array[int] = []
var _settles: Dictionary[int, Tween] = {}
var _hover_id: int = -1
var _hover_visual: Node3D
var _budget: int = 0
var _scan: ProximityScan = ProximityScan.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if tuning == null or not tuning.validate().is_empty():
		push_error("Invalid PileTuning resource")
		set_physics_process(false)
		return
	spatial = SpatialHash.new(tuning.cell_size)
	for index: int in range(tuning.collider_capacity):
		var collider: PileCollider = PileCollider.new()
		add_child(collider)
		colliders.append(collider)
	for index: int in range(tuning.loose_capacity):
		var body: WorldItem = WorldItem.new()
		body.freeze = true
		body.collision_layer = 0
		body.collision_mask = 0
		add_child(body)
		loose_pool.append(body)

func add_pile(data: PileData, placement: Transform3D = Transform3D.IDENTITY) -> bool:
	if not data.validate().is_empty():
		return false
	for id: int in data.ids:
		if records.has(id):
			return false
	var counts: Dictionary[StringName, int] = {}
	_pool(data.pile_id).reserve = data.ids.size()
	for type: int in data.types:
		var key: StringName = data.items[type].id
		counts[key] = counts.get(key, 0) + 1
	for item: ItemDef in data.items:
		if counts.has(item.id):
			_batch(data.pile_id, item, counts[item.id])
	for index: int in range(data.ids.size()):
		add_static(data.ids[index], data.items[data.types[index]], placement * data.poses[index], data.pile_id)
	return true

func add_static(id: int, item: ItemDef, pose: Transform3D, pile: StringName = &"loose") -> bool:
	if records.has(id) or item.render_data == null:
		return false
	var record: PileRecord = PileRecord.new()
	record.instance_id = id
	record.definition = item
	record.pose = pose
	record.pile_id = pile
	record.batch = _batch(pile, item)
	record.batch.insert(id, record.batch.global_transform.affine_inverse() * pose)
	records[id] = record
	spatial.put(id, pose.origin)
	maximum_radius = maxf(maximum_radius, item.slot_footprint.length() * 0.5)
	_scan_left = 0.0
	return true

func _batch(pile: StringName, item: ItemDef, reserve: int = 16) -> ItemBatch:
	var key: String = "%s/%s" % [pile, item.id]
	if not batches.has(key):
		var batch: ItemBatch = ItemBatch.new()
		add_child(batch)
		batch.configure(item.render_data, reserve, _pool(pile) if item.atlas_enabled else null)
		batches[key] = batch
	return batches[key]

func _pool(pile: StringName) -> AtlasBatchPool:
	if not render_pools.has(pile):
		var pool: AtlasBatchPool = AtlasBatchPool.new()
		add_child(pool)
		render_pools[pile] = pool
	return render_pools[pile]

func _physics_process(delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	_budget = tuning.binds_per_frame
	_scan_left -= delta
	if (_scan.complete and _scan_left <= 0.0 and (_scan.revision != spatial.revision or _scan.center.distance_squared_to(focus) > 0.0625)) or _scan.center.distance_squared_to(focus) > 4.0:
		_scan.begin(spatial, focus, tuning.collider_radius, tuning.collider_capacity)
		_scan_left = tuning.scan_interval
	if not _scan.complete:
		_scan.step(tuning.scan_entries_per_frame)
		if _scan.complete:
			_desired = _scan.nearest_ids()
			saturated = _scan.matched > tuning.collider_capacity
	elif _scan.matched == 0:
		_desired.clear()
	var scan_done: int = Time.get_ticks_usec()
	for id: int in _desired:
		# Keep half of the bind allowance for same-frame ray occluders.
		if _budget <= tuning.binds_per_frame >> 1:
			break
		if records.has(id) and records[id].body == null and not bound.has(id):
			_bind(id)
	var binds_done: int = Time.get_ticks_usec()
	# Inactive/distant proxies must not block dropped bodies or retain stale query
	# targets outside the proximity sphere. Releases are bounded by the pool size.
	for id: int in bound.keys():
		if bound[id].global_position.distance_squared_to(focus) > pow(tuning.collider_radius + maximum_radius, 2):
			_release_collider(id)
	var releases_done: int = Time.get_ticks_usec()
	for id: int in loose_age.keys():
		if not records.has(id):
			continue
		var record: PileRecord = records[id]
		loose_age[id] += delta
		if record.body.sleeping or loose_age[id] >= tuning.loose_timeout:
			# Timeout is a bounded safety fallback for persistent contact jitter.
			_recycle(record)
		elif _hover_id == id and is_instance_valid(_hover_visual):
			_hover_visual.global_transform = record.body.global_transform
	last_update_usec = Time.get_ticks_usec() - started
	peak_update_usec = maxi(peak_update_usec, last_update_usec)
	if profiling:
		last_phases_usec = {"scan": scan_done - started, "bind": binds_done - scan_done, "release": releases_done - binds_done, "loose": Time.get_ticks_usec() - releases_done}

func _bind(id: int, protected_ids: Array[int] = []) -> void:
	if bound.has(id) or _budget <= 0:
		return
	var chosen: PileCollider
	var farthest: float = -1.0
	for collider: PileCollider in colliders:
		if collider.instance_id == -1:
			chosen = collider
			break
		if collider.instance_id in protected_ids:
			continue
		var distance: float = collider.global_position.distance_squared_to(focus)
		if distance > farthest:
			chosen = collider
			farthest = distance
	if chosen == null:
		return
	bound.erase(chosen.instance_id)
	chosen.bind(records[id])
	bound[id] = chosen
	_budget -= 1

func prepare_ray(from: Vector3, to: Vector3) -> bool:
	# Reserve every potentially occluding instance before querying physics. Saturation
	# delays selection; it can never let the player pick through an unbound object.
	var near: Array[int] = spatial.query((from + to) * 0.5, from.distance_to(to) * 0.5 + maximum_radius)
	var blocking: Array[int] = []
	for id: int in near:
		var record: PileRecord = records[id]
		var inverse: Transform3D = record.pose.affine_inverse()
		var bounds: AABB = AABB(-record.definition.slot_footprint * 0.5, record.definition.slot_footprint)
		if bounds.intersects_segment(inverse * from, inverse * to):
			blocking.append(id)
	if blocking.size() > tuning.collider_capacity:
		return false
	var ray_ready: bool = true
	for id: int in blocking:
		if not bound.has(id):
			_bind(id, blocking)
			if not bound.has(id):
				ray_ready = false
	return ray_ready

func record_for(collider: Node) -> PileRecord:
	var id: int = -1
	if collider is PileCollider:
		id = (collider as PileCollider).instance_id
	elif collider is WorldItem:
		id = (collider as WorldItem).instance_id
	return records.get(id)

## Restore a committed removal without triggering another pickup or settle.
func remove_baked(id: int) -> void:
	var record: PileRecord = records[id]
	if contacts != null:
		contacts.remove(id)
	record.batch.remove(id)
	spatial.remove(id)
	_release_collider(id)
	if _settles.has(id):
		_settles[id].kill()
		_settles.erase(id)
	records.erase(id)

func take(id: int) -> Node3D:
	if not records.has(id):
		return null
	set_hovered(-1)
	var record: PileRecord = records[id]
	var visual: Node3D
	if record.body != null:
		visual = record.body.release_visual(self)
		loose_age.erase(id)
	else:
		visual = record.definition.scene.instantiate() as Node3D
		add_child(visual)
		visual.global_transform = contacts.visual_pose(record) if contacts != null else record.pose
		remove_baked(id)
		_settle_above(record)
	records.erase(id)
	_scan_left = 0.0
	return visual

func set_hovered(id: int) -> void:
	if id == _hover_id:
		return
	if records.has(_hover_id) and records[_hover_id].batch != null:
		records[_hover_id].batch.set_flag(_hover_id, 0.0)
	if is_instance_valid(_hover_visual):
		_hover_visual.queue_free()
		_hover_visual = null
	_hover_id = id
	if not records.has(id):
		return
	var record: PileRecord = records[id]
	if record.batch != null:
		record.batch.set_flag(id, 1.0)
	# One bounded hull representation, never one node per pile item.
	if record.batch != null and record.batch.shared_pool != null:
		return
	_hover_visual = record.definition.scene.instantiate() as Node3D
	add_child(_hover_visual)
	if record.body != null:
		_hover_visual.global_transform = record.body.global_transform
	else:
		_hover_visual.global_transform = contacts.visual_pose(record) if contacts != null else record.pose
	if _hover_visual is MeshInstance3D:
		(_hover_visual as MeshInstance3D).material_override = WorldItem.OUTLINE
	for child: Node in _hover_visual.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).material_override = WorldItem.OUTLINE

func available_loose() -> int:
	return tuning.loose_capacity - loose_age.size()

func drop(id: int, item: ItemDef, pose: Transform3D) -> bool:
	if records.has(id) or available_loose() <= 0:
		return false
	for body: WorldItem in loose_pool:
		if body.instance_id == -1:
			body.configure(item, id, true)
			body.global_transform = pose
			body.linear_velocity = Vector3.ZERO
			body.angular_velocity = Vector3.ZERO
			body.sleeping = false
			var record: PileRecord = PileRecord.new()
			record.instance_id = id
			record.definition = item
			record.body = body
			records[id] = record
			loose_age[id] = 0.0
			return true
	return false

func _recycle(record: PileRecord) -> void:
	var pose: Transform3D = record.body.global_transform
	var id: int = record.instance_id
	if _hover_id == id:
		set_hovered(-1)
	record.body.reset()
	records.erase(id)
	loose_age.erase(id)
	add_static(id, record.definition, pose)

func _release_collider(id: int) -> void:
	if bound.has(id):
		bound[id].release()
		bound.erase(id)

func _settle_above(removed: PileRecord) -> void:
	var radius: float = removed.definition.slot_footprint.length()
	var nearby: Array[int] = spatial.query(removed.pose.origin, radius)
	nearby.sort()
	var changed: int = 0
	for id: int in nearby:
		var record: PileRecord = records[id]
		var offset: Vector3 = record.pose.origin - removed.pose.origin
		if record.pile_id != removed.pile_id or offset.y <= 0.02 or Vector2(offset.x, offset.z).length() > removed.definition.slot_footprint.length() * 0.45:
			continue
		var destination: Transform3D = record.pose
		destination.origin.y -= minf(tuning.settle_distance, offset.y * 0.25)
		# Include unbound static instances as supports: collider saturation must
		# never make fake settling sink through an unseen neighboring item.
		var footprint: AABB = AABB(-record.definition.slot_footprint * 0.5, record.definition.slot_footprint)
		var bounds: AABB = record.pose * footprint
		var drop_distance: float = record.pose.origin.y - destination.origin.y
		for support_id: int in spatial.query(record.pose.origin, maximum_radius * 2.0 + tuning.settle_distance):
			if support_id == id:
				continue
			var support: PileRecord = records[support_id]
			var support_bounds: AABB = support.pose * AABB(-support.definition.slot_footprint * 0.5, support.definition.slot_footprint)
			if support_bounds.get_center().y >= bounds.get_center().y:
				continue
			if bounds.position.x < support_bounds.end.x and bounds.end.x > support_bounds.position.x and bounds.position.z < support_bounds.end.z and bounds.end.z > support_bounds.position.z:
				drop_distance = minf(drop_distance, maxf(0.0, bounds.position.y - support_bounds.end.y))
		destination.origin.y = record.pose.origin.y - drop_distance
		# Conservative shape sweep keeps the visual nudge out of architecture/other
		# bound objects. Only a small neighborhood animates; no pile simulation.
		var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		query.shape = record.definition.collision_shape
		query.transform = record.pose
		query.motion = destination.origin - record.pose.origin
		query.collision_mask = 3
		if bound.has(id):
			query.exclude = [bound[id].get_rid()]
		var safe: PackedFloat32Array = get_world_3d().direct_space_state.cast_motion(query)
		if safe.size() == 2:
			destination.origin = record.pose.origin.lerp(destination.origin, safe[0])
		if _settles.has(id):
			_settles[id].kill()
		var tween: Tween = create_tween()
		_settles[id] = tween
		tween.tween_method(_move.bind(id), record.pose, destination, tuning.settle_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void: _settles.erase(id))
		changed += 1
		if changed >= tuning.settle_limit:
			break

func _move(pose: Transform3D, id: int) -> void:
	if not records.has(id):
		return
	var record: PileRecord = records[id]
	record.pose = pose
	if contacts != null:
		contacts.move_record(record)
	var display_pose: Transform3D = contacts.visual_pose(record) if contacts != null else pose
	record.batch.set_pose(id, record.batch.global_transform.affine_inverse() * display_pose)
	spatial.put(id, pose.origin)
	if bound.has(id):
		bound[id].global_transform = pose
	if _hover_id == id and is_instance_valid(_hover_visual):
		_hover_visual.global_transform = display_pose

func item_surface_count() -> int:
	var count: int = contacts.get_child_count() if contacts != null else 0
	for pool: AtlasBatchPool in render_pools.values():
		count += pool.draw_count()
	for batch: ItemBatch in batches.values():
		if batch.shared_pool == null and not batch.ids.is_empty():
			count += batch.descriptor.surface_count()
	return count

func set_items_visible(value: bool) -> void:
	if contacts != null:
		contacts.visible = value
	for pool: AtlasBatchPool in render_pools.values():
		pool.visible = value
	for batch: ItemBatch in batches.values():
		batch.visible = value
