class_name QualityProfile
extends Resource

@export var id: String = "high"
@export var name_key: StringName = &"QUALITY_HIGH"
@export var ssao: bool = true
@export var ssil: bool = true
@export var ssr: bool = true
@export var volumetric_fog: bool = true
@export var glow: bool = true
@export var practical_shadows: bool = true
@export var shadow_atlas: int = 2048
@export var fog_size: int = 64
@export var fog_depth: int = 64
@export var render_scale: float = 1.0
@export var taa: bool = true
@export var fsr: bool = false
@export var lod_threshold: float = 1.0
@export_range(0.0, 1.0) var particle_ratio: float = 1.0
@export var item_distance: float = 25.0

func validate() -> PackedStringArray:
	if not [512, 1024, 2048, 4096].has(shadow_atlas) or render_scale < 0.5 or render_scale > 1.0 or item_distance < 10.0 or particle_ratio <= 0.0:
		return ["Invalid quality budget"]
	return []

static func detected_default(steam_deck_flag: String, vendor: String, product: String) -> String:
	return "deck" if steam_deck_flag == "1" or (vendor.strip_edges() == "Valve" and ["Jupiter", "Galileo"].has(product.strip_edges())) else "high"
