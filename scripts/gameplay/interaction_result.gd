class_name InteractionResult
extends RefCounted

var error: StringName = &""
var instance_id: int = -1
var section_completed: bool = false

func succeeded() -> bool:
	return error.is_empty()
