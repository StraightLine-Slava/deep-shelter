class_name OpenHallBuilder
extends RefCounted
## Keep the existing stair flight, vault, readers and restoration controllers.
## Replace enclosed geometry before entering the tree, including its occluders.
const GOLD: Color = Color("ffc05a")
const BLUE: Color = Color("89e3df")
const STEEL: Color = Color("24383b")

static func prepare(kit: Node3D, world: BunkerDef, tuning: ProgressionTuning) -> void:
	var plan: OpenHallPlan = world.halls
	(kit.get_node("LightmapGI") as LightmapGI).light_data = null
	tuning.terminal_position = plan.terminal
	tuning.cart_position = plan.cart
	tuning.poster_position = Vector3(-21.85, 1.8, -26)
	tuning.cat_position = Vector3(-1.7, 0, -27)
	tuning.cat_home_bounds = AABB(Vector3(-20, -0.2, -29), Vector3(40, 4, 15))
	(kit.get_node("CRT") as Node3D).position = plan.terminal
	(kit.get_node("LogReader") as Node3D).position = plan.readers
	(kit.get_node("TapePlayer") as Node3D).position = plan.readers + Vector3.RIGHT * 1.3
	(kit.get_node("DisplayCabinet") as Node3D).position = plan.cabinet
	var hub: Node3D = kit.get_node("Hub") as Node3D
	for node: Node in hub.get_children():
		var key: String = node.name
		if not (node is Light3D or key.begins_with("Step") or key.begins_with("Guard") or key.begins_with("Rail")):
			node.free()
	for wing: BunkerRoomDef in world.rooms:
		var base: Node3D = kit.get_node("Rooms/" + wing.room.id) as Node3D
		for node: Node in base.get_children():
			if not (node is RoomAtmosphere or String(node.name).begins_with("Light")):
				node.free()
		base.position = plan.center(wing) + plan.face(wing.room.id).z * 5.5
	var upper: Material = _finish(0.0)
	var lower: Material = _finish(-5.0)
	_slab(hub, Vector3(0, -5.1, -7), Vector3(44, .2, 46), lower)
	_slab(hub, Vector3(0, 4.65, -7), Vector3(44, .2, 46), upper)
	for side: float in [-1.0, 1.0]:
		_slab(hub, Vector3(side * 11.9, -.1, -7), Vector3(20.2, .2, 46), upper)
		_slab(hub, Vector3(side * 22.1, 2.25, -7), Vector3(.2, 4.7, 46), upper)
		_slab(hub, Vector3(side * 22.1, -2.55, -7), Vector3(.2, 4.9, 46), lower)
		_slab(hub, Vector3(side * 14, -2.6, -30.1), Vector3(16, 4.8, .2), lower)
	_slab(hub, Vector3(0, -.1, -21), Vector3(3.6, .2, 18), upper)
	_slab(hub, Vector3(0, -.1, 12), Vector3(3.6, .2, 8), upper)
	_slab(hub, Vector3(0, 2.25, -30.1), Vector3(44, 4.7, .2), upper)
	_slab(hub, Vector3(0, 2.25, 16.1), Vector3(44, 4.7, .2), upper)
	_slab(hub, Vector3(0, -2.55, 16.1), Vector3(44, 4.9, .2), lower)
	for level: int in [1, 2]:
		var y: float = -5.0 if level == 1 else 0.0
		var accent: Color = BLUE if level == 1 else GOLD
		for side: float in [-1, 1]:
			var mark: Label3D = Label3D.new()
			mark.font = BunkerDressing.FONT
			mark.text = "0%d" % level
			mark.font_size = 110
			mark.pixel_size = .024
			mark.modulate = accent
			mark.rotation.y = PI
			mark.position = Vector3(side * 12.4, y + 2.1, 15.93)
			hub.add_child(mark)
			_slab(hub, Vector3(side * 12.4, y + .75, 15.9), Vector3(3.2, .08, .04), _paint(accent), false)
	# No access under the stairs. Protect the far end of the upper opening.
	var steel: StandardMaterial3D = _paint(STEEL)
	_slab(hub, Vector3(0, .48, -12), Vector3(3.63, .96, .1), steel)
	for i: int in 28:
		var step: MeshInstance3D = hub.get_node("Step%d" % i) as MeshInstance3D
		var bottom: float = step.position.y - step.get_aabb().size.y * 0.5
		if bottom > -4.99:
			_slab(hub, Vector3(0, (bottom - 5) * .5, step.position.z), Vector3(3.22, bottom + 5, .715), steel)
	_stair_sign(hub, Vector3(0, -1.25, -12.55), PI, "HALLS_UP", GOLD)
	_stair_sign(hub, Vector3(0, 3.5, 8.6), 0, "HALLS_DOWN", BLUE)
	_board(hub, Vector3(0, 2.65, -28.65), Basis.IDENTITY, "HALLS_TERMINAL", GOLD)
	_board(hub, Vector3(2.65, 2.65, -28.65), Basis.IDENTITY, "ROOM_LIBRARY", BLUE)
	_ceiling(hub, world)

