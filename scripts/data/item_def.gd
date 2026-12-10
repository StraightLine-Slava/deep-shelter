class_name ItemDef
extends Resource

@export var id: StringName = &""
@export var display_name_key: StringName = &""
@export var category: CategoryDef
@export var scene: PackedScene
@export var collision_shape: Shape3D
@export var slot_footprint: Vector3 = Vector3.ZERO
@export var max_stack: int = 1
@export var icon: Texture2D
