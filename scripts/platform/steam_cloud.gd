class_name SteamCloud
extends RefCounted
## One menu comparison. Keep the exact bytes the player saw until confirmation.
const BANKS: Array[String] = ["A", "B"]
var slot: int
var destination: int
var local_blocked: bool = false
var _destination_path: String
var local: PackedByteArray
var copies: Array[PackedByteArray] = []
var _session: SteamSession
var _path: String
var _selected: int = -1
var _unreadable: int = -1

func _init(session: SteamSession, number: int, path: String) -> void:
	_session = session
	slot = number
	_path = path

func _name(bank: int) -> String:
	return "bunker_%d_%s.save" % [slot, BANKS[bank]]

static func snapshot(bytes: PackedByteArray) -> Dictionary:
	var data: Dictionary = SaveFile.decode(bytes)
	if data.get("grant") != 0 or not SaveFile.whole(data.get("play_ms"), 9007199254740991) or not SaveFile.whole(data.get("stars")):
		return {}
	return data

func _local_file() -> Dictionary:
	# A recovery source must first go through normal local loading and saving.
	if FileAccess.file_exists(_path + ".tmp"):
		return {}
	if not FileAccess.file_exists(_path):
		return {} if SaveFile.exists(_path) else {"bytes": PackedByteArray()}
	var file: FileAccess = FileAccess.open(_path, FileAccess.READ)
	if file == null or file.get_length() <= 0 or file.get_length() > SaveFile.MAX_BYTES:
		return {}
	var bytes: PackedByteArray = file.get_buffer(file.get_length())
	if bytes.size() != file.get_length() or snapshot(bytes).is_empty():
		return {}
	return {"bytes": bytes}

func inspect() -> bool:
	copies.clear()
	_selected = -1
	destination = 0
	_unreadable = -1
	if slot < 1 or slot > SaveManager.SLOT_COUNT or _path.is_empty() or SaveManager.writing():
		return false
	var source: Dictionary = _local_file()
	local_blocked = source.is_empty()
	local = source.get("bytes", PackedByteArray())
	for index: int in BANKS.size():
		var result: Dictionary = _session.cloud_read(_name(index))
		if result.is_empty():
			if _unreadable >= 0:
				copies.clear()
				return false
			_unreadable = index
			copies.append(PackedByteArray())
		else:
			copies.append(result.bytes)
	# A broken file must not strand its readable sibling. Disable all writes.
	if (_unreadable >= 0 or local_blocked) and not can_play(0) and not can_play(1):
		copies.clear()
		return false
	return _session.cloud_available()

func unreadable(bank: int) -> bool:
	return bank == _unreadable

func can_upload(bank: int) -> bool:
	if _unreadable >= 0 or bank < 0 or bank >= copies.size() or local.is_empty() or copies.has(local):
		return false
	# Fill empty banks first. Never overwrite unreadable or newer formats.
	return copies[bank].is_empty() or (not snapshot(copies[bank]).is_empty() and not snapshot(copies[1 - bank]).is_empty())

func can_play(bank: int) -> bool:
	return bank >= 0 and bank < copies.size() and not snapshot(copies[bank]).is_empty() and copies[bank] != local

func _unchanged(check_local: bool = true) -> bool:
	if SaveManager.writing() or copies.size() != BANKS.size():
		return false
	if check_local and (local_blocked or _local_file().get("bytes") != local):
		return false
	for index: int in BANKS.size():
		if not unreadable(index) and _session.cloud_read(_name(index)).get("bytes") != copies[index]:
			return false
	return _session.cloud_available()

func upload(bank: int) -> bool:
	if not can_upload(bank) or not _unchanged():
		return false
	if not _session.cloud_write(_name(bank), local):
		return false
	return _session.cloud_read(_name(bank)).get("bytes") == local

## A separate destination must have no primary, backup or interrupted write.
static func unused(path: String) -> bool:
	if path.is_empty():
		return false
	for suffix: String in ["", ".bak", ".tmp", ".next", ".bak.next"]:
		if FileAccess.file_exists(path + suffix) or DirAccess.dir_exists_absolute(path + suffix):
			return false
	return true

func can_replace_local(bank: int) -> bool:
	return not local_blocked and can_play(bank) and (local.is_empty() or snapshot(local).content == snapshot(copies[bank]).content)

func selected_content() -> String:
	return String(snapshot(copies[_selected]).content) if can_play(_selected) else ""

func select_copy(bank: int) -> bool:
	_selected = bank if can_replace_local(bank) else -1
	destination = slot
	_destination_path = _path
	return _selected >= 0

func select_empty(bank: int, number: int, path: String) -> bool:
	_selected = -1
	if number < 1 or number > SaveManager.SLOT_COUNT or number == slot or path == _path:
		return false
	if not can_play(bank) or not unused(path):
		return false
	_selected = bank
	destination = number
	_destination_path = path
	return true

func restore(room: BunkerRoom, number: int, path: String) -> bool:
	if destination != number or _destination_path != path or not can_play(_selected):
		return false
	var same_slot: bool = slot == number
	if not _unchanged(same_slot):
		return false
	if not same_slot:
		if not unused(path):
			return false
	# A bad primary must not displace a known-good local backup on next save.
	elif not local.is_empty() and not BunkerRestore.new().validate(room, snapshot(local)):
		return false
	return BunkerRestore.new().restore(room, snapshot(copies[_selected]))
