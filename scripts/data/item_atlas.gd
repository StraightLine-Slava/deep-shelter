@tool
class_name ItemAtlas
extends Resource

@export var geometry: Texture2D
@export var albedo: Texture2D
@export var row_count: int = 0
@export var vertex_counts: PackedInt32Array = []
@export var budgets: PackedInt32Array = []
@export var bounds: Array[AABB] = []
var _meshes: Dictionary[int, ArrayMesh] = {}
var _material: ShaderMaterial
var _outline: ShaderMaterial

func valid() -> bool:
	return geometry != null and albedo != null and row_count > 0 and geometry.get_height() == row_count * 3 and vertex_counts.size() == row_count and budgets.size() == row_count and bounds.size() == row_count

func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/heterogeneous_items.gdshader")
		_material.set_shader_parameter("geometry_table", geometry)
		_material.set_shader_parameter("albedo_atlas", albedo)

	return _material

func outline_material() -> ShaderMaterial:
	if _outline == null:
		_outline = ShaderMaterial.new()
		_outline.shader = preload("res://shaders/atlas_outline.gdshader")
		_outline.set_shader_parameter("geometry_table", geometry)
	return _outline

func mesh_for(budget: int) -> ArrayMesh:
	if not _meshes.has(budget):
		var vertices: PackedVector3Array = []
		var normals: PackedVector3Array = []
		vertices.resize(budget)
		normals.resize(budget)
		normals.fill(Vector3.UP)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var combined: AABB = bounds[0]
		for index: int in range(row_count):
			if budgets[index] == budget:
				combined = combined.merge(bounds[index])
		# Vertex-fetch meshes otherwise have zero CPU bounds and are culled wrongly.
		mesh.custom_aabb = combined.grow(0.006)
		mesh.surface_set_material(0, material())
		_meshes[budget] = mesh
	return _meshes[budget]
