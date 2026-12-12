extends SceneTree
## Synthetic draw-call audit: 160 geometry/material variants derived from ten
## authored recipes. This is not 160 finished content ItemDefs.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Diversity draw-call audit requires a graphics renderer")
		quit(1)
		return
	root.size = Vector2i(1280, 800)
	var catalog: ContentCatalog = load("res://data/catalog.tres") as ContentCatalog
	var legacy: bool = "--legacy" in OS.get_cmdline_user_args()
	var distributed: bool = "--distributed" in OS.get_cmdline_user_args()
	if legacy and distributed:
		printerr("Distributed audit is for the atlas backend; use --legacy for the original single-pool baseline")
		quit(1)
		return
	var descriptors: Array[ItemRenderData] = []
	for type: int in range(160):
		var data: ItemRenderData = catalog.items[type % catalog.items.size()].render_data.duplicate() as ItemRenderData
		data.atlas = null
		data.atlas_row = -1
		data.meshes = data.meshes.duplicate()
		data.materials = data.materials.duplicate()
		data.transforms = data.transforms.duplicate()
		var variant: int = floori(float(type) / float(catalog.items.size()))
		var tint: float = 0.88 + float(variant) * 0.008
		for part: int in range(data.meshes.size()):
			var mesh: Mesh = data.meshes[part].duplicate() as Mesh
			if mesh is CylinderMesh:
				(mesh as CylinderMesh).radial_segments = 12 + variant * 2
				(mesh as CylinderMesh).rings = 1 + variant % 3
			elif mesh is BoxMesh:
				(mesh as BoxMesh).subdivide_width = variant % 3
				(mesh as BoxMesh).subdivide_height = variant % 3
				(mesh as BoxMesh).subdivide_depth = variant % 3
			data.meshes[part] = mesh
			var material: StandardMaterial3D = data.materials[part].duplicate() as StandardMaterial3D
			if material.metallic < 0.5:
				material.albedo_color = Color(material.albedo_color.r * tint, material.albedo_color.g * tint, material.albedo_color.b * tint, 1.0)
			data.materials[part] = material
			var pose: Transform3D = data.transforms[part]
			data.transforms[part] = Transform3D(Basis.from_scale(Vector3(0.94 + float(variant) * 0.008, 0.94 + float(variant) * 0.009, 0.96 + float(variant) * 0.006)), Vector3.ZERO) * pose
		descriptors.append(data)
	var baker: ItemAtlasBaker = ItemAtlasBaker.new()
	var atlas: ItemAtlas = baker.bake(descriptors)
	assert(atlas != null, baker.error)
	for type: int in range(160):
		descriptors[type].atlas = atlas
		descriptors[type].atlas_row = type
	var scene: Node3D = Node3D.new()
	root.add_child(scene)
	var camera: Camera3D = Camera3D.new()
	scene.add_child(camera)
	camera.position = Vector3(15, 13, 18)
	camera.look_at(Vector3.ZERO)
	var light: DirectionalLight3D = DirectionalLight3D.new()
	scene.add_child(light)
	light.rotation_degrees = Vector3(-65, -25, 0)
	var batches: Array[ItemBatch] = []
	var pool: AtlasBatchPool = AtlasBatchPool.new()
	pool.reserve = 10000
	scene.add_child(pool)
	var pools: Array[AtlasBatchPool] = [pool]
	if distributed:
		pool.reserve = 1250
		for index: int in range(1, 84):
			var extra: AtlasBatchPool = AtlasBatchPool.new()
			extra.reserve = 1250 if index < 4 else 120
			scene.add_child(extra)
			pools.append(extra)
	var surfaces: int = 0
	for type: int in range(160):
		var batch: ItemBatch = ItemBatch.new()
		scene.add_child(batch)
		var data: ItemRenderData = descriptors[type]
		batch.configure(data, 63, null if legacy else pool)
		batches.append(batch)
		surfaces += data.surface_count()
	for id: int in range(10000):
		var point: Vector3 = Vector3(float(id % 100) * 0.2 - 10, 0.2, floorf(float(id) / 100.0) * 0.2 - 10)
		if distributed:
			var pool_index: int = id % 4 if id < 5000 else 4 + floori(float(id - 5000) * 80.0 / 5000.0)
			pools[pool_index].insert(id, descriptors[id % 160], Transform3D(Basis.IDENTITY, point))
		else:
			batches[id % 160].insert(id, Transform3D(Basis.IDENTITY, point))
	for frame: int in range(45):
		await process_frame
	var all_calls: float = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var output: String = "res://.artifacts/m2-atlas-diversity-legacy" if legacy else "res://.artifacts/m2-atlas-diversity"
	if distributed:
		output += "-distributed"
	DirAccess.make_dir_recursive_absolute(output)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(output.path_join("160-types.png")) == OK)
	var physical_count: int = 0
	var vertex_work: Dictionary[String, int] = {"source_triangle_vertices": 0, "submitted_vertices": 0}
	for current: AtlasBatchPool in pools:
		physical_count += current.draw_count()
		var work: Dictionary[String, int] = current.vertex_work()
		for key: String in work:
			vertex_work[key] += work[key]
		current.hide()
	if legacy:
		vertex_work.erase("submitted_vertices")
		for id: int in range(10000):
			vertex_work["source_triangle_vertices"] += atlas.vertex_counts[id % 160]
	for batch: ItemBatch in batches:
		batch.hide()
	for frame: int in range(4):
		await process_frame
	var baseline: float = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var report: Dictionary = {"synthetic_types": 160, "geometry_rows": atlas.row_count, "legacy": legacy, "distributed": distributed, "pools": pools.size(), "base_authored_recipes": 10, "variation": "16 geometry subdivision, dimension and material-tint variants per recipe", "atlas_size": [atlas.albedo.get_width(), atlas.albedo.get_height()], "table_size": [atlas.geometry.get_width(), atlas.geometry.get_height()], "instances": 10000, "logical_types": 160, "physical_batches": 160 if legacy else physical_count, "source_surfaces": surfaces, "vertex_work": vertex_work, "item_draw_calls": all_calls - baseline, "renderer": RenderingServer.get_current_rendering_method(), "device": RenderingServer.get_video_adapter_name(), "passes": "one directional light, no shadows", "budget_under_200": all_calls - baseline < 200}
	var file: FileAccess = FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	quit()
