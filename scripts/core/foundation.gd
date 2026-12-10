extends Control

var initialized: bool = false

func _ready() -> void:
	initialized = true
	if "--smoke-test" in OS.get_cmdline_user_args():
		print("FOUNDATION_READY")
		get_tree().quit()
