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
