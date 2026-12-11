@tool
class_name ItemRenderData
extends Resource

@export var meshes: Array[Mesh] = []
@export var transforms: Array[Transform3D] = []
@export var materials: Array[Material] = []
@export var source_scene: String = ""

func valid() -> bool:
	return not meshes.is_empty() and meshes.size() == transforms.size() and meshes.size() == materials.size()

func surface_count() -> int:
	var count: int = 0
	for mesh: Mesh in meshes:
		count += mesh.get_surface_count()
	return count
