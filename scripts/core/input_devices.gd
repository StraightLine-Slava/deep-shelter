extends Node
## Keep prompt ownership across menu, slot picker and room changes.
## Modal controls submit their input before consuming it.
signal active_pad_lost
signal pad_capture_interrupted

var _tracker: InputDeviceTracker = InputDeviceTracker.new(preload("res://data/tuning/input_policy.tres"))
var gamepad: bool:
	get:
		return _tracker.gamepad

func _ready() -> void:
	Input.joy_connection_changed.connect(_connection_changed)

func observe(event: InputEvent) -> void:
	if _tracker.observe(event):
		EventBus.publish_input_device(gamepad)

func _connection_changed(device: int, connected: bool) -> void:
	if connected:
		return
	var lost: bool = _tracker.remove_pad(device)
	if lost:
		EventBus.publish_input_device(false)
		active_pad_lost.emit()
	# A pad binding can also have been selected with the mouse.
	if lost or (not gamepad and Input.get_connected_joypads().is_empty()):
		pad_capture_interrupted.emit()
