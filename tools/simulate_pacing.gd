extends SceneTree

func _initialize() -> void:
	var catalog: ProgressionCatalog = load("res://data/progression/catalog.tres") as ProgressionCatalog
	var reports: Array[Dictionary] = []
	for id: String in ["typical", "conservative"]:
		var scenario: PacingScenario = load("res://data/progression/pacing_%s.tres" % id) as PacingScenario
		var report: Dictionary = PacingSimulator.run(catalog, scenario)
		reports.append(report)
		print(JSON.stringify(report))
	DirAccess.make_dir_recursive_absolute("res://.artifacts/m4")
	var file: FileAccess = FileAccess.open("res://.artifacts/m4/pacing.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(reports, "\t"))
	file.close()
	quit()
