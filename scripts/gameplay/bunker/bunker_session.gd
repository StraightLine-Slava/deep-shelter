class_name BunkerSession
extends RefCounted
## Room projections share SectionState references; global model owns all transactions.
var model: BunkerOrganizingSession
var progression: ProgressionState
var rooms: Dictionary[StringName, OrganizingSession] = {}
var room_defs: Dictionary[StringName, BunkerRoomDef] = {}
var optional_ids: Dictionary[int, bool] = {}
var ended: bool = false

func configure(global_model: BunkerOrganizingSession, definitions: Array[BunkerRoomDef], catalog: ProgressionCatalog, destinations: Dictionary[StringName, StringName] = {}) -> PackedStringArray:
	if model != null or global_model == null or catalog == null or not catalog.validate().is_empty():
		return ["Invalid or already configured bunker session"]
	var next_progression: ProgressionState = ProgressionState.new(catalog)
	var next_rooms: Dictionary[StringName, OrganizingSession] = {}
	var next_defs: Dictionary[StringName, BunkerRoomDef] = {}
	var item_rooms: Dictionary[int, StringName] = {}
	var section_rooms: Dictionary[StringName, StringName] = {}
	var optional: Dictionary[int, bool] = {}
	var seen: Dictionary[int, bool] = {}
	for definition: BunkerRoomDef in definitions:
		if definition == null or not definition.validate().is_empty() or next_rooms.has(definition.room.id):
			return ["Invalid or duplicate bunker room"]
		var view: OrganizingSession = OrganizingSession.new(global_model.carry_capacity)
		view.inventory = global_model.inventory
		view.definitions = global_model.definitions
		var authored_items: Dictionary[int, ItemDef] = definition.instance_definitions()
		for id: int in authored_items:
			var item: ItemDef = authored_items[id]
			if seen.has(id) or global_model.instances.get(id, &"") != item.id:
				return ["Missing/duplicate global item identity"]
			seen[id] = true
			if item.is_collectible or item.lore != null:
				optional[id] = true
			else:
				item_rooms[id] = definition.room.id if destinations.is_empty() else destinations.get(item.category.id, &"")
		for section: ShelfSectionDef in definition.room.sections:
			if section_rooms.has(section.id) or not global_model.sections.has(section.id):
				return ["Missing/duplicate global section identity"]
			section_rooms[section.id] = definition.room.id
			view.sections[section.id] = global_model.sections[section.id]
		next_rooms[definition.room.id] = view
		next_defs[definition.room.id] = definition
	if seen.size() != global_model.instances.size() or section_rooms.size() != global_model.sections.size():
		return ["Every global item and section must belong to exactly one room"]
	# A room's progress counts its deliveries, independently of the spawn piles.
	for id: int in item_rooms:
		var target: StringName = item_rooms[id]
		if not next_rooms.has(target):
			return ["Missing delivery room for item %d" % id]
		next_rooms[target].instances[id] = global_model.instances[id]
	for definition: BunkerRoomDef in definitions:
		var target: StringName = definition.room.id
		if not next_progression.register_room(target, next_rooms[target], definition.shelf_groups):
			return ["Invalid room reward grouping"]
	if not global_model.register_storage(&"archive", maxi(1, optional.size())):
		return ["Archive identity already reserved"]
	global_model.category_carry = not destinations.is_empty()
	global_model.item_rooms = item_rooms
	global_model.section_rooms = section_rooms
	model = global_model
	progression = next_progression
	rooms = next_rooms
	room_defs = next_defs
	optional_ids = optional
	return []

func record_pickup(id: int) -> bool:
	return progression.record_pickup(model.item_rooms[id], id) if model.item_rooms.has(id) else false

func record_placement(section: StringName, id: int) -> bool:
	if not model.section_rooms.has(section) or model.item_rooms.get(id, &"") != model.section_rooms[section] or not model.sections[section].instances.has(id):
		return false
	var room_id: StringName = model.section_rooms[section]
	var view: OrganizingSession = rooms[room_id]
	view.placed_count = 0
	view.completed_sections = 0
	for state: SectionState in view.sections.values():
		view.placed_count += state.instances.size()
		view.completed_sections += int(state.complete)
	return progression.record_placement(room_id, section, id)

func discover_optional(id: int) -> bool:
	if not optional_ids.has(id) or not model.archive_world_item(id):
		return false
	progression.record_find(model.definitions[model.instances[id]])
	return true

func vault_unlocked() -> bool:
	return progression != null and progression.total_items > 0 and progression.placements.size() == progression.total_items

func enter_daylight() -> bool:
	if ended or not vault_unlocked():
		return false
	ended = true
	return true
