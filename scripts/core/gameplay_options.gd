class_name GameplayOptions
extends CanvasLayer
## Modal settings shared by the main menu and paused scenes.
var _opener: Button
var _buttons: Array[Button] = []
var _listening: Button
var _capture_timer: Timer
var _hint: Label
var _prior_focus: Array[Control] = []
var _changed: bool = false

static func add_launcher(parent: VBoxContainer, index: int, host: Node) -> Button:
	var button: Button = Button.new()
	button.text = "OPTIONS_MORE"
	button.name = "GameplaySettings"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	parent.add_child(button)
	parent.move_child(button, index)
	button.pressed.connect(func() -> void:
		AudioDirector.play_ui()
		if not host.has_node("OptionsOverlay"):
			var overlay: GameplayOptions = GameplayOptions.new()
			overlay.name = "OptionsOverlay"
			overlay._opener = button
			host.add_child(overlay)
	)
	return button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputDevices.pad_capture_interrupted.connect(_pad_lost)
	layer = 50
	_capture_timer = Timer.new()
	_capture_timer.one_shot = true
	_capture_timer.timeout.connect(_refresh)
	add_child(_capture_timer)
	for node: Node in get_parent().find_children("*", "Control", true, false):
		var control: Control = node as Control
		if control.is_visible_in_tree() and control.focus_mode == Control.FOCUS_ALL:
			_prior_focus.append(control)
			control.focus_mode = Control.FOCUS_NONE
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.015, 0.04, 0.032, 0.91)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel: PanelContainer = PanelContainer.new()
	panel.theme = preload("res://assets/ui/foundation_theme.tres")
	shade.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -436
	panel.offset_right = 436
	panel.offset_top = -360
	panel.offset_bottom = 360
	var body: VBoxContainer = VBoxContainer.new()
	panel.add_child(body)
	var title: Label = Label.new()
	title.text = "OPTIONS_MORE"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.79, 0.48))
	body.add_child(title)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 7)
	scroll.add_child(rows)
	var prefs: UserPreferences = Settings.snapshot()
	var first: HSlider = null
	for field: StringName in AudioDirector.BUS_FIELDS.values():
		var slider: HSlider = _slider(rows, field, float(prefs.get(field)), 0.0, 1.0)
		if first == null:
			first = slider
	_slider(rows, &"ui_scale", prefs.ui_scale, 0.8, 1.2)
	var contrast: CheckButton = CheckButton.new()
	contrast.text = "OPTIONS_CONTRAST"
	contrast.button_pressed = prefs.high_contrast
	rows.add_child(contrast)
	contrast.toggled.connect(func(on: bool) -> void:
		var candidate: UserPreferences = Settings.snapshot()
		candidate.high_contrast = on
		_apply(candidate)
	)
	rows.add_child(HSeparator.new())
	var columns: HBoxContainer = _row(rows, "OPTIONS_ACTION")
	for token: String in ["OPTIONS_KEYS", "OPTIONS_PAD"]:
		var label: Label = Label.new()
		label.text = token
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.custom_minimum_size.x = 190
		columns.add_child(label)
	for action: StringName in GameplayBindings.actions():
		var row: HBoxContainer = _row(rows, "BIND_" + String(action).to_upper())
		for pad: bool in [false, true]:
			var button: Button = Button.new()
			row.add_child(button)
			button.custom_minimum_size.x = 190
			button.clip_text = true
			button.set_meta("action", action)
			button.set_meta("pad", pad)
			button.pressed.connect(_capture.bind(button))
			_buttons.append(button)
	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.y = 48
	body.add_child(_hint)
	var bottom: HBoxContainer = HBoxContainer.new()
	body.add_child(bottom)
	var reset: Button = Button.new()
	reset.text = "OPTIONS_RESET"
	reset.pressed.connect(_reset)
	bottom.add_child(reset)
	var done: Button = Button.new()
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done.text = "SAVE_BACK"
	done.pressed.connect(_close)
	bottom.add_child(done)
	first.focus_previous = first.get_path_to(done)
	done.focus_next = done.get_path_to(first)
	_refresh()
	first.grab_focus()

func _row(parent: VBoxContainer, key: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	parent.add_child(row)
	var label: Label = Label.new()
	label.text = key
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row

func _slider(parent: VBoxContainer, field: StringName, value: float, low: float, high: float) -> HSlider:
	var row: HBoxContainer = _row(parent, "OPTIONS_" + String(field).to_upper())
	var slider: HSlider = HSlider.new()
	slider.custom_minimum_size = Vector2(310, 30)
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = value
	row.add_child(slider)
	var meter: Label = Label.new()
	meter.custom_minimum_size.x = 56
	meter.text = "%d%%" % roundi(slider.value * 100.0)
	row.add_child(meter)
	slider.value_changed.connect(func(amount: float) -> void:
		var candidate: UserPreferences = Settings.snapshot()
		candidate.set(field, amount)
		_apply(candidate)
		meter.text = "%d%%" % roundi(amount * 100.0)
	)
	return slider

func _apply(candidate: UserPreferences) -> void:
	if Settings.apply(candidate).is_empty():
		_changed = true

func _refresh() -> void:
	_capture_timer.stop()
	_listening = null
	_hint.text = "OPTIONS_HINT"
	for button: Button in _buttons:
		button.text = GameplayBindings.caption(button.get_meta("action"), button.get_meta("pad"))

func _capture(button: Button) -> void:
	AudioDirector.play_ui()
	_listening = button
	_capture_timer.start(10.0)
	button.text = "…"
	_hint.text = "OPTIONS_CAPTURE"

func _reset() -> void:
	var candidate: UserPreferences = Settings.snapshot()
	candidate.bindings.clear()
	_apply(candidate)
	_refresh()

func _pad_lost() -> void:
	if _listening != null and _listening.get_meta("pad"):
		_refresh()
		_hint.text = "GAME_PAD_LOST"

func _input(event: InputEvent) -> void:
	InputDevices.observe(event)
	if _listening == null:
		if event.is_action_pressed(&"ui_cancel"):
			get_viewport().set_input_as_handled()
			_close()
		return
	get_viewport().set_input_as_handled()
	if (event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE) or (
			not _listening.get_meta("pad") and event.is_action_pressed(&"ui_cancel")):
		_refresh()
		return
	if event.is_echo() or (not event.is_pressed() and not event is InputEventJoypadMotion):
		return
	var candidate: UserPreferences = Settings.snapshot()
	if GameplayBindings.reassign(candidate.bindings, _listening.get_meta("action"), _listening.get_meta("pad"), event):
		_apply(candidate)
		_refresh()

func _close() -> void:
	if _changed and Settings.persist() != OK:
		_hint.text = "UI_ERROR_SETTINGS"
		_changed = false  # Allow leaving with session-only changes on a read-only disk.
		return
	for control: Control in _prior_focus:
		if is_instance_valid(control):
			control.focus_mode = Control.FOCUS_ALL
	_opener.grab_focus()
	queue_free()
