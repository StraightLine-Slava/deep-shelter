extends SceneTree
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var path: String = "res://data/dispatch_catalog.tres" if "--dispatch" in OS.get_cmdline_user_args() else "res://data/bunker_catalog.tres"
	var catalog: ContentCatalog = load(path) as ContentCatalog
	var baker: IconBaker = IconBaker.new()
	for item: ItemDef in catalog.items:
		if not await baker.bake(root, item.scene, "res://assets/placeholder/bunker/icons/%s.png" % item.id):
			printerr(baker.error)
			quit(1)
			return
		print("ICON_OK ", item.id)
	print("BUNKER_ICONS_OK count=", catalog.items.size())
	quit()
