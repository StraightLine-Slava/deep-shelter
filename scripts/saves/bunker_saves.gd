class_name BunkerSaves
extends Node
## Only attached after explicit slot selection. Survives pause and drains on quit.
var slot: int
var snapshot_ms: float = 0.0
var elapsed: float = 0.0
var recovered: bool = false
var _room: BunkerRoom
var _rooms_done: int
var _pending: bool = false
var _status: Label
var _status_left: float = 0.0
var _prior_quit: bool

func restore_local(room: BunkerRoom, path: String) -> bool:
	if SaveFile.incompatible(path):
		return false
	for suffix: String in SaveFile.LOAD_ORDER:
		var data: Dictionary = SaveFile.read(path + suffix)
		if not data.is_empty() and BunkerRestore.new().restore(room, data):
			recovered = not suffix.is_empty()
			return true
	return false

func attach(room: BunkerRoom, selected: int, cloud: SteamCloud = null) -> bool:
	slot = selected
	var path: String = SaveManager.slot_path(slot)
	if path.is_empty():
		return false
	if cloud != null:
		if not cloud.restore(room, slot, path):
			return false
	elif SaveFile.exists(path) and not restore_local(room, path):
		return false
	_room = room
	_rooms_done = _room.progression.stats.get(&"rooms", 0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	room.add_child(self)
	_prior_quit = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	_status = Label.new()
	_status.theme = preload("res://assets/ui/foundation_theme.tres")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_constant_override("outline_size", 6)
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	room.get_node("HUD").add_child(_status)
	_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_status.offset_left = -520
	_status.offset_right = 520
	_status.offset_top = 54
	_status.offset_bottom = 90
	(room.get_node("%Return") as Button).text = "SAVE_RETURN"
	SteamBridge.enter_bunker(room.progression)
	if recovered:
		_notify("SAVE_RECOVERED")
	return true

func _notify(key: String) -> void:
	_status.text = tr(key) % slot
	_status_left = 0.0 if key == "SAVE_ERROR" else 5.0
	_status.show()

func _process(delta: float) -> void:
	if _status_left > 0.0:
		_status_left -= delta
		if _status_left <= 0.0:
			_status.hide()
	if SaveManager.finished():
		_complete()
	if not get_tree().paused:
		elapsed += delta
	var completed: int = _room.progression.stats.get(&"rooms", 0)
	if elapsed >= SaveManager.INTERVAL or completed > _rooms_done:
		_pending = true
		_rooms_done = completed
	if _pending and not SaveManager.writing():
		request()

func request() -> bool:
	if SaveManager.writing():
		_pending = true
		return true
	_pending = false
	elapsed = 0.0
	var start: int = Time.get_ticks_usec()
	var data: Dictionary = BunkerSnapshot.capture(_room)
	snapshot_ms = float(Time.get_ticks_usec() - start) / 1000.0
	if SaveManager.begin(slot, data, recovered) != OK:
		_notify("SAVE_ERROR")
		return false
	return true

func _complete() -> bool:
	var error: Error = SaveManager.finish()
	if error != OK:
		printerr("Save slot ", slot, " failed: ", error_string(error))
		_notify("SAVE_ERROR")
		return false
	recovered = false
	_notify("SAVE_DONE")
	return true

func flush() -> bool:
	if SaveManager.writing():
		_complete()
	return request() and _complete()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		if flush():
			get_tree().quit()
		else:
			_room.set_paused(true)

func _exit_tree() -> void:
	SteamBridge.leave_bunker(_room.progression)
	get_tree().auto_accept_quit = _prior_quit
	SaveManager.finish()
