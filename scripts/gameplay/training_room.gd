class_name TrainingRoom
extends Node3D

@export var definition: RoomDef
@export var tuning: InteractionTuning

@onready var player: ShelterPlayer = $Player
@onready var hand: Node3D = $Player/Camera/Hand
@onready var hud: Control = $HUD/Layout
@onready var target_text: Label = %TargetText
@onready var prompt: Label = %Prompt
@onready var carry_text: Label = %CarryText
@onready var counter: Label = %Counter
@onready var feedback: Label = %Feedback
@onready var pause_menu: PanelContainer = %PauseMenu
@onready var monitor: Label = %Monitor

var _idle_seconds: float = 0.0
var model: OrganizingSession
var initialized: bool = false
var piles: PileWorld
var items: Dictionary[int, PileRecord]:
	get:
		return piles.records
var shelves: Dictionary[StringName, ShelfView] = {}
var _target: Node3D
var _ghost: MeshInstance3D
var _next_action: float = 0.0
var _feedback_left: float = 0.0
var _sweep_id: StringName = &""
var _repeat_blocked: bool = false
var _streak: int = 0
var _in_flight: Dictionary[int, bool] = {}
var _inspect_rotation: Vector3 = Vector3.ZERO
var _last_yaw: float = 0.0
var _held_rejection: float = 0.0
var _preferences: UserPreferences
var _startup_issues: PackedStringArray = []
var _ghost_item: StringName = &""

func _enter_tree() -> void:
	_startup_issues = FoundationBootstrap.initialize()

