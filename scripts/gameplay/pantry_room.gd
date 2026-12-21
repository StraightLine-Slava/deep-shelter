class_name PantryRoom
extends TrainingRoom

var atmosphere: RoomAtmosphere
var _graphics: VBoxContainer
var _normal_options: VBoxContainer
var _compass: Array[MeshInstance3D] = []
var _scanner: bool = false

func _enter_tree() -> void:
	super._enter_tree()
	_bind_atmosphere()

func _bind_atmosphere() -> void:
	atmosphere = get_node("Atmosphere") as RoomAtmosphere
	atmosphere.profile = definition.restoration
	atmosphere.environment = (get_node("Kit/Environment") as WorldEnvironment).environment
	atmosphere.dust_material = (get_node("Kit/Architecture/Worktop") as MeshInstance3D).material_override as ShaderMaterial
	atmosphere.crt_material = (get_node("Kit/CRT") as MeshInstance3D).material_override as ShaderMaterial

func _ready() -> void:
	super._ready()
	if not initialized:
		return
	QualityController.apply(self, atmosphere.environment, QualityController.load_profile(_preferences.quality), _preferences)
	get_viewport().use_occlusion_culling = true
	get_tree().node_added.connect(_new_render_node)

func _refresh_hud() -> void:
	super._refresh_hud()
	_update_restoration()

func _update_restoration() -> void:
	if atmosphere != null:
		atmosphere.update_progress(float(model.placed_count) / maxf(1.0, float(model.instances.size())))

func _settings_changed() -> void:
	super._settings_changed()
	if initialized:
		QualityController.apply(self, atmosphere.environment, QualityController.load_profile(_preferences.quality), _preferences)

func _setup_pause() -> void:
	super._setup_pause()
	pause_menu.offset_top = -370.0
	pause_menu.offset_bottom = 370.0
	_normal_options = pause_menu.get_node("Options") as VBoxContainer
	var open: Button = Button.new()
	open.text = "VISUAL_OPTIONS"
	_normal_options.add_child(open)
	_normal_options.move_child(open, 2)
	_graphics = VBoxContainer.new()
	_graphics.add_theme_constant_override("separation", 8)
	pause_menu.add_child(_graphics)
	_graphics.hide()
	open.pressed.connect(func() -> void:
		_normal_options.hide()
		_graphics.show()
		(_graphics.get_child(1) as Control).grab_focus()
	)
	_add_label("VISUAL_OPTIONS")
	var quality: OptionButton = OptionButton.new()
	for key: String in ["low", "medium", "high", "ultra", "deck"]:
		quality.add_item("QUALITY_" + key.to_upper())
	quality.selected = ["low", "medium", "high", "ultra", "deck"].find(_preferences.quality)
	_graphics.add_child(quality)
	quality.item_selected.connect(func(index: int) -> void:
		var candidate: UserPreferences = Settings.snapshot()
		candidate.quality = ["low", "medium", "high", "ultra", "deck"][index]
		_save_graphics(candidate)
	)
	_toggle("GRAPHICS_EFFECTS", _preferences.graphics_effects, "graphics_effects")
	_toggle("GRAPHICS_MSAA", _preferences.msaa, "msaa")
	_toggle("GRAPHICS_SDFGI", _preferences.experimental_sdfgi, "experimental_sdfgi")
	_add_label("GRAPHICS_SHARPEN")
	var sharp: HSlider = HSlider.new()
	sharp.max_value = 1.0
	sharp.step = 0.05
	sharp.value = _preferences.sharpness
	_graphics.add_child(sharp)
	sharp.value_changed.connect(func(value: float) -> void:
		var candidate: UserPreferences = Settings.snapshot()
		candidate.sharpness = value
		_save_graphics(candidate)
	)
	if OS.is_debug_build():
		_add_label("RESTORE_DEBUG")
		var stage_select: OptionButton = OptionButton.new()
		stage_select.add_item("RESTORE_AUTO")
		for index: int in range(4):
			stage_select.add_item("RESTORE_%d" % index)
		_graphics.add_child(stage_select)
		stage_select.item_selected.connect(func(index: int) -> void: atmosphere.force_stage(index - 1))
		var scanner: CheckButton = CheckButton.new()
		scanner.text = "SCANNER_PREVIEW"
		_graphics.add_child(scanner)
		scanner.toggled.connect(set_scanner_preview)
		var compass: CheckButton = CheckButton.new()
		compass.text = "COMPASS_PREVIEW"
		_graphics.add_child(compass)
		compass.toggled.connect(set_compass_preview)
	var back: Button = Button.new()
	back.text = "GAME_RESUME"
	_graphics.add_child(back)
	back.pressed.connect(func() -> void:
		_graphics.hide()
		_normal_options.show()
		set_paused(false)
	)

func _add_label(key: String) -> void:
	var label_node: Label = Label.new()
	label_node.text = key
	_graphics.add_child(label_node)

func _toggle(key: String, value: bool, field: String) -> void:
	var toggle: CheckButton = CheckButton.new()
	toggle.text = key
	toggle.button_pressed = value
	_graphics.add_child(toggle)
	toggle.toggled.connect(func(enabled: bool) -> void:
		var candidate: UserPreferences = Settings.snapshot()
		candidate.set(field, enabled)
		_save_graphics(candidate)
	)

func _save_graphics(candidate: UserPreferences) -> void:
	Settings.apply(candidate)
	if Settings.persist() != OK:
		_message("UI_ERROR_SETTINGS")

func set_scanner_preview(enabled: bool) -> void:
	_scanner = enabled
	for record: PileRecord in items.values():
		if record.batch != null and record.batch.shared_pool != null:
			record.batch.shared_pool.set_scan(record.instance_id, 1.0 if enabled else 0.0)
		elif record.body != null:
			var pulse: ShaderMaterial = ShaderMaterial.new()
			pulse.shader = preload("res://shaders/scanner_pulse.gdshader")
			pulse.set_shader_parameter("strength", 1.0)
			for child: Node in record.body.find_children("*", "MeshInstance3D", true, false):
				(child as MeshInstance3D).material_overlay = pulse if enabled else null

func set_compass_preview(enabled: bool) -> void:
	for mesh: MeshInstance3D in _compass:
		mesh.queue_free()
	_compass.clear()
	if not enabled:
		return
	for shelf: ShelfView in shelves.values():
		var ghost: MeshInstance3D = MeshInstance3D.new()
		var mesh: BoxMesh = BoxMesh.new()
		mesh.size = Vector3(shelf.definition.grid_size) * shelf.definition.cell_size
		ghost.mesh = mesh
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = preload("res://shaders/compass_glow.gdshader")
		material.set_shader_parameter("color", Color(shelf.definition.accepted_category.color, 0.14))
		ghost.material_override = material
		ghost.ignore_occlusion_culling = true
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shelf.add_child(ghost)
		ghost.position = Vector3(mesh.size.x * 0.5, mesh.size.y * 0.5, -mesh.size.z * 0.5)
		_compass.append(ghost)

func _new_render_node(node: Node) -> void:
	if node is MultiMeshInstance3D and is_ancestor_of(node):
		QualityController.configure_batch(node as MultiMeshInstance3D, QualityController.load_profile(_preferences.quality))

func set_paused(paused: bool) -> void:
	super.set_paused(paused)
	if not paused and _graphics != null:
		_graphics.hide()
		_normal_options.show()
