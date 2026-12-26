class_name ShelfView
extends Node3D

@export var definition: ShelfSectionDef
@export var tuning: InteractionTuning
@export var support_base_y: float = 0.0

var label: Label3D
var target: Area3D
var _strip: MeshInstance3D
var _placed: Dictionary[int, ItemBatch] = {}
var batches: Dictionary[StringName, ItemBatch] = {}
var render_pool: AtlasBatchPool
var _poses: Dictionary[int, Transform3D] = {}
var _goals: Dictionary[int, Transform3D] = {}
var _hidden: Dictionary[int, bool] = {}
var _motion: Dictionary[int, Tween] = {}
var _plate_material: ShaderMaterial
var _flash: Tween
var _complete: bool = false
var _frame_body: StaticBody3D

var high_contrast: bool = false
var wide_sign: bool = false
var rack_finish: ShaderMaterial

func _ready() -> void:
	_frame_body = StaticBody3D.new()
	add_child(_frame_body)
	render_pool = AtlasBatchPool.new()
	render_pool.reserve = definition.capacity()
	add_child(render_pool)
	var volume: Vector3 = Vector3(definition.grid_size) * definition.cell_size
	var thickness: float = definition.frame_thickness
	var support_height: float = maxf(0.0, global_position.y - support_base_y)
	_box(Vector3(volume.x + thickness * 2.0, thickness, volume.z + thickness * 2.0), Vector3(volume.x * 0.5, -thickness * 0.5, -volume.z * 0.5))
	_box(Vector3(volume.x + thickness * 2.0, thickness, volume.z + thickness * 2.0), Vector3(volume.x * 0.5, volume.y + thickness, -volume.z * 0.5))
	for x: float in [-thickness * 0.5, volume.x + thickness * 0.5]:
		_box(Vector3(thickness, support_height + volume.y, thickness), Vector3(x, (volume.y - support_height) * 0.5, 0))
		_box(Vector3(thickness, support_height + volume.y, thickness), Vector3(x, (volume.y - support_height) * 0.5, -volume.z))
	if rack_finish != null:
		# The liner sits behind the last slot and has no pickup or movement collision.
		_box(Vector3(volume.x, volume.y, .012), Vector3(volume.x * .5, volume.y * .5, -volume.z - .007), false)
	if definition.interior_tiers:
		for layer: int in range(1, definition.grid_size.y):
			_box(Vector3(volume.x, thickness, volume.z), Vector3(volume.x * 0.5, float(layer) * definition.cell_size.y - thickness * 0.5, -volume.z * 0.5))
	if definition.fill_pattern == ShelfSectionDef.FillPattern.HANGING_HOOKS:
		for x: int in range(definition.grid_size.x):
			for y: int in range(definition.grid_size.y):
				_box(Vector3(0.018, 0.04, volume.z * 0.6), Vector3((float(x) + 0.5) * definition.cell_size.x, float(y + 1) * definition.cell_size.y, -volume.z * 0.5), false)
	elif definition.fill_pattern == ShelfSectionDef.FillPattern.CRATE_BIN:
		_box(Vector3(volume.x, volume.y * 0.2, thickness), Vector3(volume.x * 0.5, volume.y * 0.1, 0), false)
	var plate_width: float = maxf(volume.x + thickness * 2.0, definition.plate_min_width)
	_box(Vector3(plate_width, definition.plate_height, thickness), Vector3(volume.x * 0.5, volume.y + definition.plate_offset, -thickness))
	_box(Vector3(thickness, definition.plate_offset, thickness), Vector3(volume.x * 0.5, volume.y + definition.plate_offset * 0.5, -thickness))
	var color_strip: MeshInstance3D = _box(Vector3(thickness, definition.plate_height, thickness * 0.2), Vector3(volume.x * 0.5 - plate_width * 0.5 + thickness, volume.y + definition.plate_offset, -thickness * 0.4), false)
	_plate_material = ShaderMaterial.new()
	_plate_material.shader = preload("res://shaders/category_plate.gdshader")
	_plate_material.set_shader_parameter("category_color", definition.accepted_category.color)
	color_strip.material_override = _plate_material
	label = Label3D.new()
	label.font = preload("res://assets/ui/fonts/JetBrainsMono.ttf")
	label.font_size = definition.label_font_size
	label.pixel_size = definition.label_pixel_size
	if wide_sign:
		label.pixel_size = definition.label_pixel_size * 1.85
		label.outline_size = 5
	else:
		label.outline_size = 2
	label.position = Vector3(volume.x * 0.5, volume.y + definition.plate_offset, thickness * 0.3)
	add_child(label)
	set_count(0)
	_strip = _box(Vector3(volume.x, thickness * 0.5, thickness), Vector3(volume.x * 0.5, -thickness, 0.01), false)
	target = Area3D.new()
	target.collision_layer = 8
	target.collision_mask = 0
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(maxf(volume.x, plate_width), volume.y + 0.8, volume.z + thickness * 2.0)
	collision.shape = shape
	collision.position = Vector3(volume.x * 0.5, volume.y * 0.5 + 0.25, -volume.z * 0.5)
	target.add_child(collision)
	add_child(target)

