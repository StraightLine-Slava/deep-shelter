class_name BunkerRoom
extends ProgressionRoom

@export var bunker_definition: BunkerDef
var bunker: BunkerSession
var overlay: BunkerHud
var saves: BunkerSaves
var atmospheres: Dictionary[StringName, RoomAtmosphere] = {}
var current_room: StringName = &""
var _chutes: Dictionary[StringName, Node3D] = {}
var _selected_chute: StringName = &"living"
var _hub_environment: Environment
var _vault_open: bool = false
var _displayed: Dictionary[StringName, bool] = {}
var _lore_audio: AudioStreamPlayer3D
var _receiver: AudioStreamPlayer3D
var _ending: Label
var _room_light_colors: Dictionary[StringName, PackedColorArray] = {}

func content_id() -> String:
	if bunker_definition.halls != null:
		return SaveFile.HALLS
	return SaveFile.CONTENT if bunker_definition.destinations.is_empty() else SaveFile.DISPATCH

func _enter_tree() -> void:
	var content: String = SaveManager.pending_content
	if SaveManager.pending_slot == 0:
		var args: PackedStringArray = OS.get_cmdline_user_args()
		content = SaveFile.HALLS if "--halls" in args else SaveFile.DISPATCH if "--dispatch" in args else ""
	if content == SaveFile.HALLS:
		bunker_definition = load("res://data/bunker/open.res") as BunkerDef
	elif content == SaveFile.DISPATCH:
		bunker_definition = load("res://data/bunker/dispatch.res") as BunkerDef
	if bunker_definition.halls != null:
		progression_tuning = progression_tuning.duplicate(false) as ProgressionTuning
		OpenHallBuilder.prepare($Kit, bunker_definition, progression_tuning)
	definition = RoomDef.new()
	definition.id = &"bunker"
	definition.restoration = load("res://data/restoration/bunker.tres") as RestorationProfile
	for data: BunkerRoomDef in bunker_definition.rooms:
		for index: int in range(data.room.sections.size()):
			var view: ShelfView = ShelfView.new()
			view.name = String(data.room.sections[index].id)
			view.definition = data.room.sections[index]
			view.tuning = tuning
			view.wide_sign = true
			view.rack_finish = preload("res://data/rendering/shelf_enamel.tres")
			view.support_base_y = data.origin.y
			view.transform = Transform3D(Basis.IDENTITY, data.origin) * data.shelf_poses[index]
			$Shelves.add_child(view)
			definition.sections.append(view.definition)
		for authored: PilePlacement in data.room.piles:
			var placement: PilePlacement = PilePlacement.new()
			placement.data = authored.data
			placement.transform = Transform3D(Basis.IDENTITY, data.origin) * authored.transform
			definition.piles.append(placement)
		for authored: ItemSpawnDef in data.room.spawns:
			var spawn: ItemSpawnDef = authored.duplicate() as ItemSpawnDef
			spawn.transform = Transform3D(Basis.IDENTITY, data.origin) * spawn.transform
			definition.spawns.append(spawn)
	super._enter_tree()
	_startup_issues.append_array(BunkerValidator.validate(bunker_definition))

func _bind_atmosphere() -> void:
	_hub_environment = (get_node("Kit/Environment") as WorldEnvironment).environment.duplicate(true) as Environment
	_hub_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_hub_environment.ambient_light_color = Color(0.61, 0.72, 0.77)
	(get_node("Kit/Environment") as WorldEnvironment).environment = _hub_environment
	for data: BunkerRoomDef in bunker_definition.rooms:
		var room_atmosphere: RoomAtmosphere = get_node("Kit/Rooms/%s/Atmosphere" % data.room.id) as RoomAtmosphere
		room_atmosphere.profile = data.room.restoration.duplicate(true) as RestorationProfile
		room_atmosphere.shared_radio = true
		if data.room.restoration.room_ambience.has(String(data.room.id)):
			room_atmosphere.profile.ambience = data.room.restoration.room_ambience[String(data.room.id)]
		else:
			_startup_issues.append("Missing room ambience for " + String(data.room.id))
		room_atmosphere.profile.fog_size = Vector3(data.size.x - 0.5, data.size.y - 0.2, data.size.z - 0.5)
		room_atmosphere.profile.fog_position = Vector3(0, data.size.y * 0.5, 0)
		if bunker_definition.halls != null:
			room_atmosphere.profile.fog_size = Vector3(10, 4, 12)
		room_atmosphere.environment = _hub_environment.duplicate(true) as Environment
		atmospheres[data.room.id] = room_atmosphere
	atmosphere = atmospheres[bunker_definition.entry_room]