static func _finish(y: float) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = preload("res://shaders/bunker_finish.gdshader")
	material.set_shader_parameter("room_center", Vector3(0, y, -7))
	material.set_shader_parameter("room_half_width", 22.0)
	return material

static func _paint(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material

static func _slab(parent: Node3D, point: Vector3, size: Vector3, material: Material, solid: bool = true) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = point
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	if solid:
		var body: StaticBody3D = StaticBody3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		var collider: CollisionShape3D = CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		node.add_child(body)
	return node

static func _board(parent: Node3D, point: Vector3, face: Basis, key: String, color: Color, width: float = 2.58) -> void:
	var board: MeshInstance3D = _slab(parent, point, Vector3(width, .62, .10), _paint(STEEL), false)
	board.basis = face
	_slab(board, Vector3(0, -.29, .058), Vector3(width, .04, .012), _paint(color), false)
	var title: Label3D = Label3D.new()
	title.font = BunkerDressing.FONT
	title.text = key
	title.pixel_size = minf(.0074, width / 530.0)
	title.font_size = 40
	title.modulate = color
	title.position.z = .06
	title.outline_size = 2
	board.add_child(title)

static func _stair_sign(hub: Node3D, point: Vector3, yaw: float, key: String, color: Color) -> void:
	_board(hub, point, Basis(Vector3.UP, yaw), key, color, 4.3)
	for side: float in [-1.0, 1.0]:
		_slab(hub, point + Vector3(side * 1.45, .68, 0), Vector3(.05, .83, .05), _paint(STEEL), false)
		_slab(hub, point + Vector3(side * 1.82, -3.49 if yaw == 0 else -3.74, 0), Vector3(.09, .025, 6), _paint(color), false)

static func _ceiling(hub: Node3D, world: BunkerDef) -> void:
	# Four rows of lamps on each floor. Each bank controls its nearby lamps.
	var order: Dictionary[StringName, Vector2] = {
		&"workshop": Vector2(-16, -7), &"library": Vector2(-7, -11),
		&"living": Vector2(15, -18), &"infirmary": Vector2(15, 4), &"airlock": Vector2(6, -4),
		&"armory": Vector2(-12, -18), &"pantry": Vector2(-12, 4),
		&"generator": Vector2(12, -18), &"cold": Vector2(12, 4)
	}
	var housing: StandardMaterial3D = _paint(STEEL)
	for wing: BunkerRoomDef in world.rooms:
		var base: Node3D = hub.get_parent().get_node("Rooms/" + wing.room.id) as Node3D
		var center: Vector2 = order[wing.room.id]
		for i: int in 5:
			var point: Vector2 = center
			if wing.room.id in [&"airlock", &"library", &"workshop"]:
				point.y = -25 + i * 9
			elif i < 4:
				point += Vector2(4.5 if i % 2 else -4.5, 5 if i < 2 else -5)
			var position: Vector3 = Vector3(point.x, wing.origin.y + 4.16, point.y)
			(base.get_node("Light%d" % i) as Light3D).position = position - base.position - Vector3.UP * .32
			_slab(hub, position, Vector3(2.88,.13,.38), housing, false)
	for y: float in [0.0, -5.0]:
		for x: float in [-16, -7, 7, 16]:
			_slab(hub, Vector3(x, y + 4.38, -7), Vector3(.17, .33, 46), housing, false)
		for side: float in [-1.0, 1.0]:
			_slab(hub, Vector3(side * 2.8, y + .006, -7), Vector3(.055, .01, 46), _paint(GOLD if y == 0 else BLUE), false)

static func dress(parent: Node3D, wing: BunkerRoomDef, atmosphere: RoomAtmosphere, plan: OpenHallPlan) -> void:
	var color: Color = GOLD if wing.floor_index == 0 else BLUE
	var center: Vector3 = plan.center(wing)
	var face: Basis = plan.face(wing.room.id)
	_board(parent, center + Vector3.UP * 4.01 + face.z * .18, face, OpenHallPlan.bank_key(wing), color, 5.6)
	for lamp: Light3D in atmosphere.lights:
		var bulb: StandardMaterial3D = StandardMaterial3D.new()
		bulb.emission_enabled = true
		bulb.albedo_color = STEEL
		atmosphere.bulbs.append(_slab(parent, lamp.global_position + Vector3.UP * .23, Vector3(2.61, .065, .24), bulb, false))
	atmosphere.advance(0.0)
