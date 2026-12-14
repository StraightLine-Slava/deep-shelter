@tool
extends EditorPlugin
## The engine exposes lightmap baking through its editor plugin, not LightmapGI's
## script API. Use the genuine editor bake action and validate its saved output.

func _enter_tree() -> void:
	if "--bake-pantry" in OS.get_cmdline_user_args():
		_run.call_deferred()

func _run() -> void:
	await get_tree().create_timer(3.0).timeout
	EditorInterface.open_scene_from_path("res://scenes/props/kit/pantry_kit.tscn")
	await get_tree().process_frame
	var scene: Node = EditorInterface.get_edited_scene_root()
	var lightmap: LightmapGI = scene.get_node("LightmapGI") as LightmapGI
	if lightmap.light_data == null:
		lightmap.light_data = LightmapGIData.new()
		ResourceSaver.save(lightmap.light_data, "res://assets/placeholder/pantry/pantry.lmbake", ResourceSaver.FLAG_CHANGE_PATH)
	lightmap.light_data.take_over_path("res://assets/placeholder/pantry/pantry.lmbake")
	print("BAKE_INPUT ", lightmap.light_data.resource_path, " meshes=", scene.find_children("*", "MeshInstance3D", true, false).size())
	EditorInterface.edit_node(lightmap)
	await get_tree().process_frame
	var action: Button = null
	for child: Node in EditorInterface.get_base_control().find_children("*", "Button", true, false):
		var button: Button = child as Button
		if button.text == "Bake Lightmaps":
			action = button
			break
	if action == null or action.disabled:
		printerr("PANTRY_BAKE_FAILED: editor bake unavailable")
		get_tree().quit(1)
		return
	# Baking renders its own UV buffers; avoid redrawing the editor room preview.
	for index: int in range(4):
		EditorInterface.get_editor_viewport_3d(index).render_target_update_mode = SubViewport.UPDATE_DISABLED
	var previous_time: int = FileAccess.get_modified_time(lightmap.light_data.resource_path)
	action.pressed.emit()
	if lightmap.light_data.get_lightmap_textures().is_empty() or lightmap.light_data.get_user_count() == 0 or FileAccess.get_modified_time(lightmap.light_data.resource_path) <= previous_time:
		for dialog: Node in EditorInterface.get_base_control().find_children("*", "AcceptDialog", true, false):
			print("BAKE_DIALOG ", (dialog as AcceptDialog).dialog_text)
		printerr("PANTRY_BAKE_FAILED: no baked textures/users")
		get_tree().quit(1)
		return
	var probes: Dictionary = lightmap.light_data.call("_get_probe_data") as Dictionary
	if (probes.get("points", PackedVector3Array()) as PackedVector3Array).is_empty():
		printerr("PANTRY_BAKE_FAILED: no light probes")
		get_tree().quit(1)
		return
	var packed: PackedScene = PackedScene.new()
	if packed.pack(scene) != OK or ResourceSaver.save(packed, "res://scenes/props/kit/pantry_kit.tscn") != OK:
		printerr("PANTRY_BAKE_FAILED: could not save matching kit scene")
		get_tree().quit(1)
		return
	print("PANTRY_BAKE_RETURNED ", lightmap.light_data.resource_path)
	get_tree().quit()