func _create_model() -> OrganizingSession:
	return BunkerOrganizingSession.new(tuning.carry_capacity)

func _configure_progression() -> bool:
	bunker = BunkerSession.new()
	var issues: PackedStringArray = bunker.configure(model as BunkerOrganizingSession, bunker_definition.rooms, bunker_definition.progression_catalog, bunker_definition.destinations)
	if not issues.is_empty():
		push_error("\n".join(issues))
		return false
	progression = bunker.progression
	chute_storage_id = StringName("chute_" + bunker_definition.living_room)
	return true

func _ready() -> void:
	super._ready()
	if not initialized:
		return
	player.position = bunker_definition.start_position
	if bunker_definition.halls != null:
		player.rotation.y = PI
	piles.contacts = PileContacts.new()
	piles.add_child(piles.contacts)
	for wing: BunkerRoomDef in bunker_definition.rooms:
		piles.contacts.add_room(wing, piles.records)
	var dressing: BunkerDressing = BunkerDressing.new()
	$Kit.add_child(dressing)
	dressing.configure($Kit, bunker_definition, atmospheres)
	_hub_environment.fog_density = 0.007
	_hub_environment.fog_light_color = Color(0.36, 0.46, 0.43)
	# Use the same density conversion as RoomAtmosphere for Forward+.
	_hub_environment.volumetric_fog_density = _hub_environment.fog_density * 0.5
	_hub_environment.volumetric_fog_albedo = _hub_environment.fog_light_color
	_hub_environment.ambient_light_energy = 0.52
	_hub_environment.tonemap_exposure = 1.35
	_lore_audio = AudioStreamPlayer3D.new()
	_lore_audio.process_mode = Node.PROCESS_MODE_ALWAYS
	_lore_audio.bus = "SFX"
	_lore_audio.finished.connect(_stop_tape)
	_receiver = atmospheres[bunker_definition.living_room]._radio
	_receiver.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_receiver.max_distance = 0.0
	_apply_radio()
	_update_radio_mix()
	_lore_audio.max_distance = 10.0
	add_child(_lore_audio)
	_lore_audio.global_position = (get_node("Kit/TapePlayer") as Node3D).global_position
	props.chute.queue_free()
	for data: BunkerRoomDef in bunker_definition.rooms:
		var room_id: StringName = data.room.id
		var chute: Node3D = props.create_chute(bunker_definition.chute_positions[String(room_id)])
		chute.set_meta("room_id", room_id)
		for child: Node in chute.get_children():
			if child is Area3D:
				child.set_meta("chute_room", room_id)
		_chutes[room_id] = chute
		var storage_id: StringName = StringName("chute_" + room_id)
		if not model.storage.has(storage_id) and not model.register_storage(storage_id, progression_tuning.chute_capacity):
			push_error("Duplicate chute storage")
			initialized = false
			return
	_select_chute(bunker_definition.living_room)
	_add_reader(get_node("Kit/TapePlayer") as Node3D, &"tapes")
	_add_reader(get_node("Kit/LogReader") as Node3D, &"logs")
	_ending = Label.new()
	_ending.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_ending.offset_left = -430
	_ending.offset_right = 430
	_ending.offset_top = 72
	_ending.offset_bottom = 215
	_ending.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ending.add_theme_font_size_override("font_size", 26)
	_ending.add_theme_constant_override("outline_size", 6)
	_ending.add_theme_color_override("font_outline_color", Color(0.05, 0.11, 0.1, 0.95))
	$HUD.add_child(_ending)
	_ending.hide()
	if bunker_definition.halls != null:
		for zone: BunkerRoomDef in bunker_definition.rooms:
			panel.banks[zone.room.id] = zone
	overlay = BunkerHud.new()
	hud.add_child(overlay)
	hud.move_child(overlay, 0)
	overlay.configure(self)
	_update_room_context()
	_refresh_hud()

	if SaveManager.pending_slot != 0:
		var slot: int = SaveManager.pending_slot
		var cloud: SteamCloud = SaveManager.pending_cloud
		SaveManager.pending_slot = 0
		SaveManager.pending_cloud = null
		SaveManager.pending_content = ""
		saves = BunkerSaves.new()
		if not saves.attach(self, slot, cloud):
			saves.free()
			saves = null
			SaveManager.load_failed = true
			player.controls_enabled = false
			_return_to_menu.call_deferred()

