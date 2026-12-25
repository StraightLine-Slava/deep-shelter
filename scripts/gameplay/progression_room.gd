class_name ProgressionRoom
extends PantryRoom

@export var progression_tuning: ProgressionTuning
var progression: ProgressionState
var props: ProgressionProps
var panel: ProgressionPanel
var scanner_remaining: float = 0.0
var scanner_cooldown: float = 0.0
var photo_access: bool = false
var photo: PhotoMode
var _photo_button: Button
var _hidden_guides: Array[MeshInstance3D] = []
var _scanned_ids: Array[int] = []
var _base_player: PlayerTuning
var _utility_target: StringName = &""
var _distant_item: ItemDef
var chute_storage_id: StringName = &"chute"
var _chute_elapsed: float = 0.0
var _chute_flight: bool = false
var _compass_id: StringName = &""
var _arrow: Label
var _radio_choice: int = 0
var _lamp_choice: int = 0
var _base_light_colors: Array[Color] = []

func _enter_tree() -> void:
	super._enter_tree()
	tuning = tuning.duplicate() as InteractionTuning
	tuning.sweep_enabled = false

func _ready() -> void:
	super._ready()
	if not initialized:
		return
	if progression_tuning == null or not progression_tuning.validate().is_empty():
		initialized = false
		player.controls_enabled = false
		feedback.text = tr("UI_FAILED")
		push_error("Invalid progression tuning")
		return
	var registered: bool = _configure_progression()
	var cart_registered: bool = model.register_storage(&"cart", int(progression.upgrade_definition(&"cart").levels[0].effect.amount))
	var chute_registered: bool = model.register_storage(chute_storage_id, progression_tuning.chute_capacity)
	if not registered or not cart_registered or not chute_registered:
		initialized = false
		player.controls_enabled = false
		feedback.text = tr("UI_FAILED")
		push_error("Invalid progression room/storage layout")
		return
	_base_player = player.tuning.duplicate() as PlayerTuning
	player.tuning = player.tuning.duplicate() as PlayerTuning
	props = ProgressionProps.new()
	add_child(props)
	props.configure(progression_tuning, player)
	for light: Light3D in atmosphere.lights:
		_base_light_colors.append(light.light_color)
	panel = ProgressionPanel.new()
	hud.add_child(panel)
	panel.configure(progression)
	panel.purchase_requested.connect(purchase_upgrade)
	panel.command_requested.connect(_command)
	panel.closed.connect(close_panel)
	_photo_button = Button.new()
	_photo_button.text = "PHOTO_TITLE"
	_photo_button.hide()
	_normal_options.add_child(_photo_button)
	_normal_options.move_child(_photo_button, 2)
	_photo_button.pressed.connect(open_photo)
	_arrow = Label.new()
	hud.add_child(_arrow)
	_arrow.position = Vector2(32, 100)
	_arrow.hide()
	if OS.is_debug_build():
		var budget: Button = Button.new()
		budget.text = "TEST_BUDGET"
		_graphics.add_child(budget)
		budget.pressed.connect(grant_test_stars)
	_refresh_hud()

func open_photo() -> void:
	if photo != null or not photo_access or not pause_menu.is_visible_in_tree() or not _normal_options.visible or has_node("OptionsOverlay"):
		return
	photo = preload("res://scenes/ui/photo_mode.tscn").instantiate() as PhotoMode
	add_child(photo)
	photo.closed.connect(_leave_photo)
	($HUD as CanvasLayer).hide()
	hand.hide()
	for guide: MeshInstance3D in _compass:
		if guide.visible:
			guide.hide()
			_hidden_guides.append(guide)
	_ghost.hide()
	piles.set_hovered(-1)
	_show_scan_marks(false)
	photo.open(player.camera, _preferences, InputDevices.gamepad)

func _show_scan_marks(enabled: bool) -> void:
	for id: int in _scanned_ids:
		if items.has(id):
			_set_scan(items[id], enabled)

func _leave_photo() -> void:
	photo = null
	_show_scan_marks(true)
	hand.show()
	for guide: MeshInstance3D in _hidden_guides:
		if is_instance_valid(guide):
			guide.show()
	_hidden_guides.clear()
	($HUD as CanvasLayer).show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_photo_button.grab_focus()

