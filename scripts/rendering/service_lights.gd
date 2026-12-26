class_name ServiceLights
extends MultiMeshInstance3D
## Additional direct light in the circulation spaces. The kit's baked sources,
## occluders, collisions and saved transforms stay in place.
@export var ceiling_energy: float
@export var ceiling_range: float
@export var entry_energy: float
@export var entry_range: float
@export var upper_color: Color
@export var lower_color: Color
@export var guide_color: Color
@export var fade_begin: float
@export var fade_length: float

# Light layers only. Rooms, railings and stairs stay on the default layer.
const UPPER: int = 1 << 1
const LOWER: int = 1 << 2
const STEEL: Color = Color("526565")
const TRIM: Color = Color("273534")
const COPPER: Color = Color("b37446")

var _parts: Array[Transform3D] = []
var _colors: Array[Color] = []
var _brightness: PackedFloat32Array = []

func install(hub: Node3D, definition: BunkerDef) -> void:
	var upper: ShaderMaterial = _finish(0.0)
	var lower: ShaderMaterial = _finish(definition.vault_position.y)
	var steps: Array[MeshInstance3D] = []
	var fixtures: Array[OmniLight3D] = []
	var tread: StandardMaterial3D = StandardMaterial3D.new()
	tread.albedo_color = STEEL
	tread.emission_enabled = true
	tread.emission = STEEL
	tread.emission_energy_multiplier = 0.27
	tread.roughness = 0.71
	var stripe: StandardMaterial3D = StandardMaterial3D.new()
	stripe.albedo_color = guide_color
	stripe.emission_enabled = true
	stripe.emission = guide_color
	stripe.emission_energy_multiplier = 0.42
	for child: Node in hub.get_children():
		if child is OmniLight3D:
			fixtures.append(child)
			continue
		var surface: MeshInstance3D = child as MeshInstance3D
		if surface == null:
			continue
		var key: String = surface.name
		if key.begins_with("StepMark"):
			surface.material_override = stripe
		elif key.begins_with("Step"):
			surface.material_override = tread
			steps.append(surface)
		elif key.begins_with("Guard"):
			if surface.position.y > 0.8:
				_guard(surface)
		elif definition.halls == null and not key.begins_with("Rail"):
			surface.layers = LOWER if surface.position.y < -0.5 else UPPER
			surface.material_override = lower if surface.layers == LOWER else upper
			if key.begins_with("Wall") or key.begins_with("CorridorWall") or key == "LowerFrontWall":
				_wall(surface)
			elif key.begins_with("Upper") and surface.position.y < 0.0:
				_ceiling_panel(surface, lower)
	# The descending flight shares the central opening with the upper level.
	# Suspend lower lights from solid side landings where no ceiling exists.
	var first: MeshInstance3D = steps.front()
	var last: MeshInstance3D = steps.back()
	var well: Vector2 = Vector2(minf(first.position.z, last.position.z), maxf(first.position.z, last.position.z))
	for fixture: OmniLight3D in fixtures:
		var point: Vector3 = fixture.position
		if point.y > 0.0:
			_fixture(point, upper_color)
		elif point.z > well.x and point.z < well.y:
			for side: float in [-1.0, 1.0]:
				_fixture(point + Vector3(3.8 * side, 0.85, 0), lower_color)
		else:
			_fixture(point + Vector3.UP * 0.85, lower_color)
	_stair(steps)
	if definition.halls == null:
		for data: BunkerRoomDef in definition.rooms:
			_entry(data)
	_batch()

func _finish(y: float) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = preload("res://shaders/bunker_finish.gdshader")
	material.set_shader_parameter("room_center", Vector3(0, y, 0))
	material.set_shader_parameter("concourse", true)
	return material

# The upper slab is also the ceiling below. Only its underside should
# receive the cool light from fixtures on the lower floor.
func _ceiling_panel(slab: MeshInstance3D, finish: ShaderMaterial) -> void:
	var bounds: AABB = slab.get_aabb()
	var panel: QuadMesh = QuadMesh.new()
	panel.size = Vector2(bounds.size.x, bounds.size.z)
	var ceiling: MeshInstance3D = MeshInstance3D.new()
	ceiling.mesh = panel
	ceiling.material_override = finish
	ceiling.layers = LOWER
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ceiling.position = slab.position + Vector3.UP * (bounds.position.y - 0.005)
	ceiling.rotation.x = PI * 0.5
	add_child(ceiling)

func _wall(surface: MeshInstance3D) -> void:
	var bounds: Vector3 = surface.get_aabb().size
	var center: Vector3 = surface.position
	var side: float = signf(center.x)
	var along: bool = bounds.x < bounds.z
	var orientation: Basis = Basis.IDENTITY if along else Basis(Vector3.UP, PI * 0.5)
	var length: float = maxf(bounds.x, bounds.z)
	if center.y < 0.0:
		# Cover the lintel gap up to the underside of the upper landing.
		_box(center + Vector3.UP * 2.4, Vector3(0.24, 0.8, length), STEEL, 0.0, orientation)
	if not along:
		return
	for height: float in [-1.93, 1.89]:
		_box(center + Vector3(-side * .19, height, 0), Vector3(.24,.15,length), TRIM)
	for height: float in [1.30, 1.52]:
		_box(center + Vector3(-side * .19, height, 0), Vector3(.135, .135, length), STEEL if height > 1.5 else COPPER)
	for i: int in range(ceili(length / 3.0)):
		var offset: float = (i + 0.5) * length / ceili(length / 3.0) - length * 0.5
		var mount: Vector3 = center + Vector3(-side * .19, 0, offset)
		_box(mount + Vector3.UP * 1.42, Vector3(.21,.56,.085), TRIM)
		_box(mount - Vector3.UP * 1.63, Vector3(.065,.18,.45), TRIM)
		_box(mount + Vector3(-side * .04,-1.63,0), Vector3(.025,.08,.34), lower_color, 1.1)

