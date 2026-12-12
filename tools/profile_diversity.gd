extends SceneTree
## Synthetic draw-call audit: 160 distinct type batches, using the ten authored
## shape/material recipes repeatedly. This is not 160 finished content ItemDefs.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Diversity draw-call audit requires a graphics renderer")
		quit(1)
		return
	root.size = Vector2i(1280, 800)
	var catalog: ContentCatalog = load("res://data/catalog.tres") as ContentCatalog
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
	var surfaces: int = 0
	for type: int in range(160):
		var batch: ItemBatch = ItemBatch.new()
		scene.add_child(batch)
		var data: ItemRenderData = catalog.items[type % catalog.items.size()].render_data
		batch.configure(data, 63)
		batches.append(batch)
		surfaces += data.surface_count()
	for id: int in range(10000):
		var point: Vector3 = Vector3(float(id % 100) * 0.2 - 10, 0.2, floorf(float(id) / 100.0) * 0.2 - 10)
		batches[id % 160].insert(id, Transform3D(Basis.IDENTITY, point))
	for frame: int in range(45):
		await process_frame
	var all_calls: float = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	DirAccess.make_dir_recursive_absolute("res://.artifacts/m2-diversity")
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://.artifacts/m2-diversity/160-types.png") == OK)
	for batch: ItemBatch in batches:
		batch.hide()
	for frame: int in range(4):
		await process_frame
	var baseline: float = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var report: Dictionary = {"synthetic_types": 160, "distinct_authored_recipes": 10, "instances": 10000, "batch_nodes": 160, "surfaces": surfaces, "item_draw_calls": all_calls - baseline, "renderer": RenderingServer.get_current_rendering_method(), "device": RenderingServer.get_video_adapter_name(), "passes": "one directional light, no shadows", "budget_under_200": all_calls - baseline < 200}
	var file: FileAccess = FileAccess.open("res://.artifacts/m2-diversity/report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	quit()