func _device_changed(pad: bool) -> void:
	super._device_changed(pad)
	if photo != null:
		photo.refresh_hint(pad)

func _pad_lost() -> void:
	super._pad_lost()
	# Leave composition and exposure intact. A pending shutter owns panel visibility.
	if photo != null and photo.flying and not photo.busy:
		photo.set_flying(false)

func _handle_input(event: InputEvent) -> void:
	if photo != null:
		if not photo.flying and _menu_owns(event):
			return
		photo.handle(event)
		return
	if panel != null and panel.visible:
		if _menu_owns(event):
			return
		if event.is_action_pressed(&"pause") or event.is_action_pressed(&"clipboard") or event.is_action_pressed(&"ui_cancel"):
			close_panel()
			get_viewport().set_input_as_handled()
		return
	if initialized and not pause_menu.visible:
		if event.is_action_pressed(&"clipboard"):
			open_panel(&"clipboard")
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed(&"scanner"):
			activate_scanner()
		if event.is_action_pressed(&"flashlight") and props != null:
			props.flashlight.visible = not props.flashlight.visible
	super._handle_input(event)

func _physics_process(delta: float) -> void:
	if panel != null and panel.visible:
		return
	super._physics_process(delta)
	if progression == null or get_tree().paused:
		return
	scanner_cooldown = maxf(0.0, scanner_cooldown - delta)
	if scanner_remaining > 0.0:
		scanner_remaining = maxf(0.0, scanner_remaining - delta)
		if scanner_remaining == 0.0:
			_clear_scanner()
	if progression.level(&"magnet") > 0 and Input.is_action_pressed(&"interact") and _next_action <= 0.0 and not player.inspecting and not _repeat_blocked:
		magnet_pickup()
	_chute_elapsed += delta
	if _has_active_chute() and _chute_elapsed >= progression_tuning.chute_interval:
		_chute_elapsed = 0.0
		advance_chute()
	_update_compass()

func _resolve_target(delta: float) -> void:
	super._resolve_target(delta)
	_distant_item = null
	_utility_target = &""
	if props == null or player.inspecting:
		return
	var from: Vector3 = player.camera.global_position
	var hit: Dictionary = _ray(from, from - player.camera.global_basis.z * tuning.reach)
	if not hit.is_empty() and (hit.collider as Node).has_meta("progression_action"):
		_utility_target = StringName((hit.collider as Node).get_meta("progression_action"))
		_target = null
		_ghost.hide()
	elif _target == null and progression.level(&"label") > 0:
		var to: Vector3 = from - player.camera.global_basis.z * progression.effect(&"label").amount
		if piles.prepare_ray(from, to):
			var distant: Dictionary = _ray(from, to)
			var item: PileRecord = piles.record_for(distant.get("collider"))
			if item != null:
				_distant_item = item.definition

func _describe_target() -> void:
	if not _utility_target.is_empty():
		target_text.text = tr("USE_" + String(_utility_target).to_upper()).get_slice(" · ", 0) + " · " + GameplayBindings.caption(&"interact", InputDevices.gamepad)
	elif _distant_item != null:
		target_text.text = "%s %s · %s" % [_distant_item.category.symbol(), tr(_distant_item.display_name_key), tr(_distant_item.category.name_key)]
	else:
		super._describe_target()

func interact() -> void:
	if not _utility_target.is_empty():
		open_panel(_utility_target)
		_repeat_blocked = true
		return
	super.interact()

func _pickup_record(item: PileRecord) -> bool:
	var id: int = item.instance_id
	if not super._pickup_record(item):
		return false
	if progression != null:
		_record_pickup(id)
		_refresh_hud()
	return true

func _complete_placement(result: InteractionResult, shelf: ShelfView, origin: Transform3D) -> void:
	super._complete_placement(result, shelf, origin)
	if progression != null:
		_record_placement(shelf.definition.id, result.instance_id)
		_refresh_hud()

