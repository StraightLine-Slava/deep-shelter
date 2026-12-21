extends GutTest

var _path: String

func before_each() -> void:
	_path = "user://test_save_%d.save" % Time.get_ticks_usec()

func after_each() -> void:
	for suffix: String in ["", ".tmp", ".next", ".bak", ".bak.next"]:
		if FileAccess.file_exists(_path + suffix):
			DirAccess.remove_absolute(_path + suffix)

func test_migration_and_both_encodings_preserve_container_identity() -> void:
	var migrated: Dictionary = SaveFile.read("res://tests/fixtures/saves/v1.json")
	assert_eq(migrated.get("version"), 2)
	assert_eq(migrated.get("play_ms"), 321000)
	assert_false(migrated.has("containers"))
	for compressed: bool in [false, true]:
		var encoded: PackedByteArray = SaveFile.encode(migrated, compressed)
		var restored: Dictionary = SaveFile.decode(encoded)
		assert_false(restored.is_empty())
		if restored.is_empty():
			continue
		assert_eq(int(restored.play_ms), 321000)
		assert_eq(int(restored.inventory[0]), 0)
		assert_eq(int(restored.archive[0]), 3)
		assert_eq(restored.removed, migrated.removed)
		assert_true(restored.storage.is_empty())
		if not compressed:
			assert_true(JSON.parse_string(encoded.get_string_from_utf8()) is Dictionary)

func test_rejects_truncation_tampering_and_unknown_versions() -> void:
	var sample: Dictionary = SaveFile.read("res://tests/fixtures/saves/v1.json")
	var bytes: PackedByteArray = SaveFile.encode(sample, false)
	assert_true(SaveFile.decode(bytes.slice(0, -1)).is_empty())
	var tampered: String = bytes.get_string_from_utf8().replace("321000", "999999")
	assert_true(SaveFile.decode(tampered.to_utf8_buffer()).is_empty())
	var compressed: PackedByteArray = SaveFile.encode(sample, true)
	compressed[-1] ^= 1
	assert_true(SaveFile.decode(compressed).is_empty())
	assert_true(SaveFile.decode('{"broken":'.to_utf8_buffer()).is_empty())
	sample.version = 42
	assert_true(SaveFile.decode(SaveFile.encode(sample, true)).is_empty())
	assert_true(SaveFile.decode('{"version":1}'.to_utf8_buffer()).is_empty())
	assert_eq(SaveFile.write(_path, sample, false), ERR_INVALID_DATA)
	assert_false(FileAccess.file_exists(_path))

func test_backup_and_interrupted_first_promotion() -> void:
	var sample: Dictionary = SaveFile.read("res://tests/fixtures/saves/v1.json")
	assert_eq(SaveFile.write(_path + ".tmp", sample, true), OK)
	assert_true(SaveFile.exists(_path))
	assert_eq(SaveFile.write(_path, sample, false, true), OK)
	sample.play_ms = 654321
	assert_eq(SaveFile.write(_path, sample, true), OK)
	assert_eq(int(SaveFile.read(_path).play_ms), 654321)
	assert_eq(int(SaveFile.read(_path + ".bak").play_ms), 321000)
	var corrupt: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	corrupt.store_string("broken")
	corrupt.close()
	assert_eq(SaveFile.write(_path, sample, false), ERR_FILE_CORRUPT)
	assert_eq(FileAccess.get_file_as_string(_path), "broken")
	assert_eq(SaveFile.write(_path, sample, false, true), OK)
	assert_eq(int(SaveFile.read(_path + ".bak").play_ms), 321000)
	assert_eq(int(SaveFile.read(_path).play_ms), 654321)

func test_future_slot_survives_even_if_a_backup_exists() -> void:
	var sample: Dictionary = SaveFile.read("res://tests/fixtures/saves/v1.json")
	assert_eq(SaveFile.write(_path + ".bak", sample, false), OK)
	var future: Dictionary = sample.duplicate(true)
	future.version = 3
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_buffer(SaveFile.encode(future, true))
	file.close()
	var checksum: String = FileAccess.get_sha256(_path)
	assert_true(SaveFile.incompatible(_path))
	assert_eq(SaveFile.write(_path, sample, false, true), ERR_FILE_UNRECOGNIZED)
	assert_eq(FileAccess.get_sha256(_path), checksum)

