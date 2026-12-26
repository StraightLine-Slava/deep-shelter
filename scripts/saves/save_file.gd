class_name SaveFile
extends RefCounted
## Disk operations run on a worker. No Resource loading or scene references.
const MAX_BYTES: int = 16 * 1024 * 1024
const MAGIC: String = "DSZ2"
const HEADER: String = '{"sha256":"'
const SEPARATOR: String = '","snapshot":\n'
const VERSION: int = 2
const CONTENT: String = "bunker-1"
const DISPATCH: String = "bunker-dispatch-1"
const HALLS: String = "bunker-halls-1"
const LOAD_ORDER: Array[String] = ["", ".bak", ".tmp"]

static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()

static func _parse(source: String) -> Dictionary:
	var parser: JSON = JSON.new()
	if parser.parse(source) != OK or not parser.data is Dictionary:
		return {}
	return parser.data

static func encode(snapshot: Dictionary, compressed: bool) -> PackedByteArray:
	var body: String = JSON.stringify(snapshot, "", true, true)
	var raw: PackedByteArray = (HEADER + body.sha256_text() + SEPARATOR + body + "}").to_utf8_buffer()
	if raw.size() > MAX_BYTES:
		return PackedByteArray()
	if not compressed:
		return raw
	var result: PackedByteArray = MAGIC.to_ascii_buffer()
	result.resize(8)
	result.encode_u32(4, raw.size())
	var packed: PackedByteArray = raw.compress(FileAccess.COMPRESSION_ZSTD)
	result.append_array(_digest(result + packed))
	result.append_array(packed)
	return result

static func decode(bytes: PackedByteArray, inspect_version: bool = false) -> Dictionary:
	if bytes.size() < 8 or bytes.size() > MAX_BYTES:
		return {}
	if bytes.slice(0, 4) == MAGIC.to_ascii_buffer():
		var size: int = bytes.decode_u32(4)
		if size < 8 or size > MAX_BYTES or bytes.size() <= 40 or _digest(bytes.slice(0, 8) + bytes.slice(40)) != bytes.slice(8, 40):
			return {}
		bytes = bytes.slice(40).decompress(size, FileAccess.COMPRESSION_ZSTD)
		if bytes.size() != size:
			return {}
	if bytes.slice(0, HEADER.length()) == HEADER.to_ascii_buffer():
		var offset: int = HEADER.length() + 64
		if bytes.size() <= offset + SEPARATOR.length() or bytes.slice(offset, offset + SEPARATOR.length()) != SEPARATOR.to_ascii_buffer() or bytes[-1] != 125:
			return {}
		var body: PackedByteArray = bytes.slice(offset + SEPARATOR.length(), -1)
		if body.is_empty() or _digest(body).hex_encode().to_ascii_buffer() != bytes.slice(HEADER.length(), offset):
			return {}
		var parsed: Dictionary = _parse(body.get_string_from_utf8())
		if inspect_version or (parsed.get("version") == VERSION and parsed.get("content") in [CONTENT, DISPATCH, HALLS]):
			return parsed
		return {}
	# The v1 fixture used whole seconds and one combined container table.
	if bytes[0] != 123:
		return {}
	var legacy: Dictionary = _parse(bytes.get_string_from_utf8())
	if inspect_version:
		return legacy
	if legacy.get("version") != 1 or legacy.get("content") != CONTENT:
		return {}
	if not whole(legacy.get("seconds")) or not legacy.get("containers") is Dictionary:
		return {}
	var containers: Dictionary = legacy.containers
	if not containers.has("hands") or not containers.has("archive"):
		return {}
	legacy["inventory"] = containers.hands
	legacy["archive"] = containers.archive
	containers.erase("hands")
	containers.erase("archive")
	legacy["storage"] = containers
	legacy["play_ms"] = int(legacy.seconds) * 1000
	legacy.erase("seconds")
	legacy.erase("containers")
	legacy["version"] = VERSION
	return legacy

static func whole(value: Variant, maximum: int = 2147483647) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= 0 and value <= maximum and value == int(value)

static func read(path: String, inspect_version: bool = false) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return {}
	return decode(file.get_buffer(file.get_length()), inspect_version)

static func incompatible(path: String) -> bool:
	var header: Dictionary = read(path, true)
	if not header.has("version"):
		return false
	if header.version == 1:
		return header.get("content") != CONTENT
	return header.version != VERSION or header.get("content") not in [CONTENT, DISPATCH, HALLS]

static func slot_content(path: String) -> String:
	for suffix: String in LOAD_ORDER:
		var data: Dictionary = read(path + suffix)
		if not data.is_empty():
			return String(data.content)
	return ""

static func exists(path: String) -> bool:
	# A committed file always occupies its slot, even if loading must fail.
	if FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"):
		return true
	var temp: String = path + ".tmp"
	if not FileAccess.file_exists(temp):
		return false
	# No committed generation exists. A crash may have left only the start of
	# our first write. Never classify an I/O failure or unknown format as empty.
	var file: FileAccess = FileAccess.open(temp, FileAccess.READ)
	if file == null:
		return true
	var length: int = file.get_length()
	if length > MAX_BYTES or file.get_error() != OK:
		return true
	if length == 0:
		return false
	var bytes: PackedByteArray = file.get_buffer(length)
	if bytes.size() != length:
		return true
	for prefix: String in [MAGIC, HEADER]:
		var count: int = mini(length, prefix.length())
		if bytes.slice(0, count) == prefix.to_ascii_buffer().slice(0, count):
			return not decode(bytes, true).is_empty()
	return true

static func write(path: String, snapshot: Dictionary, compressed: bool, preserve_backup: bool = false) -> Error:
	if path.is_empty() or snapshot.get("version") != VERSION or snapshot.get("content") not in [CONTENT, DISPATCH, HALLS]:
		return ERR_INVALID_DATA
	var primary: bool = FileAccess.file_exists(path)
	var temp: String = path + ".tmp"
	if primary and incompatible(path):
		return ERR_FILE_UNRECOGNIZED
	if primary and not preserve_backup and read(path).is_empty():
		return ERR_FILE_CORRUPT
	if not primary:
		if not FileAccess.file_exists(path + ".bak") and FileAccess.file_exists(temp) and incompatible(temp):
			return ERR_FILE_UNRECOGNIZED
		if not preserve_backup and exists(path):
			return ERR_ALREADY_EXISTS
	var error: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if error != OK:
		return error
	var bytes: PackedByteArray = encode(snapshot, compressed)
	if bytes.is_empty():
		return ERR_INVALID_DATA
	# Keep the original first-write fragment or recovery source intact.
	if (preserve_backup or not primary) and FileAccess.file_exists(temp):
		temp = path + ".next"
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(bytes)
	file.flush()
	error = file.get_error()
	file.close()
	if error != OK or read(temp).is_empty():
		return ERR_FILE_CANT_WRITE
	if not preserve_backup and primary:
		var backup: String = path + ".bak"
		error = DirAccess.copy_absolute(path, backup + ".next")
		if error != OK or read(backup + ".next").is_empty():
			return ERR_FILE_CANT_WRITE
		error = DirAccess.rename_absolute(backup + ".next", backup)
		if error != OK:
			return error
	return DirAccess.rename_absolute(temp, path)
