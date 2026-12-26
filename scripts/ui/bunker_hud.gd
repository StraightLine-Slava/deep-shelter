class_name BunkerHud
extends Control
## Production HUD. Read the same room, inventory and placement preview as gameplay.
const INK: Color = Color("10201ef0")
const CREAM: Color = Color("fff5d6")
const MINT: Color = Color("abe1c0")
const AMBER: Color = Color("ffc56c")

enum Aim { IDLE, READY, BLOCKED, INSPECT }

var _room: BunkerRoom
var _fonts: Dictionary[Label, int] = {}
var _colors: Dictionary[Label, Color] = {}
var _location: Label
var _room_count: Label
var _bar: ProgressBar
var _items: Label
var _sections: Label
var _stack: PanelContainer
var _destination: Label
var _capacity: Label
var _focus: PanelContainer
var _image: TextureRect
var _detail: Label
var _verb: Label
var _buttons: Dictionary[StringName, PanelContainer] = {}
var _keys: Dictionary[StringName, Label] = {}
var _captions: Dictionary[StringName, Label] = {}
var _aim: Aim = Aim.IDLE
var _high_contrast: bool = false
var _seconds: int = -1

func configure(room: BunkerRoom) -> void:
	_room = room
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# The generated scene shares the training layout. Reuse its live labels
	# and keep the pause and progression panels outside the gameplay overlay.
	for node: String in ["TopShade", "BottomShade", "TargetShade", "Crosshair"]:
		(room.hud.get_node(node) as Control).hide()
	_location = room.hud.get_node("RoomTitle") as Label
	_build_location()
	_build_totals()
	_build_focus()
	_build_stack()
	_build_keys()
	room._arrow.reparent(self, false)
	room._arrow.position = Vector2(24, 112)
	room._arrow.add_theme_stylebox_override("normal", _style(INK, 10, 5))
	_fonts[room._arrow] = 15
	_colors[room._arrow] = CREAM
	room.monitor.offset_top = 82
	room.monitor.offset_bottom = 115
	room.monitor.add_theme_constant_override("outline_size", 5)
	room.feedback.offset_top = 35
	room.feedback.offset_bottom = 70
	room.feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	room.feedback.add_theme_constant_override("outline_size", 6)
	readability()

