class_name PileCollider
extends StaticBody3D

var instance_id: int = -1
var shape: CollisionShape3D

func _init() -> void:
	collision_layer = 0
	collision_mask = 0
	shape = CollisionShape3D.new()
	add_child(shape)

func bind(record: PileRecord) -> void:
	instance_id = record.instance_id
	shape.shape = record.definition.collision_shape
	global_transform = record.pose
	collision_layer = 2

func release() -> void:
	collision_layer = 0
	instance_id = -1
