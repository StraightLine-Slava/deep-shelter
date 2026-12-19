extends GutTest

const ROOM: PackedScene = preload("res://scenes/rooms/training_room.tscn")
var _room: TrainingRoom

func before_each() -> void:
	_room = ROOM.instantiate() as TrainingRoom
	add_child_autofree(_room)
	await wait_physics_frames(4)

func after_each() -> void:
	for action: StringName in FoundationBootstrap.INPUT_POLICY.required_actions:
		Input.action_release(action)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _aim(point: Vector3) -> void:
	_room.player.controls_enabled = false
	_room.player.global_position = point + Vector3(0, 0.3, 0.65) - _room.player.camera.position
	_room.player.camera.look_at(point)
	await wait_physics_frames(2)

func test_real_raycast_pickup_preview_wrong_shelf_and_place() -> void:
	assert_true(_room.initialized)
	var item: PileRecord = _room.items[0]
	await _aim(item.global_position)
	assert_same(_room.piles.record_for(_room.get("_target")), item)
	_room.interact()
	assert_eq(_room.model.inventory, [0])
	await wait_seconds(0.2)
	assert_eq(_room.hand.get_child_count(), 1)
	_room.place_into(_room.shelves[&"library"])
	assert_eq(_room.model.inventory, [0])
	assert_eq(_room.model.placed_count, 0)
	var shelf: ShelfView = _room.shelves[&"pantry"]
	await _aim(shelf.target_point())
	assert_not_null(_room.model.preview(&"pantry"))
	_room.place_into(shelf)
	await wait_seconds(0.2)
	assert_eq(_room.model.placed_count, 1)
	assert_true(_room.model.inventory.is_empty())
	assert_eq(_room.model.conserved_count(), 30)

func test_complete_authored_room_through_scene_transactions() -> void:
	var ids: Array[int] = _room.model.instances.keys()
	for id: int in ids:
		var item: PileRecord = _room.items[id]
		var definition: ItemDef = item.definition
		await _aim(item.global_position)
		_room.interact()
		assert_eq(_room.model.inventory, [id], "picked the targeted instance")
		for shelf: ShelfView in _room.shelves.values():
			if shelf.definition.accepts(definition):
				_room.place_into(shelf)
				break
	await wait_seconds(0.3)
	assert_eq(_room.model.placed_count, 30)
	assert_eq(_room.model.completed_sections, 3)
	assert_eq(GameState.session.stars, 3)
	assert_eq(_room.model.conserved_count(), 30)
	assert_true(_room.items.is_empty())
	assert_true(_room.model.inventory.is_empty())

func test_drop_creates_repickable_physics_body_without_changing_identity() -> void:
	await _aim(_room.items[0].global_position)
	_room.interact()
	await wait_seconds(0.2)
	_room.player.global_position = Vector3(3.5, 0, 3.4)
	_room.player.rotation = Vector3.ZERO
	_room.player.camera.rotation = Vector3.ZERO
	await wait_physics_frames(2)
	_room.drop_held()
	assert_true(_room.model.inventory.is_empty())
	assert_true(_room.items.has(0))
	assert_false(_room.items[0].body.freeze)
	await wait_physics_frames(10)
	await _aim(_room.items[0].global_position)
	_room.interact()
	assert_eq(_room.model.inventory, [0])
	assert_eq(_room.model.conserved_count(), 30)

func test_movement_accelerates_decelerates_and_jumps() -> void:
	await wait_physics_frames(10)
	Input.action_press(&"move_right")
	await wait_physics_frames(4)
	assert_gt(_room.player.velocity.x, 0.0)
	assert_lt(_room.player.velocity.x, _room.player.tuning.walk_speed)
	Input.action_release(&"move_right")
	await wait_physics_frames(1)
	assert_gt(_room.player.velocity.x, 0.0)
	await wait_physics_frames(20)
	assert_almost_eq(_room.player.velocity.x, 0.0, 0.001)
	Input.action_press(&"jump")
	await wait_physics_frames(2)
	Input.action_release(&"jump")
	assert_gt(_room.player.global_position.y, 0.01)

func test_crouch_cannot_stand_inside_low_beam() -> void:
	Input.action_press(&"crouch")
	await wait_physics_frames(2)
	_room.player.global_position = Vector3(4, 0.01, 1)
	await wait_physics_frames(2)
	Input.action_release(&"crouch")
	await wait_physics_frames(2)
	assert_almost_eq((_room.player.collision.shape as CapsuleShape3D).height, _room.player.tuning.crouch_height, 0.001)
	_room.player.global_position = Vector3(3, 0.01, 3.5)
	await wait_physics_frames(2)
	assert_almost_eq((_room.player.collision.shape as CapsuleShape3D).height, _room.player.tuning.standing_height, 0.001)

