class_name ProgressionPanel
extends PanelContainer

signal purchase_requested(id: StringName, expected_level: int)
signal command_requested(action: StringName)
signal closed
var state: ProgressionState
var mode: StringName = &"terminal"
var chute_built: bool = false
var banks: Dictionary[StringName, BunkerRoomDef] = {}
var room_chutes: Dictionary[StringName, bool] = {}
var pushing: bool = false
var cart_count: int = 0
var chute_count: int = 0
var _rows: VBoxContainer
var _header: Label
var _close: Button

func configure(progression: ProgressionState) -> void:
	state = progression
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = preload("res://assets/ui/foundation_theme.tres")
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -330
	offset_right = 330
	offset_top = -360
	offset_bottom = 360
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	margin.add_child(stack)
	_header = Label.new()
	_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_header)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	stack.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 10)
	scroll.add_child(_rows)
	_close = Button.new()
	_close.text = "GAME_RESUME"
	stack.add_child(_close)
	_close.pressed.connect(func() -> void: closed.emit())
	hide()

func show_mode(next_mode: StringName) -> void:
	mode = next_mode
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_header.text = tr("PROGRESSION_HEADER") % [state.stars, state.tier(), roundi(state.completion() * 100.0)]
	if state.test_grant > 0:
		_header.text += "\n" + tr("TEST_BUDGET_ACTIVE")
	match mode:
		&"terminal":
			_terminal()
		&"clipboard":
			_clipboard()
		&"cart":
			_text(tr("CART_STATUS") % cart_count)
			_button(tr("STORE_HANDS"), func() -> void: command_requested.emit(&"store_cart"))
			_button(tr("RETRIEVE_ITEMS"), func() -> void: command_requested.emit(&"retrieve_cart"))
			_button(tr("CART_STOP" if pushing else "CART_PUSH"), func() -> void: command_requested.emit(&"push_cart"))
		&"chute":
			_text(tr("CHUTE_STATUS") % chute_count)
			_text(tr("CHUTE_KNOWLEDGE"))
			_button(tr("STORE_HANDS"), func() -> void: command_requested.emit(&"store_chute"))
			_button(tr("RETRIEVE_ITEMS"), func() -> void: command_requested.emit(&"retrieve_chute"))
	show()
	_close.grab_focus()

func _terminal() -> void:
	for upgrade: UpgradeDef in state.catalog.upgrades:
		var current: int = state.level(upgrade.id)
		var complete: bool = current >= upgrade.levels.size()
		var description: String = tr(upgrade.description_key)
		var label: String = "%s · %d/%d" % [tr(upgrade.name_key), current, upgrade.levels.size()]
		if complete:
			label += " · " + tr("UPGRADE_MAXED")
		else:
			label += " · %d ★" % upgrade.levels[current].cost
		var error: StringName = state.purchase_error(upgrade.id, current)
		_button(label, func() -> void: purchase_requested.emit(upgrade.id, current), not error.is_empty())
		if not error.is_empty() and not complete:
			description += "\n" + tr(error)
		_text(description)
	if state.level(&"chute") > 0:
		if room_chutes.is_empty() and not chute_built:
			_button(tr("BUILD_CHUTE"), func() -> void: command_requested.emit(&"build_chute"))
		for room_id: StringName in room_chutes:
			_button(tr("BUILD_CHUTE") + " · " + _zone_name(room_id), func() -> void: command_requested.emit(StringName("build_room_chute:" + room_id)), room_chutes[room_id])
	for id: StringName in [&"radio", &"lamps", &"poster", &"cat", &"flashlight"]:
		if state.level(id) > 0:
			_button(tr("TOGGLE_" + String(id).to_upper()), func() -> void: command_requested.emit(id))
	if state.level(&"photo") > 0:
		_text(tr("PHOTO_ENTITLEMENT"))

func _clipboard() -> void:
	_text(tr("CLIPBOARD_ROOMS" if banks.is_empty() else "HALLS_BANKS"))
	for id: StringName in state.rooms:
		var model: OrganizingSession = state.rooms[id]
		_text("%s · %d / %d" % [_zone_name(id), model.placed_count, model.instances.size()])
	_text(tr("CLIPBOARD_CATEGORIES"))
	var seen: Dictionary[StringName, bool] = {}
	for model: OrganizingSession in state.rooms.values():
		for item: ItemDef in model.definitions.values():
			if seen.has(item.category.id):
				continue
			seen[item.category.id] = true
			_text("%s %s" % [item.category.symbol(), tr(item.category.name_key) if state.discovered.has(item.category.id) else tr("UNDISCOVERED")])
	_text(tr("CLIPBOARD_COLLECTIBLES") % state.collectibles.size())
	for row: int in range(6):
		var cells: PackedStringArray = []
		for column: int in range(8):
			var found: bool = false
			for item: ItemDef in state.collectibles.values():
				found = found or item.collection_index == row * 8 + column
			cells.append("●" if found else "□")
		_text("  ".join(cells))
	for item: ItemDef in state.collectibles.values():
		_text(tr(item.display_name_key))
	if state.lore.is_empty():
		_text(tr("CLIPBOARD_LORE_EMPTY"))
	for entry: LoreEntry in state.lore.values():
		_text(tr(entry.title_key) + "\n" + tr(entry.transcript_key))
	_text(tr("CLIPBOARD_ACHIEVEMENTS") % [state.achievements.size(), state.catalog.achievements.size()])
	for achievement: AchievementDef in state.catalog.achievements:
		_text("%s %s · %d/%d" % ["●" if state.achievements.has(achievement.id) else "○", tr(achievement.name_key), mini(state.stats.get(achievement.metric, 0), achievement.threshold), achievement.threshold])

func _text(value: String) -> void:
	var label: Label = Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 16)
	_rows.add_child(label)

func _button(value: String, action: Callable, disabled: bool = false) -> void:
	var button: Button = Button.new()
	button.text = value
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 16)
	button.disabled = disabled
	button.pressed.connect(AudioDirector.play_ui)
	button.pressed.connect(action)
	_rows.add_child(button)

func _zone_name(id: StringName) -> String:
	if banks.has(id):
		return tr("HALLS_ZONE") % [2 - banks[id].floor_index, tr(OpenHallPlan.bank_key(banks[id]))]
	return tr("ROOM_" + String(id).to_upper())
