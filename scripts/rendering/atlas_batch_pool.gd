class_name AtlasBatchPool
extends Node3D
## Physical heterogeneous MultiMeshes. Logical per-type batches share these slots.

var groups: Dictionary[String, ItemBatch] = {}
var memberships: Dictionary[int, ItemBatch] = {}
var rows: Dictionary[int, int] = {}
var source_vertices: Dictionary[int, int] = {}
var reserve: int = 16

func insert(id: int, data: ItemRenderData, pose: Transform3D) -> bool:
	if memberships.has(id):
		return false
	var key: String = "%s/%d" % [data.atlas.get_instance_id(), data.atlas.budgets[data.atlas_row]]
	if not groups.has(key):
		var physical: ItemBatch = ItemBatch.new()
		add_child(physical)
		var descriptor: ItemRenderData = ItemRenderData.new()
		descriptor.meshes = [data.atlas.mesh_for(data.atlas.budgets[data.atlas_row])]
		descriptor.transforms = [Transform3D.IDENTITY]
		descriptor.materials = [data.atlas.material()]
		physical.configure(descriptor, reserve)
		groups[key] = physical
	var group: ItemBatch = groups[key]
	memberships[id] = group
	rows[id] = data.atlas_row
	source_vertices[id] = data.atlas.vertex_counts[data.atlas_row]
	group.insert(id, pose)
	group.set_custom(id, Color(float(data.atlas_row), 0, 0, 0))
	return true

func remove(id: int) -> void:
	if memberships.has(id):
		memberships[id].remove(id)
		memberships.erase(id)
		rows.erase(id)
		source_vertices.erase(id)

func set_pose(id: int, pose: Transform3D, hidden: bool) -> void:
	if memberships.has(id):
		memberships[id].set_pose(id, pose, hidden)

func set_flag(id: int, flag: float) -> void:
	if memberships.has(id):
		memberships[id].set_custom(id, Color(float(rows[id]), flag, 0, 0))

func draw_count() -> int:
	var result: int = 0
	for group: ItemBatch in groups.values():
		if not group.ids.is_empty():
			result += 1
	return result

func vertex_work() -> Dictionary[String, int]:
	var source: int = 0
	var submitted: int = 0
	for count: int in source_vertices.values():
		source += count
	for group: ItemBatch in groups.values():
		submitted += group.descriptor.meshes[0].surface_get_array_len(0) * group.ids.size()
	return {"source_triangle_vertices": source, "submitted_vertices": submitted}
