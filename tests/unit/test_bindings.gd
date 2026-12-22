extends GutTest
const PATH: String = "user://tests/m6_bindings.cfg"

func after_each() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	Settings.initialize(FoundationBootstrap.DEFAULTS, "user://tests/absent.cfg")

func test_defaults_cover_distinct_actions_and_axes() -> void:
	var base: Dictionary = GameplayBindings.defaults()
	assert_eq(base.size(), 38)
	assert_true(GameplayBindings.valid(base))
	for token: String in base.values():
		var event: InputEvent = GameplayBindings.decode(token)
		assert_not_null(event, token)
		if event != null:
			assert_eq(GameplayBindings.code(event), token)
			if GameplayBindings.is_pad(event):
				assert_eq(event.device, -1)
	var light: InputEventKey = InputEventKey.new()
	light.physical_keycode = KEY_L
	assert_true(InputMap.event_is_action(light, &"flashlight"))
	assert_false(InputMap.event_is_action(light, &"look_right"))

func test_conflicts_swap_per_device_and_survive_settings_reload() -> void:
	assert_true(Settings.initialize(FoundationBootstrap.DEFAULTS, PATH).is_empty())
	var prefs: UserPreferences = Settings.snapshot()
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_Q
	assert_true(GameplayBindings.reassign(prefs.bindings, &"jump", false, key))
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_B
	pad.device = 4
	assert_true(GameplayBindings.reassign(prefs.bindings, &"jump", true, pad))
	assert_true(Settings.snapshot().bindings.is_empty())
	assert_true(Settings.apply(prefs).is_empty())
	assert_eq(Settings.persist(PATH), OK)
	GameplayBindings.apply({})
	assert_false(InputMap.event_is_action(key, &"jump"))
	assert_true(Settings.initialize(FoundationBootstrap.DEFAULTS, PATH).is_empty())
	assert_true(InputMap.event_is_action(key, &"jump"))
	assert_false(InputMap.event_is_action(key, &"drop"))
	key.physical_keycode = KEY_SPACE
	assert_true(InputMap.event_is_action(key, &"drop"))
	assert_true(InputMap.event_is_action(pad, &"jump"))
	assert_eq(GameplayBindings.caption(&"jump",true), "B")
	assert_eq(GameplayBindings.caption(&"drop",true), "A")
	assert_true(InputMap.event_is_action(pad, &"ui_cancel"))
	prefs.bindings.clear()
	assert_false(Settings.snapshot().bindings.is_empty())

func test_invalid_bindings_and_stick_noise_cannot_replace_a_control() -> void:
	var motion: InputEventJoypadMotion = InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = 0.15
	var overrides: Dictionary = {}
	assert_false(GameplayBindings.reassign(overrides, &"drop", true, motion))
	motion.axis_value = -1.0
	assert_false(GameplayBindings.reassign(overrides, &"drop", false, motion))
	assert_false(GameplayBindings.reassign(overrides, &"ui_cancel", true, motion))
	assert_true(overrides.is_empty())
	for invalid: Dictionary in [{"jump/key":"k81"}, {"jump/key":"b1"}, {"jump/pad":"a99"}, {"jump/pad":42}, {"missing/pad":"b0"}]:
		assert_false(GameplayBindings.valid(invalid))

func test_ui_fonts_cover_both_languages_and_input_captions() -> void:
	var theme: Theme = preload("res://assets/ui/foundation_theme.tres")
	var mono: FontVariation = theme.default_font as FontVariation
	assert_not_null(mono)
	if mono == null:
		return
	var supported: String = mono.base_font.get_supported_chars()
	for fallback: Font in mono.fallbacks:
		supported += fallback.get_supported_chars()
	var required: String = "★+−" + "".join(PackedStringArray(GameplayBindings.PAD_NAMES)) + "".join(PackedStringArray(GameplayBindings.AXES))
	var file: FileAccess = FileAccess.open("res://data/localization/strings.csv", FileAccess.READ)
	assert_not_null(file)
	if file == null:
		return
	var en: Translation = preload("res://data/localization/strings.en.translation")
	var ru: Translation = preload("res://data/localization/strings.ru.translation")
	assert_eq(file.get_csv_line(), PackedStringArray(["keys", "en", "ru"]))
	var keys: Dictionary = {}
	while file.get_position() < file.get_length():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() != 3 or row[0].is_empty() or keys.has(row[0]):
			fail_test("Invalid or duplicate translation row: " + str(row))
			return
		keys[row[0]] = true
		var english: String = row[1].c_unescape()
		var russian: String = row[2].c_unescape()
		if english.is_empty() or russian.is_empty() or String(en.get_message(row[0])) != english or String(ru.get_message(row[0])) != russian:
			fail_test("Empty or stale translation: " + row[0])
			return
		required += english + russian
	for action: StringName in GameplayBindings.actions():
		assert_true(keys.has("BIND_" + String(action).to_upper()), String(action))
	for index: int in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
		assert_true(keys.has("MOUSE_%d" % index))
	for language: Translation in [en, ru]:
		assert_eq(String(language.get_message(&"PHOTO_HINT")).count("%s"), 4, language.locale)
	var missing: String = ""
	for glyph: String in required:
		if glyph not in ["\n", "\r", "\t"] and not supported.contains(glyph) and not missing.contains(glyph):
			missing += glyph
	assert_eq(missing, "", "Characters missing from the bundled UI fonts")