func _ready() -> void:
	if not _startup_issues.is_empty():
		feedback.text = tr("UI_FAILED")
		printerr("\n".join(_startup_issues))
		if "--room-smoke" in OS.get_cmdline_user_args():
			get_tree().quit(1)
		return
	model = _create_model()
	for child: Node in $Shelves.get_children():
		var shelf: ShelfView = child as ShelfView
		if shelf == null or not model.register_section(shelf.definition):
			push_error("Invalid or duplicate section in training room")
			return
		shelves[shelf.definition.id] = shelf
	piles = PileWorld.new()
	$Items.add_child(piles)
	for spawn: ItemSpawnDef in definition.spawns:
		if not model.register_item(spawn.instance_id, spawn.item):
			push_error("Invalid or duplicate item instance in room definition")
			return
		piles.add_static(spawn.instance_id, spawn.item, global_transform * spawn.transform, definition.id)
	for placement: PilePlacement in definition.piles:
		if placement.data == null or not piles.add_pile(placement.data, global_transform * placement.transform):
			push_error("Invalid pile data or overlapping instance identities")
			return
		for index: int in range(placement.data.ids.size()):
			if not model.register_item(placement.data.ids[index], placement.data.items[placement.data.types[index]]):
				push_error("Invalid or duplicate baked instance in room")
				return
	_ghost = MeshInstance3D.new()
	var ghost_material: StandardMaterial3D = StandardMaterial3D.new()
	ghost_material.albedo_color = Color(0.5, 0.9, 0.6, 0.25)
	ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost.material_override = ghost_material
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.hide()
	add_child(_ghost)
	GameState.start_session()
	_preferences = Settings.snapshot()
	_setup_pause()
	EventBus.settings_changed.connect(_settings_changed)
	EventBus.input_device_changed.connect(_device_changed)
	InputDevices.active_pad_lost.connect(_pad_lost)
	player.gamepad = InputDevices.gamepad
	initialized = true
	player.controls_enabled = true
	if not get_tree().root.has_meta("automated_capture"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh_hud()
	if "--room-smoke" in OS.get_cmdline_user_args():
		print("ROOM_READY items=%d sections=%d" % [items.size(), shelves.size()])
		get_tree().quit()

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	if initialized:
		AudioDirector.stop_feedback()
		GameState.end_session()

func _menu_owns(event: InputEvent) -> bool:
	# Gameplay bindings may overlap fixed menu controls.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		return true
	for action: StringName in [&"ui_accept", &"ui_left", &"ui_right", &"ui_up", &"ui_down"]:
		if event.is_action(action):
			return true
	return false

func _device_changed(pad: bool) -> void:
	player.gamepad = pad
	prompt.text = _control_prompt()
	if pad:
		(%Title as Label).text = "GAME_PAUSED"

func _pad_lost() -> void:
	if not initialized or not is_inside_tree():
		return
	# A held trigger must go neutral before another pickup or placement.
	_repeat_blocked = true
	_sweep_id = &""
	_streak = 0
	if get_tree().paused:
		return
	player.velocity.x = 0.0
	player.velocity.z = 0.0
	set_paused(true)
	(%Title as Label).text = "GAME_PAD_LOST"

func _input(event: InputEvent) -> void:
	if not initialized or has_node("OptionsOverlay"):
		return
	InputDevices.observe(event)
	_handle_input(event)

func _handle_input(event: InputEvent) -> void:
	if event.is_pressed() or (event is InputEventMouseMotion and not event.relative.is_zero_approx()) or (event is InputEventJoypadMotion and absf(event.axis_value) >= FoundationBootstrap.INPUT_POLICY.device_switch_threshold):
		_wake_hud()
	if pause_menu.visible and _menu_owns(event):
		return
	if event.is_action_pressed(&"pause") or (pause_menu.visible and event.is_action_pressed(&"ui_cancel")):
		set_paused(not pause_menu.visible)
		get_viewport().set_input_as_handled()
		return
	if pause_menu.visible:
		return
	if event.is_action_pressed(&"debug_overlay"):
		monitor.visible = not monitor.visible
	if event.is_action_pressed(&"inspect") and not model.inventory.is_empty():
		player.inspecting = not player.inspecting
		_inspect_rotation = Vector3.ZERO
		_rebuild_held()
	if player.inspecting and event is InputEventMouseMotion:
		_inspect_rotation += Vector3(event.relative.y, event.relative.x, 0) * deg_to_rad(_preferences.mouse_sensitivity)
	if event.is_action_pressed(&"drop"):
		drop_held()

func _physics_process(delta: float) -> void:
	if not initialized or get_tree().paused:
		return
	_next_action = maxf(0.0, _next_action - delta)
	piles.focus = player.global_position
	_update_target(delta)
	if not Input.is_action_pressed(&"interact"):
		_sweep_id = &""
		_repeat_blocked = false
		_streak = 0
	elif not player.inspecting and _next_action <= 0.0 and not _repeat_blocked:
		interact()

func _wake_hud() -> void:
	_idle_seconds = 0.0
	hud.modulate.a = 1.0

func _update_idle_hud(delta: float) -> void:
	if _preferences.motion_reduction or _preferences.high_contrast or feedback.visible or monitor.visible or not model.inventory.is_empty() or player.velocity.length_squared() > 0.01:
		_wake_hud()
		return
	_idle_seconds += delta
	if _idle_seconds >= tuning.hud_idle_seconds:
		hud.modulate.a = move_toward(hud.modulate.a, tuning.hud_idle_opacity, delta / tuning.hud_fade_seconds)

func _process(delta: float) -> void:
	if not initialized or get_tree().paused:
		return
	_feedback_left = maxf(0.0, _feedback_left - delta)
	feedback.visible = _feedback_left > 0.0
	_update_idle_hud(delta)
	_held_rejection = maxf(0.0, _held_rejection - delta)
	var goal: Vector3 = tuning.inspect_offset if player.inspecting else tuning.carry_offset
	var local_velocity: Vector3 = player.global_basis.inverse() * player.velocity
	if not _preferences.motion_reduction:
		goal.x -= local_velocity.x * tuning.sway_strength
		goal.y += sin(Time.get_ticks_msec() * 0.004) * local_velocity.length() * tuning.sway_strength * 0.15
		goal.x += sin(_held_rejection * 40.0) * _held_rejection * 0.05
	hand.position = hand.position.lerp(goal, 1.0 - exp(-tuning.sway_speed * delta))
	if player.inspecting:
		var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		_inspect_rotation += Vector3(stick.y, stick.x, 0) * deg_to_rad(tuning.inspect_degrees_per_second) * delta
		hand.rotation = _inspect_rotation
	else:
		var yaw_delta: float = angle_difference(_last_yaw, player.rotation.y)
		var tilt: Vector3 = Vector3(0, clampf(-yaw_delta * 4.0, -0.15, 0.15), -local_velocity.x * tuning.sway_strength) if not _preferences.motion_reduction else Vector3.ZERO
		hand.rotation = hand.rotation.lerp(tilt, 1.0 - exp(-tuning.sway_speed * delta))
	_last_yaw = player.rotation.y
	if monitor.visible:
		var fps: float = Engine.get_frames_per_second()
		monitor.text = tr("UI_MONITOR") % [fps, 1000.0 / maxf(fps, 1.0)]

func _ray(from: Vector3, to: Vector3, mask: int = 11) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, mask, [player.get_rid()])
	query.collide_with_areas = true
	return get_world_3d().direct_space_state.intersect_ray(query)

