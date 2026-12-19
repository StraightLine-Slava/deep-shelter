class_name InteractionTuning
extends Resource

@export var reach: float = 2.7
@export var carry_capacity: int = 4
@export var visible_stack_limit: int = 6
@export var sweep_enabled: bool = true
@export var pickup_interval: float = 0.18
@export var place_interval: float = 0.075
@export var flight_seconds: float = 0.15
@export var settle_seconds: float = 0.16
@export var aim_assist_degrees: float = 9.0
@export var aim_assist_speed: float = 4.0
@export var carry_offset: Vector3 = Vector3(0.32, -0.32, -0.65)
@export var carry_spacing: float = 0.09
@export var inspect_offset: Vector3 = Vector3(0.0, -0.05, -0.58)
@export var inspect_degrees_per_second: float = 90.0
@export var sway_strength: float = 0.025
@export var sway_speed: float = 8.0
@export var drop_distance: float = 0.8
@export var drop_spacing: float = 0.3
@export_range(1.0, 60.0) var hud_idle_seconds: float = 5.0
@export_range(0.1, 5.0) var hud_fade_seconds: float = 0.8
@export_range(0.0, 1.0) var hud_idle_opacity: float = 0.2
@export var feedback_seconds: float = 1.4
@export var section_star_reward: int = 1
