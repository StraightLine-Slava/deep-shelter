class_name SteamSession
extends RefCounted
## Optional GodotSteam boundary. All calls and callbacks run on the main thread.
const METHODS: Array[StringName] = [
	&"steamInit", &"steamShutdown", &"getAppID", &"getSteamID", &"loggedOn", &"run_callbacks",
	&"getAchievement", &"setAchievement", &"storeStats", &"setRichPresence", &"clearRichPresence",
]
const RESULT_OK: int = 1
const RETRY_SECONDS: float = 30.0
const STATUS_IDLE: String = "#DS_Shelter"
const STATUS_ACTIVE: String = "#DS_Organizing"

var _api: Object
var _app_id: int
var _account: int
var _presence: String = ""
var _confirmed: Dictionary[String, bool] = {}
var _pending: Dictionary[String, bool] = {}
var _batch: Array[String] = []
var _waiting: bool = false
var _delay: float = 0.0

static func compatible(api: Object) -> bool:
	if api == null or not api.has_signal(&"user_stats_stored"):
		return false
	for method: StringName in METHODS:
		if not api.has_method(method):
			return false
	return true

func start(api: Object, app_id: int) -> bool:
	if _api != null or app_id <= 0 or app_id > 0xffffffff or not compatible(api):
		return false
	if not api.call(&"steamInit", app_id, false):
		return false
	var account: int = api.call(&"getSteamID")
	if api.call(&"getAppID") != app_id or account <= 0:
		api.call(&"steamShutdown")
		return false
	_account = account
	_app_id = app_id
	_api = api
	_api.connect(&"user_stats_stored", _stored)
	return true

func _same_user() -> bool:
	return _api != null and _api.call(&"getSteamID") == _account and _api.call(&"getAppID") == _app_id

func poll(delta: float) -> void:
	if _api == null:
		return
	_api.call(&"run_callbacks")
	_delay = maxf(0.0, _delay - delta)
	if _delay == 0.0:
		_waiting = false

func sync(names: Array[String], playing: bool) -> void:
	if _api == null:
		return
	if not _same_user():
		close()
		return
	for token: String in names:
		if not _confirmed.has(token):
			_pending[token] = true
	if not _api.call(&"loggedOn"):
		_presence = ""
		return
	var target: String = STATUS_ACTIVE if playing else STATUS_IDLE
	if _presence != target and _api.call(&"setRichPresence", "steam_display", target):
		_presence = target
	if _pending.is_empty() or _delay > 0.0:
		return
	# Retry a failed or unacknowledged batch unchanged. A local achieved flag
	# set by setAchievement is not evidence that Steam stored the batch.
	if _batch.is_empty():
		for token: String in _pending.keys():
			var info: Dictionary = _api.call(&"getAchievement", token)
			if info.get("ret") != true:
				continue
			if info.get("achieved") == true:
				_confirmed[token] = true
				_pending.erase(token)
			elif _api.call(&"setAchievement", token):
				_batch.append(token)
	_delay = RETRY_SECONDS
	if not _batch.is_empty():
		_waiting = true
		if not _api.call(&"storeStats"):
			_waiting = false
	elif _pending.is_empty():
		_delay = 0.0

func _stored(game_id: int, result: int) -> void:
	if not _waiting or game_id != _app_id or not _same_user():
		return
	_waiting = false
	if result != RESULT_OK:
		return
	for token: String in _batch:
		_confirmed[token] = true
		_pending.erase(token)
	_batch.clear()
	_delay = 0.0

func close() -> void:
	if _api == null:
		return
	_api.disconnect(&"user_stats_stored", _stored)
	if _same_user():
		_api.call(&"clearRichPresence")
	_api.call(&"steamShutdown")
	_api = null
	_pending.clear()
	_confirmed.clear()
	_batch.clear()
	_waiting = false
	_delay = 0.0
	_presence = ""

static func cloud_compatible(api: Object) -> bool:
	if api == null:
		return false
	for method: StringName in [&"isCloudEnabledForAccount", &"isCloudEnabledForApp", &"fileExists", &"getFileSize", &"fileRead", &"fileWrite"]:
		if not api.has_method(method):
			return false
	return true

func cloud_available() -> bool:
	if not _same_user() or not _api.call(&"loggedOn") or not cloud_compatible(_api):
		return false
	return _api.call(&"isCloudEnabledForAccount") and _api.call(&"isCloudEnabledForApp")

## An absent file is an empty bank. A failed read must never imply an empty bank.
func cloud_read(filename: String) -> Dictionary:
	if not cloud_available():
		return {}
	if not _api.call(&"fileExists", filename):
		return {"bytes": PackedByteArray()}
	var size: int = _api.call(&"getFileSize", filename)
	if size <= 0 or size > SaveFile.MAX_BYTES:
		return {}
	var result: Dictionary = _api.call(&"fileRead", filename, size)
	if result.get("ret") != size or not result.get("buf") is PackedByteArray or result.buf.size() != size:
		return {}
	return {"bytes": result.buf}

func cloud_write(filename: String, bytes: PackedByteArray) -> bool:
	return not bytes.is_empty() and bytes.size() <= SaveFile.MAX_BYTES and cloud_available() and _api.call(&"fileWrite", filename, bytes, bytes.size())
