extends Node

const SETTINGS_PATH: String = "user://settings.cfg"

var initialized: bool = false
var _store: SettingsStore

func initialize(defaults: UserPreferences, path: String = SETTINGS_PATH) -> PackedStringArray:
	initialized = false
	var issues: PackedStringArray = defaults.validate()
	if not issues.is_empty():
		return issues
	var initial: UserPreferences = defaults.duplicate(true) as UserPreferences
	var vendor: String = ""
	var product: String = ""
	if OS.get_name() == "Linux":
		if FileAccess.file_exists("/sys/devices/virtual/dmi/id/sys_vendor"):
			vendor = FileAccess.get_file_as_string("/sys/devices/virtual/dmi/id/sys_vendor")
		if FileAccess.file_exists("/sys/devices/virtual/dmi/id/product_name"):
			product = FileAccess.get_file_as_string("/sys/devices/virtual/dmi/id/product_name")
	initial.quality = QualityProfile.detected_default(OS.get_environment("SteamDeck"), vendor, product)
	_store = SettingsStore.new(initial)
	issues = _store.read_file(path)
	if not issues.is_empty():
		return issues
	initialized = true
	GameplayBindings.apply(_store.preferences.bindings)
	TranslationServer.set_locale(_store.preferences.language)
	return []

func snapshot() -> UserPreferences:
	return _store.preferences.duplicate(true) as UserPreferences

func apply(candidate: UserPreferences) -> PackedStringArray:
	var issues: PackedStringArray = candidate.validate()
	if not issues.is_empty():
		return issues
	if not initialized:
		return ["settings: service is not initialized"]
	if candidate.bindings != _store.preferences.bindings:
		GameplayBindings.apply(candidate.bindings)
	_store.preferences = candidate.duplicate(true) as UserPreferences
	TranslationServer.set_locale(candidate.language)
	EventBus.publish_settings()
	return []

func persist(path: String = SETTINGS_PATH) -> Error:
	if not initialized:
		return ERR_UNCONFIGURED
	return _store.write_file(path)
