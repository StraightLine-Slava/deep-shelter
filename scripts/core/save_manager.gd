extends Node
## One serialized writer. The active room owns the slot, never the test scenes.
const SLOT_COUNT: int = 3
const SAVE_ROOT: String = "user://saves"
const INTERVAL: float = 120.0

var initialized: bool = false
var pending_slot: int = 0
var pending_dispatch: bool = false
var pending_cloud: SteamCloud
var load_failed: bool = false
var last_write_ms: float = 0.0
var _started: int
var _thread: Thread

func initialize() -> void:
	initialized = true

func is_available() -> bool:
	return initialized and DirAccess.make_dir_recursive_absolute(SAVE_ROOT) == OK

func slot_path(slot: int) -> String:
	if slot < 1 or slot > SLOT_COUNT:
		return ""
	return "%s/slot_%d.save" % [SAVE_ROOT, slot]

func select(slot: int, cloud: SteamCloud = null, dispatch: bool = false) -> bool:
	if slot_path(slot).is_empty() or not is_available() or _thread != null:
		return false
	var content: String = cloud.selected_content() if cloud != null else SaveFile.slot_content(slot_path(slot))
	pending_dispatch = dispatch if content.is_empty() else content == SaveFile.DISPATCH
	pending_slot = slot
	pending_cloud = cloud
	return true

func writing() -> bool:
	return _thread != null

func finished() -> bool:
	return writing() and not _thread.is_alive()

func begin(slot: int, snapshot: Dictionary, recovery: bool) -> Error:
	var path: String = slot_path(slot)
	if not initialized or path.is_empty():
		return ERR_INVALID_PARAMETER
	if writing():
		return ERR_BUSY
	_thread = Thread.new()
	_started = Time.get_ticks_usec()
	var error: Error = _thread.start(SaveFile.write.bind(path, snapshot, not OS.is_debug_build(), recovery))
	if error != OK:
		_thread = null
	return error

func finish() -> Error:
	if not writing():
		return OK
	var result: Variant = _thread.wait_to_finish()
	last_write_ms = float(Time.get_ticks_usec() - _started) / 1000.0
	_thread = null
	if not result is int:
		return FAILED
	return int(result) as Error

func _exit_tree() -> void:
	finish()
