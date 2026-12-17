extends SceneTree

func _initialize() -> void:
	var target: String = "bunker" if "--bunker" in OS.get_cmdline_user_args() else "pantry"
	var kit: Node3D = (load("res://scenes/props/kit/%s_kit.tscn" % target) as PackedScene).instantiate() as Node3D
	var lightmap: LightmapGI = kit.get_node("LightmapGI") as LightmapGI
	var data: LightmapGIData = lightmap.light_data
	var issues: PackedStringArray = []
	var report: Dictionary = {}
	if data == null or data.get_user_count() == 0 or data.get_lightmap_textures().is_empty():
		issues.append("Missing baked texture or static mesh users")
	else:
		for index: int in range(data.get_user_count()):
			if not lightmap.has_node(data.get_user_path(index)):
				issues.append("Unresolved baked path: %s" % data.get_user_path(index))
		var textures: Array[Dictionary] = []
		for texture: TextureLayered in data.get_lightmap_textures():
			textures.append({"width": texture.get_width(), "height": texture.get_height(), "layers": texture.get_layers()})
		var probes: Dictionary = data.call("_get_probe_data") as Dictionary
		var points: PackedVector3Array = probes.get("points", PackedVector3Array())
		if DisplayServer.get_name() != "headless" and points.is_empty():
			issues.append("Missing dynamic-object light probes")
		report = {"baked_users": data.get_user_count(), "textures": textures, "probe_check": "graphics" if DisplayServer.get_name() != "headless" else "unavailable_headless"}
		if DisplayServer.get_name() != "headless":
			report["probe_count"] = points.size()
	kit.free()
	if not issues.is_empty():
		printerr("\n".join(issues))
	else:
		print(JSON.stringify(report))
	quit(1 if not issues.is_empty() else 0)
