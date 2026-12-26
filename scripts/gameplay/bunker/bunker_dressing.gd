class_name BunkerDressing
extends Node3D
## Emissive fittings and signs are separate from the structural lightmap.
const FONT: Font = preload("res://assets/ui/fonts/JetBrainsMono.ttf")
const LAMP: Color = Color(1.0, 0.82, 0.48)
const INK: Color = Color(0.075, 0.15, 0.145)

func configure(kit: Node3D, definition: BunkerDef, atmospheres: Dictionary[StringName, RoomAtmosphere]) -> void:
	var paint: StandardMaterial3D = _paint(INK)
	var amber: StandardMaterial3D = _paint(LAMP)
	for data: BunkerRoomDef in definition.rooms:
		var id: StringName = data.room.id
		var atmosphere: RoomAtmosphere = atmospheres[id]
		var wing: Node3D = kit.get_node("Rooms/%s" % id) as Node3D
		if definition.halls != null:
			OpenHallBuilder.dress(self, data, atmosphere, definition.halls)
			continue
		_surface_finish(wing, data)
		BunkerFittings.new().install(wing, data)
		# Keep room names above the entry instead of behind the supplies.
		var title: Label3D = wing.get_node("Name") as Label3D
		title.pixel_size = 0.007
		title.modulate = Color(1, 0.91, 0.68)
		if not is_zero_approx(data.origin.x):
			title.position = Vector3(-signf(data.origin.x) * 7.82, 3.24, 0)
			title.rotation.y = signf(data.origin.x) * PI * 0.5
		var plaque: MeshInstance3D = _box(data.origin + title.position - title.basis.z * .045, Vector3(3.5,.55,.07), paint)
		plaque.basis = title.basis
		for index: int in range(atmosphere.lights.size()):
			var fixture: MeshInstance3D = wing.get_node("Fixture%d" % index) as MeshInstance3D
			var bulb: StandardMaterial3D = StandardMaterial3D.new()
			bulb.emission_enabled = true
			bulb.emission = atmosphere.lights[index].light_color
			bulb.albedo_color = INK
			var strip: MeshInstance3D = _box(fixture.position + data.origin - Vector3.UP * 0.05, Vector3(1.48, 0.035, 0.14), bulb)
			atmosphere.bulbs.append(strip)
		atmosphere.advance(0.0)
		var side: float = signf(data.origin.x)
		if side == 0:
			if not definition.destinations.is_empty():
				_delivery_sign(data.origin + Vector3(0, 3.15, -data.size.z * 0.5 - 0.1), PI, data, definition, paint)
			continue
		# The face points into the central aisle so the room is named before entry.
		var header: Vector3 = Vector3(side * 5.93, data.origin.y + 3.13, data.origin.z)
		if definition.destinations.is_empty():
			_box(header, Vector3(0.12, 0.66, 3.2), paint)
			_sign(header - Vector3.RIGHT * side * 0.08, -side * PI * 0.5, String(data.room.name_key))
		else:
			_delivery_sign(header, -side * PI * 0.5, data, definition, paint)
		for end: float in [-1.0, 1.0]:
			_box(header + Vector3(0, -1.72, end * 1.48), Vector3(0.15, 2.78, 0.07), amber)
		_box(header + Vector3(0, -0.35, 0), Vector3(0.15, 0.055, 3.2), amber)
	var lights: ServiceLights = preload("res://scenes/props/kit/service_lights.tscn").instantiate() as ServiceLights
	add_child(lights)
	lights.install(kit.get_node("Hub") as Node3D, definition)
	for name_id: String in ["CRT", "TapePlayer", "LogReader"]:
		var device: Node3D = kit.get_node(name_id) as Node3D
		var base: Vector3 = device.position - Vector3.UP * 0.34
		_box(base, Vector3(0.79, 0.08, 0.46), paint)
		var height: float = base.y - 0.04
		_box(Vector3(base.x, height * 0.5, base.z), Vector3(0.17, height, 0.17), paint)
		_box(device.position + Vector3(0.24, -0.22, 0.2), Vector3(0.09, 0.03, 0.02), amber)
	# The single shared radio sits on top of the living quarters terminal.
	var receiver: Vector3 = atmospheres[definition.living_room]._radio.global_position
	if definition.halls != null:
		receiver = definition.halls.terminal + Vector3.UP * .51
		atmospheres[definition.living_room]._radio.global_position = receiver
	_box(receiver, Vector3(0.49, 0.28, 0.21), paint)
	for row: int in range(5):
		_box(receiver + Vector3(-0.091, -0.07 + row * 0.035, 0.11), Vector3(0.22, 0.012, 0.015), amber)
	_box(receiver + Vector3(0.12, 0.059, 0.11), Vector3(0.15, 0.045, 0.015), amber)
	for side: float in [0.08, 0.16]:
		_box(receiver + Vector3(side, -0.045, 0.12), Vector3(0.048, 0.048, 0.042), amber)
	# Close the overlook beyond the vault, keeping the stairs and door unobstructed.
	var vista: MeshInstance3D = MeshInstance3D.new()
	var sky: QuadMesh = QuadMesh.new()
	sky.size = Vector2(36, 15)
	vista.mesh = sky
	var morning: ShaderMaterial = ShaderMaterial.new()
	morning.shader = preload("res://shaders/morning.gdshader")
	vista.material_override = morning
	vista.position = definition.daylight_position + Vector3(0, 7, -6)
	add_child(vista)
	var sill: MeshInstance3D = _box(definition.daylight_position + Vector3(0, 0.55, -4.9), Vector3(12, 1.1, 0.32), paint)
	var stop: StaticBody3D = StaticBody3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(12, 5, 0.32)
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 1.95
	stop.add_child(collision)
	sill.add_child(stop)
	_box(sill.position + Vector3.UP * 0.56, Vector3(12, 0.04, 0.36), amber)
	var sunrise: OmniLight3D = OmniLight3D.new()
	sunrise.position = definition.daylight_position + Vector3(0, 2.6, -2.0)
	sunrise.light_color = LAMP
	sunrise.light_energy = 6.0
	sunrise.omni_range = 9.0
	add_child(sunrise)

