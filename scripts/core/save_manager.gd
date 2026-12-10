extends Node

const SLOT_COUNT: int = 3
const SAVE_ROOT: String = "user://saves"

var initialized: bool = false

func initialize() -> void:
	initialized = true

func is_available() -> bool:
	# World persistence is explicitly scheduled for M6.
	return false

func slot_path(slot: int) -> String:
	if slot < 1 or slot > SLOT_COUNT:
		return ""
	return "%s/slot_%d.save" % [SAVE_ROOT, slot]
