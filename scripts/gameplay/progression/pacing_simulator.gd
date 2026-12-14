class_name PacingSimulator
extends RefCounted
## Deterministic estimate using real organizing/economy transactions, never rewards injected by time.

static func run(catalog: ProgressionCatalog, scenario: PacingScenario) -> Dictionary:
	var state: ProgressionState = ProgressionState.new(catalog)
	var definitions: Array[ItemDef] = []
	for index: int in range(scenario.categories):
		var category: CategoryDef = CategoryDef.new()
		category.id = StringName("category_%d" % index)
		var item: ItemDef = ItemDef.new()
		item.id = StringName("item_%d" % index)
		item.category = category
		item.slot_footprint = Vector3(0.1, 0.1, 0.1)
		item.max_stack = 120
		definitions.append(item)
	for room_index: int in range(scenario.room_count):
		var model: OrganizingSession = OrganizingSession.new(scenario.initial_capacity)
		var groups: Dictionary[String, PackedStringArray] = {}
		for section_index: int in range(scenario.sections_per_room):
			var section: ShelfSectionDef = ShelfSectionDef.new()
			section.id = StringName("section_%d" % section_index)
			section.accepted_category = definitions[section_index % definitions.size()].category
			section.grid_size = Vector3i(scenario.items_per_section, 1, 1)
			if not model.register_section(section):
				return {"error": "Invalid pacing transaction"}
			var shelf: String = "shelf_%d" % floori(float(section_index) / float(scenario.sections_per_shelf))
			var members: PackedStringArray = groups.get(shelf, PackedStringArray())
			members.append(String(section.id))
			groups[shelf] = members
			for local_id: int in range(scenario.items_per_section):
				model.register_item(section_index * scenario.items_per_section + local_id, definitions[section_index % definitions.size()])
		if not state.register_room(StringName("room_%d" % room_index), model, groups):
			return {"error": "Invalid pacing transaction"}
	var seconds: float = scenario.onboarding_seconds
	var at_ninety: float = 0.0
	var purchases: Array[Dictionary] = []
	var order: int = 0
	for room_id: StringName in state.rooms:
		var model: OrganizingSession = state.rooms[room_id]
		for id: int in model.instances:
			var capacity: float = float(scenario.initial_capacity) if state.effect(&"capacity") == null else state.effect(&"capacity").amount
			var search: float = scenario.search_seconds
			if state.level(&"sweep") > 0:
				search /= sqrt(capacity)
			if state.level(&"magnet") > 0:
				search /= 1.0 + state.effect(&"magnet").amount * scenario.magnet_search_factor
			if state.level(&"scanner") > 0:
				search *= scenario.scanner_search_factor
			var speed: float = 1.0 if state.effect(&"speed") == null else state.effect(&"speed").amount
			var trip_capacity: float = capacity if state.effect(&"cart") == null else state.effect(&"cart").amount
			seconds += search + scenario.pickup_seconds + scenario.place_seconds + scenario.round_trip_seconds / (speed * trip_capacity)
			if not model.pickup(id).succeeded():
				return {"error": "Invalid pacing transaction"}
			state.record_pickup(room_id, id)
			var section: StringName = StringName("section_%d" % floori(float(id) / float(scenario.items_per_section)))
			if not model.place_next(section).succeeded():
				return {"error": "Invalid pacing transaction"}
			state.record_placement(room_id, section, id)
			while order < scenario.purchase_order.size():
				var upgrade_id: StringName = scenario.purchase_order[order]
				if not state.purchase_error(upgrade_id, state.level(upgrade_id)).is_empty():
					break
				if not state.purchase(upgrade_id, state.level(upgrade_id)).is_empty():
					return {"error": "Invalid pacing transaction"}
				seconds += scenario.terminal_seconds
				purchases.append({"upgrade": upgrade_id, "level": state.level(upgrade_id), "minute": seconds / 60.0, "placed": state.placements.size(), "completion": state.completion()})
				order += 1
			if state.placements.size() == ceili(float(state.total_items) * 0.9):
				at_ninety = seconds / 60.0
		seconds += scenario.room_transition_seconds
	var previous: float = 0.0
	var max_gap: float = 0.0
	for purchase: Dictionary in purchases:
		if float(purchase.minute) <= at_ninety:
			max_gap = maxf(max_gap, float(purchase.minute) - previous)
			previous = float(purchase.minute)
	max_gap = maxf(max_gap, at_ninety - previous)
	return {"scenario": scenario.id, "items": state.total_items, "first_purchase_minute": purchases[0].minute if not purchases.is_empty() else -1.0, "max_gap_until_90_minutes": max_gap, "ninety_percent_minute": at_ninety, "purchases": purchases, "earned": state.earned, "spent": state.spent, "remaining": state.stars, "all_purchases": order == scenario.purchase_order.size()}