func test_step_up_climbs_authored_low_crate() -> void:
	_room.player.global_position = Vector3(-4, 0.01, 2.8)
	await wait_physics_frames(4)
	Input.action_press(&"move_forward")
	await wait_physics_frames(24)
	Input.action_release(&"move_forward")
	assert_gt(_room.player.global_position.y, 0.18)

func test_pause_freezes_player_and_settings_apply_to_camera() -> void:
	_room.set_paused(true)
	var position: Vector3 = _room.player.global_position
	Input.action_press(&"move_right")
	await wait_process_frames(3)
	assert_eq(_room.player.global_position, position)
	(_room.get_node("%Fov") as HSlider).value = 100.0
	assert_eq(_room.player.camera.fov, 100.0)
	_room.set_paused(false)
	assert_true(_room.player.controls_enabled)

func test_hold_sweeps_identical_items_and_places_the_stack() -> void:
	await _aim(_room.items[0].global_position)
	Input.action_press(&"interact")
	await wait_seconds(0.22)
	assert_eq(_room.model.inventory, [0])
	await _aim(_room.items[1].global_position)
	await wait_seconds(0.22)
	assert_eq(_room.model.inventory, [0], "hold cannot switch item type")
	await _aim(_room.items[10].global_position)
	await wait_seconds(0.22)
	assert_eq(_room.model.inventory, [0, 10])
	Input.action_release(&"interact")
	await _aim(_room.shelves[&"pantry"].target_point())
	Input.action_press(&"interact")
	await wait_seconds(0.35)
	Input.action_release(&"interact")
	assert_eq(_room.model.placed_count, 2)
	assert_true(_room.model.inventory.is_empty())

func test_inspection_rotates_item_without_rotating_camera() -> void:
	await _aim(_room.items[0].global_position)
	_room.interact()
	await wait_seconds(0.2)
	_room.player.controls_enabled = true
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	assert_true(_room.player.inspecting)
	var before: Vector3 = _room.player.camera.rotation
	var mouse: InputEventMouseMotion = InputEventMouseMotion.new()
	mouse.relative = Vector2(30, 10)
	Input.parse_input_event(mouse)
	Input.flush_buffered_events()
	await wait_process_frames(2)
	assert_eq(_room.player.camera.rotation, before)
	assert_gt(_room.hand.rotation.length(), 0.01)

func test_gamepad_soft_snap_reduces_angle_to_visible_item() -> void:
	var point: Vector3 = _room.items[0].global_position
	await _aim(point)
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_LEFT_SHOULDER
	button.pressed = true
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	_room.player.rotate_y(deg_to_rad(8.0))
	var direction: Vector3 = (point - _room.player.camera.global_position).normalized()
	var before: float = (-_room.player.camera.global_basis.z).angle_to(direction)
	await wait_physics_frames(12)
	var after: float = (-_room.player.camera.global_basis.z).angle_to(direction)
	assert_lt(after, before)

func test_idle_hud_returns_for_motion_and_pause() -> void:
	_room.player.velocity = Vector3.ZERO
	_room.feedback.hide()
	_room._update_idle_hud(_room.tuning.hud_idle_seconds + 1.0)
	assert_almost_eq(_room.hud.modulate.a, _room.tuning.hud_idle_opacity, 0.001)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(3.0, 0.0)
	_room._input(motion)
	assert_eq(_room.hud.modulate.a, 1.0)
	_room._update_idle_hud(_room.tuning.hud_idle_seconds + 1.0)
	_room.set_paused(true)
	assert_eq(_room.hud.modulate.a, 1.0)
	_room.set_paused(false)

func test_rebound_pause_cannot_intercept_menu_clicks() -> void:
	var before: UserPreferences = Settings.snapshot()
	var prefs: UserPreferences = Settings.snapshot()
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	assert_true(GameplayBindings.reassign(prefs.bindings, &"pause", false, click))
	assert_true(Settings.apply(prefs).is_empty())
	_room._input(click)
	assert_true(_room.pause_menu.visible)
	_room._input(click)
	assert_true(_room.pause_menu.visible, "Click belongs to a pause menu control")
	var cancel: InputEventJoypadButton = InputEventJoypadButton.new()
	cancel.button_index = JOY_BUTTON_B
	cancel.pressed = true
	_room._input(cancel)
	assert_false(_room.pause_menu.visible, "The fixed menu escape route remains available")
	Settings.apply(before)
