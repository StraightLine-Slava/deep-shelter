extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node3D
	if "--empty" in OS.get_cmdline_user_args():
		scene = Node3D.new()
	elif "--lightmap-only" in OS.get_cmdline_user_args():
		scene = Node3D.new()
		var lightmap: LightmapGI = LightmapGI.new()
		lightmap.light_data = load("res://assets/placeholder/pantry/pantry.lmbake") as LightmapGIData
		scene.add_child(lightmap)
	else:
		scene = (load("res://scenes/props/kit/pantry_kit.tscn") as PackedScene).instantiate() as Node3D
	if "--without-lightmap" in OS.get_cmdline_user_args() and scene.has_node("LightmapGI"):
		var gi: LightmapGI = scene.get_node("LightmapGI") as LightmapGI
		gi.light_data = null
		gi.free()
	root.add_child(scene)
	var camera: Camera3D = Camera3D.new()
	scene.add_child(camera)
	camera.position = Vector3(2.4, 1.6, 3.2)
	camera.look_at(Vector3(0, 1.4, -1.2))
	for frame: int in range(3):
		await process_frame
	scene.queue_free()
	for frame: int in range(5):
		await process_frame
	quit()