func _update_target(delta: float) -> void:
	_resolve_target(delta)
	_describe_target()

func _resolve_target(delta: float) -> void:
	if player.inspecting:
		piles.set_hovered(-1)
		_target = null
		_ghost.hide()
		return
	var from: Vector3 = player.camera.global_position
	var to: Vector3 = from - player.camera.global_basis.z * tuning.reach
	var hit: Dictionary = _ray(from, to) if piles.prepare_ray(from, to) else {}
	var next: Node3D = null
	if not hit.is_empty():
		var collider: Node = hit.collider as Node
		if piles.record_for(collider) != null:
			next = collider as Node3D
		elif collider is Area3D and collider.get_parent() is ShelfView:
			next = collider.get_parent() as ShelfView
	if InputDevices.gamepad and next == null and not player.inspecting:
		_assist(delta)

	_target = next
	_ghost.hide()
	var item: PileRecord = piles.record_for(_target)
	piles.set_hovered(item.instance_id if item != null else -1)
	if _target is ShelfView:
		var shelf: ShelfView = _target as ShelfView
		var slot: SlotPlacement = model.preview(shelf.definition.id)
		if slot != null:
			if _ghost_item != slot.item_id:
				var mesh: BoxMesh = BoxMesh.new()
				mesh.size = model.definitions[slot.item_id].slot_footprint
				_ghost.mesh = mesh
				_ghost_item = slot.item_id
			_ghost.global_transform = shelf.global_transform * slot.transform
			_ghost.show()

func _describe_target() -> void:
	var item: PileRecord = piles.record_for(_target)
	if player.inspecting:
		target_text.text = tr("OPTIONS_INSPECT") % GameplayBindings.caption(&"inspect", InputDevices.gamepad)
	elif item != null:
		target_text.text = "%s %s · %s" % [item.definition.category.symbol(), tr(item.definition.display_name_key), tr(item.definition.category.name_key)]
	elif _target is ShelfView:
		target_text.text = tr((_target as ShelfView).definition.accepted_category.name_key)
	else:
		target_text.text = _idle_hint()

func _idle_hint() -> String:
	return tr("GAME_AIM_HINT")

