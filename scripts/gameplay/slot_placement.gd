class_name SlotPlacement
extends RefCounted

var item_id: StringName = &""
var ordinal: int = 0
var transform: Transform3D = Transform3D.IDENTITY
var bounds: AABB = AABB()
var cell: Vector3i = Vector3i.ZERO
var span: Vector3i = Vector3i.ONE
