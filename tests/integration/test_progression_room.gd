extends GutTest

const SCENE: PackedScene = preload("res://scenes/rooms/progression_room.tscn")
var room: ProgressionRoom

func before_each() -> void:
	get_tree().root.set_meta("automated_capture", true)
	room = SCENE.instantiate() as ProgressionRoom
	add_child_autofree(room)
	room.player.set_physics_process(false)
	room.set_physics_process(false)
	await wait_physics_frames(2)

func after_each() -> void:
	if room.panel.visible:
		room.close_panel()
	get_tree().root.remove_meta("automated_capture")
	# Flush deferred UI/cargo disposal before GUT audits detached nodes.
	await get_tree().process_frame
	await get_tree().process_frame

func _place(id: int) -> void:
	assert_true(room._pickup_record(room.items[id]))
	for shelf: ShelfView in room.shelves.values():
		if room.model.preview(shelf.definition.id) != null:
			room.place_into(shelf)
			return
	fail_test("No available section for picked item")

func _unlock() -> void:
	room.grant_test_stars()
	for id: int in range(36):
		_place(id)
	for upgrade: UpgradeDef in room.progression.catalog.upgrades:
		for level: int in range(upgrade.levels.size()):
			room.purchase_upgrade(upgrade.id, level)
			assert_eq(room.progression.level(upgrade.id), level + 1)

func test_sixty_items_complete_with_actual_rays_and_no_free_upgrades() -> void:
	assert_true(room.initialized)
	assert_eq(room.model.instances.size(), 60)
	assert_eq(room.model.sections.size(), 6)
	assert_false(room.tuning.sweep_enabled)
	assert_false(room.activate_scanner())
	room.open_panel(&"cart")
	assert_false(room.panel.visible)
	var ids: Array[int] = room.items.keys()
	ids.reverse()
	for id: int in ids:
		var point: Vector3 = room.items[id].global_position
		room.player.global_position = point + Vector3(0, 0.3, 0.65) - room.player.camera.position
		room.player.camera.look_at(point)
		room.piles.focus = room.player.global_position
		await wait_physics_frames(3)
		room._update_target(0.0)
		var record: PileRecord = room.piles.record_for(room._target)
		assert_not_null(record, "all authored items remain reachable")
		if record == null:
			return
		assert_eq(record.instance_id, id)
		room._sweep_id = &""
		room.interact()
		for shelf: ShelfView in room.shelves.values():
			if room.model.preview(shelf.definition.id) != null:
				room.place_into(shelf)
				break
	assert_eq(room.model.placed_count, 60)
	assert_eq(room.progression.earned, 20, "3 categories + 6 sections + 3 shelves × 2 + room × 5")
	assert_eq(room.progression.stats[&"shelves"], 3)
	assert_eq(room.atmosphere.stage, 3)
	assert_eq(room.model.conserved_count(), 60)
	assert_eq(room.items.size(), 0)
	assert_eq(room.model.inventory.size(), 0)

func test_purchases_apply_effects_without_compounding_and_ui_pauses() -> void:
	_unlock()
	assert_eq(room.model.carry_capacity, 20)
	assert_true(room.model.mixed_carry)
	assert_true(room.tuning.sweep_enabled)
	assert_almost_eq(room.player.tuning.walk_speed, room._base_player.walk_speed * 1.2, 0.001)
	assert_almost_eq(room.player.tuning.jump_velocity, room._base_player.jump_velocity * 1.25, 0.001)
	room.apply_upgrades()
	assert_almost_eq(room.player.tuning.walk_speed, room._base_player.walk_speed * 1.2, 0.001)
	assert_true(room.props.cart.visible)
	assert_true(room.props.cat.visible)
	assert_true(room.props.poster.visible)
	assert_true(room.photo_access)
	assert_eq(room.atmosphere._radio.stream, room.progression_tuning.radio_tracks[1])
	room._command(&"radio")
	assert_eq(room.atmosphere._radio.stream, room.atmosphere.profile.radio)
	room._command(&"lamps")
	assert_eq(room.atmosphere.lights[1].light_color, room._base_light_colors[1])
	room._command(&"poster")
	assert_false(room.props.poster.visible)
	room._command(&"flashlight")
	assert_true(room.props.flashlight.visible)
	assert_eq(room.props.flashlight.light_color, room.progression.effect(&"flashlight").color)
	room.open_panel(&"clipboard")
	assert_true(get_tree().paused)
	assert_true(room.panel.visible)
	assert_false(room.player.controls_enabled)
	room.close_panel()
	assert_false(get_tree().paused)
	assert_true(room.player.controls_enabled)

