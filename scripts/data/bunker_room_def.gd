@tool
class_name BunkerRoomDef
extends Resource
## Authored room content and placement. IDs are global within a bunker.
@export var room: RoomDef
@export var origin: Vector3 = Vector3.ZERO
@export var size: Vector3 = Vector3(14, 4, 14)
@export var floor_index: int = 0
@export var shelf_groups: Dictionary[String, PackedStringArray] = {}
@export var shelf_poses: Array[Transform3D] = []
@export var connections: PackedStringArray = []
@export var light_color: Color = Color(0.9, 0.75, 0.5)
@export var entrance: Vector3 = Vector3.ZERO

func instance_definitions() -> Dictionary[int, ItemDef]:
	var result: Dictionary[int, ItemDef] = {}
	if room == null:
		return result
	for spawn: ItemSpawnDef in room.spawns:
		result[spawn.instance_id] = spawn.item
	for pile: PilePlacement in room.piles:
		for index: int in range(pile.data.ids.size()):
			result[pile.data.ids[index]] = pile.data.items[pile.data.types[index]]
	return result

func validate() -> PackedStringArray:
	var issues: PackedStringArray = []
	if room == null or room.id.is_empty() or room.sections.is_empty():
		return ["Bunker room requires an ID and sections"]
	if not origin.is_finite() or not size.is_finite() or size.x <= 0.0 or size.y <= 0.0 or size.z <= 0.0 or floor_index not in [0, 1]:
		issues.append("Invalid room bounds/floor: " + room.id)
	if shelf_poses.size() != room.sections.size():
		issues.append("Every section requires an authored pose: " + room.id)
	var seen: Dictionary[int, bool] = {}
	for spawn: ItemSpawnDef in room.spawns:
		if spawn == null or spawn.item == null or spawn.instance_id < 0 or not spawn.transform.is_finite():
			issues.append("Invalid spawn: " + room.id)
			continue
		if seen.has(spawn.instance_id):
			issues.append("Duplicate instance: " + room.id)
		seen[spawn.instance_id] = true
	for pile: PilePlacement in room.piles:
		if pile == null or pile.data == null:
			issues.append("Missing baked pile: " + room.id)
			continue
		issues.append_array(pile.data.validate())
		for id: int in pile.data.ids:
			if seen.has(id):
				issues.append("Duplicate pile instance: " + room.id)
			seen[id] = true
	return issues