func _animate_placement(flying: Node3D, destination: Transform3D, shelf: ShelfView, id: int) -> void:
	if not _chute_flight:
		super._animate_placement(flying, destination, shelf, id)
		return
	var height: float = props.chute.global_position.y + progression_tuning.pipe_height
	var tween: Tween = create_tween()
	tween.set_meta("chute_flight", true)
	var duration: float = progression_tuning.chute_flight_seconds / 3.0
	tween.tween_property(flying, "global_position", Vector3(flying.global_position.x, height, flying.global_position.z), duration)
	tween.tween_property(flying, "global_position", Vector3(shelf.target_point().x, height, shelf.target_point().z), duration)
	tween.tween_property(flying, "global_transform", destination, duration)
	tween.tween_callback(func() -> void:
		flying.queue_free()
		shelf.reveal(id, _preferences.motion_reduction)
		_puff(destination.origin)
	)

func purchase_upgrade(id: StringName, expected_level: int) -> void:
	var error: StringName = progression.purchase(id, expected_level)
	if not error.is_empty():
		_message(String(error))
	else:
		apply_upgrades(id)
		AudioDirector.play_feedback(true)
	_refresh_panel()
	_refresh_hud()

func apply_upgrades(changed: StringName = &"") -> void:
	model.carry_capacity = int(progression.effect(&"capacity").amount) if progression.level(&"capacity") > 0 else tuning.carry_capacity
	model.mixed_carry = progression.level(&"mixed") > 0
	tuning.sweep_enabled = progression.level(&"sweep") > 0
	var speed: float = progression.effect(&"speed").amount if progression.level(&"speed") > 0 else 1.0
	player.tuning.walk_speed = _base_player.walk_speed * speed
	player.tuning.sprint_speed = _base_player.sprint_speed * speed
	player.tuning.jump_velocity = _base_player.jump_velocity * (progression.effect(&"jump").amount if progression.level(&"jump") > 0 else 1.0)
	props.set_cart_available(progression.level(&"cart") > 0)
	if progression.level(&"cart") > 0:
		model.storage[&"cart"].capacity = int(progression.effect(&"cart").amount)
	if changed in [&"", &"poster"]:
		props.poster.visible = progression.level(&"poster") > 0
	if changed in [&"", &"cat"]:
		props.cat.visible = progression.level(&"cat") > 0
	if progression.level(&"flashlight") > 0:
		props.flashlight.light_color = progression.effect(&"flashlight").color
	photo_access = progression.level(&"photo") > 0
	_photo_button.visible = photo_access
	if progression.level(&"lamps") > 0 and changed in [&"", &"lamps"]:
		_lamp_choice = progression.level(&"lamps")
		_apply_lamp_theme()
	if progression.level(&"radio") > 0 and changed in [&"", &"radio"]:
		_radio_choice = progression.level(&"radio")
		_apply_radio()
	_rebuild_held()

func open_panel(mode: StringName) -> void:
	if panel == null:
		return
	if mode == &"cart" and progression.level(&"cart") == 0:
		return
	if mode == &"chute" and (progression.level(&"chute") == 0 or not props.chute.visible):
		return
	set_paused(true)
	pause_menu.hide()
	panel.mode = mode
	_refresh_panel()

func close_panel() -> void:
	panel.hide()
	set_paused(false)
	_repeat_blocked = true

func _refresh_panel() -> void:
	if panel == null:
		return
	panel.chute_built = props.chute.visible
	panel.pushing = props.pushing
	panel.cart_count = model.storage[&"cart"].ids.size()
	panel.chute_count = model.storage[chute_storage_id].ids.size()
	if get_tree().paused and not pause_menu.visible:
		panel.show_mode(panel.mode)

