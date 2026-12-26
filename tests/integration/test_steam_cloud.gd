extends GutTest
const SteamTests = preload("res://tests/unit/test_steam_session.gd")
const SHELL: PackedScene = preload("res://scenes/main/foundation.tscn")
const A: String = "bunker_2_A.save"
const B: String = "bunker_2_B.save"

class Client extends SteamTests.Client:
	var enabled: bool = true
	var allowed: bool = true
	var short_read: bool = false
	var deny: bool = false
	var truncate: bool = false
	var oversized: bool = false
	var writes: int = 0
	var files: Dictionary[String, PackedByteArray] = {}

	func isCloudEnabledForAccount() -> bool:
		return enabled

	func isCloudEnabledForApp() -> bool:
		return allowed

	func fileExists(filename: String) -> bool:
		return files.has(filename)

	func getFileSize(filename: String) -> int:
		return SaveFile.MAX_BYTES + 1 if oversized else files[filename].size()

	func fileRead(filename: String, size: int) -> Dictionary:
		return {"ret": size - int(short_read), "buf": files[filename].duplicate()}

	func fileWrite(filename: String, bytes: PackedByteArray, size: int) -> bool:
		writes += 1
		if deny or size != bytes.size():
			return false
		files[filename] = bytes.slice(0, size - int(truncate))
		return true

var client: Client
var session: SteamSession
var desktop: SteamCloud
var handheld: SteamCloud
var first: String
var second: String
var sample: Dictionary

func before_each() -> void:
	client = Client.new()
	session = SteamSession.new()
	assert_true(session.start(client, client.app))
	first = "user://cloud_test_%d.save" % Time.get_ticks_usec()
	second = first + ".other"
	desktop = SteamCloud.new(session, 2, first)
	handheld = SteamCloud.new(session, 2, second)
	sample = SaveFile.read("res://tests/fixtures/saves/v1.json")

