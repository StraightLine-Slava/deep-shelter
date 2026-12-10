extends SceneTree

## Run with a real graphics backend; software Compatibility is sufficient for UI inspection.
func _initialize() -> void:
	_capture.call_deferred()

func _capture() -> void:
	root.size = Vector2i(1280, 800)
	var scene: PackedScene = load("res://scenes/main/foundation.tscn")
	var shell: Control = scene.instantiate() as Control
	root.add_child(shell)
	if not bool(shell.get("initialized")):
		quit(1)
		return
	var settings: Node = root.get_node("Settings")
	var preferences: UserPreferences = settings.call("snapshot") as UserPreferences
	if preferences.language != "en":
		shell.call("toggle_language")
	var error: Error = DirAccess.make_dir_recursive_absolute("res://.artifacts/visual")
	if error != OK:
		quit(1)
		return
	await _save_frame("foundation-en.png", shell)
	shell.call("toggle_diagnostics")
	await _save_frame("input-en.png", shell)
	shell.call("toggle_language")
	await _save_frame("input-ru.png", shell)
	shell.call("toggle_language")
	quit()

func _save_frame(filename: String, shell: Control) -> void:
	for frame: int in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var screenshot: Image = root.get_texture().get_image()
	var error: Error = screenshot.save_png("res://.artifacts/visual/" + filename)
	if error != OK:
		push_error("Could not save visual check: %s" % error_string(error))
	_check_bounds(shell)
	print("Captured ", filename)

func _check_bounds(node: Node) -> void:
	if node is Control and node.is_visible_in_tree():
		var bounds: Rect2 = node.get_global_rect()
		var viewport: Rect2 = Rect2(Vector2.ZERO, Vector2(root.size))
		if not viewport.grow(1.0).encloses(bounds):
			push_error("UI outside viewport: %s %s" % [node.get_path(), bounds])
	for child: Node in node.get_children():
		_check_bounds(child)
