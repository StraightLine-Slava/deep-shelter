class_name SteamCloud
extends RefCounted
## One menu comparison. Keep the exact bytes the player saw until confirmation.
const BANKS: Array[String] = ["A", "B"]
var slot: int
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
	_unreadable = -1
	if slot < 1 or slot > SaveManager.SLOT_COUNT or _path.is_empty() or SaveManager.writing():
		return false
	var source: Dictionary = _local_file()
	if source.is_empty():
		return false
	local = source.bytes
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
	if _unreadable >= 0 and not can_play(1 - _unreadable):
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

func _unchanged() -> bool:
	if SaveManager.writing() or copies.size() != BANKS.size() or _local_file().get("bytes") != local:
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

func select_copy(bank: int) -> bool:
	_selected = bank if can_play(bank) else -1
	return _selected >= 0

func restore(room: BunkerRoom, number: int, path: String) -> bool:
	if slot != number or _path != path or not can_play(_selected) or not _unchanged():
		return false
	# A bad primary must not displace a known-good local backup on next save.
	if not local.is_empty() and not BunkerRestore.new().validate(room, snapshot(local)):
		return false
	return BunkerRestore.new().restore(room, snapshot(copies[_selected]))
