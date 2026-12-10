class_name FoundationBootstrap
extends RefCounted

const DEFAULTS: UserPreferences = preload("res://data/tuning/default_preferences.tres")
const CATALOG: ContentCatalog = preload("res://data/catalog.tres")
const INPUT_POLICY: InputPolicy = preload("res://data/tuning/input_policy.tres")

static func initialize() -> PackedStringArray:
	var issues: PackedStringArray = Settings.initialize(DEFAULTS)
	if not issues.is_empty():
		return issues
	issues = InputDeviceTracker.validate_actions(INPUT_POLICY)
	if not issues.is_empty():
		return issues
	var localized_keys: PackedStringArray = []
	for category: CategoryDef in CATALOG.categories:
		if category != null and _is_localized(category.name_key):
			localized_keys.append(String(category.name_key))
	for item: ItemDef in CATALOG.items:
		if item != null and _is_localized(item.display_name_key):
			localized_keys.append(String(item.display_name_key))
	issues = ItemDB.initialize(CATALOG, localized_keys)
	if not issues.is_empty():
		return issues
	GameState.initialize()
	SaveManager.initialize()
	issues = AudioDirector.initialize()
	if issues.is_empty():
		EventBus.publish_ready()
	return issues

static func _is_localized(key: StringName) -> bool:
	for locale: String in ["en", "ru"]:
		var translation: Translation = TranslationServer.get_translation_object(locale)
		if translation == null or translation.get_message(key).is_empty():
			return false
	return not key.is_empty()
