@tool
class_name ShelfSectionDef
extends Resource

enum FillPattern { FRONT_TO_BACK, STACKED, LEANING_BOOKS, HANGING_HOOKS, CRATE_BIN }

@export var id: StringName = &""
@export var accepted_category: CategoryDef
@export var accepted_subcategory: StringName = &""
@export var grid_size: Vector3i = Vector3i(3, 1, 3)
@export var cell_size: Vector3 = Vector3(0.2, 0.3, 0.2)
@export var fill_pattern: FillPattern = FillPattern.FRONT_TO_BACK
@export_range(0.0, 15.0) var lean_degrees: float = 8.0
@export var interior_tiers: bool = false
@export var frame_material: Material
@export var complete_color: Color = Color(0.55, 0.85, 0.35)
@export var frame_thickness: float = 0.035
@export var plate_min_width: float = 1.25
@export var plate_height: float = 0.35
@export var plate_offset: float = 0.3
@export var label_font_size: int = 42
@export var label_pixel_size: float = 0.003

func capacity() -> int:
	var cells: int = 0
	for layer: int in range(grid_size.y):
		cells += row_width(layer) * grid_size.z
	return cells

func row_width(layer: int) -> int:
	return maxi(0, grid_size.x - layer) if fill_pattern == FillPattern.STACKED else grid_size.x

func accepts(item: ItemDef) -> bool:
	return item.category == accepted_category and (accepted_subcategory.is_empty() or item.subcategory == accepted_subcategory)

func validate() -> PackedStringArray:
	var issues: PackedStringArray = []
	if id.is_empty() or accepted_category == null:
		issues.append("section: missing ID/category")
	if grid_size.x <= 0 or grid_size.y <= 0 or grid_size.z <= 0 or capacity() > 120:
		issues.append("section: grid must contain 1–120 cells")
	if not cell_size.is_finite() or cell_size.x <= 0.0 or cell_size.y <= 0.0 or cell_size.z <= 0.0:
		issues.append("section: invalid cell size")
	if fill_pattern == FillPattern.HANGING_HOOKS and grid_size.z != 1:
		issues.append("section: hanging hooks require a single depth row")
	if not FillPattern.values().has(fill_pattern):
		issues.append("section: invalid fill pattern")
	return issues
