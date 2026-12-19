extends GutTest

const SCENE: PackedScene = preload("res://scenes/main/foundation.tscn")
var _shell: FoundationShell

func before_each() -> void:
	_shell = SCENE.instantiate() as FoundationShell
	add_child_autofree(_shell)
	await wait_process_frames(2)

func after_each() -> void:
	var preferences: UserPreferences = Settings.snapshot()
	preferences.language = "en"
	Settings.apply(preferences)
	Settings.persist()

func test_navigation_has_initial_focus_and_input_panel_toggles() -> void:
	assert_true(_shell.pantry_button.has_focus())
	assert_false(_shell.diagnostics.visible)
	_shell.input_button.pressed.emit()
	assert_true(_shell.diagnostics.visible)
	_shell.input_button.pressed.emit()
	assert_false(_shell.diagnostics.visible)

func test_controller_navigation_moves_focus_and_updates_prompts() -> void:
	for expected: Button in [_shell.get_node("%PlayButton") as Button, _shell.get_node("Margin/Layout/Body/Welcome/GameplaySettings") as Button, _shell.input_button]:
		var button: InputEventJoypadButton = InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_DPAD_DOWN
		button.pressed = true
		Input.parse_input_event(button)
		Input.flush_buffered_events()
		button = button.duplicate() as InputEventJoypadButton
		button.pressed = false
		Input.parse_input_event(button)
		Input.flush_buffered_events()
		assert_true(expected.has_focus(), "D-pad follows visible menu order")
	assert_eq(_shell.device_label.text, _shell.tr("UI_DEVICE_GAMEPAD"))

func test_controller_accept_activates_focused_button() -> void:
	_shell.input_button.grab_focus()
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	button = button.duplicate() as InputEventJoypadButton
	button.pressed = false
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	assert_true(_shell.diagnostics.visible)

func test_language_switch_persists_and_russian_translation_exists() -> void:
	var before: String = Settings.snapshot().language
	_shell.toggle_language()
	assert_ne(Settings.snapshot().language, before)
	assert_eq(_shell.status_label.text, _shell.tr("UI_READY"))
	assert_ne(_shell.tr("UI_READY"), "UI_READY")
	var store: SettingsStore = SettingsStore.new(FoundationBootstrap.DEFAULTS)
	assert_true(store.read_file(Settings.SETTINGS_PATH).is_empty())
	assert_eq(store.preferences.language, Settings.snapshot().language)

func test_both_locales_cover_every_csv_key() -> void:
	var file: FileAccess = FileAccess.open("res://data/localization/strings.csv", FileAccess.READ)
	var header: PackedStringArray = file.get_csv_line()
	assert_eq(header, PackedStringArray(["keys", "en", "ru"]))
	var seen: Dictionary[String, bool] = {}
	var glyphs: Dictionary[int, bool] = {}
	var font: Font = _shell.theme.default_font
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() == 1 and row[0].is_empty():
			continue
		assert_eq(row.size(), 3)
		assert_false(seen.has(row[0]), "unique translation key")
		seen[row[0]] = true
		for locale: String in ["en", "ru"]:
			var translation: Translation = TranslationServer.get_translation_object(locale)
			assert_not_null(translation)
			assert_false(translation.get_message(row[0]).is_empty(), "%s / %s" % [row[0], locale])
			var value: String = translation.get_message(row[0])
			for i: int in value.length():
				glyphs[value.unicode_at(i)] = true
	file.close()
	for code: int in glyphs:
		if code in [9, 10, 13]:  # Layout controls have no visible glyph.
			continue
		assert_true(font.has_char(code) or font.fallbacks[0].has_char(code), "Missing bundled glyph " + String.chr(code))

func test_modal_capture_cancel_and_reopen_on_disk() -> void:
	var previous: UserPreferences = Settings.snapshot()
	var launcher: Button = _shell.get_node("Margin/Layout/Body/Welcome/GameplaySettings") as Button
	launcher.pressed.emit()
	var modal: GameplayOptions = _shell.get_node("OptionsOverlay") as GameplayOptions
	assert_eq(modal._buttons.size(), 38)
	assert_eq(_shell.pantry_button.focus_mode, Control.FOCUS_NONE)
	for button: Button in modal._buttons:
		if button.get_meta("action") != &"drop":
			continue
		button.pressed.emit()
		var escape: InputEventKey = InputEventKey.new()
		escape.physical_keycode = KEY_ESCAPE
		escape.pressed = true
		get_viewport().push_input(escape)
		assert_null(modal._listening)
		assert_eq(button.text, GameplayBindings.caption(&"drop", button.get_meta("pad")))
		button.pressed.emit()
		if button.get_meta("pad"):
			var pad: InputEventJoypadButton = InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_LEFT_STICK
			pad.pressed = true
			get_viewport().push_input(pad)
			assert_eq(button.text, "L3")
		else:
			var key: InputEventKey = InputEventKey.new()
			key.physical_keycode = KEY_G
			key.pressed = true
			get_viewport().push_input(key)
			assert_eq(button.text, "G")
	modal._close()
	await wait_process_frames(2)
	assert_true(launcher.has_focus())
	assert_true(Settings.initialize(FoundationBootstrap.DEFAULTS).is_empty())
	assert_eq(GameplayBindings.caption(&"drop", false), "G")
	assert_eq(GameplayBindings.caption(&"drop", true), "L3")
	Settings.apply(previous)

func test_exterior_stops_drifting_with_reduced_motion() -> void:
	var scene: ShelterEntrance = _shell.get_node("Exterior") as ShelterEntrance
	var prefs: UserPreferences = Settings.snapshot()
	var original: bool = prefs.motion_reduction
	prefs.motion_reduction = false
	Settings.apply(prefs)
	scene._process(1.0)
	assert_ne(scene.camera.position, scene._origin)
	prefs.motion_reduction = true
	Settings.apply(prefs)
	scene._process(1.0)
	assert_eq(scene.camera.position, scene._origin)
	prefs.motion_reduction = original
	Settings.apply(prefs)
