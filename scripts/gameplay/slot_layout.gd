class_name SlotLayout
extends RefCounted

var slots: Array[SlotPlacement] = []
var occupied_cells: int = 0
var error: StringName = &""

func is_valid() -> bool:
	return error.is_empty()
