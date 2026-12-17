@tool
class_name PileBakeSettings
extends Resource

@export var pile_id: StringName = &"pile"
@export var items: Array[ItemDef] = []
@export var type_sequence: PackedInt32Array = []
@export var weights: PackedFloat32Array = []
@export_range(1, 10000) var count: int = 100
@export var first_instance_id: int = 0
@export var seed_value: int = 1986
@export var area: Vector3 = Vector3(4, 4, 4)
@export var maximum_frames: int = 3600
@export var sleep_confirmation_frames: int = 30

func validate() -> PackedStringArray:
	var issues: PackedStringArray = []
	if pile_id.is_empty() or items.is_empty() or count < 1 or count > 10000 or first_instance_id < 0 or not area.is_finite() or area.x <= 0 or area.y <= 0 or area.z <= 0 or maximum_frames < 1 or sleep_confirmation_frames < 1:
		issues.append("Invalid pile bake settings")
	if not weights.is_empty() and weights.size() != items.size():
		issues.append("Mix weights must match item count")
	var total: float = 0.0
	for weight: float in weights:
		if not is_finite(weight) or weight < 0:
			issues.append("Mix weights must be finite and nonnegative")
		total += weight
	if not weights.is_empty() and total <= 0:
		issues.append("Mix must have positive weight")
	if not type_sequence.is_empty() and type_sequence.size() != count:
		issues.append("Explicit type sequence must match count")
	for type: int in type_sequence:
		if type < 0 or type >= items.size():
			issues.append("Explicit type index outside item mix")
	for item: ItemDef in items:
		if item == null or item.collision_shape == null or item.render_data == null:
			issues.append("Bake requires valid item collision/render resources")
	return issues
