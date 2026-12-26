class_name FoundationShell
extends Control

var initialized: bool = false
var pantry_button: Button
var _cloud_panel: CloudSlots

@onready var input_button: Button = %InputButton
@onready var diagnostics: VBoxContainer = %Diagnostics
@onready var input_values: Label = %InputValues
@onready var device_label: Label = %Device
@onready var prompt_label: Label = %Prompt
@onready var status_label: Label = %Status
@onready var error_label: Label = %Error
@onready var monitor: Label = %Monitor

func _ready() -> void:
	var issues: PackedStringArray = FoundationBootstrap.initialize()
	initialized = issues.is_empty()
	EventBus.settings_changed.connect(_refresh_labels)
	input_button.pressed.connect(toggle_diagnostics)
	(%LanguageButton as Button).pressed.connect(toggle_language)
	(%QuitButton as Button).pressed.connect(_quit)
	(%PlayButton as Button).pressed.connect(_play)
	if initialized:
		EventBus.input_device_changed.connect(_refresh_labels.unbind(1))
		($Exterior as ShelterEntrance)._changed()
		_refresh_labels()
	else:
		$Margin/Layout/Body/Terminal.show()
		status_label.text = tr("UI_FAILED")
		for index: int in range(6):
			var row: HBoxContainer = get_node("Margin/Layout/Body/Terminal/Readout/Service%d" % index) as HBoxContainer
			row.hide()
		printerr("\n".join(issues))
		error_label.text = tr("UI_FAILED")
		error_label.show()
		input_button.disabled = true
		(%LanguageButton as Button).disabled = true
		(%PlayButton as Button).disabled = true
	pantry_button = Button.new()
	pantry_button.text = "PLAY_BUNKER"
	pantry_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	(%PlayButton as Button).get_parent().add_child(pantry_button)
	(%PlayButton as Button).get_parent().move_child(pantry_button, (%PlayButton as Button).get_index())
	pantry_button.pressed.connect(_select_slot)
	if SaveManager.load_failed:
		SaveManager.load_failed = false
		error_label.text = tr("SAVE_LOAD_ERROR")
		error_label.show()
	pantry_button.disabled = not initialized
	GameplayOptions.add_launcher(input_button.get_parent() as VBoxContainer, input_button.get_index(), self).disabled = not initialized
	if initialized:
		pantry_button.grab_focus()
	if "--verify-bunker" in OS.get_cmdline_user_args():
		_verify_bunker.call_deferred()
		return
	if "--smoke-test" in OS.get_cmdline_user_args():
		if OS.has_feature("steam"):
			var api: Object = Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null
			if not SteamSession.compatible(api) or not SteamSession.cloud_compatible(api):
				printerr("Missing or incompatible GodotSteam extension")
				get_tree().quit(1)
				return
			print("STEAM_EXTENSION_READY")
		if initialized:
			print("FOUNDATION_READY")
		else:
			printerr("\n".join(issues))
		get_tree().quit(0 if initialized else 1)

## Release templates disallow scene path overrides. Load the fixed production
## scene without selecting a slot so a packaging check never writes user saves.
func _verify_bunker() -> void:
	if not initialized or SaveManager.pending_slot != 0:
		get_tree().quit(1)
		return
	var scene: PackedScene = load("res://scenes/rooms/bunker.tscn") as PackedScene
	if scene == null:
		get_tree().quit(1)
		return
	var room: BunkerRoom = scene.instantiate() as BunkerRoom
	hide()
	get_tree().root.set_meta("automated_capture", true)
	get_tree().root.add_child(room)
	await get_tree().physics_frame
	await get_tree().process_frame
	var count: int = room.items.size() if room.initialized else 0
	var valid: bool = count > 0 and room.hand != null and room.saves == null and room.shelves.size() > 0
	if valid:
		var first: int = room.bunker.model.item_rooms.keys()[0]
		valid = room._pickup_record(room.items[first])
		# The audio mixer can outlast the hand animation, especially at fixed FPS.
		var started: bool = AudioDirector.feedback_playing()
		var deadline: int = Time.get_ticks_msec() + 5000
		while valid and (room.hand.get_child_count() == 0 or AudioDirector.feedback_playing()) and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		valid = valid and started and not AudioDirector.feedback_playing()
		print("PICKUP accepted=%s held=%d visuals=%d conserved=%d" % [valid, room.model.inventory.size(), room.hand.get_child_count(), room.model.conserved_count()])
		valid = valid and room.hand.get_child_count() == 1 and room.model.inventory.has(first)
		valid = valid and room.model.conserved_count() == count
	var sections: int = room.shelves.size()
	var snapshot: Dictionary = BunkerSnapshot.capture(room) if valid else {}
	room.queue_free()
	await get_tree().process_frame
	if valid:
		var fresh: BunkerRoom = scene.instantiate() as BunkerRoom
		get_tree().root.add_child(fresh)
		valid = fresh.initialized and DesktopRecovery.verify(fresh, snapshot, count)
		fresh.queue_free()
	if valid:
		print("BUNKER_READY items=%d shelves=%d slot=none held=1" % [count, sections])
	else:
		printerr("Bunker verification failed")
	for frame: int in range(4):
		await get_tree().process_frame
	get_tree().quit(0 if valid else 1)

func toggle_diagnostics() -> void:
	diagnostics.visible = not diagnostics.visible
	$Margin/Layout/Body/Terminal.visible = diagnostics.visible
	_refresh_labels()

func toggle_language() -> void:
	var candidate: UserPreferences = Settings.snapshot()
	candidate.language = "ru" if candidate.language == "en" else "en"
	var issues: PackedStringArray = Settings.apply(candidate)
	if issues.is_empty():
		_refresh_labels()
		if Settings.persist() != OK:
			error_label.text = tr("UI_ERROR_SETTINGS")
			error_label.show()

