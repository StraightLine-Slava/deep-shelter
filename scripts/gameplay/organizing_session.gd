class_name OrganizingSession
extends RefCounted

var definitions: Dictionary[StringName, ItemDef] = {}
var instances: Dictionary[int, StringName] = {}
var world: Dictionary[int, bool] = {}
var inventory: Array[int] = []
var sections: Dictionary[StringName, SectionState] = {}
var carry_capacity: int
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

func pickup(instance_id: int) -> InteractionResult:
	var result: InteractionResult = InteractionResult.new()
	if not world.has(instance_id):
		result.error = &"ITEM_UNAVAILABLE"
		return result
	var item: ItemDef = definitions[instances[instance_id]]
	if inventory.size() >= carry_capacity or inventory.size() >= item.max_stack:
		result.error = &"HANDS_FULL"
	elif not mixed_carry and not inventory.is_empty() and instances[inventory[0]] != item.id:
		result.error = &"IDENTICAL_ONLY"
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
	var state: SectionState = sections[section_id]
	var instance_id: int = inventory[0]
	var item_id: StringName = instances[instance_id]
	var candidate: Dictionary[StringName, int] = state.counts.duplicate()
	candidate[item_id] = candidate.get(item_id, 0) + 1
	var layout: SlotLayout = SlotAllocator.plan(state.definition, candidate, definitions)
	if not layout.is_valid():
		result.error = layout.error
		return result
	inventory.pop_front()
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
	var id: StringName = instances[inventory[0]]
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
	return count
