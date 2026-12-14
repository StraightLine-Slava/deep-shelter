class_name PacingScenario
extends Resource

@export var id: String = "typical"
@export var room_count: int = 8
@export var sections_per_room: int = 10
@export var items_per_section: int = 100
@export var sections_per_shelf: int = 2
@export var categories: int = 10
@export var initial_capacity: int = 4
@export var onboarding_seconds: float = 30.0
@export var search_seconds: float = 1.15
@export var round_trip_seconds: float = 8.0
@export var pickup_seconds: float = 0.18
@export var place_seconds: float = 0.075
@export var terminal_seconds: float = 8.0
@export var room_transition_seconds: float = 25.0
@export var scanner_search_factor: float = 0.85
@export var magnet_search_factor: float = 0.1
@export var purchase_order: Array[StringName] = []
