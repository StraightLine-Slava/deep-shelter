extends GutTest

const Bridge = preload("res://scripts/platform/steam_bridge.gd")
const CATALOG: ProgressionCatalog = preload("res://data/bunker/progression.tres")

class Client extends RefCounted:
	signal user_stats_stored(game_id: int, result: int)
	var app: int = 123
	var account: int = 456
	var online: bool = true
	var accept_init: bool = true
	var accept_store: bool = true
	var accept_set: bool = true
	var published: bool = true
	var calls: int = 0
	var stores: int = 0
	var pumps: int = 0
	var shutdowns: int = 0
	var clears: int = 0
	var changed: Array[String] = []
	var displays: Array[String] = []
	var unlocked: Dictionary[String, bool] = {}

	func steamInit(_app_id: int, embedded: bool) -> bool:
		calls += 1
		return accept_init and not embedded

	func steamShutdown() -> void:
		shutdowns += 1

	func getAppID() -> int:
		return app

	func getSteamID() -> int:
		return account

	func loggedOn() -> bool:
		return online

	func run_callbacks() -> void:
		pumps += 1

	func setRichPresence(key: String, value: String) -> bool:
		if key != "steam_display":
			return false
		displays.append(value)
		return true

	func clearRichPresence() -> void:
		clears += 1

	func getAchievement(token: String) -> Dictionary:
		return {"ret": published, "achieved": unlocked.has(token)}

	func setAchievement(token: String) -> bool:
		if not accept_set:
			return false
		changed.append(token)
		unlocked[token] = true
		return true

	func storeStats() -> bool:
		stores += 1
		return accept_store

var client: Client
var session: SteamSession

func before_each() -> void:
	client = Client.new()
	session = SteamSession.new()

func after_each() -> void:
	session.close()

func test_default_build_and_unavailable_clients_leave_game_offline() -> void:
	assert_null(SteamBridge._session)
	assert_false(SteamBridge.is_processing())
	assert_false(session.start(null, 123))
	assert_false(session.start(RefCounted.new(), 123))
	assert_false(session.start(client, 0))
	assert_eq(client.calls, 0)
	client.accept_init = false
	assert_false(session.start(client, 123))
	client.accept_init = true
	assert_false(session.start(client, 999))
	assert_eq(client.shutdowns, 1)
	session.sync(["ACH_FIRST_ITEM"], true)
	assert_eq(client.stores, 0)
	assert_true(client.displays.is_empty())

func test_reconcile_earned_achievements_and_wait_for_matching_callback() -> void:
	assert_true(session.start(client, client.app))
	client.unlocked["KNOWN"] = true
	session.sync(["KNOWN", "NEW", "OTHER", "NEW"], true)
	assert_eq(client.changed, ["NEW", "OTHER"])
	assert_eq(client.stores, 1)
	client.user_stats_stored.emit(999, 1)
	session.sync(["LATER"], true)
	assert_eq(client.stores, 1)
	client.user_stats_stored.emit(client.app, 1)
	session.sync(["KNOWN", "NEW"], false)
	assert_eq(client.changed, ["NEW", "OTHER", "LATER"])
	assert_eq(client.stores, 2)
	client.user_stats_stored.emit(client.app, 1)
	session.poll(60.0)
	session.sync(["NEW", "OTHER", "LATER"], false)
	assert_eq(client.stores, 2)
	assert_eq(client.displays, ["#DS_Organizing", "#DS_Shelter"])
	session.close()
	session.close()
	assert_eq(client.shutdowns, 1)
	assert_eq(client.clears, 1)
	assert_eq(client.pumps, 1)

func test_offline_and_failed_store_retry_without_losing_pending_batch() -> void:
	assert_true(session.start(client, client.app))
	client.online = false
	session.sync(["OFFLINE"], true)
	assert_true(client.changed.is_empty())
	client.online = true
	client.accept_store = false
	session.sync([], false)
	assert_eq(client.stores, 1)
	session.poll(0.5)
	session.sync([], false)
	assert_eq(client.stores, 1)
	client.accept_store = true
	for expected: int in [2, 3, 4]:
		session.poll(SteamSession.RETRY_SECONDS)
		session.sync([], false)
		assert_eq(client.stores, expected)
		if expected == 2:
			client.user_stats_stored.emit(client.app, 2)
		# The third store deliberately never calls back.
	client.user_stats_stored.emit(client.app, 1)
	session.poll(SteamSession.RETRY_SECONDS)
	session.sync(["OFFLINE"], false)
	assert_eq(client.stores, 4)
	assert_eq(client.changed, ["OFFLINE"])

func test_delayed_stats_and_account_change_do_not_transfer_pending_unlocks() -> void:
	assert_true(session.start(client, client.app))
	client.published = false
	session.sync(["NEW"], true)
	assert_eq(client.stores, 0)
	client.published = true
	client.accept_set = false
	session.poll(SteamSession.RETRY_SECONDS)
	session.sync([], true)
	assert_eq(client.stores, 0)
	client.accept_set = true
	session.poll(SteamSession.RETRY_SECONDS)
	session.sync([], true)
	assert_eq(client.stores, 1)
	client.account += 1
	client.user_stats_stored.emit(client.app, 1)
	session.sync(["ANOTHER"], false)
	assert_eq(client.shutdowns, 1)
	assert_eq(client.clears, 0)
	assert_eq(client.changed, ["NEW"])
	assert_eq(client.displays, ["#DS_Organizing"])

func test_bunker_catalog_and_grant_exclusion_with_final_unlock_on_leave() -> void:
	var bridge: Bridge = Bridge.new()
	add_child_autofree(bridge)
	assert_true(session.start(client, client.app))
	bridge._session = session
	var progress: ProgressionState = ProgressionState.new(CATALOG)
	progress.record_utility(&"scanner", 10)
	assert_true(progress.achievements.has(&"scanner"))
	bridge.enter_bunker(progress)
	assert_eq(client.changed, ["ACH_SCANNER"])
	client.user_stats_stored.emit(client.app, 1)
	for definition: AchievementDef in CATALOG.achievements:
		progress.achievements[definition.id] = true
	bridge.leave_bunker(progress)
	assert_eq(client.changed.size(), 20)
	assert_eq(client.stores, 2)
	assert_eq(client.displays, ["#DS_Organizing", "#DS_Shelter"])
	client.user_stats_stored.emit(client.app, 1)
	session.close()
	var other: Client = Client.new()
	assert_true(session.start(other, other.app))
	progress.grant_test_budget(100)
	bridge.enter_bunker(progress)
	bridge.leave_bunker(progress)
	assert_true(other.changed.is_empty())
	assert_eq(other.stores, 0)
