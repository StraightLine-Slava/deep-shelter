@tool
class_name ProgressionCatalog
extends Resource

@export var economy: EconomyDef
@export var upgrades: Array[UpgradeDef] = []
@export var achievements: Array[AchievementDef] = []

func validate() -> PackedStringArray:
	if economy == null or not economy.validate().is_empty():
		return ["Missing/invalid economy"]
	var lookup: Dictionary[StringName, UpgradeDef] = {}
	for upgrade: UpgradeDef in upgrades:
		if upgrade == null or not upgrade.validate().is_empty() or lookup.has(upgrade.id):
			return ["Invalid/duplicate upgrade"]
		lookup[upgrade.id] = upgrade
	var visited: Dictionary[StringName, bool] = {}
	for pass_index: int in range(upgrades.size()):
		for upgrade: UpgradeDef in upgrades:
			var ready: bool = true
			for prerequisite: StringName in upgrade.prerequisites:
				if not lookup.has(prerequisite) or lookup[prerequisite].tier > upgrade.tier:
					return ["Missing prerequisite or backward tier dependency"]
				ready = ready and visited.has(prerequisite)
			if ready:
				visited[upgrade.id] = true
	if visited.size() != lookup.size():
		return ["Cyclic upgrade dependency"]
	var ids: Dictionary[StringName, bool] = {}
	for achievement: AchievementDef in achievements:
		if achievement == null or achievement.id.is_empty() or achievement.name_key.is_empty() or achievement.threshold <= 0 or ids.has(achievement.id):
			return ["Invalid/duplicate achievement"]
		if not ["placements", "sections", "shelves", "rooms", "categories", "purchases", "food", "books", "supplies", "chute", "cart", "scanner", "collectibles", "lore"].has(String(achievement.metric)):
			return ["Unknown achievement metric"]
		ids[achievement.id] = true
	return []
