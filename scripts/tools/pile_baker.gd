@tool
class_name PileBaker
extends RefCounted
## Offline only. Timeout/cancellation returns null and never saves a partial bake.

var cancelled: bool = false
var error: String = ""
var last_frames: int = 0

func bake(parent: Node, settings: PileBakeSettings) -> PileData:
	error = ""
	last_frames = 0
	var issues: PackedStringArray = settings.validate()
	if not issues.is_empty():
		error = "\n".join(issues)
		return null
	var viewport: SubViewport = SubViewport.new()
	viewport.own_world_3d = true
	parent.add_child(viewport)
	PhysicsServer3D.space_set_active(viewport.find_world_3d().space, true)
	var arena: Node3D = Node3D.new()
	viewport.add_child(arena)
	_box(arena, Vector3(settings.area.x + 1, 0.2, settings.area.z + 1), Vector3(0, -0.1, 0))
	_box(arena, Vector3(0.2, settings.area.y * 2, settings.area.z + 1), Vector3(-settings.area.x * 0.5 - 0.1, settings.area.y, 0))
	_box(arena, Vector3(0.2, settings.area.y * 2, settings.area.z + 1), Vector3(settings.area.x * 0.5 + 0.1, settings.area.y, 0))
	_box(arena, Vector3(settings.area.x + 1, settings.area.y * 2, 0.2), Vector3(0, settings.area.y, -settings.area.z * 0.5 - 0.1))
	_box(arena, Vector3(settings.area.x + 1, settings.area.y * 2, 0.2), Vector3(0, settings.area.y, settings.area.z * 0.5 + 0.1))
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = settings.seed_value
	var spacing: float = 0.0
	for item: ItemDef in settings.items:
		spacing = maxf(spacing, item.slot_footprint.length() + 0.025)
	var columns: int = floori(settings.area.x / spacing)
	var rows: int = floori(settings.area.z / spacing)
	if columns < 1 or rows < 1 or float(ceili(float(settings.count) / float(columns * rows))) * spacing > settings.area.y:
		error = "Spawn volume too small for nonoverlapping initial bodies"
		viewport.free()
		return null
	var bodies: Array[RigidBody3D] = []
	var data: PileData = PileData.new()
	data.pile_id = settings.pile_id
	data.seed_value = settings.seed_value
	data.items = settings.items.duplicate()
	data.engine_version = Engine.get_version_info().string
	for index: int in range(settings.count):
		var type: int = random.randi_range(0, settings.items.size() - 1) if settings.weights.is_empty() else random.rand_weighted(settings.weights)
		if not settings.type_sequence.is_empty():
			type = settings.type_sequence[index]
		var item: ItemDef = settings.items[type]
		var body: RigidBody3D = RigidBody3D.new()
		body.mass = item.weight_feel
		body.linear_damp = 0.8
		body.angular_damp = 1.0
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = item.collision_shape
		body.add_child(shape)
		arena.add_child(body)
		var layer: int = floori(float(index) / float(columns * rows))
		var row: int = floori(float(index % (columns * rows)) / float(columns))
		body.position = Vector3((float(index % columns) + 0.5) * spacing - float(columns) * spacing * 0.5, (float(layer) + 0.65) * spacing, (float(row) + 0.5) * spacing - float(rows) * spacing * 0.5)
		body.rotation = Vector3(random.randf_range(-PI, PI), random.randf_range(-PI, PI), random.randf_range(-PI, PI))
		bodies.append(body)
		data.ids.append(settings.first_instance_id + index)
		data.types.append(type)
	var sleeping_frames: int = 0
	for frame: int in range(settings.maximum_frames):
		await parent.get_tree().physics_frame
		last_frames = frame + 1
		if cancelled:
			error = "Bake cancelled"
			viewport.free()
			return null
		var sleeping: bool = true
		for body: RigidBody3D in bodies:
			if not body.sleeping:
				sleeping = false
				break
		sleeping_frames = sleeping_frames + 1 if sleeping else 0
		if sleeping_frames >= settings.sleep_confirmation_frames:
			data.all_sleeping = true
			break
	if not data.all_sleeping:
		error = "Bake timed out: bodies still awake after %d frames" % last_frames
		viewport.free()
		return null
	data.simulated_frames = last_frames
	for body: RigidBody3D in bodies:
		data.poses.append(body.transform)
	viewport.free()
	return data

func _box(parent: Node3D, size: Vector3, center: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var collider: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)
	body.position = center
