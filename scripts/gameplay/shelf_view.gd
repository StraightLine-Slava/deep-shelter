class_name ShelfView
extends Node3D

@export var definition: ShelfSectionDef
@export var tuning: InteractionTuning

var label: Label3D
var target: Area3D
var _strip: MeshInstance3D
var _placed: Dictionary[int, Node3D] = {}
var _motion: Dictionary[int, Tween] = {}
var _flash: Tween

func _ready() -> void:
	var volume: Vector3 = Vector3(definition.grid_size) * definition.cell_size
	var thickness: float = definition.frame_thickness
	_box(Vector3(volume.x + thickness * 2.0, thickness, volume.z + thickness * 2.0), Vector3(volume.x * 0.5, -thickness * 0.5, -volume.z * 0.5))
	_box(Vector3(volume.x + thickness * 2.0, thickness, volume.z + thickness * 2.0), Vector3(volume.x * 0.5, volume.y + thickness, -volume.z * 0.5))
	for x: float in [-thickness * 0.5, volume.x + thickness * 0.5]:
		_box(Vector3(thickness, global_position.y + volume.y, thickness), Vector3(x, (volume.y - global_position.y) * 0.5, 0))
		_box(Vector3(thickness, global_position.y + volume.y, thickness), Vector3(x, (volume.y - global_position.y) * 0.5, -volume.z))
	var plate_width: float = maxf(volume.x + thickness * 2.0, definition.plate_min_width)
	_box(Vector3(plate_width, definition.plate_height, thickness), Vector3(volume.x * 0.5, volume.y + definition.plate_offset, -thickness))
	_box(Vector3(thickness, definition.plate_offset, thickness), Vector3(volume.x * 0.5, volume.y + definition.plate_offset * 0.5, -thickness))
	var color_strip: MeshInstance3D = _box(Vector3(thickness, definition.plate_height, thickness * 0.2), Vector3(volume.x * 0.5 - plate_width * 0.5 + thickness, volume.y + definition.plate_offset, -thickness * 0.4), false)
	var category_material: StandardMaterial3D = StandardMaterial3D.new()
	category_material.albedo_color = definition.accepted_category.color
	color_strip.material_override = category_material
	label = Label3D.new()
	label.font = preload("res://assets/ui/fonts/JetBrainsMono.ttf")
	label.font_size = definition.label_font_size
	label.pixel_size = definition.label_pixel_size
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
	label.text = "%s %s\n%d / %d" % [definition.accepted_category.symbol(), tr(definition.accepted_category.name_key), count, definition.capacity()]
	label.modulate = definition.complete_color if count == definition.capacity() else definition.accepted_category.color

func refresh(state: SectionState, model: OrganizingSession, hidden_instance: int = -1) -> void:
	for slot: SlotPlacement in state.layout.slots:
		var matching: Array[int] = []
		for id: int in state.instances:
			if model.instances[id] == slot.item_id:
				matching.append(id)
		matching.sort()
		var instance_id: int = matching[slot.ordinal]
		if not _placed.has(instance_id):
			var visual: Node3D = model.definitions[slot.item_id].scene.instantiate() as Node3D
			add_child(visual)
			visual.transform = slot.transform
			_placed[instance_id] = visual
		elif _placed[instance_id].transform != slot.transform:
			if _motion.has(instance_id) and _motion[instance_id].is_valid():
				_motion[instance_id].kill()
			_motion[instance_id] = create_tween()
			_motion[instance_id].tween_property(_placed[instance_id], "transform", slot.transform, tuning.settle_seconds)
		if instance_id == hidden_instance:
			_placed[instance_id].hide()
	set_count(state.layout.occupied_cells)
	if state.complete:
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = definition.complete_color
		material.emission_enabled = true
		material.emission = definition.complete_color
		material.emission_energy_multiplier = 0.0
		_strip.material_override = material
		create_tween().tween_property(material, "emission_energy_multiplier", 1.0, tuning.feedback_seconds * 0.5)

func reveal(instance_id: int, motion_reduced: bool) -> void:
	if not _placed.has(instance_id):
		return
	var visual: Node3D = _placed[instance_id]
	visual.show()
	if not motion_reduced:
		visual.scale = Vector3(1.08, 0.88, 1.08)
		create_tween().tween_property(visual, "scale", Vector3.ONE, tuning.settle_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func reject() -> void:
	if _flash != null and _flash.is_valid():
		_flash.kill()
	label.modulate = Color(0.95, 0.65, 0.25)
	_flash = create_tween()
	_flash.tween_property(label, "modulate", definition.accepted_category.color, tuning.settle_seconds * 3.0)

func _box(size: Vector3, center: Vector3, solid: bool = true) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = definition.frame_material
	instance.position = center
	add_child(instance)
	if solid:
		var body: StaticBody3D = StaticBody3D.new()
		var collision: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
		instance.add_child(body)
	return instance