func test_cart_storage_scanner_compass_and_magnet_share_real_items() -> void:
	_unlock()
	room.player.position = Vector3(0, 0, 2.5)
	assert_true(room._pickup_record(room.items[40]))
	room._sweep_id = &""
	assert_true(room.magnet_pickup())
	assert_gt(room.model.inventory.size(), 1)
	room._update_compass()
	assert_true(room._arrow.visible)
	assert_false(room._compass_id.is_empty())
	assert_true(room.activate_scanner())
	assert_false(room.activate_scanner(), "cooldown rejects a second pulse")
	assert_gt(room._scanned_ids.size(), 0)
	var id: int = room._scanned_ids[0]
	var record: PileRecord = room.items[id]
	var batch: ItemBatch = record.batch.shared_pool.memberships[id]
	assert_eq(batch.custom[batch.indices[id]].b, 1.0)
	assert_not_null(batch.parts[0].material_overlay)
	assert_true(batch.parts[0].ignore_occlusion_culling)
	var carried: int = room.model.inventory.size()
	room._command(&"store_cart")
	assert_eq(room.model.storage[&"cart"].ids.size(), carried)
	assert_eq(room.model.inventory.size(), 0)
	room._command(&"retrieve_cart")
	assert_eq(room.model.inventory.size(), carried)
	assert_eq(room.model.conserved_count(), 60)
	room._physics_process(room.progression_tuning.scanner_duration + 0.1)
	assert_eq(batch.custom[batch.indices[id]].b, 0.0)
	assert_eq(room._scanned_ids.size(), 0)
	room.props.cart.position = Vector3(-2.5, 0, 2)
	room.player.position = Vector3(-2.5, 0, 3.1)
	room.player.rotation = Vector3.ZERO
	var before: Vector3 = room.props.cart.position
	var cat_before: Vector3 = room.props.cat.position
	room.props.pushing = true
	await wait_physics_frames(20)
	assert_gt(room.props.cart.position.distance_to(before), 0.05, "cart moves through CharacterBody collision handling")
	assert_gt(room.props.cat.position.distance_to(cat_before), 0.05, "unlocked cat follows the player")
	assert_eq(room.model.conserved_count(), 60)

func test_chute_requires_completed_category_and_preserves_unknown_items() -> void:
	room.grant_test_stars()
	var candidates: Array[int] = room.items.keys()
	for id: int in candidates:
		var category: StringName = room.items[id].definition.category.id
		if category != &"books" and room.model.placed_count < 36:
			_place(id)
	assert_eq(room.progression.tier(), 3)
	for upgrade: StringName in [&"capacity", &"mixed", &"chute"]:
		room.purchase_upgrade(upgrade, 0)
	room._command(&"build_chute")
	assert_true(room.props.chute.visible)
	var book: int = -1
	for id: int in room.items:
		if room.items[id].definition.category.id == &"books":
			book = id
			break
	assert_true(room._pickup_record(room.items[book]))
	room._command(&"store_chute")
	assert_false(room.advance_chute(), "unknown category remains in the input bin")
	assert_eq(room.model.storage[&"chute"].ids, [book])
	var count: int = 0
	candidates = room.items.keys()
	for id: int in candidates:
		if room.items[id].definition.category.id == &"books" and count < 9:
			_place(id)
			count += 1
	assert_true(room.progression.completed_categories.has(&"books"))
	var placed: int = room.model.placed_count
	assert_true(room.advance_chute())
	assert_false(room.advance_chute(), "empty chute cannot replay a delivery")
	assert_eq(room.model.placed_count, placed + 1)
	assert_eq(room.model.storage[&"chute"].ids.size(), 0)
	assert_eq(room.progression.stats[&"chute"], 1)
	assert_eq(room.model.conserved_count(), 60)

func test_physical_terminal_target_and_long_range_label_do_not_pick_from_afar() -> void:
	room.player.position = Vector3(3.15, 0, -0.7)
	room.player.camera.look_at(room.progression_tuning.terminal_position)
	await wait_physics_frames(2)
	room._update_target(0.0)
	assert_eq(room._utility_target, &"terminal")
	room.interact()
	assert_true(room.panel.visible)
	assert_eq(room.panel.mode, &"terminal")
	room.close_panel()
	room.grant_test_stars()
	room.purchase_upgrade(&"label", 0)
	var id: int = 0
	var pose: Transform3D = room.items[id].pose
	pose.origin = Vector3(-2.7, 0.8, -1.8)
	room.piles._move(pose, id)
	room.player.position = Vector3(-2.7, 0, 2.0)
	room.player.camera.look_at(pose.origin)
	await wait_physics_frames(3)
	room._update_target(0.0)
	assert_null(room._target, "label reader does not increase pickup reach")
	assert_true(room.target_text.text.contains(room.tr(room.items[id].definition.display_name_key)))
	room.interact()
	assert_eq(room.model.inventory.size(), 0)

