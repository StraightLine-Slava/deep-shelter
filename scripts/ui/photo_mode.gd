class_name PhotoMode
extends CanvasLayer
## Temporary camera for a paused scene. The game camera and environment stay intact.

signal closed
signal captured(path: String)

const DIRECTORY: String = "user://photos"
const FLIGHT_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_forward", &"move_back",
	&"look_left", &"look_right", &"look_up", &"look_down",
	&"sprint", &"jump", &"crouch", &"interact",
]
@export var flight_speed: float
@export var fast_multiplier: float
@export var radius: float
@export var turn_speed: float
@export var clearance: float
@export var focus_width: float
@export var blur_transition: float

@onready var camera: Camera3D = $Camera
@onready var panel: PanelContainer = $Panel
@onready var controls: VBoxContainer = $Panel/Controls
@onready var filters: OptionButton = $Panel/Controls/Filter
@onready var grade: ShaderMaterial = $ColorGrade.material as ShaderMaterial

var flying: bool = false
var busy: bool = false
var lens: CameraAttributesPractical
var _start: Transform3D
var _preferences: UserPreferences
var _source: Camera3D
var _sliders: Dictionary[String, HSlider] = {}
var _last_path: String = ""

func open(source: Camera3D, prefs: UserPreferences, pad: bool) -> void:
	_source = source
	_start = source.global_transform
	_preferences = prefs
	camera.global_transform = _start
	camera.fov = source.fov
	camera.make_current()
	for key: String in ["PHOTO_NATURAL", "PHOTO_AMBER", "PHOTO_COOL", "PHOTO_MONO"]:
		filters.add_item(tr(key))
	filters.item_selected.connect(_filter)
	_slider("PHOTO_FOV", 25, 110, 1, camera.fov, "%.0f°")
	_slider("PHOTO_EV", -2, 2, 0.1, 0.0, "%+.1f EV")
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		lens = CameraAttributesPractical.new()
		camera.attributes = lens
		_slider("PHOTO_FOCUS", 0.3, 18, 0.1, 3.0, "%.1f m")
		_slider("PHOTO_BLUR", 0, 1, 0.01, 0.0, "%.2f")
	else:
		var note: Label = Label.new()
		note.text = "PHOTO_NO_DOF"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		controls.get_node("Optics").add_child(note)
	refresh_hint(pad)
	(controls.get_node("Fly") as Button).pressed.connect(set_flying.bind(true))
	(controls.get_node("Save") as Button).pressed.connect(shoot)
	(controls.get_node("Reset") as Button).pressed.connect(reset)
	(controls.get_node("Back") as Button).pressed.connect(close)
	_update_lens()
	set_flying(false)

# A fixed menu cancel button may have been rebound to a camera control.
# In flight that binding wins, and the player's pause binding still exits.
func _flight_back_action(pad: bool) -> StringName:
	for binding: InputEvent in InputMap.action_get_events(&"ui_cancel"):
		if GameplayBindings.is_pad(binding) != pad:
			continue
		for action: StringName in FLIGHT_ACTIONS:
			if InputMap.event_is_action(binding, action):
				return &"pause"
	return &"ui_cancel"

func refresh_hint(pad: bool) -> void:
	var hint: String = tr("PHOTO_HINT") % [
		GameplayBindings.caption(&"jump", pad), GameplayBindings.caption(&"crouch", pad),
		GameplayBindings.caption(&"interact", pad)]
	var back: String = GameplayBindings.caption(_flight_back_action(pad), pad)
	(controls.get_node("Hint") as Label).text = hint.replace("Esc / B", back)

func _slider(key: String, lower: float, upper: float, step: float, initial: float, format: String) -> void:
	var label: Label = Label.new()
	var slider: HSlider = HSlider.new()
	slider.min_value = lower
	slider.max_value = upper
	slider.step = step
	slider.value = initial
	slider.custom_minimum_size.y = 22
	_sliders[key] = slider
	var optics: VBoxContainer = controls.get_node("Optics") as VBoxContainer
	optics.add_child(label)
	optics.add_child(slider)
	label.text = tr(key) + "   " + format % initial
	slider.value_changed.connect(func(value: float) -> void:
		label.text = tr(key) + "   " + format % value
		_update_lens()
	)

