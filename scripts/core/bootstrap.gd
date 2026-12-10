class_name FoundationBootstrap
extends RefCounted

const DEFAULTS: UserPreferences = preload("res://data/tuning/default_preferences.tres")
const CATALOG: ContentCatalog = preload("res://data/catalog.tres")

static func initialize() -> PackedStringArray:
	var issues: PackedStringArray = Settings.initialize(DEFAULTS)
	if not issues.is_empty():
		return issues
	issues = ItemDB.initialize(CATALOG, [])
	if not issues.is_empty():
		return issues
	GameState.initialize()
	SaveManager.initialize()
	issues = AudioDirector.initialize()
	if issues.is_empty():
		EventBus.publish_ready()
	return issues
