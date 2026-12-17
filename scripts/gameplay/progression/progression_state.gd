class_name ProgressionState
extends RefCounted
## Receipts observe committed organizing transactions. UI never grants rewards.
var catalog: ProgressionCatalog
var rooms: Dictionary[StringName, OrganizingSession] = {}
var shelf_groups: Dictionary[String, PackedStringArray] = {}
var total_items: int = 0
var stars: int = 0
var earned: int = 0
var spent: int = 0
var test_grant: int = 0
var levels: Dictionary[StringName, int] = {}
var discovered: Dictionary[StringName, bool] = {}
var collectibles: Dictionary[StringName, ItemDef] = {}
var lore: Dictionary[StringName, LoreEntry] = {}
var completed_categories: Dictionary[StringName, bool] = {}
var receipts: Dictionary[String, int] = {}
var placements: Dictionary[String, bool] = {}
var stats: Dictionary[StringName, int] = {}
var achievements: Dictionary[StringName, bool] = {}
var _upgrades: Dictionary[StringName, UpgradeDef] = {}
var _sealed: bool = false

func _init(data: ProgressionCatalog) -> void:
	assert(data != null and data.validate().is_empty())
	catalog = data
	for upgrade: UpgradeDef in catalog.upgrades:
		_upgrades[upgrade.id] = upgrade

func register_room(id: StringName, model: OrganizingSession, groups: Dictionary[String, PackedStringArray]) -> bool:
	if _sealed or id.is_empty() or rooms.has(id) or model == null or model.instances.is_empty():
		return false
	var assigned: Dictionary[StringName, bool] = {}
	for shelf: String in groups:
		if shelf.is_empty() or groups[shelf].is_empty():
			return false
		for section: String in groups[shelf]:
			if not model.sections.has(StringName(section)) or assigned.has(StringName(section)):
				return false
			assigned[StringName(section)] = true
	if assigned.size() != model.sections.size():
		return false
	rooms[id] = model
	for shelf: String in groups:
		shelf_groups["%s/%s" % [id, shelf]] = groups[shelf].duplicate()
	total_items += model.instances.size()
	return true

func record_pickup(room_id: StringName, id: int) -> bool:
	if not rooms.has(room_id) or not rooms[room_id].inventory.has(id):
		return false
	_sealed = true
	var model: OrganizingSession = rooms[room_id]
	var item: ItemDef = model.definitions[model.instances[id]]
	record_find(item)
	var category: StringName = item.category.id
	if not discovered.has(category):
		discovered[category] = true
		_add_stat(&"categories")
		_award("discover/" + category, catalog.economy.discovery_stars)
	return true

func record_placement(room_id: StringName, section: StringName, id: int) -> bool:
	if not rooms.has(room_id):
		return false
	var model: OrganizingSession = rooms[room_id]
	var key: String = "%s/%d" % [room_id, id]
	if placements.has(key) or not model.sections.has(section) or not model.sections[section].instances.has(id):
		return false
	_sealed = true
	placements[key] = true
	_add_stat(&"placements")
	var category: StringName = model.definitions[model.instances[id]].category.id
	var category_def: CategoryDef = model.definitions[model.instances[id]].category
	_add_stat(category if category_def.achievement_metric.is_empty() else category_def.achievement_metric)
	if placements.size() % catalog.economy.trickle_interval == 0:
		_award("trickle/%d" % placements.size(), catalog.economy.trickle_stars)
	if model.sections[section].complete:
		if _award("section/%s/%s" % [room_id, section], catalog.economy.section_stars):
			completed_categories[category] = true
			_add_stat(&"sections")
	for shelf: String in shelf_groups:
		if not shelf.begins_with(String(room_id) + "/"):
			continue
		var complete: bool = true
		for member: String in shelf_groups[shelf]:
			complete = complete and model.sections[StringName(member)].complete
		if complete and _award("shelf/" + shelf, catalog.economy.shelf_stars):
			_add_stat(&"shelves")
	if model.placed_count == model.instances.size() and model.completed_sections == model.sections.size() and _award("room/" + room_id, catalog.economy.room_stars):
		_add_stat(&"rooms")
	return true

func _award(key: String, amount: int) -> bool:
	if receipts.has(key):
		return false
	receipts[key] = amount
	stars += amount
	earned += amount
	return true

func _add_stat(metric: StringName, amount: int = 1) -> void:
	stats[metric] = stats.get(metric, 0) + amount
	for achievement: AchievementDef in catalog.achievements:
		if stats.get(achievement.metric, 0) >= achievement.threshold:
			achievements[achievement.id] = true

func record_utility(metric: StringName, amount: int = 1) -> void:
	if metric in [&"cart", &"chute", &"scanner"] and amount > 0:
		_add_stat(metric, amount)

func completion() -> float:
	return float(placements.size()) / maxf(1.0, float(total_items))

func tier() -> int:
	var result: int = 1
	for index: int in range(3):
		if completion() >= catalog.economy.tier_thresholds[index] or is_equal_approx(completion(), catalog.economy.tier_thresholds[index]):
			result = index + 1
	return result

func level(id: StringName) -> int:
	return levels.get(id, 0)

func effect(id: StringName) -> UpgradeEffect:
	return _upgrades[id].levels[level(id) - 1].effect if level(id) > 0 and _upgrades.has(id) else null

func purchase_error(id: StringName, expected_level: int) -> StringName:
	if not _upgrades.has(id):
		return &"UPGRADE_UNKNOWN"
	var upgrade: UpgradeDef = _upgrades[id]
	if expected_level != level(id):
		return &"UPGRADE_CHANGED"
	if level(id) >= upgrade.levels.size():
		return &"UPGRADE_MAXED"
	if tier() < upgrade.tier:
		return &"UPGRADE_TIER"
	for prerequisite: StringName in upgrade.prerequisites:
		if level(prerequisite) == 0:
			return &"UPGRADE_PREREQUISITE"
	if stars < upgrade.levels[level(id)].cost:
		return &"UPGRADE_FUNDS"
	return &""

func purchase(id: StringName, expected_level: int) -> StringName:
	var error: StringName = purchase_error(id, expected_level)
	if not error.is_empty():
		return error
	var cost: int = _upgrades[id].levels[expected_level].cost
	stars -= cost
	spent += cost
	levels[id] = expected_level + 1
	_add_stat(&"purchases")
	return &""

func grant_test_budget(amount: int) -> void:
	# Explicit lab control; excluded from earned rewards and pacing simulation.
	if test_grant == 0 and amount > 0:
		test_grant = amount
		stars += amount

func upgrade_definition(id: StringName) -> UpgradeDef:
	return _upgrades.get(id)

func record_find(item: ItemDef) -> void:
	if item.is_collectible and not collectibles.has(item.id):
		collectibles[item.id] = item
		_add_stat(&"collectibles")
	if item.lore != null and not lore.has(item.lore.id):
		lore[item.lore.id] = item.lore
		_add_stat(&"lore")
