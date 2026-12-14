class_name ItemStorage
extends RefCounted

var capacity: int
var ids: Array[int] = []

func _init(limit: int) -> void:
	capacity = limit