func _assist(delta: float) -> void:
	var from: Vector3 = player.camera.global_position
	var forward: Vector3 = -player.camera.global_basis.z
	var best: float = deg_to_rad(tuning.aim_assist_degrees)
	var best_point: Vector3 = Vector3.INF
	var candidates: Array[Node3D] = []
	for collider: PileCollider in piles.bound.values():
		var item: PileRecord = items[collider.instance_id]
		if model.inventory.is_empty() or model.instances[model.inventory[0]] == item.definition.id:
			candidates.append(collider)
	for body: WorldItem in piles.loose_pool:
		if body.instance_id >= 0 and (model.inventory.is_empty() or model.instances[model.inventory[0]] == body.definition.id):
			candidates.append(body)
	if not model.inventory.is_empty():
		for shelf: ShelfView in shelves.values():
			if shelf.definition.accepts(model.definitions[model.instances[model.inventory[0]]]):
				candidates.append(shelf)
	for candidate: Node3D in candidates:
		var point: Vector3 = (candidate as ShelfView).target_point() if candidate is ShelfView else candidate.global_position
		var offset: Vector3 = point - from
		if offset.length() > tuning.reach:
			continue
		var angle: float = forward.angle_to(offset)
		if angle >= best:
			continue
		var hit: Dictionary = _ray(from, point)
		if not hit.is_empty() and (hit.collider == candidate or (candidate is ShelfView and hit.collider == (candidate as ShelfView).target)):
			best = angle
			best_point = point
	if best_point.is_finite():
		player.assist_toward(best_point, 1.0 - exp(-tuning.aim_assist_speed * delta))

func interact() -> void:
	if not is_instance_valid(_target):
		return
	var item: PileRecord = piles.record_for(_target)
	if item != null:
		if not _sweep_id.is_empty() and item.definition.id != _sweep_id:
			return
		_pickup_record(item)
	elif _target is ShelfView:
		place_into(_target as ShelfView)
	_refresh_hud()

func _pickup_record(item: PileRecord) -> bool:
	var result: InteractionResult = model.pickup(item.instance_id)
	if not result.succeeded():
		_reject(result.error)
		return false
	_sweep_id = item.definition.id
	_in_flight[item.instance_id] = true
	AudioDirector.play_item(item.definition.material_sound, false)
	_puff(item.global_position)
	var flying: Node3D = piles.take(item.instance_id)
	_target = null
	_fly_pickup(flying, result.instance_id)
	_next_action = tuning.pickup_interval
	_repeat_blocked = not tuning.sweep_enabled
	return true

func place_into(shelf: ShelfView) -> void:
	var result: InteractionResult = model.place_next(shelf.definition.id)
	if not result.succeeded():
		shelf.reject()
		_reject(result.error)
		return
	_complete_placement(result, shelf, hand.global_transform)

func _complete_placement(result: InteractionResult, shelf: ShelfView, origin: Transform3D) -> void:
	var item: ItemDef = model.definitions[model.instances[result.instance_id]]
	AudioDirector.play_item(item.material_sound, true, _streak)
	_streak += 1
	var flying: Node3D = item.scene.instantiate() as Node3D
	add_child(flying)
	flying.global_transform = origin
	shelf.refresh(model.sections[shelf.definition.id], model, result.instance_id)
	var destination: Transform3D = shelf.global_transform * shelf.pose_for(result.instance_id)
	_animate_placement(flying, destination, shelf, result.instance_id)
	_next_action = tuning.place_interval
	if model.inventory.is_empty():
		player.inspecting = false
	_rebuild_held()
	if result.section_completed:
		AudioDirector.play_feedback(true)
		_message("GAME_SECTION_COMPLETE", tuning.section_star_reward)
		_star()
	GameState.session.placed_items = model.placed_count
	GameState.session.completed_sections = model.completed_sections
	GameState.session.stars = model.completed_sections * tuning.section_star_reward
	_refresh_hud()

func _animate_placement(flying: Node3D, destination: Transform3D, shelf: ShelfView, id: int) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(flying, "global_transform", destination, tuning.flight_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		flying.queue_free()
		shelf.reveal(id, _preferences.motion_reduction)
		_puff(destination.origin)
	)

func _fly_pickup(visual: Node3D, id: int) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(visual, "global_position", hand.global_position, tuning.flight_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		visual.queue_free()
		_in_flight.erase(id)
		_rebuild_held()
	)

func _rebuild_held() -> void:
	for child: Node in hand.get_children():
		hand.remove_child(child)
		child.queue_free()
	var index: int = 0
	for id: int in model.inventory:
		if _in_flight.has(id):
			continue
		var visual: Node3D = model.definitions[model.instances[id]].scene.instantiate() as Node3D
		hand.add_child(visual)
		visual.position.y = float(index) * tuning.carry_spacing
		index += 1
		if player.inspecting or index >= tuning.visible_stack_limit:
			break
	_refresh_hud()

