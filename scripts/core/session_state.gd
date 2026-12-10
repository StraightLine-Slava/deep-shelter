class_name SessionState
extends RefCounted

var active: bool = false
var generation: int = 0
var placed_items: int = 0
var completed_sections: int = 0
var stars: int = 0
var playtime_seconds: float = 0.0

func start() -> void:
	generation += 1
	placed_items = 0
	completed_sections = 0
	stars = 0
	playtime_seconds = 0.0
	active = true

func stop() -> void:
	active = false

func advance(delta: float) -> void:
	if active and is_finite(delta) and delta > 0.0:
		playtime_seconds += delta
