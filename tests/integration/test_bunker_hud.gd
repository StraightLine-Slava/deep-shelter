extends GutTest

var room: BunkerRoom
var overlay: BunkerHud
var original: UserPreferences

func before_each() -> void:
	room = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
	add_child_autofree(room)
	room.set_physics_process(false)
	room.player.set_physics_process(false)
	original = Settings.snapshot()
	overlay = room.overlay
	await wait_physics_frames(2)

func after_each() -> void:
	room.set_paused(false)
	Settings.apply(original)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(12, 0)
	InputDevices.observe(motion)
	await wait_process_frames(2)

func _sight(id: int) -> void:
	var collider: PileCollider = PileCollider.new()
	room.add_child(collider)
	collider.instance_id = id
	room._target = collider
	room._describe_target()
	room._target = null
	collider.free()

func test_stack_and_optional_find_prompts_use_actual_pickup_rules() -> void:
	var pantry: Array[int] = room.bunker.rooms[&"pantry"].instances.keys()
	var other: int = room.bunker.rooms[&"armory"].instances.keys()[0]
	assert_false(overlay._stack.visible)
	assert_false(overlay._buttons[&"inspect"].visible)
	assert_false(overlay._buttons[&"scanner"].visible)
	_sight(pantry[0])
	assert_eq(overlay._verb.text, tr("HUD_TAKE"))
	assert_same(overlay._image.texture, room.items[pantry[0]].definition.icon)
	assert_true(room.model.inventory.is_empty())
	assert_true(room._pickup_record(room.items[pantry[0]]))
	assert_true(overlay._buttons[&"drop"].visible)
	assert_string_contains(overlay._destination.text, tr("ROOM_PANTRY"))
	assert_eq(room.counter.text, "★ 1")
	_sight(other)
	assert_false(room.prompt.visible)
	assert_eq(overlay._detail.text, tr("IDENTICAL_ONLY"))
	room.model.carry_capacity = 1
	_sight(other)
	assert_eq(overlay._detail.text, tr("HUD_FULL"))
	var optional: int = room.bunker.optional_ids.keys()[0]
	_sight(optional)
	assert_eq(overlay._verb.text, tr("HUD_FIND"))
	assert_true(room._pickup_record(room.items[optional]))
	assert_eq(room.model.inventory, [pantry[0]])
	assert_eq(room.model.conserved_count(), 7752)
	room._distant_item = room.items[other].definition
	room._describe_target()
	assert_false(room.prompt.visible)
	assert_eq(overlay._detail.text, tr("HUD_NEAR"))

func test_mixed_preview_and_room_totals_follow_the_placement() -> void:
	var supply: int = room.bunker.rooms[&"armory"].instances.keys()[0]
	var food: int = room.bunker.rooms[&"pantry"].instances.keys()[0]
	var name_key: StringName = room.items[food].definition.display_name_key
	room.model.mixed_carry = true
	assert_true(room._pickup_record(room.items[supply]))
	var shelf: ShelfView = room.shelves[&"pantry_b_food_00"]
	room.player.position = room.bunker.room_defs[&"pantry"].origin + Vector3(-1.95, 0, -4.6)
	room.player.camera.look_at(shelf.target_point())
	room._update_room_context()
	room._update_target(0.0)
	assert_same(room._target, shelf)
	assert_false(room.prompt.visible)
	assert_eq(overlay._detail.text, tr("HUD_OTHER"))
	assert_true(room._pickup_record(room.items[food]))
	room._update_target(0.0)
	assert_eq(overlay._detail.text, tr(name_key))
	assert_eq(overlay._verb.text, tr("HUD_PLACE"))
	assert_true(room.prompt.visible)
	assert_eq(room.model.inventory, [supply, food])
	room.interact()
	room._update_target(0.0)
	assert_eq(room.model.inventory, [supply])
	assert_eq(overlay._room_count.text, "1 / 960")
	assert_eq(overlay._items.text, tr("HUD_ITEMS") % [1, 7680])
	assert_string_contains(room.target_text.text, "1 / 96")
	assert_false(room.prompt.visible)
	assert_eq(room.model.conserved_count(), 7752)
	room.player.position = Vector3.ZERO
	room._update_room_context()
	assert_false(overlay._room_count.visible)
	assert_false(overlay._bar.visible)
	assert_string_contains(overlay._destination.text, tr("ROOM_ARMORY"))

func test_maximum_text_and_input_changes_preserve_readable_actions() -> void:
	var prefs: UserPreferences = Settings.snapshot()
	prefs.ui_scale = 1.2
	prefs.language = "ru"
	prefs.high_contrast = true
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_P
	assert_true(GameplayBindings.reassign(prefs.bindings, &"interact", false, key))
	assert_true(Settings.apply(prefs).is_empty())
	key.pressed = true
	room._input(key)
	assert_eq(room.prompt.text, "P")
	assert_eq(room.prompt.get_theme_color("font_color"), Color.BLACK)
	assert_eq(room.counter.get_theme_color("font_color"), Color.WHITE)
	var id: int = room.bunker.rooms[&"armory"].instances.keys()[0]
	assert_true(room._pickup_record(room.items[id]))
	room.progression.levels[&"scanner"] = 1
	room._refresh_hud()
	assert_true(overlay._buttons[&"scanner"].visible)
	assert_true(room.activate_scanner())
	overlay.clock()
	assert_eq(overlay._captions[&"scanner"].text, tr("HUD_SECONDS") % ceili(room.scanner_cooldown))
	room.scanner_cooldown = 0
	overlay.clock()
	assert_eq(overlay._captions[&"scanner"].text, tr("BIND_SCANNER"))
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.pressed = true
	button.button_index = JOY_BUTTON_DPAD_DOWN
	room._input(button)
	assert_eq(room.prompt.text, "RT")
	assert_eq(overlay._keys[&"clipboard"].text, "Y")
	await wait_process_frames(5)
	var stack: Rect2 = overlay._stack.get_global_rect()
	for panel: PanelContainer in overlay._buttons.values():
		assert_false(stack.intersects(panel.get_global_rect()), panel.name)
		assert_true(room.hud.get_global_rect().encloses(panel.get_global_rect()))
	assert_true(room.hud.get_global_rect().encloses(room.counter.get_global_rect()))
	room.open_panel(&"clipboard")
	assert_false(overlay.is_visible_in_tree())
	assert_true(room.panel.is_visible_in_tree())
	room.close_panel()
	assert_true(overlay.is_visible_in_tree())