func _refresh_labels() -> void:
	status_label.text = tr("UI_READY")
	input_button.text = tr("UI_HIDE_INPUT" if diagnostics.visible else "UI_INPUT_CHECK")
	device_label.text = tr("UI_DEVICE_GAMEPAD" if InputDevices.gamepad else "UI_DEVICE_KEYBOARD")
	prompt_label.text = tr("UI_PROMPT_GAMEPAD" if InputDevices.gamepad else "UI_PROMPT_KEYBOARD") % GameplayBindings.caption(&"debug_overlay", InputDevices.gamepad)

func _input(event: InputEvent) -> void:
	if not initialized or has_node("OptionsOverlay"):
		return
	InputDevices.observe(event)
	if has_node("SlotPicker") and event.is_action_pressed(&"ui_cancel"):
		if _cloud_panel != null:
			_cloud_panel.cancel()
		else:
			get_node("SlotPicker").queue_free()
			pantry_button.grab_focus()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"debug_overlay"):
		monitor.visible = not monitor.visible
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not initialized:
		return
	if diagnostics.visible:
		var movement: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		var look: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		input_values.text = tr("UI_INPUT_VALUES") % [movement.x, movement.y, look.x, look.y, Input.get_action_strength(&"interact"), Input.get_connected_joypads().size()]
	if monitor.visible:
		var fps: float = Engine.get_frames_per_second()
		monitor.text = tr("UI_MONITOR") % [fps, 1000.0 / maxf(fps, 1.0)]

func _quit() -> void:
	if initialized and Settings.persist() != OK:
		error_label.text = tr("UI_ERROR_SETTINGS")
		error_label.show()
		return
	get_tree().quit()

func _play() -> void:
	get_tree().change_scene_to_file("res://scenes/rooms/training_room.tscn")

func _select_slot() -> void:
	AudioDirector.play_ui()
	var overlay: ColorRect = ColorRect.new()
	overlay.name = "SlotPicker"
	overlay.color = Color(0.03, 0.08, 0.07, 0.92)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center: CenterContainer = CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack: VBoxContainer = VBoxContainer.new()
	center.add_child(stack)
	stack.add_theme_constant_override("separation", 16)
	stack.custom_minimum_size.x = 440
	var title: Label = Label.new()
	title.text = "SAVE_SELECT"
	stack.add_child(title)
	var layout: OptionButton = OptionButton.new()
	var choices: Array[String] = [SaveFile.HALLS, SaveFile.DISPATCH, SaveFile.CONTENT]
	for key: String in ["HALLS_NEW", "DISPATCH_NEW", "CLASSIC_NEW"]:
		layout.add_item(tr(key))
	var buttons: Array[Button] = []
	for slot: int in range(1, SaveManager.SLOT_COUNT + 1):
		var button: Button = Button.new()
		var used: bool = SaveFile.exists(SaveManager.slot_path(slot))
		var caption: String = "SAVE_CONTINUE" if used else "SAVE_NEW"
		if used:
			match SaveFile.slot_content(SaveManager.slot_path(slot)):
				SaveFile.DISPATCH:
					caption = "DISPATCH_SLOT"
				SaveFile.HALLS:
					caption = "HALLS_SLOT"
		button.text = tr(caption) % slot
		stack.add_child(button)
		buttons.append(button)
		button.pressed.connect(func() -> void:
			if not _start_slot(slot, null, choices[layout.selected]):
				title.text = tr("SAVE_ERROR") % slot
		)
	stack.add_child(layout)
	buttons.append(layout)
	var help: Label = Label.new()
	help.text = "HALLS_EXPLAIN"
	help.add_theme_font_size_override("font_size", 16)
	help.modulate = Color("a6dfca")
	stack.add_child(help)
	var session: SteamSession = SteamBridge.cloud_session()
	if session != null:
		var cloud: Button = Button.new()
		cloud.text = "CLOUD_MENU"
		stack.add_child(cloud)
		buttons.append(cloud)
		cloud.pressed.connect(func() -> void:
			stack.hide()
			_cloud_panel = CloudSlots.new()
			center.add_child(_cloud_panel)
			_cloud_panel.dismissed.connect(func() -> void:
				_cloud_panel.queue_free()
				_cloud_panel = null
				stack.show()
				cloud.grab_focus()
			)
			_cloud_panel.play_requested.connect(func(source: SteamCloud) -> void:
				if not _start_slot(source.destination, source):
					_cloud_panel.failed()
			)
			_cloud_panel.open(session)
		)
	var back: Button = Button.new()
	back.text = "SAVE_BACK"
	stack.add_child(back)
	buttons.append(back)
	back.pressed.connect(func() -> void:
		overlay.queue_free()
		pantry_button.grab_focus()
	)
	overlay.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			back.pressed.emit()
	)
	for index: int in range(buttons.size()):
		var button: Button = buttons[index]
		button.focus_previous = button.get_path_to(buttons[index - 1])
		button.focus_next = button.get_path_to(buttons[(index + 1) % buttons.size()])
		button.focus_neighbor_top = button.focus_previous
		button.focus_neighbor_bottom = button.focus_next
		button.focus_neighbor_left = NodePath(".")
		button.focus_neighbor_right = NodePath(".")
	buttons.front().grab_focus()

func _start_slot(slot: int, cloud: SteamCloud = null, new_content: String = SaveFile.HALLS) -> bool:
	if not SaveManager.select(slot, cloud, new_content):
		return false
	if get_tree().change_scene_to_file("res://scenes/rooms/bunker.tscn") == OK:
		return true
	SaveManager.pending_slot = 0
	SaveManager.pending_cloud = null
	SaveManager.pending_content = ""
	return false
