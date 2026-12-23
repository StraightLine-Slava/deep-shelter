class_name DesktopRecovery
extends RefCounted
## Release smoke check. Only write inside a private auto-deleting temporary directory.
static func verify(room: BunkerRoom, snapshot: Dictionary, count: int) -> bool:
	var scratch: DirAccess = DirAccess.create_temp("deep-shelter-")
	if scratch == null or room.saves != null or snapshot.inventory.size() != 1:
		printerr("Recovery check failed at scratch directory or starting inventory")
		return false
	var path: String = scratch.get_current_dir().path_join("probe.save")
	if not _write(path, snapshot, false):
		printerr("Recovery check failed at first write")
		return false
	var original: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if original.slice(0, 4) != SaveFile.MAGIC.to_ascii_buffer() or SteamCloud.snapshot(original).is_empty():
		printerr("Recovery check failed at compressed header or snapshot")
		return false
	var newer: Dictionary = snapshot.duplicate(true)
	newer.play_ms += 1000
	if not _write(path, newer, false) or SaveFile.read(path).get("play_ms") != newer.play_ms:
		printerr("Recovery check failed at second write")
		return false
	var damaged: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if damaged == null:
		printerr("Recovery check failed at opening test primary for truncation")
		return false
	damaged.store_string(SaveFile.MAGIC)
	damaged.close()
	var reader: BunkerSaves = BunkerSaves.new()
	var loaded: bool = reader.restore_local(room, path) and reader.recovered
	reader.free()
	if not loaded or room.model.conserved_count() != count or room.model.inventory != snapshot.inventory:
		printerr("Recovery check failed at backup selection or recovered inventory")
		return false
	if not _write(path, BunkerSnapshot.capture(room), true) or FileAccess.get_file_as_bytes(path + ".bak") != original:
		printerr("Recovery check failed at backup preservation")
		return false
	var restored: Dictionary = SaveFile.read(path)
	# JSON numbers decode as floats. Compare the single ID numerically.
	var held: Array = restored.get("inventory", [])
	if restored.get("play_ms") != snapshot.play_ms or held.size() != 1 or held[0] != snapshot.inventory[0]:
		printerr("Recovery check failed at resaved state")
		return false
	print("RECOVERY_OK format=DSZ2 backup=preserved held=1 conserved=", count)
	return true

static func _write(path: String, data: Dictionary, preserve: bool) -> bool:
	var worker: Thread = Thread.new()
	if worker.start(SaveFile.write.bind(path, data, true, preserve)) != OK:
		printerr("Recovery check failed at worker start")
		return false
	return worker.wait_to_finish() == OK
