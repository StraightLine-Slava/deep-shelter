class_name UserPreferences
extends Resource

@export_range(70.0, 110.0) var fov: float = 85.0
@export_range(0.01, 2.0) var mouse_sensitivity: float = 0.15
@export_range(0.1, 5.0) var gamepad_sensitivity: float = 1.0
@export var bindings: Dictionary = {}
@export var high_contrast: bool = false
@export var invert_y: bool = false
@export var head_bob: bool = true
@export var motion_reduction: bool = false
@export_range(0.75, 2.0) var ui_scale: float = 1.0
@export_enum("en", "ru") var language: String = "en"
@export_range(0.0, 1.0) var master_volume: float = 0.8
@export_range(0.0, 1.0) var music_volume: float = 0.65
@export_range(0.0, 1.0) var ambience_volume: float = 0.7
@export_range(0.0, 1.0) var sfx_volume: float = 0.8
@export_range(0.0, 1.0) var ui_volume: float = 0.7

@export_enum("low", "medium", "high", "ultra", "deck") var quality: String = "high"
@export var graphics_effects: bool = true
@export var msaa: bool = false
@export_range(0.0, 1.0) var sharpness: float = 0.2
@export var experimental_sdfgi: bool = false

func fields() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for property: Dictionary in get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(property.usage) & PROPERTY_USAGE_STORAGE:
			result.append(property)
	return result

func validate() -> PackedStringArray:
	var issues: PackedStringArray = []
	for property: Dictionary in fields():
		var value: Variant = get(property.name)
		if property.hint == PROPERTY_HINT_RANGE:
			var bounds: PackedStringArray = String(property.hint_string).split(",")
			var number: float = float(value)
			if not is_finite(number) or number < float(bounds[0]) or number > float(bounds[1]):
				issues.append("settings: %s is outside %s" % [property.name, property.hint_string])
		elif property.hint == PROPERTY_HINT_ENUM:
			if not String(property.hint_string).split(",").has(str(value)):
				issues.append("settings: invalid %s" % property.name)
	if not GameplayBindings.valid(bindings):
		issues.append("settings: invalid or conflicting input bindings")
	return issues
