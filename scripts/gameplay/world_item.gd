class_name WorldItem
extends RigidBody3D

const OUTLINE: Material = preload("res://assets/placeholder/outline.tres")

var instance_id: int = -1
var definition: ItemDef
var visual: Node3D

func configure(item: ItemDef, id: int, loose: bool) -> void:
	definition = item
	instance_id = id
	collision_layer = 2
	collision_mask = 3
	freeze = not loose
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	mass = item.weight_feel
	continuous_cd = true
	visual = item.scene.instantiate() as Node3D
	add_child(visual)
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = item.collision_shape
	add_child(collider)

func set_hovered(hovered: bool) -> void:
	if visual is MeshInstance3D:
		(visual as MeshInstance3D).material_overlay = OUTLINE if hovered else null
	for child: Node in visual.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).material_overlay = OUTLINE if hovered else null

func release_visual(parent: Node3D) -> Node3D:
	set_hovered(false)
	collision_layer = 0
	collision_mask = 0
	visual.reparent(parent, true)
	var released: Node3D = visual
	visual = null
	queue_free()
	return released
