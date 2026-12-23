extends SceneTree
## Run outside the project so a loose source file cannot satisfy a pack check.
func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var steam_build: bool = args.size() == 2 and args[1] == "steam"
	if (args.size() != 1 and not steam_build) or FileAccess.file_exists("res://project.godot") or not ProjectSettings.load_resource_pack(args[0]):
		printerr("Expected a standalone PCK in a clean directory")
		quit(1)
		return
	var pack_root: DirAccess = DirAccess.open("res://")
	pack_root.include_hidden = true
	if steam_build:
		if not FileAccess.file_exists("res://addons/godotsteam/godotsteam.gdextension") or DirAccess.get_directories_at("res://addons") != PackedStringArray(["godotsteam"]):
			printerr("Expected GodotSteam as the only packaged addon")
			quit(1)
			return
		print("STEAM_PACK_OK")
	for folder: String in pack_root.get_directories():
		if steam_build and folder == "addons":
			continue
		if folder not in [".godot", "assets", "data", "scenes", "scripts", "shaders"]:
			printerr("Unexpected directory in export: ", folder)
			quit(1)
			return
	for asset: String in ["scenes/main/foundation.tscn", "scenes/rooms/bunker.tscn", "scenes/ui/photo_mode.tscn",
			"data/localization/strings.en.translation", "data/localization/strings.ru.translation", "data/bunker_catalog.tres",
			"data/render/bunker/catalog_atlas.res", "data/rendering/deck.tres"]:
		var path: String = "res://" + asset
		if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".remap"):
			printerr("Missing resource in pack: ", asset)
			quit(1)
			return
	var notices: FileAccess = FileAccess.open(args[0].get_base_dir().path_join("Godot-Notices.txt"), FileAccess.WRITE)
	if notices == null:
		quit(1)
		return
	notices.store_line(Engine.get_license_text())
	for entry: Dictionary in Engine.get_copyright_info():
		notices.store_line("\n" + String(entry.name))
		for part: Dictionary in entry.parts:
			notices.store_line("\n".join(part.copyright))
			notices.store_line(String(part.license))
	var licenses: Dictionary = Engine.get_license_info()
	for key: String in licenses:
		notices.store_line("\n" + key + "\n" + String(licenses[key]))
	notices.close()
	print("PACK_OK project, bunker, camera, EN/RU, catalog, atlas, Deck and third-party notices")
	quit()
