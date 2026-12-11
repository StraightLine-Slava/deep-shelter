class_name ShelterPlayer
extends CharacterBody3D

@export var tuning: PlayerTuning
@onready var camera: Camera3D = $Camera
@onready var collision: CollisionShape3D = $Collision

var controls_enabled: bool = false
var inspecting: bool = false
var gamepad: bool = false
var _height: float = 1.75
var _bob_time: float = 0.0
var _preferences: UserPreferences

func _ready() -> void:
	collision.shape = collision.shape.duplicate()
	_height = tuning.standing_height
	_apply_preferences()
	EventBus.settings_changed.connect(_apply_preferences)
	_set_height(_height)

func _apply_preferences() -> void:
	_preferences = Settings.snapshot() if Settings.initialized else FoundationBootstrap.DEFAULTS
	camera.fov = _preferences.fov

func _input(event: InputEvent) -> void:
	if not controls_enabled or inspecting or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		look_by(Vector2(event.relative) * deg_to_rad(_preferences.mouse_sensitivity))

func look_by(radians: Vector2) -> void:
	rotation.y -= radians.x
	camera.rotation.x = clampf(camera.rotation.x - radians.y * (-1.0 if _preferences.invert_y else 1.0), -deg_to_rad(tuning.maximum_pitch_degrees), deg_to_rad(tuning.maximum_pitch_degrees))

func _physics_process(delta: float) -> void:
	if not controls_enabled:
		velocity = Vector3.ZERO
		return
	if not inspecting:
		var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		look_by(stick * deg_to_rad(tuning.stick_degrees_per_second) * _preferences.gamepad_sensitivity * delta)
	var crouching: bool = Input.is_action_pressed(&"crouch")
	if crouching:
		_set_height(tuning.crouch_height)
	elif _height < tuning.standing_height and _can_stand():
		_set_height(tuning.standing_height)
	var axis: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var direction: Vector3 = global_basis * Vector3(axis.x, 0, axis.y)
	var speed: float = tuning.walk_speed
	if _height < tuning.standing_height:
		speed = tuning.crouch_speed
	elif Input.is_action_pressed(&"sprint"):
		speed = tuning.sprint_speed
	velocity.x = move_toward(velocity.x, direction.x * speed, tuning.acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, tuning.acceleration * delta)
	if not is_on_floor():
		velocity.y -= tuning.gravity * delta
	elif Input.is_action_just_pressed(&"jump") and _height >= tuning.standing_height:
		velocity.y = tuning.jump_velocity
	else:
		velocity.y = 0.0
	_try_step(Vector3(velocity.x, 0, velocity.z) * delta)
	move_and_slide()
	_bob_time += delta * tuning.head_bob_frequency
	var bob: float = sin(_bob_time) * tuning.head_bob_height * minf(Vector2(velocity.x, velocity.z).length() / tuning.walk_speed, 1.0) if is_on_floor() and _preferences.head_bob and not _preferences.motion_reduction else 0.0
	camera.position.y = lerpf(camera.position.y, _height - tuning.eye_offset + bob, 1.0 - exp(-tuning.camera_smoothing * delta))

func _set_height(height: float) -> void:
	_height = height
	var capsule: CapsuleShape3D = collision.shape as CapsuleShape3D
	capsule.height = height
	capsule.radius = tuning.radius
	collision.position.y = height * 0.5

func _can_stand() -> bool:
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = tuning.radius
	shape.height = tuning.standing_height
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(global_basis, global_position + Vector3.UP * (tuning.standing_height * 0.5 + 0.005))
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _try_step(motion: Vector3) -> void:
	if not is_on_floor() or velocity.y > 0.0 or motion.length_squared() < 0.00001:
		return
	var forward: Vector3 = motion.normalized() * maxf(motion.length(), tuning.step_probe_distance)
	if not test_move(global_transform, forward):
		return
	var raised: Transform3D = global_transform
	if test_move(raised, Vector3.UP * tuning.step_height):
		return
	raised.origin.y += tuning.step_height
	if test_move(raised, forward):
		return
	raised.origin += forward
	var landing: KinematicCollision3D = KinematicCollision3D.new()
	if test_move(raised, Vector3.DOWN * tuning.step_height, landing) and landing.get_normal().y >= tuning.floor_normal_min:
		var rise: float = tuning.step_height + landing.get_travel().y
		if rise > 0.005:
			global_position.y += rise + 0.005

func assist_toward(point: Vector3, amount: float) -> void:
	var direction: Vector3 = (point - camera.global_position).normalized()
	var desired_yaw: float = atan2(-direction.x, -direction.z)
	var desired_pitch: float = asin(clampf(direction.y, -1.0, 1.0))
	rotation.y = lerp_angle(rotation.y, desired_yaw, amount)
	camera.rotation.x = lerp_angle(camera.rotation.x, desired_pitch, amount)
