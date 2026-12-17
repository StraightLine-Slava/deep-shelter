@tool
class_name RestorationStage
extends Resource

@export_range(0.0, 1.0) var threshold: float = 0.0
@export var name_key: StringName = &""
@export var light_energy: PackedFloat32Array = []
@export var ambient_color: Color = Color(0.5, 0.65, 0.7)
@export var ambient_energy: float = 0.2
@export var fog_color: Color = Color(0.15, 0.22, 0.23)
@export var fog_density: float = 0.02
@export var saturation: float = 0.8
@export var exposure: float = 1.0
@export_range(0.0, 1.0) var dust: float = 1.0
@export_range(0.0, 1.0) var crt: float = 0.0
@export_range(0.0, 1.0) var life: float = 0.0
