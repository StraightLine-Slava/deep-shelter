class_name ProgressionProps
extends Node3D
## Bounded interactive placeholder props; ownership lives in OrganizingSession.
var tuning: ProgressionTuning
var player: ShelterPlayer
var cart: CharacterBody3D
var chute: Node3D
var cat: CharacterBody3D
var poster: Node3D
var flashlight: SpotLight3D
var cart_label: Label3D
var chute_label: Label3D
var pushing: bool = false
var _steel: StandardMaterial3D
var _wood: StandardMaterial3D
var _cat_material: StandardMaterial3D

func configure(data: ProgressionTuning, actor: ShelterPlayer) -> void:
	tuning = data
	player = actor
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_steel = _material(Color(0.26, 0.4, 0.36))
	_wood = _material(Color(0.48, 0.31, 0.16))
	_cat_material = _material(Color(0.72, 0.49, 0.25))
	_action(self, tuning.terminal_position, Vector3(0.76, 0.66, 0.5), &"terminal")
	cart = _body(tuning.cart_position, Vector3(0.8, 0.85, 0.6))
	cart.name = "Cart"
	cart.collision_mask = 5
	_box(cart, Vector3(0.85, 0.08, 0.62), Vector3(0, 0.3, 0), _steel)
	for x: float in [-0.37, 0.37]:
		for z: float in [-0.24, 0.24]:
			_sphere(cart, Vector3(x, 0.16, z), Vector3(0.16, 0.16, 0.1), _wood)
		_box(cart, Vector3(0.04, 0.7, 0.04), Vector3(x, 0.62, 0.25), _steel)
	_box(cart, Vector3(0.78, 0.04, 0.04), Vector3(0, 0.95, 0.25), _wood)
	cart_label = _label(cart, Vector3(0, 1.12, 0), "CART")
	_action(cart, Vector3(0, 0.6, 0), Vector3(0.9, 1.1, 0.7), &"cart")
	cart.hide()
	cart.collision_layer = 0
	create_chute(tuning.chute_position)
	poster = Node3D.new()
	add_child(poster)
	poster.position = tuning.poster_position
	poster.rotation.y = PI * 0.5
	_box(poster, Vector3(0.75, 1.0, 0.03), Vector3.ZERO, _wood)
	var poster_label: Label3D = _label(poster, Vector3(0, 0, 0.025), "POSTER_TEXT")
	poster_label.font_size = 28
	poster.hide()
	cat = _body(tuning.cat_position, Vector3(0.22, 0.38, 0.4))
	cat.name = "Cat"
	cat.collision_layer = 0
	_sphere(cat, Vector3(0, 0.25, 0), Vector3(0.23, 0.3, 0.42), _cat_material)
	_sphere(cat, Vector3(0, 0.47, -0.18), Vector3(0.25, 0.23, 0.23), _cat_material)
	for x: float in [-0.09, 0.09]:
		_box(cat, Vector3(0.06, 0.12, 0.07), Vector3(x, 0.6, -0.18), _cat_material)
		_box(cat, Vector3(0.05, 0.18, 0.05), Vector3(x, 0.09, -0.1), _cat_material)
		_sphere(cat, Vector3(x * 0.65, 0.5, -0.285), Vector3(0.035, 0.035, 0.018), _steel)
	_box(cat, Vector3(0.045, 0.26, 0.045), Vector3(0, 0.43, 0.22), _cat_material)
	cat.hide()
	flashlight = SpotLight3D.new()
	player.camera.add_child(flashlight)
	flashlight.position = Vector3(0.2, -0.2, 0)
	flashlight.spot_range = 8.0
	flashlight.spot_angle = 32.0
	flashlight.light_energy = 1.2
	flashlight.shadow_enabled = false
	flashlight.hide()

func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	return material

func _body(point: Vector3, size: Vector3) -> CharacterBody3D:
	var body: CharacterBody3D = CharacterBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	add_child(body)
	body.position = point
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position.y = size.y * 0.5
	body.add_child(collision)
	return body

