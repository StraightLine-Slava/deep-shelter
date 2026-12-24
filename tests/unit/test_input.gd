extends GutTest

const POLICY: InputPolicy = preload("res://data/tuning/input_policy.tres")

func test_all_semantic_actions_have_keyboard_and_controller_bindings() -> void:
	assert_true(InputDeviceTracker.validate_actions(POLICY).is_empty())
	for action: StringName in POLICY.required_actions:
		var keyboard: bool = false
		var controller: bool = false
		for event: InputEvent in InputMap.action_get_events(action):
			keyboard = keyboard or event is InputEventKey or event is InputEventMouseButton
			controller = controller or event is InputEventJoypadButton or event is InputEventJoypadMotion
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				assert_eq(event.device, -1, "%s supports any controller slot" % action)
		assert_true(keyboard, "%s has keyboard/mouse input" % action)
		assert_true(controller, "%s has controller input" % action)
		assert_between(InputMap.action_get_deadzone(action), 0.1, 0.3)

func test_rt_mouse_and_drop_buttons_resolve_to_correct_actions() -> void:
	var trigger: InputEventJoypadMotion = InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 1.0
	assert_true(InputMap.event_is_action(trigger, &"interact"))
	var mouse: InputEventMouseButton = InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	assert_true(InputMap.event_is_action(mouse, &"interact"))
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_B
	assert_true(InputMap.event_is_action(button, &"drop"))
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_F3
	assert_true(InputMap.event_is_action(key, &"debug_overlay"))
	key.physical_keycode = KEY_SHIFT
	assert_true(InputMap.event_is_action(key, &"sprint"))

func test_stick_deadzone_and_analog_strength_reach_input_map() -> void:
	var motion: InputEventJoypadMotion = InputEventJoypadMotion.new()
	motion.device = 4
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = 0.05
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	assert_eq(Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back"), Vector2.ZERO)
	motion = motion.duplicate() as InputEventJoypadMotion
	motion.axis_value = 0.8
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	assert_gt(Input.get_action_strength(&"move_right"), 0.5)
	motion = motion.duplicate() as InputEventJoypadMotion
	motion.axis_value = 0.0
	Input.parse_input_event(motion)
	Input.flush_buffered_events()

func test_device_switch_ignores_drift_and_released_buttons() -> void:
	var tracker: InputDeviceTracker = InputDeviceTracker.new(POLICY)
	var motion: InputEventJoypadMotion = InputEventJoypadMotion.new()
	motion.axis_value = 0.05
	assert_false(tracker.observe(motion))
	motion.axis_value = 0.8
	assert_true(tracker.observe(motion))
	assert_true(tracker.gamepad)
	var mouse: InputEventMouseMotion = InputEventMouseMotion.new()
	mouse.relative = Vector2(0.1, 0.1)
	assert_false(tracker.observe(mouse))
	var key: InputEventKey = InputEventKey.new()
	key.pressed = false
	assert_false(tracker.observe(key))
	key.pressed = true
	assert_true(tracker.observe(key))
	assert_false(tracker.gamepad)

func test_missing_action_is_reported_with_its_name() -> void:
	var policy: InputPolicy = InputPolicy.new()
	policy.required_actions = [&"missing_test_action"]
	assert_string_contains("\n".join(InputDeviceTracker.validate_actions(policy)), "missing_test_action")

func test_pad_handoff_ignores_releases_drift_and_keyboard_repeat() -> void:
	var tracker: InputDeviceTracker = InputDeviceTracker.new(POLICY)
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.device = 5
	button.pressed = true
	assert_true(tracker.observe(button))
	var stick: InputEventJoypadMotion = InputEventJoypadMotion.new()
	stick.device = 2
	stick.axis_value = POLICY.device_switch_threshold - 0.01
	assert_false(tracker.observe(stick))
	assert_eq(tracker.active_pad, 5)
	stick.axis_value = -POLICY.device_switch_threshold
	assert_false(tracker.observe(stick), "second pad uses the same prompts")
	assert_eq(tracker.active_pad, 2)
	button.pressed = false
	assert_false(tracker.observe(button))
	var key: InputEventKey = InputEventKey.new()
	key.pressed = true
	key.echo = true
	assert_false(tracker.observe(key))
	assert_false(tracker.remove_pad(5))
	assert_true(tracker.remove_pad(2))
	assert_false(tracker.remove_pad(2))
	assert_false(tracker.gamepad)
