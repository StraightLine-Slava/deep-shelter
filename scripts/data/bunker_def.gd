@tool
class_name BunkerDef
extends Resource

@export var catalog: ContentCatalog
@export var halls: OpenHallPlan
@export var progression_catalog: ProgressionCatalog
@export var rooms: Array[BunkerRoomDef] = []
## Empty for classic layouts where supplies belong to their spawn rooms.
@export var destinations: Dictionary[StringName, StringName] = {}
@export var required_items: int = 7680
@export var collectible_count: int = 48
@export var lore_count: int = 24
@export var entry_room: StringName = &"airlock"
@export var hub_connections: Dictionary[String, PackedStringArray] = {}
@export var living_room: StringName = &"living"
@export var chute_positions: Dictionary[String, Vector3] = {}
@export var start_position: Vector3 = Vector3(0, 0.05, 24)
@export var vault_position: Vector3 = Vector3(0, -5, -32)
@export var daylight_position: Vector3 = Vector3(0, -5, -40)

func validate_connections() -> PackedStringArray:
	var graph: Dictionary[String, PackedStringArray] = hub_connections.duplicate()
	for definition: BunkerRoomDef in rooms:
		if definition == null or definition.room == null or graph.has(String(definition.room.id)):
			return ["Invalid or duplicate navigation room"]
		graph[String(definition.room.id)] = definition.connections
	if not graph.has(String(entry_room)):
		return ["Entry room is absent from navigation graph"]
	for id: String in graph:
		for target: String in graph[id]:
			if not graph.has(target) or not graph[target].has(id):
				return ["Navigation links must exist in both directions: " + id]
	var reached: Dictionary[String, bool] = {}
	var pending: Array[String] = [String(entry_room)]
	while not pending.is_empty():
		var id: String = pending.pop_back()
		if reached.has(id):
			continue
		reached[id] = true
		for target: String in graph[id]:
			pending.append(target)
	return [] if reached.size() == graph.size() else ["Bunker contains unreachable rooms"]