func _style(color: Color, horizontal: int, vertical: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(7)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	return style

func _plate(parent: Control, padding: int = 14) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = _style(INK, padding, 10)
	style.set_border_width_all(1)
	style.border_color = Color("96b7a655")
	style.shadow_color = Color(0, 0, 0, 0.24)
	style.shadow_size = 4
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel

func _row(parent: Control, gap: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row

func _column(parent: Control) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_vertical = SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 3)
	parent.add_child(column)
	return column

func _label(parent: Control, points: int, color: Color, existing: Label = null) -> Label:
	var label: Label = existing
	if label == null:
		label = Label.new()
		parent.add_child(label)
	else:
		label.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
		label.reparent(parent, false)
	label.size_flags_vertical = SIZE_SHRINK_CENTER
	_colors[label] = color
	_fonts[label] = points
	return label

func _icon(parent: Control, icon: TextureRect) -> void:
	if icon.get_parent() == null:
		parent.add_child(icon)
	else:
		icon.reparent(parent, false)
	icon.custom_minimum_size = Vector2(54, 54)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

func _build_location() -> void:
	var panel: PanelContainer = _plate(self)
	panel.position = Vector2(24, 22)
	var column: VBoxContainer = _column(panel)
	column.custom_minimum_size.x = 258
	var row: HBoxContainer = _row(column, 18)
	_label(row, 19, CREAM, _location)
	_location.size_flags_horizontal = SIZE_EXPAND_FILL
	_room_count = _label(row, 14, MINT)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size.y = 5
	_bar.show_percentage = false
	_bar.add_theme_stylebox_override("background", _style(Color("42564f"), 0, 0))
	_bar.add_theme_stylebox_override("fill", _style(MINT, 0, 0))
	column.add_child(_bar)

func _build_totals() -> void:
	var panel: PanelContainer = _plate(self)
	panel.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	panel.offset_right = -24
	panel.offset_left = -24
	panel.offset_top = 22
	panel.grow_horizontal = GROW_DIRECTION_BEGIN
	var row: HBoxContainer = _row(panel, 15)
	_items = _label(row, 15, CREAM)
	_sections = _label(row, 15, CREAM)
	_label(row, 18, AMBER, _room.counter)

func _build_stack() -> void:
	_stack = _plate(self)
	_stack.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	_stack.offset_left = 24
	_stack.offset_bottom = -22
	_stack.offset_top = -22
	_stack.grow_vertical = GROW_DIRECTION_BEGIN
	var row: HBoxContainer = _row(_stack, 12)
	_icon(row, _room.get_node("%CarryIcon") as TextureRect)
	var column: VBoxContainer = _column(row)
	_label(column, 17, CREAM, _room.carry_text)
	_destination = _label(column, 14, MINT)
	_capacity = _label(row, 16, AMBER)

func _build_focus() -> void:
	var center: CenterContainer = CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_CENTER)
	center.offset_left = -600
	center.offset_right = 600
	center.offset_top = 100
	center.offset_bottom = 195
	_focus = _plate(center)
	var row: HBoxContainer = _row(_focus, 15)
	_image = TextureRect.new()
	_icon(row, _image)
	var column: VBoxContainer = _column(row)
	_label(column, 18, CREAM, _room.target_text)
	_room.target_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_detail = _label(column, 14, MINT)
	_key(row, _room.prompt).add_theme_stylebox_override("normal", _style(AMBER, 8, 4))
	_verb = _label(row, 16, MINT)
	_room.target_text.text = ""
	_focus.hide()

func _key(parent: Control, existing: Label = null) -> Label:
	var key: Label = _label(parent, 14, INK, existing)
	key.add_theme_stylebox_override("normal", _style(CREAM, 7, 3))
	key.custom_minimum_size.x = 26
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return key

func _build_keys() -> void:
	var flow: HFlowContainer = HFlowContainer.new()
	add_child(flow)
	flow.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	flow.offset_left = -700
	flow.offset_right = -24
	flow.offset_top = -22
	flow.offset_bottom = -22
	flow.grow_vertical = GROW_DIRECTION_BEGIN
	flow.alignment = FlowContainer.ALIGNMENT_END
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 5)
	for action: StringName in [&"drop", &"inspect", &"clipboard", &"scanner", &"flashlight", &"pause"]:
		var panel: PanelContainer = _plate(flow, 8)
		var row: HBoxContainer = _row(panel, 7)
		_buttons[action] = panel
		_keys[action] = _key(row)
		_captions[action] = _label(row, 14, CREAM)

func bindings() -> void:
	for action: StringName in _keys:
		_keys[action].text = GameplayBindings.caption(action, InputDevices.gamepad)
		_captions[action].text = tr("BIND_" + String(action).to_upper())
	_seconds = -1
	clock()

func clock() -> void:
	var remaining: int = ceili(_room.scanner_cooldown)
	if remaining == _seconds:
		return
	_seconds = remaining
	_captions[&"scanner"].text = tr("HUD_SECONDS") % remaining if remaining > 0 else tr("BIND_SCANNER")

func readability() -> void:
	_high_contrast = _room._preferences.high_contrast
	for label: Label in _fonts:
		label.add_theme_font_size_override("font_size", roundi(_fonts[label] * _room._preferences.ui_scale))
		_tint(label, _colors[label])
	_room.feedback.add_theme_font_size_override("font_size", roundi(16 * _room._preferences.ui_scale))
	_tint(_room.feedback, AMBER)
	bindings()
	queue_redraw()