func _put_bytes(suffix: String, bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(_path + suffix, FileAccess.WRITE)
	assert_not_null(file)
	if file == null:
		return
	if not bytes.is_empty():
		file.store_buffer(bytes)
	file.close()

func test_interrupted_first_write_does_not_lock_slot() -> void:
	var sample: Dictionary = SaveFile.read("res://tests/fixtures/saves/v1.json")
	var fragment: PackedByteArray = PackedByteArray()
	for compressed: bool in [false, true]:
		var encoded: PackedByteArray = SaveFile.encode(sample, compressed)
		for length: int in [0, 1, 3, 8, 40, encoded.size() - 1]:
			fragment = encoded.slice(0, length)
			_put_bytes(".tmp", fragment)
			assert_false(SaveFile.exists(_path))
			assert_true(FileAccess.file_exists(_path + ".tmp"))
			assert_eq(FileAccess.get_file_as_bytes(_path + ".tmp"), fragment)
	assert_eq(SaveFile.write(_path, sample, true), OK)
	assert_eq(int(SaveFile.read(_path).play_ms), 321000)
	assert_eq(FileAccess.get_file_as_bytes(_path + ".tmp"), fragment)
	assert_false(FileAccess.file_exists(_path + ".next"))

func test_sole_temp_requires_recovery_and_preserves_future_data() -> void:
	var sample: Dictionary = SaveFile.read("res://tests/fixtures/saves/v1.json")
	var future: Dictionary = sample.duplicate(true)
	future.version = 3
	for compressed: bool in [false, true]:
		var valid: PackedByteArray = SaveFile.encode(sample, compressed)
		_put_bytes(".tmp", valid)
		assert_true(SaveFile.exists(_path))
		assert_eq(SaveFile.write(_path, sample, compressed), ERR_ALREADY_EXISTS)
		assert_eq(FileAccess.get_file_as_bytes(_path + ".tmp"), valid)
		var newer: PackedByteArray = SaveFile.encode(future, compressed)
		_put_bytes(".tmp", newer)
		assert_true(SaveFile.exists(_path))
		assert_eq(SaveFile.write(_path, sample, compressed, true), ERR_FILE_UNRECOGNIZED)
		assert_eq(FileAccess.get_file_as_bytes(_path + ".tmp"), newer)
	assert_false(FileAccess.file_exists(_path))

func test_unknown_temp_and_damaged_committed_files_stay_occupied() -> void:
	var sample: Dictionary = SaveFile.read("res://tests/fixtures/saves/v1.json")
	_put_bytes(".tmp", "DSZ3-unknown".to_ascii_buffer())
	assert_true(SaveFile.exists(_path))
	assert_eq(SaveFile.write(_path, sample, true), ERR_ALREADY_EXISTS)
	_put_bytes(".tmp", PackedByteArray())
	_put_bytes(".bak", PackedByteArray())
	assert_true(SaveFile.exists(_path))
	assert_eq(SaveFile.write(_path, sample, true), ERR_ALREADY_EXISTS)
	assert_false(FileAccess.file_exists(_path))

func test_rejected_write_leaves_recovery_source_untouched() -> void:
	var sample: Dictionary = SaveFile.read("res://tests/fixtures/saves/v1.json")
	var original: PackedByteArray = SaveFile.encode(sample, false)
	_put_bytes(".tmp", original)
	_put_bytes("", PackedByteArray())
	assert_true(SaveFile.exists(_path))
	sample.play_ms = 654321
	assert_eq(SaveFile.write(_path, sample, true), ERR_FILE_CORRUPT)
	assert_eq(FileAccess.get_file_as_bytes(_path + ".tmp"), original)
	assert_eq(SaveFile.write(_path, sample, true, true), OK)
	assert_eq(int(SaveFile.read(_path).play_ms), 654321)
	assert_eq(FileAccess.get_file_as_bytes(_path + ".tmp"), original)