func test_terminal_button_uses_expected_level_to_reject_double_activation() -> void:
	room.grant_test_stars()
	room.open_panel(&"terminal")
	var buy: Button = room.panel._rows.get_child(0) as Button
	assert_false(buy.disabled)
	buy.pressed.emit()
	assert_eq(room.progression.level(&"capacity"), 1)
	var remaining: int = room.progression.stars
	buy.pressed.emit()
	assert_eq(room.progression.level(&"capacity"), 1)
	assert_eq(room.progression.stars, remaining)

func test_photo_unlock_free_camera_and_return_preserve_the_run() -> void:
	room.set_paused(true)
	room.open_photo()
	assert_null(room.photo)
	assert_false(room._photo_button.visible)
	room.set_paused(false)
	_unlock()
	assert_true(room._pickup_record(room.items[40]))
	room.open_photo()
	assert_null(room.photo, "Photo mode requires the pause menu")
	var player_pose: Transform3D = room.player.global_transform
	var view: Transform3D = room.player.camera.global_transform
	var fov: float = room.player.camera.fov
	room._update_compass()
	var guides: Array[MeshInstance3D] = []
	for guide: MeshInstance3D in room._compass:
		if guide.visible:
			guides.append(guide)
	assert_false(guides.is_empty())
	var inventory: Array[int] = room.model.inventory.duplicate()
	var stars: int = room.progression.stars
	room.set_paused(true)
	room._photo_button.pressed.emit()
	var mode: PhotoMode = room.photo
	assert_not_null(mode)
	if mode == null:
		room.set_paused(false)
		return
	assert_eq(get_viewport().get_camera_3d(), mode.camera)
	assert_false(room.hud.is_visible_in_tree())
	assert_false((room.get_node("HUD") as CanvasLayer).visible)
	for guide: MeshInstance3D in guides:
		assert_false(guide.visible)
	assert_false(room.hand.visible)
	assert_eq(mode.camera.global_transform, view)
	mode._sliders["PHOTO_FOV"].value = 40.0
	mode._sliders["PHOTO_EV"].value = 0.5
	mode.filters.item_selected.emit(3)
	assert_eq(mode.camera.fov, 40.0)
	assert_eq(mode.grade.get_shader_parameter("preset"), 3)
	assert_eq(mode.grade.get_shader_parameter("ev"), 0.5)
	assert_eq(room.player.camera.fov, fov)
	mode.set_flying(true)
	assert_false(mode.panel.visible)
	mode._travel(Vector3(0, 0.1, 0))
	assert_gt(mode.camera.global_position.y, view.origin.y)
	mode._travel(Vector3.DOWN * 100.0)
	assert_gt(mode.camera.global_position.y, 0.0, "Walls and floors stop flight")
	mode._turn(Vector2(0.4, 5.0))
	assert_lt(absf(mode.camera.rotation.x), PI / 2.0)
	var drop: InputEventAction = InputEventAction.new()
	drop.action = &"drop"
	drop.pressed = true
	room._input(drop)
	assert_eq(room.model.inventory, inventory)
	var cancel: InputEventJoypadButton = InputEventJoypadButton.new()
	cancel.button_index = JOY_BUTTON_B
	cancel.pressed = true
	room._input(cancel)
	assert_true(mode.panel.visible)
	mode.reset()
	assert_eq(mode.camera.global_transform, view)
	assert_eq(mode.grade.get_shader_parameter("preset"), 0)
	assert_eq(mode.grade.get_shader_parameter("ev"), 0.0)
	room._input(cancel)
	assert_null(room.photo)
	assert_true(get_tree().paused)
	assert_true(room.pause_menu.is_visible_in_tree())
	assert_true(room.hand.visible)
	for guide: MeshInstance3D in guides:
		assert_true(guide.visible)
	assert_eq(get_viewport().get_camera_3d(), room.player.camera)
	assert_eq(room.player.global_transform, player_pose)
	assert_eq(room.player.camera.global_transform, view)
	assert_eq(room.progression.stars, stars)
	assert_eq(room.model.conserved_count(), 60)
	room.set_paused(false)
	assert_true(room.player.controls_enabled)

