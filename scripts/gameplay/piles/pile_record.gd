class_name PileRecord
extends RefCounted

var instance_id: int = -1
var definition: ItemDef
var pose: Transform3D = Transform3D.IDENTITY
var batch: ItemBatch
var body: WorldItem
var pile_id: StringName = &""
var global_position: Vector3:
	get:
		return body.global_position if is_instance_valid(body) else pose.origin
