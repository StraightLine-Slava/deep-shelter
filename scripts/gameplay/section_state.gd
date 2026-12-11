class_name SectionState
extends RefCounted

var definition: ShelfSectionDef
var instances: Array[int] = []
var counts: Dictionary[StringName, int] = {}
var layout: SlotLayout = SlotLayout.new()
var complete: bool = false
