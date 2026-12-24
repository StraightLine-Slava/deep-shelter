class_name InputDeviceTracker
extends RefCounted

var active_pad: int = -1
var gamepad: bool:
	get:
		return active_pad >= 0
var _policy: InputPolicy

func _init(policy: InputPolicy) -> void:
	_policy = policy

func observe(event: InputEvent) -> bool:
	var was_gamepad: bool = gamepad
	if event is InputEventJoypadButton and event.pressed:
		active_pad = event.device
	elif event is InputEventJoypadMotion and absf(event.axis_value) >= _policy.device_switch_threshold:
		active_pad = event.device
	elif event is InputEventKey and event.pressed and not event.echo:
		active_pad = -1
	elif event is InputEventMouseButton and event.pressed:
		active_pad = -1
	elif event is InputEventMouseMotion and event.relative.length() >= _policy.mouse_switch_distance:
		active_pad = -1
	# Switching between pads changes which disconnect matters, but not the glyphs.
	return gamepad != was_gamepad

func remove_pad(device: int) -> bool:
	if not gamepad or active_pad != device:
		return false
	active_pad = -1
	return true

static func validate_actions(policy: InputPolicy) -> PackedStringArray:
	var issues: PackedStringArray = []
	for action: StringName in policy.required_actions:
		if not InputMap.has_action(action):
			issues.append("input: missing action %s" % action)
		elif InputMap.action_get_events(action).is_empty():
			issues.append("input: no bindings for %s" % action)
	return issues
