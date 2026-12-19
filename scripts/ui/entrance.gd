class_name ShelterEntrance
extends Node3D
## The menu set is independent of the playable shelter and its item pools.
@export var drift_metres: float = 0.14
@export var cycle_seconds: float = 34.0
@onready var camera: Camera3D = $Camera
var _elapsed: float = 0.0
var _origin: Vector3
var _still: bool

func _ready() -> void:
	_origin = camera.position
	_changed()
	EventBus.settings_changed.connect(_changed)

func _changed() -> void:
	_still = not Settings.initialized or Settings.snapshot().motion_reduction
	if _still:
		camera.position = _origin

func _process(delta: float) -> void:
	if not _still:
		_elapsed = fmod(_elapsed + delta, cycle_seconds)
		var phase: float = _elapsed * TAU / cycle_seconds
		camera.position = _origin + Vector3(sin(phase), sin(phase * 2.0) * 0.16, 0.0) * drift_metres
