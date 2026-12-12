@tool
class_name ItemAtlasBaker
extends RefCounted
## Offline material validation and triangle expansion. No runtime scene instances.

const TILE: int = 256
const BORDER: int = 8
var error: String = ""
var _materials: Array[StandardMaterial3D] = []
var _keys: Dictionary[String, int] = {}

func bake(descriptors: Array[ItemRenderData]) -> ItemAtlas:
	error = ""
	_materials.clear()
	_keys.clear()
	if descriptors.is_empty():
		error = "Atlas requires at least one descriptor"
		return null
	var rows: Array[Array] = []
	var largest: int = 0
	var result: ItemAtlas = ItemAtlas.new()
	for data: ItemRenderData in descriptors:
		var triangles: Array = _triangles(data)
		if triangles.is_empty():
			return null
		rows.append(triangles)
		var count: int = (triangles[0] as PackedVector3Array).size()
		var budget: int = 3
		while budget < count:
			budget *= 2
		largest = maxi(largest, budget)
		result.vertex_counts.append(count)
		result.budgets.append(budget)
		var vertices: PackedVector3Array = triangles[0]
		var bounds: AABB = AABB(vertices[0], Vector3.ZERO)
		for point: Vector3 in vertices:
			bounds = bounds.expand(point)
		result.bounds.append(bounds)
	# At most two physical batches per pile/section, independent of the number
	# of different type budgets. Choose the split with least padded vertex work
	# for the catalog's equally weighted types; retain both costs in profiling.
	var best_split: int = largest
	var best_cost: int = largest * result.budgets.size()
	for split: int in result.budgets:
		var cost: int = 0
		for budget: int in result.budgets:
			cost += split if budget <= split else largest
		if cost < best_cost or (cost == best_cost and split < best_split):
			best_cost = cost
			best_split = split
	for index: int in range(result.budgets.size()):
		result.budgets[index] = best_split if result.budgets[index] <= best_split else largest
	if largest > 8192 or rows.size() * 3 > 8192:
		error = "Geometry table exceeds 8192 texture limit; simplify or split catalog"
		return null
	var columns: int = ceili(sqrt(float(_materials.size())))
	var stride: int = TILE + BORDER * 2
	var atlas_size: Vector2i = Vector2i(columns * stride, ceili(float(_materials.size()) / float(columns)) * stride)
	if atlas_size.x > 8192 or atlas_size.y > 8192:
		error = "Material atlas exceeds 8192 texture limit"
		return null
	var atlas_image: Image = Image.create(atlas_size.x, atlas_size.y, false, Image.FORMAT_RGBA8)
	for index: int in range(_materials.size()):
		var tile: Image = _tile(_materials[index])
		var offset: Vector2i = Vector2i(index % columns, floori(float(index) / float(columns))) * stride
		# Repeated edge pixels preserve filtering across the eight-pixel gutter.
		for y: int in range(stride):
			for x: int in range(stride):
				atlas_image.set_pixel(offset.x + x, offset.y + y, tile.get_pixel(clampi(x - BORDER, 0, TILE - 1), clampi(y - BORDER, 0, TILE - 1)))
	var table: Image = Image.create(largest, rows.size() * 3, false, Image.FORMAT_RGBAF)
	for row: int in range(rows.size()):
		var vertices: PackedVector3Array = rows[row][0]
		var normals: PackedVector3Array = rows[row][1]
		var uvs: PackedVector2Array = rows[row][2]
		var materials: PackedInt32Array = rows[row][3]
		for vertex: int in range(largest):
			if vertex >= vertices.size():
				table.set_pixel(vertex, row * 3 + 1, Color(0, 1, 0, 0))
				continue
			var material_index: int = materials[vertex]
			var material: StandardMaterial3D = _materials[material_index]
			var offset: Vector2 = Vector2(material_index % columns, floori(float(material_index) / float(columns))) * float(stride) + Vector2.ONE * float(BORDER)
			var uv: Vector2 = (offset + Vector2.ONE * 0.5 + uvs[vertex] * float(TILE - 1)) / Vector2(atlas_size)
			var point: Vector3 = vertices[vertex]
			var normal: Vector3 = normals[vertex]
			table.set_pixel(vertex, row * 3, Color(point.x, point.y, point.z, material.roughness))
			table.set_pixel(vertex, row * 3 + 1, Color(normal.x, normal.y, normal.z, material.metallic))
			table.set_pixel(vertex, row * 3 + 2, Color(uv.x, uv.y, 1.0 if material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else 0.0, 0.0))
	atlas_image.generate_mipmaps()
	result.albedo = ImageTexture.create_from_image(atlas_image)
	result.geometry = ImageTexture.create_from_image(table)
	result.row_count = rows.size()
	return result

