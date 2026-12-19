extends Node
## Capture with an isolated settings profile. No slot is selected or written.
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	get_tree().root.size = Vector2i(1280, 800)
	var shell: FoundationShell = (load("res://scenes/main/foundation.tscn") as PackedScene).instantiate() as FoundationShell
	add_child(shell)
	if not shell.initialized:
		get_tree().quit(1)
		return
	var prefs: UserPreferences = Settings.snapshot()
	for locale: String in ["en", "ru"]:
		prefs.language = locale
		Settings.apply(prefs)
		await _capture("entrance-" + locale)
	var launcher: Button = shell.get_node("Margin/Layout/Body/Welcome/GameplaySettings") as Button
	launcher.pressed.emit()
	await _capture("options-ru")
	var options: GameplayOptions = shell.get_node("OptionsOverlay") as GameplayOptions
	options._buttons[-1].grab_focus()
	await _capture("controls-ru")
	options._close()
	await get_tree().process_frame
	shell.pantry_button.pressed.emit()
	await _capture("slots-ru")
	shell.queue_free()
	for frame: int in range(3):
		await get_tree().process_frame
	get_tree().quit()

func _capture(label: String) -> void:
	for frame: int in range(5):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.artifacts/m6")
	if get_tree().root.get_texture().get_image().save_png("res://.artifacts/m6/" + label + ".png") != OK:
		get_tree().quit(1)
	print("MENU_CAPTURE ", label)
