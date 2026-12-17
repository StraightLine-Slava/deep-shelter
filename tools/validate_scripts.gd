extends SceneTree

func _initialize() -> void:
	_validate.call_deferred()

func _validate() -> void:
	var invalid: int = 0
	for directory: String in ["res://scripts", "res://tests", "res://tools", "res://addons/pantry_bake", "res://addons/item_workshop"]:
		invalid += _scan(directory)
	print("First-party script validation: %d invalid" % invalid)
	quit(1 if invalid > 0 else 0)

func _scan(path: String) -> int:
	var invalid: int = 0
	for filename: String in DirAccess.get_files_at(path):
		if filename.ends_with(".gd"):
			var script: GDScript = load(path.path_join(filename)) as GDScript
			if script == null or not script.can_instantiate():
				invalid += 1
	for directory: String in DirAccess.get_directories_at(path):
		invalid += _scan(path.path_join(directory))
	return invalid
