extends SceneTree

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	var catalog: ContentCatalog = load("res://data/catalog.tres") as ContentCatalog
	for item: ItemDef in catalog.items:
		var data: ItemRenderData = ItemRenderBaker.extract(item.scene)
		if data == null or ResourceSaver.save(data, "res://data/render/%s.res" % item.id) != OK:
			push_error("Unsupported static visual or failed write: %s" % item.id)
			quit(1)
			return
	print("Baked %d shared render descriptors" % catalog.items.size())
	quit()