func _return_to_menu() -> void:
	if saves == null or saves.flush():
		super._return_to_menu()

func _add_reader(parent: Node3D, action: StringName) -> void:
	var area: Area3D = Area3D.new()
	area.collision_layer = 8
	area.collision_mask = 0
	area.set_meta("progression_action", action)
	parent.add_child(area)
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(0.8, 0.7, 0.5)
	collision.shape = shape
	area.add_child(collision)

func _record_pickup(id: int) -> void:
	bunker.record_pickup(id)

func _record_placement(section: StringName, id: int) -> void:
	bunker.record_placement(section, id)

func _pickup_record(item: PileRecord) -> bool:
	if bunker == null or not bunker.optional_ids.has(item.instance_id):
		return super._pickup_record(item)
	var id: int = item.instance_id
	var item_definition: ItemDef = item.definition
	if not bunker.discover_optional(id):
		return false
	AudioDirector.play_item(item_definition.material_sound, false)
	_puff(item.global_position)
	var visual: Node3D = piles.take(id)
	var tween: Tween = create_tween()
	tween.tween_property(visual, "global_position", player.camera.global_position - player.camera.global_basis.z * 0.5, tuning.flight_seconds)
	tween.tween_callback(visual.queue_free)
	_target = null
	_next_action = tuning.pickup_interval
	_repeat_blocked = true
	_update_cabinet()
	_refresh_hud()
	_message("ROBOT_FOUND" if item_definition.is_collectible else "LORE_FOUND")
	return true

func _update_cabinet() -> void:
	var cabinet: Node3D = get_node("Kit/DisplayCabinet") as Node3D
	for item: ItemDef in progression.collectibles.values():
		if _displayed.has(item.id):
			continue
		var visual: Node3D = item.scene.instantiate() as Node3D
		cabinet.add_child(visual)
		var column: int = item.collection_index % 8
		var row: int = floori(float(item.collection_index) / 8.0)
		visual.position = Vector3((float(column) - 3.5) * 0.36, 0.325 + float(row) * 0.42 + item.slot_footprint.y * 0.5, 0)
		_displayed[item.id] = true

func _update_restoration() -> void:
	if bunker == null:
		return
	for room_id: StringName in atmospheres:
		var view: OrganizingSession = bunker.rooms[room_id]
		atmospheres[room_id].update_progress(float(view.placed_count) / maxf(1.0, float(view.instances.size())))

func _apply_lamp_theme() -> void:
	for room_id: StringName in atmospheres:
		var lights: Array[Light3D] = atmospheres[room_id].lights
		if not _room_light_colors.has(room_id):
			var colors: PackedColorArray = []
			for light: Light3D in lights:
				colors.append(light.light_color)
			_room_light_colors[room_id] = colors
		for index: int in range(lights.size()):
			lights[index].light_color = _room_light_colors[room_id][index] if _lamp_choice == 0 else progression.upgrade_definition(&"lamps").levels[_lamp_choice - 1].effect.color
			atmospheres[room_id].sync_bulb(index)

func _apply_radio() -> void:
	if _receiver == null:
		return
	_receiver.stream = definition.restoration.radio if _radio_choice == 0 else progression_tuning.radio_tracks[_radio_choice - 1]
	if DisplayServer.get_name() != "headless":
		_receiver.play()

func _update_radio_mix() -> void:
	# One playback clock. Narrow the stereo pan to the centre away from the set.
	var distance: float = player.global_position.distance_to(_receiver.global_position)
	var near: float = 1.0 - smoothstep(1.0, definition.restoration.radio_blend_distance, distance)
	_receiver.panning_strength = near
	_receiver.volume_linear = lerpf(0.09, 0.22, near)