func target_point() -> Vector3:
	var volume: Vector3 = Vector3(definition.grid_size) * definition.cell_size
	return to_global(Vector3(volume.x * 0.5, volume.y * 0.5, 0.0))

func set_count(count: int) -> void:
	_complete = count == definition.capacity()
	if _plate_material != null:
		_plate_material.set_shader_parameter("complete", 1.0 if _complete else 0.0)
	label.text = "%s %s\n%d / %d" % [definition.accepted_category.symbol(), tr(definition.accepted_category.name_key), count, definition.capacity()]
	if wide_sign:
		label.text = label.text.replace("\n", "   ")
		var width: float = maxf(definition.plate_min_width, definition.grid_size.x * definition.cell_size.x)
		var pixels: float = label.font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
		label.pixel_size = minf(definition.label_pixel_size * 1.85, (width - 0.12) / maxf(pixels, 1.0))
	label.modulate = _label_color()

func _label_color() -> Color:
	if high_contrast:
		return Color.WHITE
	var color: Color = definition.complete_color if _complete else definition.accepted_category.color
	return color.lerp(Color(1.0, .96, .81), .43) if rack_finish != null else color

func refresh(state: SectionState, model: OrganizingSession, hidden_instance: int = -1) -> void:
	var grouped: Dictionary[StringName, Array] = {}
	for id: int in state.instances:
		var type: StringName = model.instances[id]
		if not grouped.has(type):
			grouped[type] = []
		grouped[type].append(id)
	for type: StringName in grouped:
		grouped[type].sort()
	if hidden_instance >= 0:
		_hidden[hidden_instance] = true
	for slot: SlotPlacement in state.layout.slots:
		var instance_id: int = grouped[slot.item_id][slot.ordinal]
		_goals[instance_id] = slot.transform
		if not batches.has(slot.item_id):
			var batch: ItemBatch = ItemBatch.new()
			add_child(batch)
			var item: ItemDef = model.definitions[slot.item_id]
			batch.configure(item.render_data, definition.capacity(), render_pool if item.atlas_enabled else null)
			batches[slot.item_id] = batch
		if not _placed.has(instance_id):
			_placed[instance_id] = batches[slot.item_id]
			_placed[instance_id].insert(instance_id, slot.transform)
			_set_pose(slot.transform, instance_id)
		elif _poses[instance_id] != slot.transform:
			if _motion.has(instance_id) and _motion[instance_id].is_valid():
				_motion[instance_id].kill()
			_motion[instance_id] = create_tween()
			_motion[instance_id].tween_method(_set_pose.bind(instance_id), _poses[instance_id], slot.transform, tuning.settle_seconds)
	set_count(state.layout.occupied_cells)
	if state.complete:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = definition.complete_color
		material.emission_enabled = true
		material.emission = definition.complete_color
		material.emission_energy_multiplier = 0.0
		_strip.material_override = material
		create_tween().tween_property(material, "emission_energy_multiplier", 1.0, tuning.feedback_seconds * 0.5)

func _set_pose(pose: Transform3D, instance_id: int) -> void:
	_poses[instance_id] = pose
	_placed[instance_id].set_pose(instance_id, pose, _hidden.has(instance_id))

func pose_for(instance_id: int) -> Transform3D:
	return _goals[instance_id]

func item_surface_count() -> int:
	var count: int = render_pool.draw_count()
	for batch: ItemBatch in batches.values():
		if batch.shared_pool == null and not batch.ids.is_empty():
			count += batch.descriptor.surface_count()
	return count

func reveal(instance_id: int, motion_reduced: bool) -> void:
	if not _placed.has(instance_id):
		return
	_hidden.erase(instance_id)
	var pose: Transform3D = _goals[instance_id]
	_placed[instance_id].set_pose(instance_id, pose)
	if not motion_reduced:
		var squashed: Transform3D = pose
		squashed.basis = pose.basis.scaled_local(Vector3(1.08, 0.88, 1.08))
		if _motion.has(instance_id) and _motion[instance_id].is_valid():
			_motion[instance_id].kill()
		_motion[instance_id] = create_tween()
		_motion[instance_id].tween_method(_set_pose.bind(instance_id), squashed, pose, tuning.settle_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func reject() -> void:
	if _flash != null and _flash.is_valid():
		_flash.kill()
	label.modulate = Color(0.95, 0.65, 0.25)
	_flash = create_tween()
	_flash.tween_property(label, "modulate", _label_color(), tuning.settle_seconds * 3.0)

func _box(size: Vector3, center: Vector3, solid: bool = true) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = rack_finish if rack_finish != null else definition.frame_material
	instance.position = center
	add_child(instance)
	if solid:
		var collision: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		collision.position = center
		_frame_body.add_child(collision)
	return instance
