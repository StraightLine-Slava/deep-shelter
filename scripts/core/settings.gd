extends Node

const SETTINGS_PATH: String = "user://settings.cfg"

var initialized: bool = false
var _store: SettingsStore

func initialize(defaults: UserPreferences, path: String = SETTINGS_PATH) -> PackedStringArray:
	initialized = false
	var issues: PackedStringArray = defaults.validate()
	if not issues.is_empty():
		return issues
	_store = SettingsStore.new(defaults)
	issues = _store.read_file(path)
	if not issues.is_empty():
		return issues
	initialized = true
	TranslationServer.set_locale(_store.preferences.language)
	return []

func snapshot() -> UserPreferences:
	return _store.preferences.duplicate() as UserPreferences

func apply(candidate: UserPreferences) -> PackedStringArray:
	var issues: PackedStringArray = candidate.validate()
	if not issues.is_empty():
		return issues
	if not initialized:
		return ["settings: service is not initialized"]
	_store.preferences = candidate.duplicate() as UserPreferences
	TranslationServer.set_locale(candidate.language)
	EventBus.publish_settings()
	return []

func persist(path: String = SETTINGS_PATH) -> Error:
	if not initialized:
		return ERR_UNCONFIGURED
	return _store.write_file(path)
