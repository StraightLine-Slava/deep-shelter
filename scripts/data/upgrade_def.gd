@tool
class_name UpgradeDef
extends Resource

@export var id: StringName
@export var name_key: StringName
@export var description_key: StringName
@export_range(1, 3) var tier: int = 1
@export var prerequisites: Array[StringName] = []
@export var levels: Array[UpgradeLevel] = []

func validate() -> PackedStringArray:
	if id.is_empty() or name_key.is_empty() or description_key.is_empty() or tier < 1 or tier > 3 or levels.is_empty():
		return ["Invalid upgrade identity/tier/levels"]
	for level: UpgradeLevel in levels:
		if level == null or level.effect == null or level.cost <= 0:
			return ["Upgrade level requires positive cost and a typed effect"]
		if level.effect.kind < 0 or level.effect.kind >= UpgradeEffect.Kind.size() or not is_finite(level.effect.amount) or level.effect.amount <= 0.0:
			return ["Invalid upgrade effect"]
	return []
