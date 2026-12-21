extends GutTest

const PATH: String = "user://tests/preferences.cfg"
const DEFAULTS: UserPreferences = preload("res://data/tuning/default_preferences.tres")

func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)

func after_each() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	Settings.initialize(DEFAULTS, "user://tests/absent.cfg")
	if AudioDirector.initialized:
		EventBus.publish_settings()

func test_missing_file_uses_independent_defaults() -> void:
	var store: SettingsStore = SettingsStore.new(DEFAULTS)
	assert_true(store.read_file(PATH).is_empty())
	store.preferences.fov = 100.0
	assert_eq(DEFAULTS.fov, 85.0)

func test_round_trip_preserves_all_preferences_and_replaces_existing_file() -> void:
	var store: SettingsStore = SettingsStore.new(DEFAULTS)
	assert_eq(store.write_file(PATH), OK)
	store.preferences.fov = 103.0
	store.preferences.language = "ru"
	store.preferences.invert_y = true
	store.preferences.head_bob = false
	store.preferences.music_volume = 0.0
	assert_eq(store.write_file(PATH), OK)
	var restored: SettingsStore = SettingsStore.new(DEFAULTS)
	assert_true(restored.read_file(PATH).is_empty())
	for property: Dictionary in store.preferences.fields():
		assert_eq(restored.preferences.get(property.name), store.preferences.get(property.name), str(property.name))
	assert_false(FileAccess.file_exists(PATH + ".tmp"))

func test_invalid_file_types_and_versions_do_not_mutate_live_settings() -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("meta", "version", 1)
	config.set_value("preferences", "fov", "very wide")
	assert_eq(config.save(PATH), OK)
	var store: SettingsStore = SettingsStore.new(DEFAULTS)
	assert_false(store.read_file(PATH).is_empty())
	assert_eq(store.preferences.fov, DEFAULTS.fov)
	config.set_value("meta", "version", 999)
	assert_eq(config.save(PATH), OK)
	assert_string_contains("\n".join(store.read_file(PATH)), "version")

func test_out_of_range_nonfinite_and_unknown_language_are_rejected() -> void:
	var candidate: UserPreferences = DEFAULTS.duplicate() as UserPreferences
	candidate.fov = 111.0
	candidate.master_volume = NAN
	candidate.language = "unknown"
	assert_eq(candidate.validate().size(), 3)
	var store: SettingsStore = SettingsStore.new(candidate)
	assert_eq(store.write_file(PATH), ERR_INVALID_DATA)
	assert_false(FileAccess.file_exists(PATH))

func test_apply_is_transactional_and_snapshots_are_isolated() -> void:
	assert_true(Settings.initialize(DEFAULTS, PATH).is_empty())
	var candidate: UserPreferences = Settings.snapshot()
	candidate.fov = 110.0
	assert_eq(Settings.snapshot().fov, DEFAULTS.fov)
	assert_true(Settings.apply(candidate).is_empty())
	candidate.fov = 69.0
	assert_false(Settings.apply(candidate).is_empty())
	assert_eq(Settings.snapshot().fov, 110.0)

func test_audio_uses_gains_and_mutes_zero_without_duplicate_connections() -> void:
	assert_true(Settings.initialize(DEFAULTS, PATH).is_empty())
	assert_true(AudioDirector.initialize().is_empty())
	assert_true(AudioDirector.initialize().is_empty())
	var candidate: UserPreferences = Settings.snapshot()
	candidate.music_volume = 0.0
	candidate.sfx_volume = 0.4
	assert_true(Settings.apply(candidate).is_empty())
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")))
	assert_almost_eq(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(&"SFX")), 0.4, 0.001)

func test_deck_first_run_and_manual_override_survive_restart() -> void:
	var present: bool = OS.has_environment("SteamDeck")
	var previous: String = OS.get_environment("SteamDeck")
	OS.set_environment("SteamDeck", "1")
	assert_true(Settings.initialize(DEFAULTS, PATH).is_empty())
	assert_eq(Settings.snapshot().quality, "deck")
	var manual: UserPreferences = Settings.snapshot()
	manual.quality = "medium"
	assert_true(Settings.apply(manual).is_empty())
	assert_eq(Settings.persist(PATH), OK)
	assert_true(Settings.initialize(DEFAULTS, PATH).is_empty())
	assert_eq(Settings.snapshot().quality, "medium")
	if present:
		OS.set_environment("SteamDeck", previous)
	else:
		OS.unset_environment("SteamDeck")

func test_stop_feedback_releases_active_pickup_streams_and_allows_reuse() -> void:
	assert_true(Settings.initialize(DEFAULTS, PATH).is_empty())
	assert_true(AudioDirector.initialize().is_empty())
	AudioDirector.play_feedback(true)
	AudioDirector.play_feedback(false)
	assert_true(AudioDirector.feedback_playing())
	AudioDirector.stop_feedback()
	assert_false(AudioDirector.feedback_playing())
	for player: AudioStreamPlayer in AudioDirector._voices:
		assert_null(player.stream)
	AudioDirector.play_feedback(true)
	assert_true(AudioDirector.feedback_playing())
	AudioDirector.stop_feedback()
