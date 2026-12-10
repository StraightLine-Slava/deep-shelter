extends Node

signal foundation_ready
signal settings_changed
signal input_device_changed(gamepad: bool)
signal session_changed(active: bool, generation: int)

func publish_ready() -> void:
	foundation_ready.emit()

func publish_settings() -> void:
	settings_changed.emit()

func publish_input_device(gamepad: bool) -> void:
	input_device_changed.emit(gamepad)

func publish_session(active: bool, generation: int) -> void:
	session_changed.emit(active, generation)
