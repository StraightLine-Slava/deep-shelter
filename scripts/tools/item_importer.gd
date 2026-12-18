@tool
class_name ItemImporter
extends RefCounted
## Imports only mapped static models. Purchased source files remain untouched.
const IMPORT_ROOT: String = "res://data/items/imported/"
var error: String = ""

static func icon_path(item_path: String) -> String:
	return item_path.get_base_dir().path_join("icons").path_join(item_path.get_file().get_basename() + ".png")


func import_model(source: String, mapping: Dictionary, output_directory: String) -> ItemDef:
	error = ""
	var id: String = String(mapping.get("id", ""))
	output_directory = output_directory.simplify_path()
	if id.to_lower() == "catalog" or not id.is_valid_identifier() or not output_directory.begins_with(IMPORT_ROOT) or output_directory == IMPORT_ROOT:
		error = "Use a valid stable ID (catalog is reserved) and an output directory under " + IMPORT_ROOT
		return null
	if source.get_extension().to_lower() not in ["gltf", "glb", "fbx"]:
		error = "Select an imported glTF/GLB/FBX static model"
		return null
	for path: String in [source, String(mapping.get("category", "")), String(mapping.get("icon", "res://assets/placeholder/icons/peas.svg"))]:
		if not FileAccess.file_exists(path):
			error = "Missing mapped resource: " + path
			return null
	var visual: PackedScene = load(source) as PackedScene
	var category: CategoryDef = load(String(mapping.get("category", ""))) as CategoryDef
	var icon: Texture2D = load(String(mapping.get("icon", "res://assets/placeholder/icons/peas.svg"))) as Texture2D
	var units: float = float(mapping.get("meters_per_unit", 1.0))
	if visual == null or category == null or icon == null or not is_finite(units) or units <= 0.0 or String(mapping.get("name_key", "")).is_empty() or String(mapping.get("subcategory", "")).is_empty():
		error = "Mapping needs category, name_key, subcategory and positive metres-per-unit"
		return null
	var source_data: ItemRenderData = ItemRenderBaker.extract(visual)
	if source_data == null:
		error = "Model has unsupported animated/scripted visual nodes"
		return null
	var source_bounds: AABB = ItemValidator.visual_bounds(source_data)
	var wrapper: Node3D = Node3D.new()
	wrapper.name = id
	var instance: Node3D = visual.instantiate() as Node3D
	wrapper.add_child(instance)
	instance.owner = wrapper
	instance.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * units), -source_bounds.get_center() * units) * instance.transform
	var packed: PackedScene = PackedScene.new()
	if packed.pack(wrapper) != OK:
		wrapper.free()
		error = "Could not pack normalized visual wrapper"
		return null
	wrapper.free()
	var render: ItemRenderData = ItemRenderBaker.extract(packed)
	if render == null:
		error = "Normalized visual is not supported"
		return null
	var item: ItemDef = ItemDef.new()
	item.id = StringName(id)
	item.display_name_key = StringName(String(mapping.name_key))
	item.category = category
	item.subcategory = StringName(String(mapping.subcategory))
	item.scene = packed
	item.slot_footprint = ItemValidator.visual_bounds(render).size + Vector3.ONE * 0.004
	item.max_stack = int(mapping.get("max_stack", 20))
	item.material_sound = int(mapping.get("material_sound", ItemDef.MaterialSound.METAL)) as ItemDef.MaterialSound
	item.icon = icon
	item.render_data = render
	# Imported materials retain their own supported render path until an explicit
	# whole-catalog atlas bake. Never silently flatten a purchased material.
	item.atlas_enabled = false
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = item.slot_footprint
	item.collision_shape = shape
	if item.max_stack < 1 or not ItemDef.MaterialSound.values().has(item.material_sound):
		error = "Invalid stack/material mapping"
		return null
	DirAccess.make_dir_recursive_absolute(output_directory)
	var wrapper_directory: String = "res://scenes/props/imported/" + output_directory.trim_prefix(IMPORT_ROOT)
	DirAccess.make_dir_recursive_absolute(wrapper_directory)
	var paths: Array[String] = [wrapper_directory.path_join(id + ".tscn"), output_directory.path_join(id + "_render.res"), output_directory.path_join(id + ".tres")]
	var png: String = icon_path(paths[2])
	for path: String in paths + [png, png.get_basename() + ".res"]:
		if FileAccess.file_exists(path):
			error = "Import would overwrite existing output: " + path
			return null
	var resources: Array[Resource] = [packed, render, item]
	for index: int in range(resources.size()):
		if ResourceSaver.save(resources[index], paths[index], ResourceSaver.FLAG_CHANGE_PATH) != OK:
			for created: int in range(index):
				DirAccess.remove_absolute(paths[created])
			error = "Could not save imported output"
			return null
		resources[index].take_over_path(paths[index])
		if index == 0:
			render.source_scene = paths[0]
	return item

func read_mapping(path: String) -> Array[Dictionary]:
	error = ""
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		error = "Cannot open category mapping CSV"
		return []
	var header: PackedStringArray = file.get_csv_line()
	for required: String in ["file", "id", "category", "name_key", "subcategory"]:
		if not header.has(required):
			error = "Mapping CSV is missing " + required
			return []
	var rows: Array[Dictionary] = []
	while not file.eof_reached():
		var values: PackedStringArray = file.get_csv_line()
		if values.size() == 1 and values[0].is_empty():
			continue
		if values.size() != header.size():
			error = "Mapping column count mismatch"
			return []
		var row: Dictionary = {}
		for index: int in range(header.size()):
			row[header[index]] = values[index]
		rows.append(row)
	return rows
