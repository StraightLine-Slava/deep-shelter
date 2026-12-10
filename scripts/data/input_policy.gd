class_name InputPolicy
extends Resource

@export_range(0.0, 1.0) var device_switch_threshold: float = 0.25
@export_range(0.0, 10.0) var mouse_switch_distance: float = 2.0
@export var required_actions: Array[StringName] = []