func _physics_process(delta: float) -> void:
	if initialized and not get_tree().paused:
		_update_room_context()
		_update_radio_mix()
	super._physics_process(delta)
	if not initialized or bunker == null or get_tree().paused:
		return
	overlay.clock()
	if bunker.vault_unlocked() and not _vault_open:
		_open_vault()
	if _vault_open and not bunker.ended and player.global_position.z <= bunker_definition.daylight_position.z + 2.0 and player.global_position.y < bunker_definition.daylight_position.y + 1.0:
		enter_daylight()
	if bunker.ended:
		_show_morning(player.global_position.z <= bunker_definition.daylight_position.z + 2.0)

func _show_morning(active: bool) -> void:
	_ending.visible = active
	hud.visible = not active

func set_paused(paused: bool) -> void:
	if _ending != null and bunker.ended:
		_show_morning(not paused and player.global_position.z <= bunker_definition.daylight_position.z + 2.0)
	super.set_paused(paused)
	if overlay != null:
		overlay.visible = not paused

func _update_room_context() -> void:
	var next: StringName = &""
	if bunker_definition.halls != null:
		var zone: BunkerRoomDef = bunker_definition.halls.nearest(bunker_definition.rooms, player.global_position)
		if zone != null and player.position.z > -30.0:
			next = zone.room.id
	else:
		next = _enclosed_room()
	_change_context(next)

func _enclosed_room() -> StringName:
	for data: BunkerRoomDef in bunker_definition.rooms:
		var point: Vector3 = player.global_position - data.origin
		if absf(point.x) < data.size.x * 0.5 and absf(point.z) < data.size.z * 0.5 and point.y >= -0.2 and point.y < data.size.y:
			return data.room.id
	return &""

func _change_context(next: StringName) -> void:
	if next == current_room:
		return
	current_room = next
	var environment: Environment = _hub_environment
	if atmospheres.has(next):
		atmosphere = atmospheres[next]
		environment = atmosphere.environment
	(get_node("Kit/Environment") as WorldEnvironment).environment = environment
	QualityController.apply(self, environment, QualityController.load_profile(_preferences.quality), _preferences)
	overlay.refresh()
	if _chutes.has(next):
		_select_chute(next)

func _idle_hint() -> String:
	if _vault_open:
		return tr("GAME_ROOM_COMPLETE" if bunker.ended else "VAULT_OPEN")
	if model.inventory.is_empty() and progression.placements.is_empty():
		if bunker_definition.halls != null:
			return tr("HALLS_HINT")
		return tr("DISPATCH_HINT" if model.category_carry else "HUD_HINT")
	return ""

func _device_changed(pad: bool) -> void:
	super._device_changed(pad)
	if overlay != null:
		overlay.bindings()

func _control_prompt() -> String:
	return GameplayBindings.caption(&"interact", InputDevices.gamepad)

func _describe_target() -> void:
	overlay.describe(_idle_hint())

func _update_target(delta: float) -> void:
	super._update_target(delta)
	if _utility_target == &"chute":
		var from: Vector3 = player.camera.global_position
		var hit: Dictionary = _ray(from, from - player.camera.global_basis.z * tuning.reach)
		if not hit.is_empty() and (hit.collider as Node).has_meta("chute_room"):
			_select_chute(StringName((hit.collider as Node).get_meta("chute_room")))

func _update_compass() -> void:
	if bunker_definition.halls == null:
		super._update_compass()
		return
	_arrow.hide()
	var nearest: ShelfView
	var destination: StringName
	if not model.inventory.is_empty():
		var id: int = model.inventory[0]
		destination = bunker.model.item_rooms[id]
		var item: ItemDef = model.definitions[model.instances[id]]
		var best: float = INF
		for section: StringName in bunker.rooms[destination].sections:
			var shelf: ShelfView = shelves[section]
			if model.sections[section].complete or not shelf.definition.accepts(item):
				continue
			var distance: float = player.global_position.distance_squared_to(shelf.target_point())
			if distance < best:
				nearest = shelf
				best = distance
	var glow: StringName = nearest.definition.id if nearest != null and progression.level(&"compass") > 0 else &""
	if glow != _compass_id:
		set_compass_preview(not glow.is_empty())
		for mesh: MeshInstance3D in _compass:
			mesh.visible = mesh.get_parent() == nearest
		_compass_id = glow
	if nearest == null or player.inspecting:
		return
	var upper: bool = bunker.room_defs[destination].floor_index == 0
	var start: Vector3 = player.global_position
	var goal: Vector3 = nearest.target_point()
	var point: Vector3 = bunker_definition.halls.waypoint(start, goal, upper)
	var title: String = tr(nearest.definition.accepted_category.name_key)
	if point != goal:
		title = tr("HALLS_UP" if upper else "HALLS_DOWN") if point.x == 0.0 else tr("HALLS_AROUND")
	var delta: Vector3 = point - start
	var local: Vector3 = player.global_basis.inverse() * delta
	var angle: float = atan2(local.x, -local.z)
	var arrows: PackedStringArray = ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
	var arrow: String = arrows[posmod(roundi(angle * 4.0 / PI), 8)]
	_arrow.text = tr("HALLS_GUIDE") % [arrow, title, ceili(Vector2(delta.x, delta.z).length())]
	_arrow.show()

