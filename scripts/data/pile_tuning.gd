class_name PileTuning
extends Resource

@export var cell_size: float = 1.0
@export var collider_radius: float = 5.0
@export var collider_capacity: int = 256
@export var binds_per_frame: int = 24
@export var scan_interval: float = 0.12
@export var scan_entries_per_frame: int = 192
@export var loose_capacity: int = 16
@export var settle_seconds: float = 0.18
@export var settle_distance: float = 0.06
@export var settle_limit: int = 12
@export var loose_timeout: float = 12.0

func validate() -> PackedStringArray:
	var issues: PackedStringArray = []
	for value: float in [cell_size, collider_radius, scan_interval, settle_seconds, settle_distance, loose_timeout]:
		if not is_finite(value) or value <= 0:
			issues.append("Pile distances and times must be finite and positive")
	if collider_capacity < 1 or binds_per_frame < 2 or scan_entries_per_frame < 1 or loose_capacity < 1 or settle_limit < 1:
		issues.append("Pile pool and update budgets must be positive; bind budget >= 2")
	return issues
