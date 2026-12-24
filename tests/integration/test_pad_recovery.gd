extends GutTest
## Synthetic button events and Godot connection signals. No OS device required.
const MENU: PackedScene = preload("res://scenes/main/foundation.tscn")
const ROOM: PackedScene = preload("res://scenes/rooms/training_room.tscn")

func _button(device: int, index: JoyButton) -> InputEventJoypadButton:
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.device = device
	button.button_index = index
	button.pressed = true
	return button

func _mouse() -> InputEventMouseMotion:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(12, 0)
	return motion

func after_each() -> void:
	get_tree().paused = false
	Input.action_release(&"interact")
	InputDevices.observe(_mouse())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await wait_process_frames(2)

func test_room_inherits_menu_device_and_loses_only_the_last_active_pad() -> void:
	var shell: FoundationShell = MENU.instantiate() as FoundationShell
	add_child(shell)
	shell._input(_button(4, JOY_BUTTON_DPAD_DOWN))
	assert_eq(shell.device_label.text, shell.tr("UI_DEVICE_GAMEPAD"))
	shell.free()
	var room: TrainingRoom = ROOM.instantiate() as TrainingRoom
	add_child_autofree(room)
	assert_true(room.player.gamepad)
	assert_string_contains(room.prompt.text, "RT")
	room._input(_button(6, JOY_BUTTON_DPAD_LEFT))
	Input.joy_connection_changed.emit(4, false)
	assert_false(get_tree().paused)
	assert_true(room.player.gamepad)
	room.player.velocity = Vector3(2, -1, 1)
	Input.joy_connection_changed.emit(6, false)
	assert_true(get_tree().paused)
	assert_false(room.player.controls_enabled)
	assert_eq(room.player.velocity, Vector3.DOWN)
	assert_true(room.pause_menu.visible)
	assert_true((room.get_node("%Resume") as Button).has_focus())
	assert_eq((room.get_node("%Title") as Label).text, "GAME_PAD_LOST")
	assert_false(room.player.gamepad)
	assert_string_contains(room.prompt.text, GameplayBindings.caption(&"interact", false))
	Input.joy_connection_changed.emit(1, true)
	assert_true(get_tree().paused, "connection alone cannot resume gameplay")
	assert_false(room.player.gamepad)
	room._input(_button(1, JOY_BUTTON_START))
	assert_false(get_tree().paused)
	assert_true(room.player.gamepad)
	assert_true(room.player.controls_enabled)
	assert_eq((room.get_node("%Title") as Label).text, "GAME_PAUSED")
	room._input(_mouse())
	Input.joy_connection_changed.emit(1, false)
	assert_false(get_tree().paused, "mouse is active")

func test_disconnect_does_not_repeat_pickup_or_drop_held_items_on_resume() -> void:
	var room: TrainingRoom = ROOM.instantiate() as TrainingRoom
	add_child_autofree(room)
	var point: Vector3 = room.items[10].global_position
	room.player.controls_enabled = false
	room.player.global_position = point + Vector3(0, 0.3, 0.65) - room.player.camera.position
	room.player.camera.look_at(point)
	await wait_physics_frames(3)
	assert_true(room._pickup_record(room.items[0]))
	await wait_seconds(0.25)
	var trigger: InputEventJoypadMotion = InputEventJoypadMotion.new()
	trigger.device = 3
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 1.0
	room._input(trigger)
	Input.action_press(&"interact")
	Input.joy_connection_changed.emit(3, false)
	assert_true(get_tree().paused)
	assert_eq(room.model.inventory, [0])
	room._input(_button(5, JOY_BUTTON_B))
	room.player.controls_enabled = false
	assert_false(get_tree().paused)
	await wait_physics_frames(4)
	assert_eq(room.model.inventory, [0])
	Input.action_release(&"interact")
	await wait_physics_frames(2)
	Input.action_press(&"interact")
	await wait_physics_frames(3)
	assert_eq(room.model.inventory, [0, 10])
	assert_eq(room.model.conserved_count(), 30)

func test_disconnect_cancels_active_pad_rebinding_and_keeps_keyboard_capture() -> void:
	var shell: FoundationShell = MENU.instantiate() as FoundationShell
	add_child_autofree(shell)
	shell._input(_button(2, JOY_BUTTON_DPAD_UP))
	var launch: Button = shell.get_node("Margin/Layout/Body/Welcome/GameplaySettings") as Button
	launch.pressed.emit()
	var options: GameplayOptions = shell.get_node("OptionsOverlay") as GameplayOptions
	var bindings: Dictionary = Settings.snapshot().bindings
	var pad: Button = options._buttons[1]
	assert_true(pad.get_meta("pad"))
	pad.grab_focus()
	pad.pressed.emit()
	Input.joy_connection_changed.emit(7, false)
	assert_same(options._listening, pad)
	Input.joy_connection_changed.emit(2, false)
	assert_null(options._listening)
	assert_true(pad.has_focus())
	assert_eq(options._hint.text, "GAME_PAD_LOST")
	assert_eq(shell.device_label.text, shell.tr("UI_DEVICE_KEYBOARD"))
	assert_false(get_tree().paused)
	if Input.get_connected_joypads().is_empty():
		options._input(_mouse())
		pad.pressed.emit()
		assert_same(options._listening, pad)
		Input.joy_connection_changed.emit(3, false)
		assert_null(options._listening, "mouse-initiated capture ends when no pads remain")
	options._input(_button(1, JOY_BUTTON_DPAD_UP))
	var keyboard: Button = options._buttons[0]
	keyboard.pressed.emit()
	Input.joy_connection_changed.emit(1, false)
	assert_same(options._listening, keyboard)
	assert_eq(Settings.snapshot().bindings, bindings)
	options._close()
	await wait_process_frames(2)
	assert_true(launch.has_focus())
