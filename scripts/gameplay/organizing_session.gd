class_name OrganizingSession
extends RefCounted

var definitions: Dictionary[StringName, ItemDef] = {}
var instances: Dictionary[int, StringName] = {}
var world: Dictionary[int, bool] = {}
var inventory: Array[int] = []
var storage: Dictionary[StringName, ItemStorage] = {}
var sections: Dictionary[StringName, SectionState] = {}
var carry_capacity: int
var category_carry: bool = false
var mixed_carry: bool = false
var placed_count: int = 0
var completed_sections: int = 0

func _init(capacity: int) -> void:
	carry_capacity = capacity

func register_item(instance_id: int, item: ItemDef) -> bool:
	if instance_id < 0 or item == null or instances.has(instance_id):
		return false
	if definitions.has(item.id) and definitions[item.id] != item:
		return false
	definitions[item.id] = item
	instances[instance_id] = item.id
	world[instance_id] = true
	return true

func register_section(definition: ShelfSectionDef) -> bool:
	if definition == null or not definition.validate().is_empty() or sections.has(definition.id):
		return false
	var state: SectionState = SectionState.new()
	state.definition = definition
	sections[definition.id] = state
	return true

func _can_stack(item: ItemDef) -> bool:
	if inventory.is_empty() or mixed_carry:
		return true
	var first: ItemDef = definitions[instances[inventory[0]]]
	return first.id == item.id or (category_carry and first.category.id == item.category.id)

func pickup_error(instance_id: int) -> StringName:
	if not world.has(instance_id):
		return &"ITEM_UNAVAILABLE"
	var item: ItemDef = definitions[instances[instance_id]]
	if inventory.size() >= carry_capacity or carried_type_count(item.id) >= item.max_stack:
		return &"HANDS_FULL"
	if not _can_stack(item):
		return &"DISPATCH_SAME" if category_carry else &"IDENTICAL_ONLY"
	return &""

func pickup(instance_id: int) -> InteractionResult:
	var result: InteractionResult = InteractionResult.new()
	result.error = pickup_error(instance_id)
	if not result.succeeded():
		return result
	world.erase(instance_id)
	inventory.append(instance_id)
	result.instance_id = instance_id
	return result

func place_next(section_id: StringName) -> InteractionResult:
	var result: InteractionResult = InteractionResult.new()
	if inventory.is_empty():
		result.error = &"EMPTY_HANDS"
		return result
	if not sections.has(section_id):
		result.error = &"INVALID_SECTION"
		return result
	var chosen: int = next_for_section(section_id)
	var source: Array[int] = [chosen]
	result = _place_id(source, section_id)
	if result.succeeded():
		inventory.erase(chosen)
	return result

func _place_id(source: Array[int], section_id: StringName) -> InteractionResult:
	var result: InteractionResult = InteractionResult.new()
	var state: SectionState = sections[section_id]
	var instance_id: int = source[0]
	var item_id: StringName = instances[instance_id]
	if state.complete and state.definition.accepts(definitions[item_id]):
		result.error = &"SHELF_FULL"
		return result
	var candidate: Dictionary[StringName, int] = state.counts.duplicate()
	candidate[item_id] = candidate.get(item_id, 0) + 1
	var layout: SlotLayout = SlotAllocator.plan(state.definition, candidate, definitions)
	if not layout.is_valid():
		result.error = layout.error
		return result
	source.pop_front()
	state.instances.append(instance_id)
	state.counts = candidate
	state.layout = layout
	placed_count += 1
	result.instance_id = instance_id
	if not state.complete and layout.occupied_cells == state.definition.capacity():
		state.complete = true
		completed_sections += 1
		result.section_completed = true
	return result

func preview(section_id: StringName) -> SlotPlacement:
	if inventory.is_empty() or not sections.has(section_id):
		return null
	var state: SectionState = sections[section_id]
	if state.complete:
		return null
	var id: StringName = instances[next_for_section(section_id)]
	var candidate: Dictionary[StringName, int] = state.counts.duplicate()
	var ordinal: int = candidate.get(id, 0)
	candidate[id] = ordinal + 1
	var layout: SlotLayout = SlotAllocator.plan(state.definition, candidate, definitions)
	if layout.is_valid():
		for slot: SlotPlacement in layout.slots:
			if slot.item_id == id and slot.ordinal == ordinal:
				return slot
	return null

func drop_all() -> Array[int]:
	var dropped: Array[int] = inventory.duplicate()
	for instance_id: int in dropped:
		world[instance_id] = true
	inventory.clear()
	return dropped

func conserved_count() -> int:
	var count: int = world.size() + inventory.size()
	for state: SectionState in sections.values():
		count += state.instances.size()
	for container: ItemStorage in storage.values():
		count += container.ids.size()
	return count

func register_storage(id: StringName, capacity: int) -> bool:
	if id.is_empty() or capacity <= 0 or storage.has(id):
		return false
	storage[id] = ItemStorage.new(capacity)
	return true

func store_inventory(id: StringName) -> int:
	if not storage.has(id):
		return 0
	var container: ItemStorage = storage[id]
	var count: int = mini(inventory.size(), container.capacity - container.ids.size())
	for index: int in range(count):
		container.ids.append(inventory.pop_front())
	return count

func retrieve_storage(id: StringName) -> int:
	if not storage.has(id):
		return 0
	var container: ItemStorage = storage[id]
	var retrieved: int = 0
	for instance_id: int in container.ids.duplicate():
		var item: ItemDef = definitions[instances[instance_id]]
		if inventory.size() >= carry_capacity:
			break
		if carried_type_count(item.id) >= item.max_stack:
			continue
		if not _can_stack(item):
			continue
		container.ids.erase(instance_id)
		inventory.append(instance_id)
		retrieved += 1
	return retrieved

func place_stored(id: StringName, section: StringName, instance_id: int) -> InteractionResult:
	var result: InteractionResult = InteractionResult.new()
	if not storage.has(id) or not storage[id].ids.has(instance_id) or not sections.has(section):
		result.error = &"ITEM_UNAVAILABLE"
		return result
	# Candidate order is private until successful placement; failure preserves storage.
	var candidate: Array[int] = [instance_id]
	result = _place_id(candidate, section)
	if result.succeeded():
		storage[id].ids.erase(instance_id)
	return result

func carried_type_count(item_id: StringName) -> int:
	var count: int = 0
	for instance_id: int in inventory:
		if instances[instance_id] == item_id:
			count += 1
	return count

func next_for_section(section_id: StringName) -> int:
	if inventory.is_empty() or not sections.has(section_id):
		return -1
	if mixed_carry or category_carry:
		for id: int in inventory:
			if _matches_section(section_id, id):
				return id
	return inventory[0]

func _matches_section(section_id: StringName, id: int) -> bool:
	return sections[section_id].definition.accepts(definitions[instances[id]])
