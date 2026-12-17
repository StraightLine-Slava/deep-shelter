extends SceneTree
## Sequential offline Jolt bakes. Each output is promoted atomically after natural sleep.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var entries: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/bunker/bakes.json"))
	if not entries is Array:
		quit(1)
		return
	var reports: Array[Dictionary] = []
	DirAccess.make_dir_recursive_absolute("res://data/piles/bunker")
	DirAccess.make_dir_recursive_absolute("res://.artifacts/m5")
	for entry: Dictionary in entries:
		var settings: PileBakeSettings = load(String(entry.settings)) as PileBakeSettings
		var output: String = String(entry.output)
		var baker: PileBaker = PileBaker.new()
		var started: int = Time.get_ticks_usec()
		var data: PileData = await baker.bake(root, settings)
		var report: Dictionary = {"id": entry.id, "ok": data != null, "frames": baker.last_frames, "count": settings.count, "elapsed_ms": float(Time.get_ticks_usec() - started) / 1000.0, "error": baker.error}
		if data == null:
			printerr(JSON.stringify(report))
			quit(1)
			return
		var pending: String = output.get_base_dir().path_join("." + output.get_file() + ".pending.tres")
		if ResourceSaver.save(data, pending) != OK or DirAccess.rename_absolute(pending, output) != OK:
			printerr("Atomic pile promotion failed: ", output)
			quit(1)
			return
		reports.append(report)
		print(JSON.stringify(report))
		var log_file: FileAccess = FileAccess.open("res://.artifacts/m5/bakes.json", FileAccess.WRITE)
		log_file.store_string(JSON.stringify(reports, "\t"))
		log_file.close()
	print("BUNKER_BAKES_OK piles=", reports.size())
	quit()
