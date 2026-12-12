extends GutTest

func test_baked_table_matches_source_geometry_normals_and_bounds() -> void:
	var catalog: ContentCatalog = load("res://data/catalog.tres") as ContentCatalog
	var atlas: ItemAtlas = catalog.items[0].render_data.atlas
	assert_true(atlas.valid())
	assert_eq(atlas.row_count, 10)
	var table: Image = atlas.geometry.get_image()
	var label_uvs: Array[Vector2] = []
	for item: ItemDef in catalog.items:
		var data: ItemRenderData = item.render_data
		assert_same(data.atlas, atlas)
		var cursor: int = 0
		var same_geometry: bool = true
		var enclosed: bool = true
		for part: int in range(data.meshes.size()):
			var pose: Transform3D = data.transforms[part]
			for surface: int in range(data.meshes[part].get_surface_count()):
				var arrays: Array = data.meshes[part].surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for index: int in indices:
					var point: Color = table.get_pixel(cursor, data.atlas_row * 3)
					var normal: Color = table.get_pixel(cursor, data.atlas_row * 3 + 1)
					var actual: Vector3 = Vector3(point.r, point.g, point.b)
					same_geometry = same_geometry and actual.is_equal_approx(pose * vertices[index])
					same_geometry = same_geometry and Vector3(normal.r, normal.g, normal.b).is_equal_approx((pose.basis.inverse().transposed() * normals[index]).normalized())
					enclosed = enclosed and atlas.mesh_for(atlas.budgets[data.atlas_row]).custom_aabb.grow(0.001).has_point(actual)
					cursor += 1
		assert_true(same_geometry, String(item.id))
		assert_true(enclosed, "shader geometry must have conservative CPU culling bounds")
		assert_eq(cursor, atlas.vertex_counts[data.atlas_row])
		assert_gte(atlas.budgets[data.atlas_row], cursor)
		assert_lt(atlas.budgets[data.atlas_row], cursor * 2)
		var uv: Color = table.get_pixel(cursor - 1, data.atlas_row * 3 + 2)
		var label_uv: Vector2 = Vector2(uv.r, uv.g)
		assert_false(label_uv in label_uvs, "each authored label retains its own atlas tile")
		label_uvs.append(label_uv)
		for padding: int in range(cursor, atlas.budgets[data.atlas_row]):
			var point: Color = table.get_pixel(padding, data.atlas_row * 3)
			if Vector3(point.r, point.g, point.b) != Vector3.ZERO:
				fail_test("Padding must produce zero-area triangles")
				break

func test_compiler_rejects_unsupported_material_without_mutating_source() -> void:
	var data: ItemRenderData = ItemRenderBaker.extract((load("res://data/items/peas.tres") as ItemDef).scene)
	var material: StandardMaterial3D = data.materials[0].duplicate() as StandardMaterial3D
	material.normal_enabled = true
	data.materials[0] = material
	var baker: ItemAtlasBaker = ItemAtlasBaker.new()
	assert_null(baker.bake([data]))
	assert_true(baker.error.begins_with("Unsupported material feature"))
	assert_true(material.normal_enabled)
	assert_null(data.atlas)

func test_invalid_atlas_reference_is_a_validation_error_not_silent_fallback() -> void:
	var item: ItemDef = load("res://data/items/peas.tres") as ItemDef
	var data: ItemRenderData = item.render_data.duplicate() as ItemRenderData
	data.atlas_row = data.atlas.row_count
	assert_false(data.valid())
	data.atlas_row = -1
	assert_false(data.valid())

func test_catalog_requires_explicit_choice_of_legacy_rendering() -> void:
	var catalog: ContentCatalog = CatalogFixtureFactory.valid_catalog()
	catalog.items[0].atlas_enabled = true
	assert_string_contains("\n".join(catalog.validate(CatalogFixtureFactory.KEYS)), "atlas rendering requested but not baked")
	catalog.items[0].atlas_enabled = false
	assert_true(catalog.validate(CatalogFixtureFactory.KEYS).is_empty())

func test_compiler_limits_bucket_count_and_minimizes_catalog_padding() -> void:
	var descriptors: Array[ItemRenderData] = []
	for subdivisions: int in range(3):
		var mesh: BoxMesh = BoxMesh.new()
		mesh.subdivide_width = subdivisions
		mesh.subdivide_height = subdivisions
		mesh.subdivide_depth = subdivisions
		var data: ItemRenderData = ItemRenderData.new()
		data.meshes = [mesh]
		data.transforms = [Transform3D.IDENTITY]
		data.materials = [null]
		descriptors.append(data)
	var baker: ItemAtlasBaker = ItemAtlasBaker.new()
	var atlas: ItemAtlas = baker.bake(descriptors)
	assert_not_null(atlas)
	assert_eq(atlas.vertex_counts, PackedInt32Array([36, 144, 324]))
	assert_eq(atlas.budgets, PackedInt32Array([192, 192, 384]), "minimum-cost two-group split; no third draw group")