func _tint(label: Label, color: Color) -> void:
	if _high_contrast:
		color = Color.BLACK if color == INK else Color.WHITE
	label.add_theme_color_override("font_color", color)

func refresh() -> void:
	location()
	var progress: ProgressionState = _room.progression
	var model: BunkerOrganizingSession = _room.bunker.model
	_items.text = tr("HUD_ITEMS") % [progress.placements.size(), progress.total_items]
	_sections.text = tr("HUD_SECTIONS") % [model.completed_sections, model.sections.size()]
	_room.counter.text = "★ %d" % progress.stars
	_stack.visible = not model.inventory.is_empty()
	if _stack.visible:
		var id: int = model.inventory[0]
		var item: ItemDef = model.definitions[model.instances[id]]
		var count: int = model.inventory.size()
		var same: int = model.carried_type_count(item.id)
		var title: String = tr(item.display_name_key)
		if same < count:
			title += " ×%d  +%d" % [same, count - same]
		_room.carry_text.text = title
		var target: StringName = model.item_rooms[id]
		var hint: String = _room_name(target)
		if model.category_carry:
			var upper: bool = _room.bunker.room_defs[target].floor_index == 0
			hint = tr("DISPATCH_FLOOR_UP" if upper else "DISPATCH_FLOOR_DOWN")
			if _room.bunker_definition.halls == null and _room.current_room == target:
				hint = tr("DISPATCH_HERE")
		_destination.text = tr("HUD_DESTINATION") % [hint, _category(item.category)]
		_capacity.text = "%d / %d" % [count, model.carry_capacity]
	for action: StringName in [&"drop", &"inspect"]:
		_buttons[action].visible = _stack.visible
	_buttons[&"scanner"].visible = progress.level(&"scanner") > 0
	clock()

func _room_name(id: StringName) -> String:
	return tr("ROOM_" + String(id).to_upper()) if not id.is_empty() else tr("BUNKER_HUB")

func location() -> void:
	var id: StringName = _room.current_room
	_location.text = _room_name(id)
	if _room.bunker_definition.halls != null and not id.is_empty():
		var level: int = _room.bunker.room_defs[id].floor_index
		_location.text = tr("DISPATCH_FLOOR_UP" if level == 0 else "DISPATCH_FLOOR_DOWN")
		var placed: int = 0
		var total: int = 0
		for zone: StringName in _room.bunker.room_defs:
			if _room.bunker.room_defs[zone].floor_index == level:
				placed += _room.bunker.rooms[zone].placed_count
				total += _room.bunker.rooms[zone].instances.size()
		_bar.show()
		_room_count.show()
		_room_count.text = "%d / %d" % [placed, total]
		_bar.max_value = total
		_bar.value = placed
		return
	var view: OrganizingSession = _room.bunker.rooms.get(id)
	_bar.visible = view != null
	_room_count.visible = view != null
	if view != null:
		_room_count.text = "%d / %d" % [view.placed_count, view.instances.size()]
		_bar.max_value = view.instances.size()
		_bar.value = view.placed_count

func _category(category: CategoryDef) -> String:
	return category.symbol() + " " + tr(category.name_key)

