class_name ItemBatch
extends Node3D
## Dense stable-ID mapping shared by every mesh part of a type. Removal is O(parts).

var ids: Array[int] = []
var indices: Dictionary[int, int] = {}
var poses: Array[Transform3D] = []
var flags: Array[float] = []
var custom: Array[Color] = []
var hidden_ids: Dictionary[int, bool] = {}
var parts: Array[MultiMeshInstance3D] = []
var descriptor: ItemRenderData
var capacity: int = 0
var shared_pool: AtlasBatchPool

func configure(data: ItemRenderData, reserve: int, pool: AtlasBatchPool = null) -> void:
	descriptor = data
	capacity = maxi(reserve, 1)
	if pool != null and data.atlas != null and data.atlas.valid() and data.atlas_row >= 0 and data.atlas_row < data.atlas.row_count:
		shared_pool = pool
		return
	for index: int in range(data.meshes.size()):
		var part: MultiMeshInstance3D = MultiMeshInstance3D.new()
		var multi: MultiMesh = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = data.meshes[index]
		multi.instance_count = capacity
		multi.visible_instance_count = 0
		part.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		part.multimesh = multi
		part.material_override = data.materials[index]
		add_child(part)
		parts.append(part)

func insert(id: int, pose: Transform3D) -> bool:
	if indices.has(id) or (shared_pool != null and shared_pool.memberships.has(id)):
		return false
	if ids.size() == capacity:
		_grow()
	indices[id] = ids.size()
	ids.append(id)
	poses.append(pose)
	flags.append(0.0)
	custom.append(Color(0, 0, 0, 0))
	if shared_pool != null:
		shared_pool.insert(id, descriptor, pose)
	else:
		_write(ids.size() - 1, pose)
	for part: MultiMeshInstance3D in parts:
		part.multimesh.visible_instance_count = ids.size()
	return true

func remove(id: int) -> bool:
	if not indices.has(id):
		return false
	var index: int = indices[id]
	var last: int = ids.size() - 1
	if shared_pool != null:
		shared_pool.remove(id)
	if index != last:
		ids[index] = ids[last]
		poses[index] = poses[last]
		flags[index] = flags[last]
		custom[index] = custom[last]
		indices[ids[index]] = index
		_write(index, poses[index])
	ids.pop_back()
	poses.pop_back()
	flags.pop_back()
	custom.pop_back()
	indices.erase(id)
	hidden_ids.erase(id)
	for part: MultiMeshInstance3D in parts:
		part.multimesh.visible_instance_count = ids.size()
	return true

func set_pose(id: int, pose: Transform3D, hidden: bool = false) -> void:
	if not indices.has(id):
		return
	poses[indices[id]] = pose
	if hidden:
		hidden_ids[id] = true
	else:
		hidden_ids.erase(id)
	_write(indices[id], pose)

func set_flag(id: int, flag: float) -> void:
	if indices.has(id):
		flags[indices[id]] = flag
		if shared_pool != null:
			shared_pool.set_flag(id, flag)
		else:
			set_custom(id, Color(flag, 0, 0, 0))

func set_custom(id: int, value: Color) -> void:
	if indices.has(id):
		custom[indices[id]] = value
		for part: MultiMeshInstance3D in parts:
			part.multimesh.set_instance_custom_data(indices[id], value)

func _write(index: int, pose: Transform3D) -> void:
	if shared_pool != null:
		shared_pool.set_pose(ids[index], pose, hidden_ids.has(ids[index]))
		return
	if hidden_ids.has(ids[index]):
		pose.basis = Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	for part_index: int in range(parts.size()):
		parts[part_index].multimesh.set_instance_transform(index, pose * descriptor.transforms[part_index])
		parts[part_index].multimesh.set_instance_custom_data(index, custom[index])

func _grow() -> void:
	capacity *= 2
	if shared_pool != null:
		return
	for part: MultiMeshInstance3D in parts:
		part.multimesh.instance_count = capacity
	for index: int in range(ids.size()):
		_write(index, poses[index])
