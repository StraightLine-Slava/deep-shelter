extends SceneTree
## Same camera, meshes and lighting: original scenes vs shared geometry shader.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		quit(1)
		return
	root.size = Vector2i(1280, 800)
	var scene: Node3D = Node3D.new()
	root.add_child(scene)
	var environment: WorldEnvironment = WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.08, 0.1, 0.12)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.8, 0.85, 1)
	environment.environment.ambient_light_energy = 0.5
	scene.add_child(environment)
	var camera: Camera3D = Camera3D.new()
	scene.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.7
	camera.position = Vector3(0, 1.3, 2.5)
	camera.look_at(Vector3(0, 0.15, -0.2))
	var light: DirectionalLight3D = DirectionalLight3D.new()
	scene.add_child(light)
	light.rotation_degrees = Vector3(-45, -20, 0)
	var original: Node3D = Node3D.new()
	scene.add_child(original)
	var pooled: AtlasBatchPool = AtlasBatchPool.new()
	scene.add_child(pooled)
	var catalog: ContentCatalog = load("res://data/catalog.tres") as ContentCatalog
	for index: int in range(catalog.items.size()):
		var item: ItemDef = catalog.items[index]
		var visual: Node3D = item.scene.instantiate() as Node3D
		original.add_child(visual)
		visual.position = Vector3(float(index % 5 - 2) * 0.42, 0.15, -floorf(float(index) / 5.0) * 0.55)
		visual.rotation_degrees.y = -12.0
		pooled.insert(index, item.render_data, visual.transform)
	pooled.hide()
	var before: Image = await _image()
	original.hide()
	pooled.show()
	var after: Image = await _image()
	DirAccess.make_dir_recursive_absolute("res://.artifacts/m2-atlas-comparison")
	before.save_png("res://.artifacts/m2-atlas-comparison/original.png")
	after.save_png("res://.artifacts/m2-atlas-comparison/atlas.png")
	var background: Color = before.get_pixel(0, 0)
	var total_error: float = 0.0
	var foreground: int = 0
	var mismatches: int = 0
	for y: int in range(before.get_height()):
		for x: int in range(before.get_width()):
			var a: Color = before.get_pixel(x, y)
			var b: Color = after.get_pixel(x, y)
			var a_foreground: bool = _distance(a, background) > 0.03
			var b_foreground: bool = _distance(b, background) > 0.03
			if a_foreground or b_foreground:
				foreground += 1
				total_error += _distance(a, b)
				if a_foreground != b_foreground:
					mismatches += 1
	var report: Dictionary = {"foreground_pixels": foreground, "foreground_rgb_mae": total_error / float(maxi(foreground, 1)), "silhouette_mismatch_fraction": float(mismatches) / float(maxi(foreground, 1)), "renderer": RenderingServer.get_current_rendering_method(), "device": RenderingServer.get_video_adapter_name(), "physical_draw_batches": pooled.draw_count()}
	var file: FileAccess = FileAccess.open("res://.artifacts/m2-atlas-comparison/report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(JSON.stringify(report))
	quit(0 if foreground > 1000 and report.foreground_rgb_mae < 0.04 and report.silhouette_mismatch_fraction < 0.01 else 1)

func _image() -> Image:
	for frame: int in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _distance(a: Color, b: Color) -> float:
	return (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)) / 3.0
