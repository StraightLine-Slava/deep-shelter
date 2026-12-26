class_name CloudSlots
extends VBoxContainer
## A manual transfer never runs in the autosave loop.
signal dismissed
signal play_requested(cloud: SteamCloud)

var _session: SteamSession
var _cloud: SteamCloud
var _back: Callable
var _buttons: Array[Button] = []

func open(session: SteamSession) -> void:
	_session = session
	custom_minimum_size.x = 540
	_slots()

func _clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_buttons.clear()

func _label(caption: String) -> void:
	var label: Label = Label.new()
	label.text = caption
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)

func _button(caption: String, callback: Callable) -> void:
	var button: Button = Button.new()
	button.text = caption
	button.pressed.connect(callback)
	add_child(button)
	_buttons.append(button)

func _finish(back: Callable, focus: int = 0) -> void:
	_back = back
	_button(tr("SAVE_BACK"), cancel)
	for index: int in _buttons.size():
		var button: Button = _buttons[index]
		button.focus_previous = button.get_path_to(_buttons[index - 1])
		button.focus_next = button.get_path_to(_buttons[(index + 1) % _buttons.size()])
		button.focus_neighbor_top = button.focus_previous
		button.focus_neighbor_bottom = button.focus_next
		button.focus_neighbor_left = NodePath(".")
		button.focus_neighbor_right = NodePath(".")
	_buttons[focus].grab_focus()

func cancel() -> void:
	_back.call()

func _slots() -> void:
	var focus: int = _cloud.slot - 1 if _cloud != null else 0
	_cloud = null
	_clear()
	_label(tr("CLOUD_MENU"))
	for slot: int in range(1, SaveManager.SLOT_COUNT + 1):
		_button(tr("CLOUD_SLOT") % slot, _compare.bind(slot))
	_finish(func() -> void: dismissed.emit(), focus)

func _summary(bytes: PackedByteArray) -> String:
	if bytes.is_empty():
		return tr("CLOUD_EMPTY")
	var data: Dictionary = SteamCloud.snapshot(bytes)
	if data.is_empty():
		return tr("CLOUD_INVALID")
	return tr("CLOUD_PROGRESS") % [floori(data.play_ms / 60000.0), int(data.stars)]

func _local_summary() -> String:
	return tr("CLOUD_PROTECTED") if _cloud.local_blocked else _summary(_cloud.local)

func _compare(slot: int, message: String = "") -> void:
	_clear()
	_cloud = SteamCloud.new(_session, slot, SaveManager.slot_path(slot))
	_label(tr("CLOUD_SLOT") % slot)
	if not message.is_empty():
		_label(tr(message))
	if not _cloud.inspect():
		_label(tr("CLOUD_UNAVAILABLE"))
		_finish(_slots)
		return
	_label(tr("CLOUD_LOCAL") % _local_summary())
	for index: int in SteamCloud.BANKS.size():
		var bank: String = SteamCloud.BANKS[index]
		var copy: PackedByteArray = _cloud.copies[index]
		var summary: String = tr("CLOUD_SAME") if not copy.is_empty() and copy == _cloud.local else _summary(copy)
		if _cloud.unreadable(index):
			summary = tr("CLOUD_INVALID")
		_label("Steam Cloud %s   ·   %s" % [bank, summary])
		if _cloud.can_upload(index):
			_button(tr("CLOUD_UPLOAD") % bank, _confirm.bind(index, true))
		if _cloud.can_play(index):
			_button(tr("CLOUD_PLAY") % bank, _confirm.bind(index, false))
	_finish(_slots, -1)

func _confirm(index: int, uploading: bool) -> void:
	_clear()
	_label(tr("CLOUD_SLOT") % _cloud.slot)
	var bank: String = SteamCloud.BANKS[index]
	_label(tr("CLOUD_LOCAL") % _local_summary())
	_label("Steam Cloud %s   ·   %s" % [bank, _summary(_cloud.copies[index])])
	if uploading:
		_label(tr("CLOUD_WRITE_NOTICE") % bank)
		_button(tr("CLOUD_UPLOAD") % bank, _upload.bind(index))
	else:
		if _cloud.can_replace_local(index):
			if not _cloud.local.is_empty():
				_label(tr("CLOUD_PLAY_NOTICE") % _cloud.slot)
			_button(tr("CLOUD_RESUME_SLOT") % [bank, _cloud.slot], _play.bind(index, _cloud.slot))
		if _cloud.local_blocked or not _cloud.local.is_empty():
			for number: int in range(1, SaveManager.SLOT_COUNT + 1):
				if number != _cloud.slot and SteamCloud.unused(SaveManager.slot_path(number)):
					_button(tr("CLOUD_NEW_SLOT") % [bank, number], _play.bind(index, number))
		if _buttons.is_empty():
			_label(tr("CLOUD_NO_SPACE"))
	_finish(_compare.bind(_cloud.slot), -1)

func _upload(index: int) -> void:
	var success: bool = _cloud.upload(index)
	_compare(_cloud.slot, "CLOUD_SENT" if success else "CLOUD_FAILED")

func _play(index: int, number: int) -> void:
	var valid: bool = _cloud.select_copy(index) if number == _cloud.slot else _cloud.select_empty(index, number, SaveManager.slot_path(number))
	if valid:
		play_requested.emit(_cloud)
	else:
		failed()

func failed() -> void:
	_compare(_cloud.slot, "SAVE_LOAD_ERROR")