func _triangles(data: ItemRenderData) -> Array:
	var vertices: PackedVector3Array = []
	var normals: PackedVector3Array = []
	var uvs: PackedVector2Array = []
	var materials: PackedInt32Array = []
	for part: int in range(data.meshes.size()):
		var mesh: Mesh = data.meshes[part]
		var pose: Transform3D = data.transforms[part]
		if pose.basis.determinant() <= 0.0:
			error = "Atlas requires positive-scale static wrapper transforms"
			return []
		var normal_basis: Basis = pose.basis.inverse().transposed()
		for surface: int in range(mesh.get_surface_count()):
			if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
				error = "Atlas requires triangle primitives"
				return []
			var source: Material = data.materials[part] if data.materials[part] != null else mesh.surface_get_material(surface)
			var material_index: int = _material_index(source)
			if material_index < 0:
				return []
			var arrays: Array = mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var directions: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var coordinates: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if indices.is_empty():
				for index: int in range(points.size()):
					indices.append(index)
			if directions.size() != points.size() or indices.size() % 3 != 0:
				error = "Atlas requires triangle surfaces with vertex normals"
				return []
			for index: int in indices:
				var uv: Vector2 = coordinates[index] if coordinates.size() == points.size() else Vector2.ZERO
				if uv.x < -0.0001 or uv.x > 1.0001 or uv.y < -0.0001 or uv.y > 1.0001:
					error = "Atlas requires normalized non-repeating UV coordinates"
					return []
				vertices.append(pose * points[index])
				normals.append((normal_basis * directions[index]).normalized())
				uvs.append(uv.clamp(Vector2.ZERO, Vector2.ONE))
				materials.append(material_index)
	return [vertices, normals, uvs, materials]

func _material_index(source: Material) -> int:
	var material: StandardMaterial3D = source as StandardMaterial3D
	if source != null and material == null:
		error = "Atlas requires StandardMaterial3D; custom shaders use explicit legacy rendering"
		return -1
	if material == null:
		material = StandardMaterial3D.new()
	if material.shading_mode == BaseMaterial3D.SHADING_MODE_PER_VERTEX or material.uv1_triplanar or material.grow or material.refraction_enabled or material.proximity_fade_enabled or material.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED or material.disable_ambient_light or material.disable_receive_shadows:
		error = "Unsupported material feature: vertex shading, vertex displacement or special lighting/fade"
		return -1
	if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or material.cull_mode != BaseMaterial3D.CULL_BACK or material.normal_enabled or material.emission_enabled or material.metallic_texture != null or material.roughness_texture != null or material.ao_enabled or material.rim_enabled or material.clearcoat_enabled or material.anisotropy_enabled or material.subsurf_scatter_enabled or material.heightmap_enabled or material.detail_enabled or material.vertex_color_use_as_albedo or material.uv1_scale != Vector3.ONE or material.uv1_offset != Vector3.ZERO or material.next_pass != null:
		error = "Unsupported material feature: retain legacy descriptor or author an atlas-compatible material"
		return -1
	if material.albedo_texture != null and (material.albedo_texture.get_width() > TILE or material.albedo_texture.get_height() > TILE):
		error = "Atlas material texture exceeds 256 px; no silent downsampling"
		return -1
	var texture_key: String = "white"
	if material.albedo_texture != null:
		texture_key = material.albedo_texture.resource_path if not material.albedo_texture.resource_path.is_empty() else str(material.albedo_texture.get_instance_id())
	var key: String = "%s/%s/%s/%s/%s" % [texture_key, material.albedo_color, material.roughness, material.metallic, material.shading_mode]
	if not _keys.has(key):
		_keys[key] = _materials.size()
		_materials.append(material)
	return _keys[key]

func _tile(material: StandardMaterial3D) -> Image:
	var result: Image
	if material.albedo_texture != null:
		result = material.albedo_texture.get_image()
		if result.is_compressed():
			result.decompress()
		result.convert(Image.FORMAT_RGBA8)
		result.resize(TILE, TILE, Image.INTERPOLATE_NEAREST)
	else:
		result = Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
		result.fill(Color.WHITE)
	var tint: Color = material.albedo_color.srgb_to_linear()
	for y: int in range(TILE):
		for x: int in range(TILE):
			result.set_pixel(x, y, (result.get_pixel(x, y).srgb_to_linear() * tint).linear_to_srgb())
	return result