func describe(hint: String) -> void:
	var record: PileRecord = _room.piles.record_for(_room._target)
	if _room.player.inspecting:
		var detail: String = ""
		var model: BunkerOrganizingSession = _room.bunker.model
		if model.category_carry and not model.inventory.is_empty():
			var id: int = model.inventory[0]
			var target: StringName = model.item_rooms[id]
			var destination: String = _room_name(target)
			if _room.bunker_definition.halls != null:
				destination = tr("HALLS_ZONE") % [2 - _room.bunker.room_defs[target].floor_index, tr(OpenHallPlan.bank_key(_room.bunker.room_defs[target]))]
			detail = tr("HUD_DESTINATION") % [destination, _category(model.definitions[model.instances[id]].category)]
		_show(Aim.INSPECT, tr("OPTIONS_INSPECT") % GameplayBindings.caption(&"inspect", InputDevices.gamepad), detail)
	elif not _room._utility_target.is_empty():
		_show(Aim.READY, tr("USE_" + String(_room._utility_target).to_upper()).get_slice(" · ", 0), "", "HUD_USE")
	elif record != null:
		var item: ItemDef = record.definition
		var found: bool = _room.bunker.optional_ids.has(record.instance_id)
		var error: StringName = &"" if found else _room.model.pickup_error(record.instance_id)
		var name_text: String = tr(item.display_name_key)
		if error.is_empty():
			var category: String = _category(item.category)
			if found:
				category = tr("HUD_ROBOT" if item.is_collectible else "HUD_ARCHIVE")
			_show(Aim.READY, name_text, category, "HUD_FIND" if found else "HUD_TAKE", item.icon)
		else:
			_show(Aim.BLOCKED, name_text, tr(&"HUD_FULL" if error == &"HANDS_FULL" else error), "", item.icon)
	elif _room._target is ShelfView:
		_shelf((_room._target as ShelfView).definition)
	elif _room._distant_item != null:
		_show(Aim.IDLE, tr(_room._distant_item.display_name_key), tr("HUD_NEAR"), "", _room._distant_item.icon)
	else:
		_show(Aim.IDLE, hint)

func _shelf(section: ShelfSectionDef) -> void:
	var model: OrganizingSession = _room.model
	var state: SectionState = model.sections[section.id]
	var title: String = "%s   %d / %d" % [_category(section.accepted_category), state.layout.occupied_cells, section.capacity()]
	if _room._ghost.visible:
		var next: ItemDef = model.definitions[model.instances[model.next_for_section(section.id)]]
		_show(Aim.READY, title, tr(next.display_name_key), "HUD_PLACE", next.icon)
	elif state.complete:
		_show(Aim.BLOCKED, title, tr("HUD_COMPLETE"))
	elif model.inventory.is_empty():
		_show(Aim.IDLE, title, tr("EMPTY_HANDS"))
	else:
		_show(Aim.BLOCKED, title, tr("HUD_OTHER"))

func _show(aim: Aim, title: String, detail: String = "", action: String = "", icon: Texture2D = null) -> void:
	var verb: String = tr(action) if not action.is_empty() else ""
	if _aim == aim and _room.target_text.text == title and _detail.text == detail and _verb.text == verb and _image.texture == icon:
		return
	if _aim != aim:
		_aim = aim
		# Keep the rotated model clear of the inspection instructions.
		var center: CenterContainer = _focus.get_parent() as CenterContainer
		center.offset_top = 177 if aim == Aim.INSPECT else 100
		center.offset_bottom = center.offset_top + 95
		queue_redraw()
	_focus.visible = not title.is_empty()
	_room.target_text.text = title
	_image.visible = icon != null
	_image.texture = icon
	_detail.text = detail
	_detail.visible = not detail.is_empty()
	_colors[_detail] = AMBER if aim == Aim.BLOCKED else MINT
	_tint(_detail, _colors[_detail])
	_room.prompt.visible = not verb.is_empty()
	_verb.visible = _room.prompt.visible
	_verb.text = verb

func _draw() -> void:
	if _aim == Aim.INSPECT:
		return
	var center: Vector2 = size * 0.5
	var color: Color = Color.WHITE if _high_contrast else CREAM
	draw_circle(center, 4.0, Color("0a1414bc"), true, -1.0, true)
	draw_circle(center, 2.5, color, true, -1.0, true)
	if _aim == Aim.READY or _aim == Aim.BLOCKED:
		draw_arc(center, 12, 0, TAU, 40, Color("0a1414bc"), 4.0, true)
		draw_arc(center, 12, 0, TAU, 40, MINT if _aim == Aim.READY else AMBER, 2.0, true)
