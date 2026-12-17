class_name ProgressionTuning
extends Resource

@export var catalog: ProgressionCatalog
@export var shelf_groups: Dictionary[String, PackedStringArray] = {}
@export var terminal_position: Vector3 = Vector3(3.22, 1.22, -2.14)
@export var cart_position: Vector3 = Vector3(-2.7, 0, 2.0)
@export var chute_position: Vector3 = Vector3(2.5, 0, 2.2)
@export var cat_position: Vector3 = Vector3(-2.7, 0, -1.0)
@export var poster_position: Vector3 = Vector3(-3.87, 1.8, 0)
@export var cart_speed: float = 3.5
@export var cart_follow_distance: float = 1.25
@export var cart_step_height: float = 0.25
@export var cart_step_probe: float = 0.3
@export var cat_home_bounds: AABB = AABB()
@export var cat_speed: float = 1.5
@export var cat_stop_distance: float = 1.0
@export var scanner_duration: float = 3.0
@export var scanner_cooldown: float = 10.0
@export var scanner_max_extent: float = 0.65
@export var magnet_interval: float = 0.18
@export var chute_interval: float = 0.35
@export var chute_flight_seconds: float = 1.0
@export var chute_capacity: int = 80
@export var pipe_height: float = 2.9
@export var test_budget: int = 500
@export var radio_tracks: Array[AudioStream] = []

func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if catalog == null:
		errors.append("Missing progression catalog")
		return errors
	errors.append_array(catalog.validate())
	for value: float in [cart_speed, cart_follow_distance, cart_step_height, cart_step_probe, cat_speed, cat_stop_distance, scanner_duration, scanner_cooldown, scanner_max_extent, magnet_interval, chute_interval, chute_flight_seconds, pipe_height]:
		if not is_finite(value) or value <= 0.0:
			errors.append("Progression distances and timings must be finite and positive")
	if scanner_cooldown < scanner_duration or chute_capacity <= 0 or test_budget < 0:
		errors.append("Invalid scanner cooldown or storage/test capacity")
	for point: Vector3 in [terminal_position, cart_position, chute_position, cat_position, poster_position]:
		if not point.is_finite():
			errors.append("Invalid prop position")
	if not cat_home_bounds.position.is_finite() or not cat_home_bounds.size.is_finite() or cat_home_bounds.size.x < 0 or cat_home_bounds.size.y < 0 or cat_home_bounds.size.z < 0:
		errors.append("Invalid cat home bounds")
	var required: Array[StringName] = [&"capacity", &"sweep", &"speed", &"jump", &"label", &"magnet", &"compass", &"scanner", &"mixed", &"chute", &"cart", &"radio", &"lamps", &"poster", &"cat", &"flashlight", &"photo"]
	for upgrade: UpgradeDef in catalog.upgrades:
		required.erase(upgrade.id)
		if upgrade.id == &"radio" and radio_tracks.size() < upgrade.levels.size():
			errors.append("Every radio level requires a track")
	if not required.is_empty():
		errors.append("Playable room is missing required upgrades")
	for track: AudioStream in radio_tracks:
		if track == null:
			errors.append("Missing radio audio")
	return errors