func _paint(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material

func _box(point: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = material
	instance.position = point
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance

func _sign(point: Vector3, yaw: float, key: String) -> void:
	var label: Label3D = Label3D.new()
	label.font = FONT
	label.text = key
	label.font_size = 42
	label.pixel_size = 0.006
	label.modulate = Color(1, 0.91, 0.68)
	label.position = point
	label.rotation.y = yaw
	add_child(label)

# The same models appear on the doorway and in the pickup prompt. Use translated
# category names too, including both tool and electronics racks in the workshop.
func _delivery_sign(center: Vector3, yaw: float, data: BunkerRoomDef, definition: BunkerDef, paint: Material) -> void:
	var face: Basis = Basis(Vector3.UP, yaw)
	# Bring the panel past the conduit and steel door posts.
	var front: Vector3 = center + face.z * 0.36
	var categories: Array[CategoryDef] = []
	for section: ShelfSectionDef in data.room.sections:
		if not categories.has(section.accepted_category):
			categories.append(section.accepted_category)
	var board: MeshInstance3D = _box(center + face.z * 0.15, Vector3(4.56, 0.66, 0.38), paint)
	board.basis = face
	_sign(front + Vector3.UP * 0.11, yaw, String(data.room.name_key))
	for i: int in categories.size():
		var offset: float = (float(i) - (categories.size() - 1) * 0.5) * 1.44
		var tag: Label3D = Label3D.new()
		tag.font = FONT
		tag.font_size = 34
		tag.pixel_size = 0.0046
		tag.text = categories[i].name_key
		tag.modulate = categories[i].color.lightened(0.48)
		tag.position = front + face * Vector3(offset, -0.17, 0)
		tag.basis = face
		add_child(tag)
	var index: int = 0
	for item: ItemDef in definition.catalog.items:
		if item.subcategory != &"dispatch" or item.category not in categories:
			continue
		var x: float = -1.92 if index == 0 else 1.92
		var tile: MeshInstance3D = _box(front + face.x * x, Vector3(0.58, 0.56, 0.03), _paint(item.category.color.lightened(0.35)))
		tile.basis = face
		var sample: Sprite3D = Sprite3D.new()
		sample.texture = item.icon
		sample.pixel_size = 0.63 / item.icon.get_width()
		sample.position = tile.position + face.z * 0.025
		sample.basis = face
		add_child(sample)
		index += 1
		if index == 2:
			break

func _surface_finish(wing: Node3D, data: BunkerRoomDef) -> void:
	var finish: ShaderMaterial = ShaderMaterial.new()
	finish.shader = preload("res://shaders/bunker_finish.gdshader")
	finish.set_shader_parameter("room_center", data.origin)
	finish.set_shader_parameter("room_half_width", data.size.x * 0.5)
	for block: Node in wing.get_node("Architecture").get_children():
		var surface: MeshInstance3D = block as MeshInstance3D
		if surface == null:
			continue
		var paint: StandardMaterial3D = surface.material_override as StandardMaterial3D
		if paint != null and paint.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			surface.material_override = finish
