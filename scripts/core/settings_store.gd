class_name SettingsStore
extends RefCounted

const SCHEMA_VERSION: int = 1

var preferences: UserPreferences

func _init(defaults: UserPreferences) -> void:
	preferences = defaults.duplicate(true) as UserPreferences

func read_file(path: String) -> PackedStringArray:
	if not FileAccess.file_exists(path):
		return []
	var config: ConfigFile = ConfigFile.new()
	var error: Error = config.load(path)
	if error != OK:
		return ["%s: cannot read settings (%s)" % [path, error_string(error)]]
	var version: Variant = config.get_value("meta", "version", null)
	if typeof(version) != TYPE_INT or version != SCHEMA_VERSION:
		return ["%s: unsupported settings version" % path]
	var candidate: UserPreferences = preferences.duplicate(true) as UserPreferences
	for property: Dictionary in candidate.fields():
		var value: Variant = config.get_value("preferences", property.name, candidate.get(property.name))
		if typeof(value) != int(property.type):
			return ["%s: wrong type for %s" % [path, property.name]]
		candidate.set(property.name, value)
	var issues: PackedStringArray = candidate.validate()
	if issues.is_empty():
		preferences = candidate
	return issues

func write_file(path: String) -> Error:
	if not preferences.validate().is_empty():
		return ERR_INVALID_DATA
	var error: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if error != OK:
		return error
	var config: ConfigFile = ConfigFile.new()
	config.set_value("meta", "version", SCHEMA_VERSION)
	for property: Dictionary in preferences.fields():
		config.set_value("preferences", property.name, preferences.get(property.name))
	error = config.save(path + ".tmp")
	if error != OK:
		return error
	return DirAccess.rename_absolute(path + ".tmp", path)