func drop_held() -> void:
	if model.inventory.is_empty():
		return
	if piles.available_loose() < model.inventory.size():
		_reject(&"DROP_POOL_FULL")
		return
	var poses: Array[Transform3D] = []
	var forward: Vector3 = -player.global_basis.z
	for index: int in range(model.inventory.size()):
		var item: ItemDef = model.definitions[model.instances[model.inventory[index]]]
		var point: Vector3 = player.global_position + forward * tuning.drop_distance + player.global_basis.x * (float(index) - float(model.inventory.size() - 1) * 0.5) * tuning.drop_spacing
		var floor_hit: Dictionary = _ray(point + Vector3.UP * player.tuning.standing_height, point + Vector3.DOWN, 1)
		if floor_hit.is_empty():
			_reject(&"DROP_BLOCKED")
			return
		point = floor_hit.position + Vector3.UP * (item.slot_footprint.y * 0.5 + 0.04)
		var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		query.shape = item.collision_shape
		query.transform = Transform3D(Basis.IDENTITY, point)
		query.collision_mask = 3
		if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty() or not _ray(player.camera.global_position, point, 1).is_empty():
			_reject(&"DROP_BLOCKED")
			return
		poses.append(query.transform)
	var dropped: Array[int] = model.drop_all()
	for index: int in range(dropped.size()):
		piles.drop(dropped[index], model.definitions[model.instances[dropped[index]]], poses[index])
	player.inspecting = false
	_rebuild_held()

func _reject(error: StringName) -> void:
	AudioDirector.play_feedback(false)
	_message(String(error))
	_repeat_blocked = true
	_held_rejection = tuning.settle_seconds

func _message(key: String, amount: int = -1) -> void:
	feedback.text = tr(key) % amount if amount >= 0 else tr(key)
	_feedback_left = tuning.feedback_seconds
	feedback.show()

func _refresh_hud() -> void:
	_refresh_labels()
	prompt.text = _control_prompt()
	(%CarryIcon as TextureRect).texture = null if model.inventory.is_empty() else model.definitions[model.instances[model.inventory[0]]].icon
	if model.placed_count == model.instances.size():
		_message("GAME_ROOM_COMPLETE")

func _refresh_labels() -> void:
	counter.text = tr("GAME_COUNTER") % [model.placed_count, model.instances.size(), model.completed_sections, model.sections.size(), model.completed_sections * tuning.section_star_reward]
	carry_text.text = tr("GAME_EMPTY") if model.inventory.is_empty() else "%s × %d / %d" % [tr(model.definitions[model.instances[model.inventory[0]]].display_name_key), model.inventory.size(), model.carry_capacity]

func _control_prompt() -> String:
	var parts: PackedStringArray = []
	for action: StringName in [&"interact", &"drop", &"inspect", &"clipboard", &"scanner", &"flashlight", &"pause"]:
		if action in [&"clipboard", &"scanner", &"flashlight"] and not self is ProgressionRoom:
			continue
		parts.append(GameplayBindings.caption(action, InputDevices.gamepad) + " " + tr("BIND_" + String(action).to_upper()))
	return " · ".join(parts)

