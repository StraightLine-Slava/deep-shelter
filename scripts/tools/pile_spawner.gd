@tool
class_name PileSpawner
extends Node3D
## Authoring marker. Its transform places the baked local pile in the room.

@export var settings: PileBakeSettings
@export_file("*.tres") var output_path: String = "res://data/piles/pile.tres"
@export_tool_button("Bake pile in isolated Godot process") var bake_action: Callable = _start
@export_tool_button("Cancel this bake") var cancel_action: Callable = _cancel
var _pid: int = -1

func _start() -> void:
	if _pid != -1 or settings == null:
		return
	var issues: PackedStringArray = settings.validate()
	if not issues.is_empty():
		push_error("\n".join(issues))
		return
	var config_path: String = "user://pile-bake-%d.tres" % get_instance_id()
	if ResourceSaver.save(settings, config_path) != OK:
		push_error("Cannot write bake configuration")
		return
	_pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60", "--script", "res://tools/bake_pile.gd", "--", "--settings=" + ProjectSettings.globalize_path(config_path), "--output=" + output_path])
	set_process(true)

func _process(_delta: float) -> void:
	if _pid != -1 and not OS.is_process_running(_pid):
		_pid = -1
		set_process(false)
		print("Pile bake ended. Result: ", output_path, ".status.json (refresh filesystem to inspect).")

func _cancel() -> void:
	if _pid != -1:
		OS.kill(_pid)
		_pid = -1
		print("Pile bake cancelled; previous output preserved.")

func _exit_tree() -> void:
	_cancel()
