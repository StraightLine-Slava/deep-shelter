@tool
class_name ItemDef
extends Resource

enum SizeClass { XS, S, M, L }
enum MaterialSound { METAL, GLASS, CARDBOARD, PAPER, PLASTIC, CLOTH, WOOD }

@export var id: StringName = &""
@export var display_name_key: StringName = &""
@export var category: CategoryDef
@export var subcategory: StringName = &""
@export var scene: PackedScene
@export var render_data: ItemRenderData
@export var atlas_enabled: bool = true
@export var collision_shape: Shape3D
@export var slot_footprint: Vector3 = Vector3.ZERO
@export var max_stack: int = 1
@export var icon: Texture2D
@export var size_class: SizeClass = SizeClass.S
@export var material_sound: MaterialSound = MaterialSound.METAL
@export_range(0.01, 10.0) var weight_feel: float = 0.3
@export var lore: LoreEntry
@export var is_collectible: bool = false

@export var collection_index: int = -1
