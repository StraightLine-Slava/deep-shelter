class_name BunkerOrganizingSession
extends OrganizingSession
## Global carry/drop/storage ownership, with authored destination-room constraints.
var item_rooms: Dictionary[int, StringName] = {}
var section_rooms: Dictionary[StringName, StringName] = {}

func _matches_section(section_id: StringName, id: int) -> bool:
	return item_rooms.has(id) and item_rooms[id] == section_rooms.get(section_id, &"") and super._matches_section(section_id, id)

func _place_id(source: Array[int], section_id: StringName) -> InteractionResult:
	if source.is_empty() or not item_rooms.has(source[0]) or not section_rooms.has(section_id) or item_rooms[source[0]] != section_rooms[section_id]:
		var rejected: InteractionResult = InteractionResult.new()
		rejected.error = &"WRONG_CATEGORY"
		return rejected
	return super._place_id(source, section_id)

func preview(section_id: StringName) -> SlotPlacement:
	var candidate: int = next_for_section(section_id)
	if candidate < 0 or not item_rooms.has(candidate) or item_rooms[candidate] != section_rooms.get(section_id, &""):
		return null
	return super.preview(section_id)

func archive_world_item(id: int) -> bool:
	if not world.has(id) or not storage.has(&"archive"):
		return false
	var item: ItemDef = definitions[instances[id]]
	if not item.is_collectible and item.lore == null:
		return false
	var archive: ItemStorage = storage[&"archive"]
	if archive.ids.size() >= archive.capacity:
		return false
	world.erase(id)
	archive.ids.append(id)
	return true
