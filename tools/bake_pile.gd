extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var config_path: String = ""
	var output: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--settings="):
			config_path = argument.trim_prefix("--settings=")
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	if config_path.is_empty() or not output.ends_with(".tres"):
		printerr("Use -- --settings=<PileBakeSettings.tres> --output=<PileData.tres>")
		quit(1)
		return
	var settings: PileBakeSettings = load(config_path) as PileBakeSettings
	if settings == null:
		quit(1)
		return
	var baker: PileBaker = PileBaker.new()
	var started: int = Time.get_ticks_usec()
	var data: PileData = await baker.bake(root, settings)
	var result: Dictionary = {"ok": data != null, "error": baker.error, "frames": baker.last_frames, "elapsed_ms": float(Time.get_ticks_usec() - started) / 1000.0}
	if data != null:
		# A hidden sibling keeps an interrupted partial Resource out of Godot's
		# importer while preserving same-filesystem atomic rename semantics.
		var temporary: String = output.get_base_dir().path_join("." + output.get_file() + ".pending.tres")
		var saved: Error = ResourceSaver.save(data, temporary)
		if saved == OK:
			saved = DirAccess.rename_absolute(temporary, output)
		if saved != OK:
			result.ok = false
			result.error = "Failed atomic bake write: %s" % error_string(saved)
	var status: FileAccess = FileAccess.open(output + ".status.json", FileAccess.WRITE)
	if status != null:
		status.store_string(JSON.stringify(result, "\t"))
	print(JSON.stringify(result))
	quit(0 if result.ok else 1)