func _update_lens() -> void:
	camera.fov = _sliders["PHOTO_FOV"].value
	grade.set_shader_parameter("ev", _sliders["PHOTO_EV"].value)
	if lens == null:
		return
	var distance: float = _sliders["PHOTO_FOCUS"].value
	var blur: float = _sliders["PHOTO_BLUR"].value
	lens.dof_blur_near_distance = maxf(camera.near, distance - focus_width)
	lens.dof_blur_far_distance = distance + focus_width
	lens.dof_blur_near_transition = blur_transition
	lens.dof_blur_far_transition = blur_transition
	lens.dof_blur_amount = blur
	lens.dof_blur_near_enabled = blur > 0.0
	lens.dof_blur_far_enabled = blur > 0.0

func _filter(index: int) -> void:
	grade.set_shader_parameter("preset", index)

func reset() -> void:
	camera.global_transform = _start
	filters.select(0)
	_filter(0)
	_sliders["PHOTO_FOV"].value = _source.fov
	_sliders["PHOTO_EV"].value = 0
	if lens != null:
		_sliders["PHOTO_FOCUS"].value = 3.0
		_sliders["PHOTO_BLUR"].value = 0

func set_flying(value: bool) -> void:
	flying = value
	panel.visible = not value
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if value else Input.MOUSE_MODE_VISIBLE
	if not value:
		(controls.get_node("Fly") as Button).grab_focus()

func handle(event: InputEvent) -> void:
	if busy:
		get_viewport().set_input_as_handled()
		return
	var cancel: bool = event.is_action_pressed(&"ui_cancel")
	if flying and cancel:
		cancel = _flight_back_action(GameplayBindings.is_pad(event)) == &"ui_cancel"
	if cancel or event.is_action_pressed(&"pause"):
		if flying:
			set_flying(false)
		else:
			close()
	elif flying and event is InputEventMouseMotion:
		_turn(event.relative * deg_to_rad(_preferences.mouse_sensitivity))
	elif flying and event.is_action_pressed(&"interact"):
		shoot()
	else:
		return
	get_viewport().set_input_as_handled()

func _turn(amount: Vector2) -> void:
	camera.rotation.y -= amount.x
	var pitch: float = camera.rotation.x + amount.y * (1.0 if _preferences.invert_y else -1.0)
	camera.rotation.x = clampf(pitch, deg_to_rad(-89.0), deg_to_rad(89.0))

func _process(delta: float) -> void:
	if not flying or busy:
		return
	var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	_turn(stick * deg_to_rad(turn_speed) * _preferences.gamepad_sensitivity * delta)
	var move: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var direction: Vector3 = camera.global_basis * Vector3(move.x, 0, move.y)
	direction.y += Input.get_axis(&"crouch", &"jump")
	var speed: float = flight_speed * (fast_multiplier if Input.is_action_pressed(&"sprint") else 1.0)
	_travel(direction.limit_length() * speed * delta)

func _travel(motion: Vector3) -> void:
	if motion.is_zero_approx():
		return
	var point: Vector3 = camera.global_position
	var target: Vector3 = _start.origin + (point + motion - _start.origin).limit_length(radius)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(point, target + motion.normalized() * clearance, 1)
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		camera.global_position = target

func shoot() -> void:
	if busy:
		return
	busy = true
	panel.hide()
	var path: String = ""
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var shot: Image = get_viewport().get_texture().get_image()
		if shot != null and not shot.is_empty():
			path = write_photo(shot, DIRECTORY, Time.get_datetime_string_from_system().replace(":", "-"))
	_last_path = path
	var status: Label = controls.get_node("Status") as Label
	status.text = tr("PHOTO_FAILED") if path.is_empty() else tr("PHOTO_SAVED") % path.get_file()
	busy = false
	set_flying(false)
	(controls.get_node("Save") as Button).grab_focus()
	captured.emit(path)

static func write_photo(image: Image, directory: String, stamp: String) -> String:
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return ""
	var path: String = directory.path_join(stamp + ".png")
	var number: int = 1
	while FileAccess.file_exists(path):
		number += 1
		path = directory.path_join("%s-%d.png" % [stamp, number])
	return path if image.save_png(path) == OK else ""

func close() -> void:
	if busy:
		return
	_source.make_current()
	hide()
	closed.emit()
	queue_free()
