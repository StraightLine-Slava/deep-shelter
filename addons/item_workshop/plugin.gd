@tool
extends EditorPlugin

var _dock: VBoxContainer
var _catalog: LineEdit
var _folder: LineEdit
var _mapping: LineEdit
var _output: RichTextLabel
var _busy: bool = false

func _enter_tree() -> void:
	_dock = VBoxContainer.new()
	_dock.name = "Item Workshop"
	_catalog = _field("Catalog Resource", "res://data/bunker_catalog.tres")
	_button("Validate item catalog", _validate_items)
	_button("Validate full bunker", _validate_bunker)
	_button("Bake 256px studio icons", _bake_icons)
	_folder = _field("Imported glTF / FBX folder", "res://assets/third_party/")
	_mapping = _field("Category mapping CSV", "res://data/import_mapping.csv")
	_button("Import mapped static models", _import_models)
	_output = RichTextLabel.new()
	_output.custom_minimum_size = Vector2(260, 260)
	_output.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dock.add_child(_output)
	add_control_to_dock(EditorPlugin.DOCK_SLOT_RIGHT_UL, _dock)

func _field(title: String, value: String) -> LineEdit:
	var label: Label = Label.new()
	label.text = title
	_dock.add_child(label)
	var field: LineEdit = LineEdit.new()
	field.text = value
	_dock.add_child(field)
	return field

func _button(title: String, action: Callable) -> void:
	var button: Button = Button.new()
	button.text = title
	button.pressed.connect(action)
	_dock.add_child(button)

func _load_catalog() -> ContentCatalog:
	if not FileAccess.file_exists(_catalog.text):
		_output.text = "Catalog does not exist"
		return null
	return load(_catalog.text) as ContentCatalog

func _validate_items() -> void:
	if _busy:
		return
	var catalog: ContentCatalog = _load_catalog()
	if catalog == null:
		return
	var issues: PackedStringArray = ItemValidator.validate(catalog, ItemValidator.localized_keys(catalog))
	_output.text = "Validated %d items: %d errors\n%s" % [catalog.items.size(), issues.size(), "\n".join(issues)]

func _validate_bunker() -> void:
	if _busy:
		return
	var issues: PackedStringArray = BunkerValidator.validate(load("res://data/bunker/world.tres") as BunkerDef)
	_output.text = "Bunker validation: %d errors\n%s" % [issues.size(), "\n".join(issues)]

func _bake_icons() -> void:
	if _busy:
		return
	var catalog: ContentCatalog = _load_catalog()
	if catalog == null:
		return
	_busy = true
	var baker: IconBaker = IconBaker.new()
	var count: int = 0
	for item: ItemDef in catalog.items:
		_output.text = "Baking icon %d / %d: %s" % [count + 1, catalog.items.size(), item.id]
		if not await baker.bake_and_assign(_dock, item, "res://assets/placeholder/imported/%s.png" % item.id):
			_output.text = baker.error
			_busy = false
			return
		count += 1
	_busy = false
	_output.text = "Baked and assigned %d transparent studio icons." % count
	EditorInterface.get_resource_filesystem().scan()

func _import_models() -> void:
	if _busy:
		return
	var importer: ItemImporter = ItemImporter.new()
	var rows: Array[Dictionary] = importer.read_mapping(_mapping.text)
	if not importer.error.is_empty():
		_output.text = importer.error
		return
	_busy = true
	var results: PackedStringArray = []
	for row: Dictionary in rows:
		var item: ItemDef = importer.import_model(_folder.text.path_join(String(row.file)), row, "res://data/items/imported/workshop")
		if item == null:
			results.append(importer.error)
			continue
		var baker: IconBaker = IconBaker.new()
		if not await baker.bake_and_assign(_dock, item, "res://assets/placeholder/imported/%s.png" % item.id):
			results.append(item.id + ": " + baker.error)
		else:
			results.append("Imported " + item.resource_path)
	_output.text = "\n".join(results)
	_busy = false
	EditorInterface.get_resource_filesystem().scan()

func _exit_tree() -> void:
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()
