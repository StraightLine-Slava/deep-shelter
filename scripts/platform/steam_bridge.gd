extends Node
## Only an explicitly configured Steam export may start the native client.
const INTERVAL: float = 2.0
var _session: SteamSession
var _progress: ProgressionState
var _elapsed: float = 0.0

func _ready() -> void:
	set_process(false)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not OS.has_feature("steam") or OS.has_feature("editor") or "--smoke-test" in args or "--verify-bunker" in args:
		return
	var app_id: int = ProjectSettings.get_setting("steam/initialization/app_data/app_id", 0)
	var launched: String = OS.get_environment("SteamAppId")
	if app_id <= 0 or (not launched.is_empty() and launched != str(app_id)):
		return
	if not Engine.has_singleton("Steam") or ProjectSettings.get_setting("steam/initialization/processes/initialize_on_startup", false):
		return
	var session: SteamSession = SteamSession.new()
	if not session.start(Engine.get_singleton("Steam"), app_id):
		return
	_session = session
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	_sync()

func enter_bunker(progress: ProgressionState) -> void:
	if _session == null:
		return
	_progress = progress
	_sync()

func leave_bunker(progress: ProgressionState) -> void:
	if _session == null or progress != _progress:
		return
	_sync()
	_progress = null
	_sync()

func _process(delta: float) -> void:
	_session.poll(delta)
	_elapsed += delta
	if _elapsed >= INTERVAL:
		_sync()

func _sync() -> void:
	_elapsed = 0.0
	var earned: Array[String] = []
	if _progress != null and _progress.test_grant == 0:
		for definition: AchievementDef in _progress.catalog.achievements:
			if _progress.achievements.get(definition.id, false):
				earned.append(String(definition.name_key))
	_session.sync(earned, _progress != null)

func _exit_tree() -> void:
	if _session != null:
		_session.close()

func cloud_session() -> SteamSession:
	return _session if _session != null and _session.cloud_available() else null
