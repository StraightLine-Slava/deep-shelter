extends SceneTree

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	var catalog: ContentCatalog = load("res://data/catalog.tres") as ContentCatalog
	var descriptors: Array[ItemRenderData] = []
	for item: ItemDef in catalog.items:
		var data: ItemRenderData = ItemRenderBaker.extract(item.scene)
		if data == null:
			push_error("Unsupported static visual or failed write: %s" % item.id)
			quit(1)
			return
		descriptors.append(data)
	var eligible: Array[ItemRenderData] = []
	var indices: Array[int] = []
	for index: int in range(descriptors.size()):
		if catalog.items[index].atlas_enabled:
			eligible.append(descriptors[index])
			indices.append(index)
	if not eligible.is_empty():
		var baker: ItemAtlasBaker = ItemAtlasBaker.new()
		var atlas: ItemAtlas = baker.bake(eligible)
		if atlas == null:
			push_error(baker.error)
			quit(1)
			return
		if ResourceSaver.save(atlas, "res://data/render/catalog_atlas.res", ResourceSaver.FLAG_CHANGE_PATH | ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
		atlas.take_over_path("res://data/render/catalog_atlas.res")
		for row: int in range(indices.size()):
			descriptors[indices[row]].atlas = atlas
			descriptors[indices[row]].atlas_row = row
	for index: int in range(descriptors.size()):
		if ResourceSaver.save(descriptors[index], "res://data/render/%s.res" % catalog.items[index].id, ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
	print("Baked %d shared render descriptors" % catalog.items.size())
	quit()
