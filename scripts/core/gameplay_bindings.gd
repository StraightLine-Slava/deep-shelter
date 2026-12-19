class_name GameplayBindings
extends RefCounted
## Stable primitive codes in settings.cfg. UI actions always keep their defaults.
const POLICY: InputPolicy = preload("res://data/tuning/input_policy.tres")
const PAD_NAMES: Array[String] = ["A", "B", "X", "Y", "Back", "Guide", "Start", "L3", "R3", "LB", "RB", "↑", "↓", "←", "→"]
const AXES: Array[String] = ["LX", "LY", "RX", "RY", "LT", "RT"]

static func actions() -> Array[StringName]:
	var result: Array[StringName] = []
	for action: StringName in POLICY.required_actions:
		if not String(action).begins_with("ui_"):
			result.append(action)
	return result

static func is_pad(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion

static func code(event: InputEvent) -> String:
	if event is InputEventKey and event.physical_keycode != KEY_NONE:
		return "k%d" % event.physical_keycode
	if event is InputEventMouseButton:
		return "m%d" % event.button_index
	if event is InputEventJoypadButton:
		return "b%d" % event.button_index
	if event is InputEventJoypadMotion and absf(event.axis_value) >= 0.65:
		return "a%d" % (event.axis * 2 + int(event.axis_value > 0))
	return ""

static func decode(token: String) -> InputEvent:
	if token.length() < 2 or token.length() > 10:
		return null
	var number: int = token.substr(1).to_int()
	if str(number) != token.substr(1) or number < 0:
		return null
	match token[0]:
		"k":
			if number == KEY_NONE or number >= KEY_UNKNOWN or OS.get_keycode_string(number as Key).is_empty():
				return null
			var key: InputEventKey = InputEventKey.new()
			key.physical_keycode = number as Key
			return key
		"m":
			if number not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
				return null
			var mouse: InputEventMouseButton = InputEventMouseButton.new()
			mouse.button_index = number as MouseButton
			return mouse
		"b":
			if number >= JOY_BUTTON_MAX:
				return null
			var button: InputEventJoypadButton = InputEventJoypadButton.new()
			button.device = -1
			button.button_index = number as JoyButton
			return button
		"a":
			if (number >> 1) >= AXES.size() or number in [8, 10]:
				return null
			var stick: InputEventJoypadMotion = InputEventJoypadMotion.new()
			stick.device = -1
			stick.axis = (number >> 1) as JoyAxis
			stick.axis_value = 1.0 if number & 1 else -1.0
			return stick
	return null

static func identifier(action: StringName, pad: bool) -> String:
	return String(action) + ("/pad" if pad else "/key")

static func defaults() -> Dictionary:
	var result: Dictionary = {}
	for action: StringName in actions():
		var entry: Dictionary = ProjectSettings.get_setting("input/" + String(action))
		for event: InputEvent in entry.events:
			result[identifier(action, is_pad(event))] = code(event)
	return result

static func valid(changes: Dictionary) -> bool:
	if changes.is_empty():
		return true
	var combined: Dictionary = defaults()
	for key: Variant in changes:
		if not combined.has(key) or not changes[key] is String:
			return false
		var event: InputEvent = decode(changes[key])
		if event == null or is_pad(event) != String(key).ends_with("/pad"):
			return false
		combined[key] = changes[key]
	var assigned: Dictionary = {}
	for token: String in combined.values():
		if assigned.has(token):
			return false
		assigned[token] = true
	return true

static func reassign(changes: Dictionary, action: StringName, pad: bool, event: InputEvent) -> bool:
	var key: String = identifier(action, pad)
	var token: String = code(event)
	var base: Dictionary = defaults()
	if not base.has(key) or is_pad(event) != pad or decode(token) == null:
		return false
	var combined: Dictionary = base.duplicate()
	combined.merge(changes, true)
	var owner: Variant = combined.find_key(token)
	if owner != null:
		combined[owner] = combined[key]
	combined[key] = token
	if not valid(combined):
		return false
	changes.clear()
	for id: String in combined:
		if combined[id] != base[id]:
			changes[id] = combined[id]
	return true

static func apply(changes: Dictionary) -> void:
	var combined: Dictionary = defaults()
	combined.merge(changes, true)
	for action: StringName in actions():
		InputMap.action_erase_events(action)
		for pad: bool in [false, true]:
			InputMap.action_add_event(action, decode(combined[identifier(action, pad)]))

static func caption(action: StringName, pad: bool) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if is_pad(event) != pad:
			continue
		if event is InputEventKey:
			return OS.get_keycode_string(event.physical_keycode)
		if event is InputEventMouseButton:
			return TranslationServer.translate("MOUSE_%d" % event.button_index)
		if event is InputEventJoypadButton:
			return PAD_NAMES[event.button_index] if event.button_index < PAD_NAMES.size() else "P%d" % event.button_index
		if event is InputEventJoypadMotion:
			return AXES[event.axis] + ("" if event.axis >= 4 else ("+" if event.axis_value > 0 else "−"))
	return "?"
