class_name FoundationShell
extends Control

var initialized: bool = false
var pantry_button: Button
var _tracker: InputDeviceTracker = InputDeviceTracker.new(FoundationBootstrap.INPUT_POLICY)

@onready var input_button: Button = %InputButton
@onready var diagnostics: VBoxContainer = %Diagnostics
@onready var input_values: Label = %InputValues
@onready var device_label: Label = %Device
@onready var prompt_label: Label = %Prompt
@onready var status_label: Label = %Status
@onready var error_label: Label = %Error
@onready var monitor: Label = %Monitor

func _ready() -> void:
	var issues: PackedStringArray = FoundationBootstrap.initialize()
	initialized = issues.is_empty()
	input_button.pressed.connect(toggle_diagnostics)
	(%LanguageButton as Button).pressed.connect(toggle_language)
	(%QuitButton as Button).pressed.connect(_quit)
	(%PlayButton as Button).pressed.connect(_play)
	if initialized:
		_refresh_labels()
	else:
		status_label.text = tr("UI_FAILED")
		for index: int in range(6):
			var row: HBoxContainer = get_node("Margin/Layout/Body/Terminal/Readout/Service%d" % index) as HBoxContainer
			row.hide()
		error_label.text = "\n".join(issues)
		error_label.show()
		input_button.disabled = true
		(%LanguageButton as Button).disabled = true
		(%PlayButton as Button).disabled = true
	pantry_button = Button.new()
	pantry_button.text = "PLAY_PROGRESSION"
	pantry_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	(%PlayButton as Button).get_parent().add_child(pantry_button)
	(%PlayButton as Button).get_parent().move_child(pantry_button, (%PlayButton as Button).get_index() + 1)
	pantry_button.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/rooms/progression_room.tscn"))
	pantry_button.disabled = not initialized
	(%PlayButton as Button).grab_focus()
	if "--smoke-test" in OS.get_cmdline_user_args():
		if initialized:
			print("FOUNDATION_READY")
		else:
			printerr("\n".join(issues))
		get_tree().quit(0 if initialized else 1)

func toggle_diagnostics() -> void:
	diagnostics.visible = not diagnostics.visible
	_refresh_labels()

func toggle_language() -> void:
	var candidate: UserPreferences = Settings.snapshot()
	candidate.language = "ru" if candidate.language == "en" else "en"
	var issues: PackedStringArray = Settings.apply(candidate)
	if issues.is_empty():
		_refresh_labels()
		if Settings.persist() != OK:
			error_label.text = tr("UI_ERROR_SETTINGS")
			error_label.show()

func _refresh_labels() -> void:
	status_label.text = tr("UI_READY")
	input_button.text = tr("UI_HIDE_INPUT" if diagnostics.visible else "UI_INPUT_CHECK")
	device_label.text = tr("UI_DEVICE_GAMEPAD" if _tracker.gamepad else "UI_DEVICE_KEYBOARD")
	prompt_label.text = tr("UI_PROMPT_GAMEPAD" if _tracker.gamepad else "UI_PROMPT_KEYBOARD")

func _input(event: InputEvent) -> void:
	if not initialized:
		return
	if _tracker.observe(event):
		EventBus.publish_input_device(_tracker.gamepad)
		_refresh_labels()
	if event.is_action_pressed(&"debug_overlay"):
		monitor.visible = not monitor.visible
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not initialized:
		return
	if diagnostics.visible:
		var movement: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		var look: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		input_values.text = tr("UI_INPUT_VALUES") % [movement.x, movement.y, look.x, look.y, Input.get_action_strength(&"interact"), Input.get_connected_joypads().size()]
	if monitor.visible:
		var fps: float = Engine.get_frames_per_second()
		monitor.text = tr("UI_MONITOR") % [fps, 1000.0 / maxf(fps, 1.0)]

func _quit() -> void:
	if initialized and Settings.persist() != OK:
		error_label.text = tr("UI_ERROR_SETTINGS")
		error_label.show()
		return
	get_tree().quit()

func _play() -> void:
	get_tree().change_scene_to_file("res://scenes/rooms/training_room.tscn")