func test_photo_png_write_keeps_both_shots_in_one_second() -> void:
	var path: String = "user://photo-check-" + str(Time.get_ticks_usec())
	var image: Image = Image.create_empty(4, 2, false, Image.FORMAT_RGB8)
	image.fill(Color.RED)
	var first: String = PhotoMode.write_photo(image, path, "same")
	image.fill(Color.BLUE)
	var second: String = PhotoMode.write_photo(image, path, "same")
	assert_eq(first, path.path_join("same.png"))
	assert_eq(second, path.path_join("same-2.png"))
	assert_eq(Image.load_from_file(first).get_pixel(0, 0), Color.RED)
	assert_eq(Image.load_from_file(second).get_pixel(0, 0), Color.BLUE)
	assert_eq(DirAccess.remove_absolute(first), OK)
	assert_eq(DirAccess.remove_absolute(second), OK)
	assert_eq(DirAccess.remove_absolute(path), OK)

func test_photo_hints_follow_device_and_reassigned_cancel_during_flight() -> void:
	_unlock()
	var original: Dictionary = Settings.snapshot().bindings
	var changes: Dictionary = {}
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_B
	button.pressed = true
	assert_true(GameplayBindings.reassign(changes, &"jump", true, button))
	GameplayBindings.apply(changes)
	room.set_paused(true)
	room.open_photo()
	var mode: PhotoMode = room.photo
	assert_not_null(mode)
	if mode != null:
		var hint: Label = mode.controls.get_node("Hint") as Label
		var mouse: InputEventMouseMotion = InputEventMouseMotion.new()
		mouse.relative = Vector2(12, 0)
		room._input(mouse)
		var keyboard_hint: String = hint.text
		assert_true(keyboard_hint.contains(GameplayBindings.caption(&"interact", false)))
		var nav: InputEventJoypadButton = InputEventJoypadButton.new()
		nav.button_index = JOY_BUTTON_DPAD_DOWN
		nav.pressed = true
		room._input(nav)
		assert_ne(hint.text, keyboard_hint)
		assert_true(hint.text.contains("Start"))
		assert_true(hint.text.contains("B / R3"))
		assert_true(hint.text.contains("RT"))
		assert_true(room.player.gamepad)
		room._input(mouse)
		assert_eq(hint.text, keyboard_hint)
		mode.set_flying(true)
		room._input(button)
		assert_true(mode.flying, "Reassigned B must remain available for ascent")
		assert_true(room.prompt.text.contains("RT"))
		var pause: InputEventJoypadButton = InputEventJoypadButton.new()
		pause.button_index = JOY_BUTTON_START
		pause.pressed = true
		room._input(pause)
		assert_true(mode.panel.visible)
		room._input(button)
		assert_null(room.photo, "B still returns from the panel to pause")
	GameplayBindings.apply(original)
	room.set_paused(false)

func test_disconnect_preserves_clipboard_and_stops_camera_flight_without_closing() -> void:
	var nav: InputEventJoypadButton = InputEventJoypadButton.new()
	nav.device = 3
	nav.button_index = JOY_BUTTON_DPAD_DOWN
	nav.pressed = true
	room.open_panel(&"clipboard")
	room._input(nav)
	assert_true(room.player.gamepad)
	var focus: Control = get_viewport().gui_get_focus_owner()
	Input.joy_connection_changed.emit(3, false)
	assert_true(get_tree().paused)
	assert_true(room.panel.visible)
	assert_false(room.pause_menu.visible)
	assert_same(get_viewport().gui_get_focus_owner(), focus)
	assert_false(room.player.gamepad)
	room.close_panel()
	_unlock()
	room.set_paused(true)
	room.open_photo()
	var mode: PhotoMode = room.photo
	assert_not_null(mode)
	if mode != null:
		room._input(nav)
		mode.set_flying(true)
		var pose: Transform3D = mode.camera.global_transform
		Input.joy_connection_changed.emit(2, false)
		assert_true(mode.flying)
		Input.joy_connection_changed.emit(3, false)
		assert_false(mode.flying)
		assert_true(mode.panel.visible)
		assert_true((mode.controls.get_node("Fly") as Button).has_focus())
		assert_eq(mode.camera.global_transform, pose)
		assert_string_contains((mode.controls.get_node("Hint") as Label).text, GameplayBindings.caption(&"interact", false))
		assert_true(get_tree().paused)
		assert_same(room.photo, mode)
		mode.close()
	room.set_paused(false)
