extends Control

var initialized: bool = false

func _ready() -> void:
	var issues: PackedStringArray = FoundationBootstrap.initialize()
	initialized = issues.is_empty()
	if not initialized:
		var error_label: Label = Label.new()
		error_label.text = "Startup failed:\n" + "\n".join(issues)
		add_child(error_label)
	if "--smoke-test" in OS.get_cmdline_user_args():
		if initialized:
			print("FOUNDATION_READY")
		else:
			printerr("\n".join(issues))
		get_tree().quit(0 if initialized else 1)
