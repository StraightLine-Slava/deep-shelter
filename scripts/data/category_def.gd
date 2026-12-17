@tool
class_name CategoryDef
extends Resource

enum IconShape { CIRCLE, TRIANGLE, SQUARE, DIAMOND }

@export var id: StringName = &""
@export var name_key: StringName = &""
@export var color: Color = Color(0.5, 0.7, 0.6)
@export var icon_shape: IconShape = IconShape.CIRCLE
@export var achievement_metric: StringName = &""
@export var floor_zone: StringName = &""

func symbol() -> String:
	var symbols: Array[String] = ["●", "▲", "■", "◆"]
	return symbols[icon_shape]