func _select_chute(room_id: StringName) -> void:
	if not _chutes.has(room_id):
		return
	_selected_chute = room_id
	props.chute = _chutes[room_id]
	props.chute_label = props.chute.get_node("Status") as Label3D
	chute_storage_id = StringName("chute_" + room_id)

func _chute_shelves() -> Array[ShelfView]:
	var result: Array[ShelfView] = []
	if bunker != null:
		for section: StringName in bunker.rooms[_selected_chute].sections:
			result.append(shelves[section])
	return result

func advance_chute() -> bool:
	var selected: StringName = _selected_chute
	var delivered: bool = false
	for room_id: StringName in _chutes:
		if not _chutes[room_id].visible:
			continue
		_select_chute(room_id)
		delivered = super.advance_chute() or delivered
	_select_chute(selected)
	return delivered

func _play_tape(stream: AudioStream) -> void:
	_stop_tape()
	if stream == null:
		return
	_lore_audio.stream = stream
	AudioDirector.set_tape_active(true)
	_lore_audio.play()

func _stop_tape() -> void:
	if _lore_audio != null:
		_lore_audio.stop()
		AudioDirector.set_tape_active(false)

func _exit_tree() -> void:
	_stop_tape()
	super._exit_tree()

func open_panel(mode: StringName) -> void:
	_stop_tape()
	if mode not in [&"tapes", &"logs"]:
		super.open_panel(mode)
		return
	set_paused(true)
	pause_menu.hide()
	panel.show_mode(mode)
	var found: int = 0
	for entry: LoreEntry in progression.lore.values():
		if entry.medium != (LoreEntry.Medium.CASSETTE if mode == &"tapes" else LoreEntry.Medium.TERMINAL):
			continue
		found += 1
		panel._text(tr(entry.title_key) + "\n" + tr(entry.transcript_key))
		if entry.medium == LoreEntry.Medium.CASSETTE:
			panel._button(tr("PLAY_RECORDING"), _play_tape.bind(entry.recording))
	if found == 0:
		panel._text(tr("CLIPBOARD_LORE_EMPTY"))

func close_panel() -> void:
	_stop_tape()
	super.close_panel()

func _refresh_panel() -> void:
	if panel != null:
		panel.room_chutes.clear()
		for room_id: StringName in _chutes:
			panel.room_chutes[room_id] = _chutes[room_id].visible
	super._refresh_panel()

func _command(action: StringName) -> void:
	if String(action).begins_with("build_room_chute:"):
		var room_id: StringName = StringName(String(action).trim_prefix("build_room_chute:"))
		if not _chutes.has(room_id):
			return
		var previous: StringName = _selected_chute
		_select_chute(room_id)
		super._command(&"build_chute")
		_select_chute(previous)
		_refresh_panel()
		return
	super._command(action)

func _open_vault() -> void:
	_vault_open = true
	var door: Node3D = get_node("Kit/Vault/VaultDoor") as Node3D
	var tween: Tween = create_tween()
	tween.tween_property(door, "position:x", 3.3, 3.0)
	(get_node("Kit/Vault/VaultLabel") as Label3D).text = tr("VAULT_OPEN")
	AudioDirector.play_feedback(true)
	_message("VAULT_OPEN")

func enter_daylight() -> bool:
	if not bunker.enter_daylight():
		return false
	_ending.text = tr("DAYLIGHT_ENDING")
	_show_morning(true)
	return true

func _style_hud() -> void:
	if overlay != null:
		overlay.readability()

func _refresh_labels() -> void:
	if overlay != null:
		overlay.refresh()

func _has_active_chute() -> bool:
	for chute: Node3D in _chutes.values():
		if chute.visible:
			return true
	return false
