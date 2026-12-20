class_name PileContacts
extends Node3D
## One soft floor-contact batch per room. Only original pile IDs have known floor planes.
var _batches: Dictionary[int, ItemBatch] = {}
var _elevations: Dictionary[ItemBatch, float] = {}
var _descriptor: ItemRenderData = ItemRenderData.new()

func _ready() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = preload("res://shaders/pile_contact.gdshader")
	_descriptor.meshes = [plane]
	_descriptor.materials = [material]
	_descriptor.transforms = [Transform3D.IDENTITY]

func add_room(data: BunkerRoomDef, records: Dictionary[int, PileRecord]) -> void:
	var capacity: int = 0
	for placement: PilePlacement in data.room.piles:
		capacity += placement.data.ids.size()
	var batch: ItemBatch = ItemBatch.new()
	add_child(batch)
	batch.configure(_descriptor, capacity)
	batch.parts[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_elevations[batch] = data.origin.y
	for placement: PilePlacement in data.room.piles:
		for id: int in placement.data.ids:
			if records.has(id):
				_batches[id] = batch
				var record: PileRecord = records[id]
				batch.insert(id, _contact(record, data.origin.y))
				record.batch.set_pose(id, record.batch.global_transform.affine_inverse() * visual_pose(record))

func remove(id: int) -> void:
	if _batches.has(id):
		_batches[id].remove(id)
		_batches.erase(id)

func move_record(record: PileRecord) -> void:
	if _batches.has(record.instance_id):
		var batch: ItemBatch = _batches[record.instance_id]
		batch.set_pose(record.instance_id, _contact(record, _elevations[batch]))

func _model_bounds(record: PileRecord) -> AABB:
	var data: ItemRenderData = record.definition.render_data
	if data.atlas != null:
		return record.pose * data.atlas.bounds[data.atlas_row]
	return record.pose * ItemValidator.visual_bounds(data)

func visual_pose(record: PileRecord) -> Transform3D:
	# The pickup box is deliberately generous. Align slim models resting on
	# the floor without moving gameplay colliders, stored poses or shelf slots.
	var pose: Transform3D = record.pose
	if not _batches.has(record.instance_id):
		return pose
	var floor_y: float = _elevations[_batches[record.instance_id]]
	var extent: Vector3 = record.definition.slot_footprint
	var box: AABB = pose * AABB(-extent * 0.5, extent)
	if box.position.y < floor_y + 0.018:
		pose.origin.y -= maxf(0.0, _model_bounds(record).position.y - floor_y - 0.002)
	return pose

func _contact(record: PileRecord, floor_y: float) -> Transform3D:
	var bounds: AABB = _model_bounds(record)
	var point: Vector3 = bounds.get_center()
	var fade: float = maxf(0.001, 1.0 - smoothstep(0.09, 0.27, bounds.position.y - floor_y))
	var size: Vector3 = Vector3(bounds.size.x + 0.12, 1.0, bounds.size.z + 0.12)
	size.x *= fade
	size.z *= fade
	return Transform3D(Basis.from_scale(size), Vector3(point.x, floor_y + 0.003, point.z))
