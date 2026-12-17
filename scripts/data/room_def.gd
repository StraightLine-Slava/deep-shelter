@tool
class_name RoomDef
extends Resource

@export var id: StringName = &""
@export var name_key: StringName = &""
@export var spawns: Array[ItemSpawnDef] = []
@export var sections: Array[ShelfSectionDef] = []
@export var piles: Array[PilePlacement] = []

@export var restoration: RestorationProfile
