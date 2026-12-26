@tool
class_name BunkerValidator
extends RefCounted

static func validate(definition: BunkerDef) -> PackedStringArray:
	if definition == null or definition.catalog == null:
		return ["Missing bunker/catalog"]
	var issues: PackedStringArray = ItemValidator.validate(definition.catalog, ItemValidator.localized_keys(definition.catalog))
	issues.append_array(definition.validate_connections())
	if definition.progression_catalog == null:
		issues.append("Missing bunker progression catalog")
	else:
		issues.append_array(definition.progression_catalog.validate())
	var ids: Dictionary[int, bool] = {}
	var section_ids: Dictionary[StringName, bool] = {}
	var supplies: Dictionary[StringName, int] = {}
	var slots: Dictionary[StringName, int] = {}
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
		if not definition.chute_positions.has(room.room.id) or not definition.chute_positions[room.room.id].is_finite():
			issues.append("Missing or invalid chute position: " + room.room.id)
		for section: ShelfSectionDef in room.room.sections:
			issues.append_array(section.validate())
			if section_ids.has(section.id):
				issues.append("Section identity is not global: " + section.id)
			section_ids[section.id] = true
			if not definition.destinations.is_empty() and section.accepted_category != null:
				var category: StringName = section.accepted_category.id
				if definition.destinations.get(category, &"") != room.room.id:
					issues.append("Shelf does not match delivery room: " + section.id)
				slots[category] = slots.get(category, 0) + section.capacity()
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
				if not definition.destinations.is_empty() and item.category != null:
					var category: StringName = item.category.id
					supplies[category] = supplies.get(category, 0) + 1
		var interior: AABB = AABB(Vector3(-room.size.x * 0.5, 0, -room.size.z * 0.5), room.size).grow(0.02)
		var occupied: Dictionary[StringName, AABB] = {}
		for index: int in range(room.room.sections.size()):
			var section: ShelfSectionDef = room.room.sections[index]
			var volume: Vector3 = Vector3(section.grid_size) * section.cell_size
			var bounds: AABB = room.shelf_poses[index] * AABB(Vector3(0, 0, -volume.z), volume)
			if not interior.encloses(bounds):
				issues.append("Shelf escapes room bounds: " + section.id)
			for other: StringName in occupied:
				if occupied[other].intersects(bounds):
					issues.append("Overlapping shelf volumes: %s / %s" % [other, section.id])
			occupied[section.id] = bounds
		for pile: PilePlacement in room.room.piles:
			if definition.halls == null and (not pile.data.all_sleeping or pile.data.simulated_frames < 1):
				issues.append("Pile lacks completed physics bake: " + pile.data.pile_id)
			for index: int in range(pile.data.ids.size()):
				var item: ItemDef = pile.data.items[pile.data.types[index]]
				var bounds: AABB = pile.transform * pile.data.poses[index] * AABB(-item.slot_footprint * 0.5, item.slot_footprint)
				if not interior.encloses(bounds):
					issues.append("Pile escapes room bounds: " + pile.data.pile_id)
	if required != definition.required_items or robots.size() != definition.collectible_count or lore.size() != definition.lore_count:
		issues.append("Content totals differ from required/optional manifest: %d / %d / %d" % [required, robots.size(), lore.size()])
	if supplies != slots or slots.size() != definition.destinations.size():
		issues.append("Delivery routes, supply counts and shelf capacity must agree per category")
	if floors.size() != 2:
		issues.append("Bunker must cover both floors")
	issues.sort()
	return issues
