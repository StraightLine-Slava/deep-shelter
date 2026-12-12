extends SceneTree
## Repeatable graphics or headless CPU run. Frame timing includes renderer work;
## command timing measures synchronous gameplay work only, never claims GPU hitches.

var _room: Node3D
var _player: CharacterBody3D
var _camera: Camera3D
var _output: String = "res://.artifacts/m2-profile"
var _samples: int = 120
var _report: Dictionary = {}
var _pool_samples: Array[float] = []
var _phase_peaks: Dictionary[String, int] = {}
var _world: Node3D
var _cold_only: bool = false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument == "--cold":
			_cold_only = true
		if argument.begins_with("--output="):
			_output = argument.trim_prefix("--output=")
		if argument.begins_with("--samples="):
			_samples = argument.trim_prefix("--samples=").to_int()
	DirAccess.make_dir_recursive_absolute(_output)
	root.size = Vector2i(1280, 800)
	var legacy: bool = "--legacy" in OS.get_cmdline_user_args()
	if legacy:
		var catalog: ContentCatalog = load("res://data/catalog.tres") as ContentCatalog
		for item: ItemDef in catalog.items:
			item.atlas_enabled = false
	_report.backend = "legacy" if legacy else "atlas"
	var started: int = Time.get_ticks_usec()
	var scene: PackedScene = load("res://scenes/rooms/stress_room.tscn")
	_room = scene.instantiate() as Node3D
	root.add_child(_room)
	_report.startup_ms = float(Time.get_ticks_usec() - started) / 1000.0
	_player = _room.get_node("Player") as CharacterBody3D
	_camera = _player.get_node("Camera") as Camera3D
	_player.set("controls_enabled", false)
	if _cold_only:
		await _cold_commands()
		quit()
		return
	_overview()
	for frame: int in range(30):
		await process_frame
	var world: Node3D = _room.get("piles") as Node3D
	_world = world
	world.set("profiling", true)
	physics_frame.connect(_sample_pool)
	var model: OrganizingSession = _room.get("model") as OrganizingSession
	var shelves: Dictionary = _room.get("shelves")
	_report.initial_items = model.instances.size()
	_report.item_types = model.definitions.size()
	_report.initial_item_surfaces = world.call("item_surface_count")
	_report.scene_nodes = _room.find_children("*", "", true, false).size()
	_report.memory_static_bytes = Performance.get_monitor(Performance.MEMORY_STATIC)
	_report.memory_static_max_bytes = Performance.get_monitor(Performance.MEMORY_STATIC_MAX)
	_report.collider_capacity = (world.get("colliders") as Array).size()
	_report.loose_capacity = (world.get("loose_pool") as Array).size()
	_report.engine = Engine.get_version_info().string
	_report.renderer = RenderingServer.get_current_rendering_method()
	_report.device = RenderingServer.get_video_adapter_name()
	_report.cpu = OS.get_processor_name()
	_report.display = DisplayServer.get_name()
	_report.resolution = "1280x800"
	await _capture("overview.png")
	_report.baseline_frames_ms = await _frames(_samples)
	_report.initial_total_draw_calls = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	# Toggle only item batch visibility for a measured pass delta. No shadow lights
	# in this fixture; both states use the same camera, architecture and HUD.
	world.call("set_items_visible", false)
	for frame: int in range(4):
		await process_frame
	_report.non_item_draw_calls = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_report.measured_item_draw_calls = float(_report.initial_total_draw_calls) - float(_report.non_item_draw_calls)
	world.call("set_items_visible", true)
	var pickup_times: Array[float] = []
	var place_times: Array[float] = []
	var query_times: Array[float] = []
	var interaction_frames: Array[float] = []
	var rejected_targets: int = 0
	var ids: Array[int] = model.instances.keys()
	# Descending stable IDs start at the top spawn layers, across all four piles.
	ids.reverse()
	for id: int in ids:
		if pickup_times.size() >= _samples:
			break
		var records: Dictionary = world.get("records")
		if not records.has(id):
			continue
		var point: Vector3 = (records[id] as RefCounted).get("global_position")
		_player.global_position = point + Vector3(0, 0.65, 0.25) - _camera.position
		_player.rotation = Vector3.ZERO
		_camera.look_at(point)
		for frame: int in range(3):
			await physics_frame
		started = Time.get_ticks_usec()
		_room.call("_update_target", 1.0 / 60.0)
		query_times.append(float(Time.get_ticks_usec() - started) / 1000.0)
		var target: Node3D = _room.get("_target") as Node3D
		var record: RefCounted = world.call("record_for", target) as RefCounted
		if record == null:
			rejected_targets += 1
			continue
		var item: ItemDef = record.get("definition") as ItemDef
		var shelf: Node3D
		for candidate: Variant in shelves.values():
			var section: ShelfSectionDef = (candidate as Node3D).get("definition") as ShelfSectionDef
			if section.accepts(item) and not model.sections[section.id].complete:
				shelf = candidate as Node3D
				break
		if shelf == null:
			continue
		started = Time.get_ticks_usec()
		_room.call("interact")
		pickup_times.append(float(Time.get_ticks_usec() - started) / 1000.0)
		assert(model.inventory.size() == 1)
		await create_timer(0.17).timeout
		started = Time.get_ticks_usec()
		_room.call("place_into", shelf)
		place_times.append(float(Time.get_ticks_usec() - started) / 1000.0)
		assert(model.inventory.is_empty())
		assert(model.conserved_count() == 10000)
		started = Time.get_ticks_usec()
		await process_frame
		interaction_frames.append(float(Time.get_ticks_usec() - started) / 1000.0)
		if pickup_times.size() == 1:
			await _capture("dense-pickup.png")
	_report.pickup_cpu_ms = _stats(pickup_times)
	_report.place_cpu_ms = _stats(place_times)
	_report.target_query_cpu_ms = _stats(query_times)
	_report.interaction_frames_ms = _stats(interaction_frames)
	_report.unavailable_targets = rejected_targets
	_report.placed = model.placed_count
	_report.conserved = model.conserved_count()
	# Graphics-backed validation of the actual renderer buffer. Headless's dummy
	# RenderingServer does not retain readable MultiMesh instance data.
	if DisplayServer.get_name() != "headless":
		var checked: bool = false
		for batch: Variant in (world.get("batches") as Dictionary).values():
			var ids_in_batch: Array = (batch as Node3D).get("ids")
			if ids_in_batch.is_empty():
				continue
			var id: int = ids_in_batch[0]
			var pose: Transform3D = ((batch as Node3D).get("poses") as Array)[0]
			var physical: Node3D = batch as Node3D
			var pool: Node3D = physical.get("shared_pool") as Node3D
			if pool != null:
				physical = (pool.get("memberships") as Dictionary)[id] as Node3D
			var gpu_index: int = (physical.get("indices") as Dictionary)[id]
			var part: MultiMeshInstance3D = (physical.get("parts") as Array)[0] as MultiMeshInstance3D
			(batch as Node3D).call("set_flag", id, 1.0)
			(batch as Node3D).call("set_pose", id, pose, true)
			assert(is_zero_approx(part.multimesh.get_instance_transform(gpu_index).basis.determinant()))
			var custom: Color = part.multimesh.get_instance_custom_data(gpu_index)
			assert(is_equal_approx(custom.g if pool != null else custom.r, 1.0))
			if pool != null:
				assert(is_equal_approx(custom.r, float(((batch as Node3D).get("descriptor") as ItemRenderData).atlas_row)))
			(batch as Node3D).call("set_pose", id, pose)
			(batch as Node3D).call("set_flag", id, 0.0)
			checked = true
			break
		_report.gpu_buffer_checked = checked
	_report.sections = {}
	for id: StringName in model.sections:
		_report.sections[String(id)] = model.sections[id].instances.size()
	# Worst 120-cell section: real placement path, with world removal/ownership
	# preserved. Teleport sourcing isolates the placement cost from search time.
	var full_times: Array[float] = []
	var food: Node3D = shelves[&"stress_food"] as Node3D
	for id: int in model.world.keys():
		if model.sections[&"stress_food"].complete:
			break
		if model.definitions[model.instances[id]].category.id != &"food":
			continue
		assert(model.pickup(id).succeeded())
		(world.call("take", id) as Node3D).queue_free()
		started = Time.get_ticks_usec()
		_room.call("place_into", food)
		full_times.append(float(Time.get_ticks_usec() - started) / 1000.0)
		await create_timer(0.17).timeout
	_report.fill_to_120_cpu_ms = _stats(full_times)
	_report.final_food_count = model.sections[&"stress_food"].instances.size()
	_report.final_conserved = model.conserved_count()
	_report.peak_pool_update_ms = float(world.get("peak_update_usec")) / 1000.0
	_report.pool_update_cpu_ms = _stats(_pool_samples)
	_report.pool_phase_peak_usec = _phase_peaks
	_overview()
	await create_timer(0.3).timeout
	await _capture("after-sorting.png")
	_report.final_total_draw_calls = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_report.final_item_surfaces = world.call("item_surface_count")
	for shelf: Variant in shelves.values():
		_report.final_item_surfaces += (shelf as Node3D).call("item_surface_count")
	var file: FileAccess = FileAccess.open(_output.path_join("report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_report, "\t"))
	file.close()
	print(JSON.stringify(_report))
	quit()

func _overview() -> void:
	_player.position = Vector3(13, 10, 15)
	_player.rotation = Vector3.ZERO
	_camera.look_at(Vector3(0, 0, 0))

func _sample_pool() -> void:
	if is_instance_valid(_world):
		_pool_samples.append(float(_world.get("last_update_usec")) / 1000.0)
		var phases: Dictionary = _world.get("last_phases_usec")
		for key: String in phases:
			_phase_peaks[key] = maxi(_phase_peaks.get(key, 0), phases[key])

func _cold_commands() -> void:
	var world: Node3D = _room.get("piles") as Node3D
	var model: OrganizingSession = _room.get("model") as OrganizingSession
	var records: Dictionary = world.get("records")
	var point: Vector3 = (records[9999] as RefCounted).get("global_position")
	_player.position = point + Vector3(0, 0.65, 0.25) - _camera.position
	_camera.look_at(point)
	for frame: int in range(3):
		await physics_frame
	_room.call("_update_target", 1.0 / 60.0)
	var record: RefCounted = world.call("record_for", _room.get("_target")) as RefCounted
	assert(record != null)
	var item: ItemDef = record.get("definition") as ItemDef
	var started: int = Time.get_ticks_usec()
	_room.call("interact")
	_report.cold_pickup_cpu_ms = float(Time.get_ticks_usec() - started) / 1000.0
	assert(model.inventory.size() == 1)
	await create_timer(0.17).timeout
	var shelves: Dictionary = _room.get("shelves")
	for candidate: Variant in shelves.values():
		var section: ShelfSectionDef = (candidate as Node3D).get("definition") as ShelfSectionDef
		if section.accepts(item):
			started = Time.get_ticks_usec()
			_room.call("place_into", candidate)
			_report.cold_place_cpu_ms = float(Time.get_ticks_usec() - started) / 1000.0
			break
	_report.following_frames_ms = await _frames(10)
	_report.conserved = model.conserved_count()
	_report.display = DisplayServer.get_name()
	_report.device = RenderingServer.get_video_adapter_name()
	_report.renderer = RenderingServer.get_current_rendering_method()
	_report.method = "Fresh process; three physics frames for binding, first pickup and first place, no explicit warmup"
	var file: FileAccess = FileAccess.open(_output.path_join("report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_report, "\t"))
	file.close()
	print(JSON.stringify(_report))

func _capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(_output.path_join(filename)) == OK)

func _frames(count: int) -> Dictionary:
	var values: Array[float] = []
	for frame: int in range(count):
		var started: int = Time.get_ticks_usec()
		await process_frame
		values.append(float(Time.get_ticks_usec() - started) / 1000.0)
	return _stats(values)

func _stats(values: Array[float]) -> Dictionary:
	if values.is_empty():
		return {"samples": 0}
	var first: float = values[0]
	values.sort()
	return {"samples": values.size(), "first_ms": first, "median_ms": values[floori(values.size() * 0.5)], "p95_ms": values[mini(values.size() - 1, floori(values.size() * 0.95))], "max_ms": values[-1]}