func after_each() -> void:
	if SteamBridge._session == session:
		SteamBridge._session = null
	session.close()
	for path: String in [first, second]:
		for suffix: String in ["", ".bak", ".tmp", ".next", ".bak.next"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(path + suffix)

func test_no_cloud_without_both_permissions_login_identity_and_api() -> void:
	assert_null(SteamBridge.cloud_session())
	var basic: SteamSession = SteamSession.new()
	assert_true(basic.start(SteamTests.Client.new(), client.app))
	assert_false(basic.cloud_available())
	basic.close()
	assert_eq(SaveFile.write(first, sample, true), OK)
	assert_true(desktop.inspect())
	client.enabled = false
	assert_false(desktop.upload(0))
	client.enabled = true
	client.allowed = false
	assert_false(desktop.upload(0))
	client.allowed = true
	client.online = false
	assert_false(desktop.upload(0))
	client.online = true
	client.account += 1
	assert_false(desktop.upload(0))
	assert_eq(client.writes, 0)

func test_two_devices_compare_and_reject_stale_confirmations() -> void:
	assert_eq(SaveFile.write(first, sample, true), OK)
	sample.play_ms += 60000
	assert_eq(SaveFile.write(second, sample, false), OK)
	assert_true(desktop.inspect())
	assert_true(handheld.inspect())
	assert_true(desktop.upload(0))
	assert_false(handheld.upload(0))
	assert_true(handheld.inspect())
	assert_true(handheld.can_play(0))
	assert_false(handheld.can_upload(0))
	assert_true(handheld.upload(1))
	assert_true(desktop.inspect())
	assert_false(desktop.can_upload(1))
	assert_false(desktop.can_play(0))
	assert_true(desktop.can_play(1))
	sample.play_ms += 60000
	assert_eq(SaveFile.write(first, sample, true), OK)
	assert_true(desktop.inspect())
	assert_true(desktop.can_upload(0))
	assert_true(desktop.can_upload(1))
	sample.play_ms += 60000
	assert_eq(SaveFile.write(first, sample, true), OK)
	assert_false(desktop.upload(0))
	assert_true(desktop.inspect())
	var original: PackedByteArray = client.files[B]
	assert_true(desktop.upload(0))
	assert_eq(client.files[B], original)
	assert_eq(client.files[A], FileAccess.get_file_as_bytes(first))
	assert_eq(client.files.size(), 2)
	assert_eq(client.writes, 3)

func test_short_reads_quota_and_failed_readback_preserve_other_bank() -> void:
	assert_eq(SaveFile.write(first, sample, true), OK)
	var original: PackedByteArray = SaveFile.encode(sample, false)
	client.files[A] = original
	client.short_read = true
	assert_false(desktop.inspect())
	client.short_read = false
	client.oversized = true
	assert_false(desktop.inspect())
	client.oversized = false
	assert_true(desktop.inspect())
	client.deny = true
	assert_false(desktop.upload(1))
	client.deny = false
	client.truncate = true
	assert_false(desktop.upload(1))
	assert_true(handheld.inspect())
	assert_true(handheld.can_play(0))
	assert_false(handheld.can_play(1))
	assert_eq(client.files[A], original)
	assert_true(desktop.inspect())
	assert_false(desktop.can_upload(0))
	assert_false(desktop.can_upload(1))
	client.files[B] = PackedByteArray()
	assert_true(handheld.inspect())
	assert_true(handheld.can_play(0))
	assert_true(handheld.unreadable(1))
	assert_false(handheld.can_upload(1))

func test_test_budget_future_files_and_local_recovery_are_protected() -> void:
	sample.version = 42
	client.files[A] = SaveFile.encode(sample, true)
	sample.version = SaveFile.VERSION
	sample.grant = 500
	client.files[B] = SaveFile.encode(sample, false)
	assert_true(desktop.inspect())
	assert_false(desktop.select_copy(0))
	assert_false(desktop.select_copy(1))
	assert_eq(SaveFile.write(first, sample, true), OK)
	assert_false(desktop.inspect())
	sample.grant = 0
	assert_eq(SaveFile.write(second + ".bak", sample, false), OK)
	assert_false(handheld.inspect())
	assert_eq(client.writes, 0)

func test_remote_restore_checks_slot_ownership_and_local_backup_before_play() -> void:
	var room: BunkerRoom = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
	add_child_autofree(room)
	var initial: OrganizingSession = room.model
	client.files[A] = SaveFile.encode(sample, true)
	assert_true(handheld.inspect())
	assert_true(handheld.select_copy(0))
	assert_false(handheld.restore(room, 1, second))
	assert_false(handheld.restore(room, 2, first))
	sample.play_ms += 60000
	assert_eq(SaveFile.write(second, sample, false), OK)
	assert_false(handheld.restore(room, 2, second))
	assert_true(handheld.inspect())
	assert_true(handheld.select_copy(0))
	sample.inventory = [0, 0]
	client.files[B] = SaveFile.encode(sample, true)
	assert_false(handheld.restore(room, 2, second), "the other bank changed")
	assert_true(handheld.inspect())
	assert_true(handheld.select_copy(1))
	assert_false(handheld.restore(room, 2, second), "valid checksum but duplicate item")
	assert_eq(SaveFile.write(second, sample, false), OK)
	assert_true(handheld.inspect())
	assert_true(handheld.select_copy(0))
	assert_false(handheld.restore(room, 2, second), "damaged primary must not replace backup")
	assert_same(room.model, initial)
	assert_eq(SaveFile.read(second + ".bak").play_ms, 381000.0)
	assert_eq(SaveFile.write(first, SaveFile.read(second + ".bak"), false), OK)
	assert_true(desktop.inspect())
	assert_true(desktop.select_copy(0))
	assert_true(desktop.restore(room, 2, first))
	assert_eq(GameState.session.playtime_seconds, 321.0)
	assert_eq(room.model.conserved_count(), 7752)
	assert_eq(room.model.inventory.size(), 1)
	assert_eq(SaveFile.read(first).play_ms, 381000.0)
	assert_eq(SaveFile.write(first, BunkerSnapshot.capture(room), true), OK)
	assert_eq(SaveFile.read(first + ".bak").play_ms, 381000.0)
	assert_eq(SaveFile.read(first).play_ms, 321000.0)
	assert_eq(client.writes, 0)

func test_cloud_menu_defaults_to_back_and_cancel_returns_to_local_slots() -> void:
	SteamBridge._session = session
	var shell: FoundationShell = SHELL.instantiate() as FoundationShell
	add_child_autofree(shell)
	shell.pantry_button.pressed.emit()
	var buttons: Array[Node] = shell.get_node("SlotPicker").find_children("*", "Button", true, false)
	assert_eq(buttons.size(), 6)
	var layout: OptionButton = buttons[3] as OptionButton
	assert_eq(layout.item_count, 3)
	assert_eq(layout.selected, 0)
	var launcher: Button = buttons[4] as Button
	assert_eq(launcher.text, "CLOUD_MENU")
	launcher.pressed.emit()
	var panel: CloudSlots = shell._cloud_panel
	assert_true(panel._buttons[0].has_focus())
	client.files[A] = SaveFile.encode(sample, true)
	panel._buttons[1].pressed.emit()
	assert_true(panel._buttons[-1].has_focus())
	panel._buttons[0].pressed.emit()
	assert_true(panel._buttons[-1].has_focus())
	for step: int in 3:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_B
		event.pressed = true
		get_viewport().push_input(event)
		event = event.duplicate() as InputEventJoypadButton
		event.pressed = false
		get_viewport().push_input(event)
	await wait_process_frames(2)
	assert_null(shell._cloud_panel)
	assert_true(launcher.has_focus())
	assert_eq(SaveManager.pending_slot, 0)
	assert_eq(client.writes, 0)

func test_open_cloud_in_free_slot_preserves_protected_source_and_rechecks_destination() -> void:
	client.files[A] = SaveFile.encode(sample, true)
	var fragment: PackedByteArray = SaveFile.MAGIC.to_ascii_buffer()
	var file: FileAccess = FileAccess.open(first, FileAccess.WRITE)
	file.store_buffer(fragment)
	file.close()
	assert_true(desktop.inspect())
	assert_true(desktop.local_blocked)
	assert_false(desktop.can_upload(1))
	assert_false(desktop.select_copy(0))
	assert_false(desktop.select_empty(0, 2, second))
	assert_false(desktop.select_empty(0, 4, second))
	assert_false(desktop.select_empty(0, 1, first))
	var room: BunkerRoom = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
	add_child_autofree(room)
	var initial: OrganizingSession = room.model
	for suffix: String in ["", ".bak", ".tmp", ".next", ".bak.next"]:
		assert_true(desktop.select_empty(0, 1, second))
		file = FileAccess.open(second + suffix, FileAccess.WRITE)
		file.store_buffer(fragment)
		file.close()
		assert_false(desktop.restore(room, 1, second))
		assert_false(desktop.select_empty(0, 1, second))
		assert_eq(FileAccess.get_file_as_bytes(second + suffix), fragment)
		assert_eq(DirAccess.remove_absolute(second + suffix), OK)
	assert_true(desktop.select_empty(0, 1, second))
	assert_false(desktop.restore(room, 3, second))
	client.online = false
	assert_false(desktop.restore(room, 1, second))
	client.online = true
	assert_same(room.model, initial)
	assert_true(desktop.restore(room, 1, second))
	assert_eq(room.model.conserved_count(), 7752)
	assert_eq(SaveFile.write(second, BunkerSnapshot.capture(room), true), OK)
	assert_eq(SaveFile.read(second).play_ms, 321000.0)
	assert_eq(FileAccess.get_file_as_bytes(first), fragment)
	assert_eq(client.writes, 0)

func test_select_layout_from_recovery_or_cloud_and_keep_other_layout_safe() -> void:
	assert_eq(SaveFile.write(first, sample, true), OK)
	sample.content = SaveFile.DISPATCH
	assert_eq(SaveFile.write(second, sample, true), OK)
	assert_eq(SaveFile.slot_content(second), SaveFile.DISPATCH)
	assert_false(SaveFile.incompatible(second))
	assert_true(handheld.inspect())
	assert_true(handheld.upload(0))
	assert_true(desktop.inspect())
	assert_false(desktop.select_copy(0))
	assert_true(desktop.select_empty(0, 1, first + ".unused"))
	assert_eq(desktop.selected_content(), SaveFile.DISPATCH)
	assert_eq(DirAccess.rename_absolute(second, second + ".bak"), OK)
	assert_eq(SaveFile.slot_content(second), SaveFile.DISPATCH)
	assert_eq(SaveFile.slot_content(first), SaveFile.CONTENT)
