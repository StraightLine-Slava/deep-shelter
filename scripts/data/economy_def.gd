@tool
class_name EconomyDef
extends Resource

@export var section_stars: int = 1
@export var shelf_stars: int = 2
@export var room_stars: int = 5
@export var discovery_stars: int = 1
@export var trickle_stars: int = 1
@export var trickle_interval: int = 100
@export var tier_thresholds: PackedFloat32Array = PackedFloat32Array([0.0, 0.25, 0.6])

func validate() -> PackedStringArray:
	if mini(mini(section_stars, shelf_stars), mini(room_stars, discovery_stars)) < 0 or trickle_stars < 0 or trickle_interval <= 0:
		return ["Invalid economy rewards"]
	if tier_thresholds.size() != 3 or not is_zero_approx(tier_thresholds[0]):
		return ["Economy requires three tier thresholds starting at zero"]
	for index: int in range(1, 3):
		if not is_finite(tier_thresholds[index]) or tier_thresholds[index] <= tier_thresholds[index - 1] or tier_thresholds[index] > 1.0:
			return ["Tier thresholds must increase within zero to one"]
	return []
