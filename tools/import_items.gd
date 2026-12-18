extends SceneTree
## Batch equivalent of the Item Workshop dock. Sources must be editor-imported first.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var folder: String = ""
	var mapping: String = ""
	var output: String = "res://data/items/imported/workshop"
	var icons: bool = false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--folder="):
			folder = argument.trim_prefix("--folder=")
		elif argument.begins_with("--mapping="):
			mapping = argument.trim_prefix("--mapping=")
		elif argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
		elif argument == "--icons":
			icons = true
	if folder.is_empty() or mapping.is_empty() or (icons and DisplayServer.get_name() == "headless"):
		printerr("Use --folder=res://... --mapping=res://... [--output=res://data/items/imported/...] [--icons with graphics]")
		quit(1)
		return
	if FileAccess.file_exists(output.path_join("catalog.tres")):
		printerr("Import would overwrite an existing catalog")
		quit(1)
		return
	var started: int = Time.get_ticks_msec()
	var importer: ItemImporter = ItemImporter.new()
	var rows: Array[Dictionary] = importer.read_mapping(mapping)
	if not importer.error.is_empty() or rows.is_empty():
		printerr("Invalid/empty mapping: ", importer.error)
		quit(1)
		return
	var catalog: ContentCatalog = ContentCatalog.new()
	for row: Dictionary in rows:
		var source: String = folder.path_join(String(row.file))
		var source_hash: String = FileAccess.get_sha256(source)
		var item: ItemDef = importer.import_model(source, row, output)
		if item == null:
			printerr(importer.error)
			quit(1)
			return
		if icons:
			var baker: IconBaker = IconBaker.new()
			if not await baker.bake_and_assign(root, item, ItemImporter.icon_path(item.resource_path)):
				printerr(baker.error)
				quit(1)
				return
		catalog.items.append(item)
		if not catalog.categories.has(item.category):
			catalog.categories.append(item.category)
		if source_hash != FileAccess.get_sha256(source):
			printerr("Source changed during import")
			quit(1)
			return
	var issues: PackedStringArray = ItemValidator.validate(catalog, ItemValidator.localized_keys(catalog))
	if not issues.is_empty():
		printerr("\n".join(issues))
		quit(1)
		return
	if ResourceSaver.save(catalog, output.path_join("catalog.tres")) != OK:
		quit(1)
		return
	print("ITEM_IMPORT_OK count=", rows.size(), " elapsed_ms=", Time.get_ticks_msec()-started, " icons=", icons)
	quit()
