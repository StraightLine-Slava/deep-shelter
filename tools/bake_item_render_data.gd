extends SceneTree

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	var catalog_path: String = "res://data/catalog.tres"
	var output_path: String = "res://data/render"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--catalog="):
			catalog_path = argument.trim_prefix("--catalog=")
		if argument.begins_with("--output="):
			output_path = argument.trim_prefix("--output=")
	if not output_path.begins_with("res://data/render") or DirAccess.make_dir_recursive_absolute(output_path) != OK:
		printerr("Render output must be inside res://data/render")
		quit(1)
		return
	var catalog: ContentCatalog = load(catalog_path) as ContentCatalog
	if catalog == null:
		quit(1)
		return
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
		# The catalog may still own the previous atlas. Claim its path only after a successful save.
		if ResourceSaver.save(atlas, output_path.path_join("catalog_atlas.res"), ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
		atlas.take_over_path(output_path.path_join("catalog_atlas.res"))
		for row: int in range(indices.size()):
			descriptors[indices[row]].atlas = atlas
			descriptors[indices[row]].atlas_row = row
	for index: int in range(descriptors.size()):
		if ResourceSaver.save(descriptors[index], output_path.path_join("%s.res" % catalog.items[index].id), ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
	print("Baked %d shared render descriptors" % catalog.items.size())
	quit()
