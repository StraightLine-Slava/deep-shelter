extends SceneTree
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var catalog: ContentCatalog = load("res://data/bunker_catalog.tres") as ContentCatalog
	var baker: IconBaker = IconBaker.new()
	for item: ItemDef in catalog.items:
		if not await baker.bake(root, item.scene, "res://assets/placeholder/bunker/icons/%s.png" % item.id):
			printerr(baker.error)
			quit(1)
			return
		print("ICON_OK ", item.id)
	print("BUNKER_ICONS_OK count=", catalog.items.size())
	quit()
