class_name InputDeviceTracker
extends RefCounted

var gamepad: bool = false
var _policy: InputPolicy

func _init(policy: InputPolicy) -> void:
	_policy = policy

func observe(event: InputEvent) -> bool:
	var next_gamepad: bool = gamepad
	if event is InputEventJoypadButton and event.pressed:
		next_gamepad = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) >= _policy.device_switch_threshold:
		next_gamepad = true
	elif event is InputEventKey and event.pressed:
		next_gamepad = false
	elif event is InputEventMouseButton and event.pressed:
		next_gamepad = false
	elif event is InputEventMouseMotion and event.relative.length() >= _policy.mouse_switch_distance:
		next_gamepad = false
	if next_gamepad == gamepad:
		return false
	gamepad = next_gamepad
	return true

static func validate_actions(policy: InputPolicy) -> PackedStringArray:
	var issues: PackedStringArray = []
	for action: StringName in policy.required_actions:
		if not InputMap.has_action(action):
			issues.append("input: missing action %s" % action)
		elif InputMap.action_get_events(action).is_empty():
			issues.append("input: no bindings for %s" % action)
	return issues