func _guard(surface: MeshInstance3D) -> void:
	var length: float = surface.get_aabb().size.z
	var spans: int = ceili(length / 2.25)
	for i: int in range(1, spans):
		var z: float = surface.position.z + length * (float(i) / spans - 0.5)
		_box(Vector3(surface.position.x, .49, z), Vector3(.085,.98,.085), STEEL)
		_box(Vector3(surface.position.x, .94, z), Vector3(.11,.06,.11), guide_color, 1.2)

func _stair(steps: Array[MeshInstance3D]) -> void:
	for i: int in steps.size():
		var step: MeshInstance3D = steps[i]
		var extent: Vector3 = step.get_aabb().size * .5
		for side: float in [-1.0, 1.0]:
			var edge: Vector3 = step.position + Vector3(side * (extent.x - .23), .014, -extent.z)
			_box(edge, Vector3(.38,.105,.022), TRIM)
			_box(edge - Vector3.BACK * .015, Vector3(.29,.042,.012), guide_color, 1.5)
			if i % 4 == 0:
				var post: Vector3 = step.position + Vector3(side * (extent.x + .1), .7, 0)
				_box(post, Vector3(.13,.38,.13), TRIM)
				_box(post, Vector3(.14,.22,.14), upper_color, 1.5)

func _entry(room: BunkerRoomDef) -> void:
	var axis: float = signf(room.origin.x)
	var orientation: Basis = Basis(Vector3.UP, axis * PI * 0.5)
	var entry: Vector3 = room.origin + orientation * Vector3(0, 0, -room.size.x * .5)
	var color: Color = room.light_color.lerp(upper_color, .38)
	if axis == 0.0:
		_light(entry + Vector3(0,2.45,.36), color, entry_energy, entry_range)
		_box(entry + Vector3(0,2.67,.21), Vector3(2.12,.065,.08), color, 1.4)
		return
	var portal: Vector3 = entry + orientation * Vector3(0,0,-4.0)
	var lantern: Vector3 = portal + orientation * Vector3(0,2.68,.8)
	_light(lantern, color, entry_energy, entry_range)
	_box(lantern + Vector3.UP * .16, Vector3(1.74,.15,.34), TRIM, 0, orientation)
	_box(lantern + Vector3.UP * .05, Vector3(1.54,.075,.22), color, 1.6, orientation)
	_box(portal + Vector3.UP * 3.68, Vector3(3.06,.67,.24), STEEL, 0, orientation)
	if room.floor_index == 1:
		_box(portal + Vector3.UP * 4.4, Vector3(3.06,.8,.24), STEEL, 0, orientation)
	for side: float in [-1.0, 1.0]:
		_box(lantern + orientation * Vector3(side * .69,.76,0), Vector3(.047,1.1,.06), STEEL, 0, orientation)
		var post: Vector3 = portal + orientation * Vector3(side * 1.62,1.47,-.22)
		_box(post, Vector3(.21,2.94,.19), TRIM, 0, orientation)
		for i: int in range(5):
			_box(post + orientation * Vector3(0, -1.2 + i * .18, -.1), Vector3(.21,.078,.025), guide_color, .23, orientation)

func _fixture(point: Vector3, color: Color) -> void:
	_light(point - Vector3.UP * .24, color, ceiling_energy, ceiling_range)
	_box(point + Vector3.UP * .09, Vector3(2.68,.135,.40), TRIM)
	for side: float in [-1.0, 1.0]:
		_box(point + Vector3(side * 1.18, .28, 0), Vector3(.055,.53,.08), STEEL)
		_box(point + Vector3(0,0,side * .10), Vector3(2.46,.069,.095), color, 1.8)
		_box(point + Vector3(side * 1.27,0,0), Vector3(.10,.10,.40), STEEL)

func _light(point: Vector3, color: Color, energy: float, reach: float) -> void:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.light_bake_mode = Light3D.BAKE_DISABLED
	lamp.light_color = color
	lamp.light_cull_mask = 1 | (LOWER if point.y < 0.0 else UPPER)
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.position = point
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = fade_begin
	lamp.distance_fade_length = fade_length
	add_child(lamp)

func _box(point: Vector3, size: Vector3, color: Color, glow: float = 0.0, orientation: Basis = Basis.IDENTITY) -> void:
	_parts.append(Transform3D(orientation.scaled_local(size), point))
	_colors.append(color)
	_brightness.append(glow)

func _batch() -> void:
	var geometry: MultiMesh = MultiMesh.new()
	geometry.transform_format = MultiMesh.TRANSFORM_3D
	geometry.use_colors = true
	geometry.use_custom_data = true
	geometry.mesh = BoxMesh.new()
	geometry.instance_count = _parts.size()
	for i: int in _parts.size():
		geometry.set_instance_transform(i, _parts[i])
		geometry.set_instance_color(i, _colors[i])
		geometry.set_instance_custom_data(i, Color(_brightness[i], 0, 0))
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = preload("res://shaders/service_fittings.gdshader")
	material_override = paint
	multimesh = geometry
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parts.clear()
	_colors.clear()
	_brightness.clear()
