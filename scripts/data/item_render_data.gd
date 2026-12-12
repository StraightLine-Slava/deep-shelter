@tool
class_name ItemRenderData
extends Resource

@export var meshes: Array[Mesh] = []
@export var transforms: Array[Transform3D] = []
@export var materials: Array[Material] = []
@export var source_scene: String = ""
@export var atlas: ItemAtlas
@export var atlas_row: int = -1

func valid() -> bool:
	if atlas != null and (not atlas.valid() or atlas_row < 0 or atlas_row >= atlas.row_count):
		return false
	if meshes.is_empty() or meshes.size() != transforms.size() or meshes.size() != materials.size():
		return false
	for index: int in range(meshes.size()):
		if meshes[index] == null or not transforms[index].is_finite() or is_zero_approx(transforms[index].basis.determinant()):
			return false
	return true

func surface_count() -> int:
	var count: int = 0
	for mesh: Mesh in meshes:
		count += mesh.get_surface_count()
	return count