func _command(action: StringName) -> void:
	if String(action).ends_with("cart") and progression.level(&"cart") == 0:
		return
	if String(action).ends_with("chute") and progression.level(&"chute") == 0:
		return
	if action in [&"radio", &"lamps", &"poster", &"cat", &"flashlight"] and progression.level(action) == 0:
		return
	match action:
		&"store_cart", &"store_chute":
			var store: StringName = &"cart" if action == &"store_cart" else chute_storage_id
			var count: int = model.store_inventory(store)
			AudioDirector.play_feedback(count > 0)
			if store == &"cart":
				progression.record_utility(&"cart", count)
			player.inspecting = false
			_rebuild_held()
		&"retrieve_cart", &"retrieve_chute":
			var retrieved: int = model.retrieve_storage(&"cart" if action == &"retrieve_cart" else chute_storage_id)
			AudioDirector.play_feedback(retrieved > 0)
			_rebuild_held()
		&"push_cart":
			props.pushing = not props.pushing
			close_panel()
		&"build_chute":
			if progression.level(&"chute") > 0 and not props.chute.visible:
				var shape: BoxShape3D = BoxShape3D.new()
				shape.size = Vector3(0.7, 1.08, 0.65)
				var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
				query.shape = shape
				query.transform.origin = props.chute.global_position + Vector3(0, 0.56, 0)
				query.collision_mask = 5
				if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
					props.build_chute()
					for shelf: ShelfView in _chute_shelves():
						props.connect_pipe(shelf.target_point())
				else:
					_message("BUILD_BLOCKED")
		&"radio":
			_radio_choice = (_radio_choice + 1) % (progression.level(&"radio") + 1)
			_apply_radio()
		&"lamps":
			_lamp_choice = (_lamp_choice + 1) % (progression.level(&"lamps") + 1)
			_apply_lamp_theme()
		&"poster":
			props.poster.visible = not props.poster.visible
		&"cat":
			props.cat.visible = not props.cat.visible
		&"flashlight":
			props.flashlight.visible = not props.flashlight.visible
	_refresh_panel()
	_refresh_hud()

func _apply_lamp_theme() -> void:
	for index: int in range(atmosphere.lights.size()):
		atmosphere.lights[index].light_color = _base_light_colors[index] if _lamp_choice == 0 else progression.upgrade_definition(&"lamps").levels[_lamp_choice - 1].effect.color

func _apply_radio() -> void:
	var audio: AudioStream = atmosphere.profile.radio if _radio_choice == 0 else progression_tuning.radio_tracks[_radio_choice - 1]
	atmosphere._radio.stream = audio
	if DisplayServer.get_name() != "headless":
		atmosphere._radio.play()

func magnet_pickup() -> bool:
	if progression.level(&"magnet") == 0 or model.inventory.is_empty() or model.inventory.size() >= model.carry_capacity:
		return false
	var type: StringName = _sweep_id if not _sweep_id.is_empty() else model.instances[model.inventory[0]]
	var radius: float = progression.effect(&"magnet").amount
	var candidates: Array[int] = piles.spatial.query(player.global_position, radius)
	for body: WorldItem in piles.loose_pool:
		if body.instance_id >= 0 and body.global_position.distance_to(player.global_position) <= radius:
			candidates.append(body.instance_id)
	candidates.sort_custom(func(a: int, b: int) -> bool: return items[a].global_position.distance_squared_to(player.global_position) < items[b].global_position.distance_squared_to(player.global_position))
	for id: int in candidates:
		var record: PileRecord = items[id]
		if record.definition.id == type and _ray(player.camera.global_position, record.global_position, 1).is_empty():
			if _pickup_record(record):
				_next_action = progression_tuning.magnet_interval
				return true
	return false

func activate_scanner() -> bool:
	if progression == null or progression.level(&"scanner") == 0 or scanner_cooldown > 0.0:
		return false
	_scan_nearby()
	scanner_remaining = progression_tuning.scanner_duration
	scanner_cooldown = progression_tuning.scanner_cooldown
	progression.record_utility(&"scanner")
	AudioDirector.play_feedback(true)
	return true

func _scan_nearby() -> void:
	_clear_scanner()
	var radius: float = progression.effect(&"scanner").amount
	var nearby: Array[int] = piles.spatial.query(player.global_position, radius)
	for body: WorldItem in piles.loose_pool:
		if body.instance_id >= 0:
			nearby.append(body.instance_id)
	for id: int in nearby:
		var record: PileRecord = items[id]
		if record.global_position.distance_to(player.global_position) <= radius and record.definition.slot_footprint.length() <= progression_tuning.scanner_max_extent:
			_set_scan(record, true)
			_scanned_ids.append(id)