func _puff(point: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.amount = 8
	particles.lifetime = tuning.settle_seconds * 2.0
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.direction = Vector3.UP
	particles.spread = 70.0
	particles.gravity = Vector3(0, -1, 0)
	particles.initial_velocity_min = 0.1
	particles.initial_velocity_max = 0.4
	particles.scale_amount_min = 0.008
	particles.scale_amount_max = 0.014
	particles.color = Color(0.78, 0.72, 0.51, 0.6)
	particles.mesh = SphereMesh.new()
	add_child(particles)
	particles.global_position = point
	particles.emitting = true
	var cleanup: Tween = particles.create_tween()
	cleanup.tween_interval(particles.lifetime * 2.0)
	cleanup.tween_callback(particles.queue_free)

func _star() -> void:
	var star: Label = Label.new()
	star.text = "★"
	star.add_theme_font_size_override("font_size", 42)
	hud.add_child(star)
	star.position = hud.size * 0.5
	var tween: Tween = star.create_tween()
	tween.tween_property(star, "position", counter.global_position - hud.global_position, tuning.feedback_seconds * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(star.queue_free)

func set_paused(paused: bool) -> void:
	_wake_hud()
	(%Title as Label).text = "GAME_PAUSED"
	pause_menu.visible = paused
	player.controls_enabled = not paused
	get_tree().paused = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	if paused:
		(%Resume as Button).grab_focus()

func _setup_pause() -> void:
	var options: VBoxContainer = pause_menu.get_node("Options") as VBoxContainer
	options.add_theme_constant_override("separation", 7)
	GameplayOptions.add_launcher(options, 2, self)
	_apply_readability()
	(%Fov as HSlider).value = _preferences.fov
	(%Sensitivity as HSlider).value = _preferences.mouse_sensitivity
	(%StickSensitivity as HSlider).value = _preferences.gamepad_sensitivity
	(%HeadBob as CheckButton).button_pressed = _preferences.head_bob
	(%ReduceMotion as CheckButton).button_pressed = _preferences.motion_reduction
	(%InvertY as CheckButton).button_pressed = _preferences.invert_y
	(%Resume as Button).pressed.connect(func() -> void: set_paused(false))
	(%Return as Button).pressed.connect(_return_to_menu)
	(%Fov as HSlider).value_changed.connect(func(_value: float) -> void: _apply_menu_settings())
	(%Sensitivity as HSlider).value_changed.connect(func(_value: float) -> void: _apply_menu_settings())
	(%StickSensitivity as HSlider).value_changed.connect(func(_value: float) -> void: _apply_menu_settings())
	(%HeadBob as CheckButton).toggled.connect(func(_value: bool) -> void: _apply_menu_settings())
	(%ReduceMotion as CheckButton).toggled.connect(func(_value: bool) -> void: _apply_menu_settings())
	(%InvertY as CheckButton).toggled.connect(func(_value: bool) -> void: _apply_menu_settings())

func _apply_menu_settings() -> void:
	var candidate: UserPreferences = Settings.snapshot()
	candidate.fov = (%Fov as HSlider).value
	candidate.mouse_sensitivity = (%Sensitivity as HSlider).value
	candidate.gamepad_sensitivity = (%StickSensitivity as HSlider).value
	candidate.head_bob = (%HeadBob as CheckButton).button_pressed
	candidate.motion_reduction = (%ReduceMotion as CheckButton).button_pressed
	candidate.invert_y = (%InvertY as CheckButton).button_pressed
	Settings.apply(candidate)
	if Settings.persist() != OK:
		_message("UI_ERROR_SETTINGS")

func _settings_changed() -> void:
	_preferences = Settings.snapshot()
	if initialized:
		_apply_readability()
		_refresh_hud()

func _apply_readability() -> void:
	_style_hud()
	for shelf: ShelfView in shelves.values():
		shelf.high_contrast = _preferences.high_contrast
		shelf.set_count(model.sections[shelf.definition.id].layout.occupied_cells)

func _style_hud() -> void:
	for label: Label in [target_text, prompt, carry_text, counter, feedback]:
		var base: int = 13 if label == prompt else (18 if label == target_text else 16)
		label.add_theme_font_size_override("font_size", roundi(float(base) * _preferences.ui_scale))
		label.add_theme_constant_override("outline_size", 5 if _preferences.high_contrast else 0)
		if _preferences.high_contrast:
			label.add_theme_color_override("font_color", Color.WHITE)
		elif label != feedback:
			label.remove_theme_color_override("font_color")
		else:
			label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.43))
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.offset_top = -62

func _return_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main/foundation.tscn")

func _create_model() -> OrganizingSession:
	return OrganizingSession.new(tuning.carry_capacity)