func _box(parent: Node3D, size: Vector3, point: Vector3, material: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var visual: MeshInstance3D = MeshInstance3D.new()
	visual.mesh = mesh
	visual.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	visual.material_override = material
	parent.add_child(visual)
	visual.position = point
	return visual

func _sphere(parent: Node3D, point: Vector3, size: Vector3, material: Material) -> void:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	var visual: MeshInstance3D = MeshInstance3D.new()
	visual.mesh = mesh
	visual.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	visual.material_override = material
	parent.add_child(visual)
	visual.position = point
	visual.scale = size

func _label(parent: Node3D, point: Vector3, value: String) -> Label3D:
	var label: Label3D = Label3D.new()
	label.font = preload("res://assets/ui/fonts/JetBrainsMono.ttf")
	label.text = value
	label.font_size = 32
	label.pixel_size = 0.003
	parent.add_child(label)
	label.position = point
	return label

func _action(parent: Node3D, point: Vector3, size: Vector3, action: StringName) -> void:
	var area: Area3D = Area3D.new()
	area.collision_layer = 8 if action == &"terminal" else 0
	area.collision_mask = 0
	area.set_meta("progression_action", action)
	parent.add_child(area)
	area.position = point
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	area.add_child(collision)

func _physics_process(delta: float) -> void:
	if cart == null:
		return
	if cart.visible:
		var target: Vector3 = player.global_position - player.global_basis.z * tuning.cart_follow_distance
		var difference: Vector3 = target - cart.global_position
		var direction: Vector3 = Vector3(difference.x, 0, difference.z)
		cart.velocity = direction.limit_length(tuning.cart_speed * delta) / maxf(delta, 0.0001) if pushing else Vector3.ZERO
		cart.velocity.y = -2.0
		_step_cart(Vector3(cart.velocity.x, 0, cart.velocity.z) * delta)
		cart.move_and_slide()
		if pushing:
			cart.rotation.y = player.rotation.y
			if cart.global_position.distance_to(player.global_position) > tuning.cart_follow_distance * 2.0:
				pushing = false
	if cat.visible:
		var target: Vector3 = player.global_position
		if tuning.cat_home_bounds.has_volume() and not tuning.cat_home_bounds.has_point(target):
			target = tuning.cat_position
		var difference: Vector3 = target - cat.global_position
		var direction: Vector3 = Vector3(difference.x, 0, difference.z)
		cat.velocity = direction.normalized() * tuning.cat_speed if direction.length() > tuning.cat_stop_distance else Vector3.ZERO
		cat.velocity.y = -2.0
		cat.move_and_slide()
		if direction.length() > tuning.cat_stop_distance:
			cat.rotation.y = atan2(-direction.x, -direction.z)

func _step_cart(motion: Vector3) -> void:
	if not cart.is_on_floor() or motion.length_squared() < 0.00001:
		return
	var forward: Vector3 = motion.normalized() * maxf(motion.length(), tuning.cart_step_probe)
	if not cart.test_move(cart.global_transform, forward):
		return
	var raised: Transform3D = cart.global_transform
	if cart.test_move(raised, Vector3.UP * tuning.cart_step_height):
		return
	raised.origin.y += tuning.cart_step_height
	if cart.test_move(raised, forward):
		return
	raised.origin += forward
	var landing: KinematicCollision3D = KinematicCollision3D.new()
	if cart.test_move(raised, Vector3.DOWN * tuning.cart_step_height, landing) and landing.get_normal().y >= player.tuning.floor_normal_min:
		var rise: float = tuning.cart_step_height + landing.get_travel().y
		if rise > 0.005:
			cart.global_position.y += rise + 0.005

func set_cart_available(enabled: bool) -> void:
	cart.visible = enabled
	cart.collision_layer = 1 if enabled else 0
	for child: Node in cart.get_children():
		if child is Area3D:
			(child as Area3D).collision_layer = 8 if enabled else 0

func build_chute() -> void:
	chute.show()
	for child: Node in chute.get_children():
		if child is Area3D:
			(child as Area3D).collision_layer = 8
	if not chute.has_node("Body"):
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "Body"
		body.collision_layer = 1
		chute.add_child(body)
		var collision: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = Vector3(0.7, 1.1, 0.65)
		collision.shape = shape
		collision.position.y = 0.55
		body.add_child(collision)

func connect_pipe(destination: Vector3) -> void:
	var height: float = chute.global_position.y + tuning.pipe_height
	var top: Vector3 = Vector3(chute.global_position.x, height, chute.global_position.z)
	var end: Vector3 = Vector3(destination.x, height, destination.z)
	_pipe(top, end)
	_pipe(end, destination)

func _pipe(from: Vector3, to: Vector3) -> void:
	var difference: Vector3 = to - from
	if difference.length() < 0.01:
		return
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.17
	mesh.bottom_radius = 0.17
	mesh.height = difference.length()
	mesh.radial_segments = 12
	var material: StandardMaterial3D = _material(Color(0.42, 0.7, 0.63, 0.2))
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var visual: MeshInstance3D = MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chute.add_child(visual)
	visual.global_position = (from + to) * 0.5
	visual.global_basis = Basis(Quaternion(Vector3.UP, difference.normalized()))

func update_cargo(model: OrganizingSession, chute_id: StringName = &"chute") -> void:
	_cargo(cart, model.storage[&"cart"].ids, model, 6, 0.36)
	_cargo(chute, model.storage[chute_id].ids, model, 3, 1.18)

func _cargo(parent: Node3D, ids: Array[int], model: OrganizingSession, limit: int, height: float) -> void:
	if parent.has_meta("cargo_ids") and parent.get_meta("cargo_ids") == ids:
		return
	parent.set_meta("cargo_ids", ids.duplicate())
	if parent.has_node("Cargo"):
		var old: Node = parent.get_node("Cargo")
		parent.remove_child(old)
		old.queue_free()
	var content: Node3D = Node3D.new()
	content.name = "Cargo"
	parent.add_child(content)
	for index: int in range(mini(limit, ids.size())):
		var item: ItemDef = model.definitions[model.instances[ids[index]]]
		var visual: Node3D = item.scene.instantiate() as Node3D
		content.add_child(visual)
		visual.position = Vector3(float(index % 3 - 1) * 0.25, height + item.slot_footprint.y * 0.5, float(floori(float(index) / 3.0)) * 0.24 - 0.12)
	var tween: Tween = content.create_tween()
	content.scale = Vector3.ONE * 0.92
	tween.tween_property(content, "scale", Vector3.ONE, 0.15)

func create_chute(point: Vector3) -> Node3D:
	chute = Node3D.new()
	chute.name = "Chute"
	add_child(chute)
	chute.position = point
	_box(chute, Vector3(0.7, 1.1, 0.65), Vector3(0, 0.55, 0), _steel)
	_box(chute, Vector3(0.5, 0.08, 0.5), Vector3(0, 1.12, 0), _wood)
	_box(chute, Vector3(0.12, tuning.pipe_height - 1.1, 0.12), Vector3(0, (tuning.pipe_height + 1.1) * 0.5, 0), _steel)
	chute_label = _label(chute, Vector3(0, 1.45, 0), "CHUTE")
	_action(chute, Vector3(0, 0.65, 0), Vector3(0.8, 1.3, 0.8), &"chute")
	chute_label.name = "Status"
	chute.hide()
	return chute