func _set_scan(record: PileRecord, enabled: bool) -> void:
	if record.batch != null and record.batch.shared_pool != null:
		record.batch.shared_pool.set_scan(record.instance_id, 1.0 if enabled else 0.0)
	elif record.body != null:
		var pulse: ShaderMaterial = ShaderMaterial.new()
		pulse.shader = preload("res://shaders/scanner_pulse.gdshader")
		pulse.set_shader_parameter("strength", 1.0)
		for child: Node in record.body.find_children("*", "MeshInstance3D", true, false):
			(child as MeshInstance3D).material_overlay = pulse if enabled else null
			(child as MeshInstance3D).ignore_occlusion_culling = enabled

func _clear_scanner() -> void:
	_show_scan_marks(false)
	_scanned_ids.clear()

func _update_compass() -> void:
	var nearest: ShelfView = null
	if progression.level(&"compass") > 0 and not model.inventory.is_empty():
		for shelf: ShelfView in shelves.values():
			if model.preview(shelf.definition.id) != null and (nearest == null or player.global_position.distance_squared_to(shelf.global_position) < player.global_position.distance_squared_to(nearest.global_position)):
				nearest = shelf
	var key: StringName = nearest.definition.id if nearest != null else &""
	if key != _compass_id:
		set_compass_preview(nearest != null)
		for mesh: MeshInstance3D in _compass:
			mesh.visible = mesh.get_parent() == nearest
		_compass_id = key
	_arrow.visible = nearest != null
	if nearest != null:
		var offset: Vector3 = nearest.target_point() - player.camera.global_position
		var right: float = player.camera.global_basis.x.dot(offset)
		var front: float = -player.camera.global_basis.z.dot(offset)
		var arrow: String = "↑" if absf(right) < absf(front) * 0.4 and front > 0.0 else "→" if right >= 0.0 else "←"
		_arrow.text = "%s %s · %.1f m" % [arrow, tr(nearest.definition.accepted_category.name_key), offset.length()]

func advance_chute() -> bool:
	if progression.level(&"chute") == 0 or not props.chute.visible:
		return false
	for id: int in model.storage[chute_storage_id].ids.duplicate():
		var item: ItemDef = model.definitions[model.instances[id]]
		if not progression.completed_categories.has(item.category.id):
			continue
		for shelf: ShelfView in _chute_shelves():
			if not shelf.definition.accepts(item):
				continue
			var result: InteractionResult = model.place_stored(chute_storage_id, shelf.definition.id, id)
			if result.succeeded():
				_chute_flight = true
				_complete_placement(result, shelf, Transform3D(Basis.IDENTITY, props.chute.global_position + Vector3.UP))
				_chute_flight = false
				progression.record_utility(&"chute")
				_refresh_hud()
				return true
	return false

func grant_test_stars() -> void:
	progression.grant_test_budget(progression_tuning.test_budget)
	_refresh_hud()
	_message("TEST_BUDGET_ACTIVE")

func _refresh_hud() -> void:
	super._refresh_hud()
	if progression != null:
		GameState.session.stars = progression.stars
	if props != null:
		props.cart_label.text = tr("CART_STATUS") % model.storage[&"cart"].ids.size()
		props.chute_label.text = tr("CHUTE_STATUS") % model.storage[chute_storage_id].ids.size()
		props.update_cargo(model, chute_storage_id)

func _refresh_labels() -> void:
	super._refresh_labels()
	if progression != null:
		counter.text = tr("GAME_COUNTER") % [model.placed_count, model.instances.size(), model.completed_sections, model.sections.size(), progression.stars]
		var types: Dictionary[StringName, bool] = {}
		for id: int in model.inventory:
			types[model.instances[id]] = true
		if types.size() > 1:
			carry_text.text = tr("MIXED_STATUS") % [model.inventory.size(), model.carry_capacity, types.size()]

func _configure_progression() -> bool:
	progression = ProgressionState.new(progression_tuning.catalog)
	return progression.register_room(definition.id, model, progression_tuning.shelf_groups)

func _record_pickup(id: int) -> void:
	progression.record_pickup(definition.id, id)

func _record_placement(section: StringName, id: int) -> void:
	progression.record_placement(definition.id, section, id)

func _chute_shelves() -> Array[ShelfView]:
	return shelves.values()

func _has_active_chute() -> bool:
	return props.chute.visible
