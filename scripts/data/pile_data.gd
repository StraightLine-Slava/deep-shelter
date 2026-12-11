@tool
class_name PileData
extends Resource

@export var schema_version: int = 1
@export var pile_id: StringName = &""
@export var seed_value: int = 1
@export var engine_version: String = ""
@export var simulated_frames: int = 0
@export var all_sleeping: bool = false
@export var items: Array[ItemDef] = []
@export var ids: PackedInt64Array = []
@export var types: PackedInt32Array = []
@export var poses: Array[Transform3D] = []

func validate() -> PackedStringArray:
	var issues: PackedStringArray = []
	if schema_version != 1 or pile_id.is_empty() or ids.size() != types.size() or ids.size() != poses.size():
		issues.append("Invalid pile schema, identity or array lengths")
		return issues
	var seen: Dictionary[int, bool] = {}
	for index: int in range(ids.size()):
		if ids[index] < 0 or seen.has(ids[index]) or types[index] < 0 or types[index] >= items.size():
			issues.append("Invalid or duplicate pile instance %d" % index)
			continue
		seen[ids[index]] = true
		var item: ItemDef = items[types[index]]
		if item == null or item.render_data == null or not item.render_data.valid() or not poses[index].is_finite() or absf(poses[index].basis.determinant()) < 0.001:
			issues.append("Invalid pile item/pose %d" % index)
	return issues
