class_name BunkerFittings
extends RefCounted
## Non-colliding fittings mounted on the existing room kit. One batch per
## primitive type and room keeps the small clips and hardware out of the scene tree.
const STEEL: Color = Color(0.38, 0.46, 0.46)
const DARK: Color = Color(0.14, 0.21, 0.22)
const COPPER: Color = Color(0.78, 0.38, 0.17)
const BRASS: Color = Color(0.95, 0.67, 0.28)

var _boxes: Array[Transform3D] = []
var _box_colors: Array[Color] = []
var _pipes: Array[Transform3D] = []
var _pipe_colors: Array[Color] = []

func install(wing: Node3D, data: BunkerRoomDef) -> void:
	var span: float = data.size.x * 0.5
	var ceiling: float = data.size.y
	for side: float in [-1.0, 1.0]:
		for line: int in range(2):
			var x: float = side * (2.78 + 0.28 * line)
			var y: float = ceiling - 0.21
			var radius: float = 0.093 if line == 0 else 0.052
			_pipe(Vector3(x, y, 0), radius, data.size.z - 0.25, STEEL if line == 0 else COPPER)
			for z: float in [-6., -3., 0., 3., 6.]:
				_pipe(Vector3(x, y, z), radius + 0.026, 0.11, DARK)
				_box(Vector3(x, y + 0.11, z), Vector3(0.055, 0.22, 0.07), STEEL)
	for z: float in [-6., 0., 6.]:
		_box(Vector3(0, ceiling - 0.052, z), Vector3(data.size.x - 0.22, 0.10, 0.15), DARK)
	# Recessed entry casing, clear of the existing opening.
	var axis: float = signf(data.origin.x)
	var basis: Basis = Basis(Vector3.UP, axis * PI * 0.5)
	var center: Vector3 = basis * Vector3(0, 0, -span + 0.17)
	for side: float in [-1., 1.]:
		# Frame the glazed bays beside the door, leaving the sightline open.
		var bay: Vector3 = center + basis * Vector3(4.25 * side, 1.95, 0)
		for edge: float in [-1., 1.]:
			_box(bay + basis * Vector3(1.25 * edge,0,0), Vector3(.11,1.60,.16), DARK, basis)
			_box(bay + basis * Vector3(.42 * edge,0,0), Vector3(.043,1.5,.068), STEEL, basis)
			_box(bay + Vector3.UP * .75 * edge, Vector3(2.64,.115,.22), DARK, basis)
		_box(bay + basis * Vector3(0,-.72,.116), Vector3(2.56,.028,.018), BRASS, basis)
		_box(bay + Vector3.UP * .32, Vector3(2.5,.052,.08), STEEL, basis)
		var jamb: Vector3 = center + basis * Vector3(1.62 * side, 1.36, 0)
		_box(jamb, Vector3(0.2, 2.72, 0.15), DARK, basis)
		for i: int in range(7):
			_box(jamb + basis * Vector3(0, -1.17 + 0.17*i, 0.08), Vector3(.18, .083, .014), BRASS, basis)
	_box(center + Vector3.UP * 2.78, Vector3(3.44, 0.16, 0.15), DARK, basis)
	for child: Node in wing.get_children():
		if not child is Node3D or not String(child.name).begins_with("Furniture"):
			continue
		var origin: Vector3 = (child as Node3D).position
		if child.has_node("Door"):
			_box(origin + Vector3(0, .9, .334), Vector3(.028, 1.58, .02), DARK)
			for side: float in [-1., 1.]:
				_box(origin + Vector3(side*.12, .94, .36), Vector3(.04, .26, .055), BRASS)
				for row: int in range(5):
					_box(origin + Vector3(side*.34, 1.33+.052*row, .336), Vector3(.37, .024, .02), DARK)
		if child.has_node("Top"):
			for edge: float in [-1., 1.]:
				_box(origin + Vector3(0, .81, edge*.473), Vector3(2, .088, .055), STEEL)
				_box(origin + Vector3(edge, .9, 0), Vector3(.069, .126, 1.106), DARK)
			for n: int in range(5):
				_box(origin + Vector3(0, .96, -.44+.22*n), Vector3(2.18, .004, .009), DARK)
			_work_light(wing, origin + Vector3(0, ceiling - .6, 0), data.room.restoration)
	var pipe: CylinderMesh = CylinderMesh.new()
	pipe.top_radius = 1.
	pipe.bottom_radius = 1.
	pipe.height = 1.
	pipe.radial_segments = 10
	pipe.rings = 0
	_batch(wing, pipe, _pipes, _pipe_colors)
	_batch(wing, BoxMesh.new(), _boxes, _box_colors)

func _box(point: Vector3, size: Vector3, color: Color, basis: Basis = Basis.IDENTITY) -> void:
	_boxes.append(Transform3D(basis.scaled_local(size), point))
	_box_colors.append(color)

func _pipe(point: Vector3, radius: float, length: float, color: Color) -> void:
	var basis: Basis = Basis(Vector3.RIGHT, PI * .5)
	_pipes.append(Transform3D(basis.scaled_local(Vector3(radius, length, radius)), point))
	_pipe_colors.append(color)

func _batch(wing: Node3D, mesh: Mesh, poses: Array[Transform3D], colors: Array[Color]) -> void:
	var batch: MultiMesh = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = poses.size()
	for i: int in poses.size():
		batch.set_instance_transform(i, poses[i])
		batch.set_instance_color(i, colors[i])
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.metallic = 0.29
	material.roughness = 0.51
	var fittings: MultiMeshInstance3D = MultiMeshInstance3D.new()
	fittings.material_override = material
	fittings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fittings.multimesh = batch
	wing.add_child(fittings)

func _work_light(wing: Node3D, point: Vector3, profile: RestorationProfile) -> void:
	var lamp: SpotLight3D = SpotLight3D.new()
	lamp.position = point
	lamp.rotation.x = -PI * .5
	lamp.light_color = profile.task_light_color
	lamp.light_energy = profile.task_light_energy
	lamp.spot_range = 4.9
	lamp.spot_angle = 44.
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 11.
	lamp.distance_fade_length = 4.
	wing.add_child(lamp)
	_box(point + Vector3.UP * .11, Vector3(.56,.18,.29), DARK)
	_box(point + Vector3.UP * .35, Vector3(.04,.5,.04), STEEL)
	var bulb: StandardMaterial3D = StandardMaterial3D.new()
	bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb.albedo_color = lamp.light_color
	var diffuser: MeshInstance3D = MeshInstance3D.new()
	diffuser.mesh = BoxMesh.new()
	diffuser.material_override = bulb
	diffuser.scale = Vector3(.49,.025,.23)
	diffuser.position = point
	diffuser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wing.add_child(diffuser)
