@tool
class_name BunkerValidator
extends RefCounted

static func validate(definition: BunkerDef) -> PackedStringArray:
	if definition == null or definition.catalog == null:
		return ["Missing bunker/catalog"]
	var issues: PackedStringArray = ItemValidator.validate(definition.catalog, ItemValidator.localized_keys(definition.catalog))
	issues.append_array(definition.validate_connections())
	var ids: Dictionary[int, bool] = {}
	var section_ids: Dictionary[StringName, bool] = {}
	var required: int = 0
	var robots: Dictionary[int, bool] = {}
	var lore: Dictionary[StringName, bool] = {}
	var floors: Dictionary[int, bool] = {}
	for room: BunkerRoomDef in definition.rooms:
		if room == null:
			issues.append("Missing room")
			continue
		var room_issues: PackedStringArray = room.validate()
		issues.append_array(room_issues)
		if not room_issues.is_empty():
			continue
		floors[room.floor_index] = true
		for section: ShelfSectionDef in room.room.sections:
			issues.append_array(section.validate())
			if section_ids.has(section.id):
				issues.append("Section identity is not global: " + section.id)
			section_ids[section.id] = true
		var items: Dictionary[int, ItemDef] = room.instance_definitions()
		for id: int in items:
			if ids.has(id):
				issues.append("Duplicate bunker instance: %d" % id)
			ids[id] = true
			var item: ItemDef = items[id]
			if not definition.catalog.items.has(item):
				issues.append("Room uses an unregistered item: " + item.id)
			if item.is_collectible:
				if robots.has(item.collection_index):
					issues.append("Duplicate robot instance: " + item.id)
				robots[item.collection_index] = true
			elif item.lore != null:
				if lore.has(item.lore.id):
					issues.append("Duplicate lore instance: " + item.id)
				lore[item.lore.id] = true
			else:
				required += 1
		var interior: AABB = AABB(Vector3(-room.size.x * 0.5, 0, -room.size.z * 0.5), room.size).grow(0.02)
		for index: int in range(room.room.sections.size()):
			var section: ShelfSectionDef = room.room.sections[index]
			var volume: Vector3 = Vector3(section.grid_size) * section.cell_size
			var bounds: AABB = room.shelf_poses[index] * AABB(Vector3(0, 0, -volume.z), volume)
			if not interior.encloses(bounds):
				issues.append("Shelf escapes room bounds: " + section.id)
		for pile: PilePlacement in room.room.piles:
			if not pile.data.all_sleeping or pile.data.simulated_frames < 1:
				issues.append("Pile lacks completed physics bake: " + pile.data.pile_id)
			for index: int in range(pile.data.ids.size()):
				var item: ItemDef = pile.data.items[pile.data.types[index]]
				var bounds: AABB = pile.transform * pile.data.poses[index] * AABB(-item.slot_footprint * 0.5, item.slot_footprint)
				if not interior.encloses(bounds):
					issues.append("Pile escapes room bounds: " + pile.data.pile_id)
	if required != definition.required_items or robots.size() != definition.collectible_count or lore.size() != definition.lore_count:
		issues.append("Content totals differ from required/optional manifest: %d / %d / %d" % [required, robots.size(), lore.size()])
	if floors.size() != 2:
		issues.append("Bunker must cover both floors")
	issues.sort()
	return issues
