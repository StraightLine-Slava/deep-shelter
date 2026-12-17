@tool
class_name ContentCatalog
extends Resource

@export var categories: Array[CategoryDef] = []
@export var items: Array[ItemDef] = []

func validate(localization_keys: PackedStringArray) -> PackedStringArray:
	var issues: PackedStringArray = []
	var known_categories: Dictionary[StringName, CategoryDef] = {}
	var known_items: Dictionary[StringName, bool] = {}
	for category: CategoryDef in categories:
		if category == null:
			issues.append("catalog: null category reference")
			continue
		var context: String = _context(category, category.id)
		if category.id.is_empty() or known_categories.has(category.id):
			issues.append(context + ": empty or duplicate category ID")
		known_categories[category.id] = category
		if not localization_keys.has(String(category.name_key)):
			issues.append(context + ": missing category localization key")
		if not CategoryDef.IconShape.values().has(category.icon_shape):
			issues.append(context + ": invalid category icon shape")
		if category.floor_zone.is_empty():
			issues.append(context + ": missing floor zone")
	for item: ItemDef in items:
		if item == null:
			issues.append("catalog: null item reference")
			continue
		var context: String = _context(item, item.id)
		if item.id.is_empty() or known_items.has(item.id):
			issues.append(context + ": empty or duplicate item ID")
		known_items[item.id] = true
		if not localization_keys.has(String(item.display_name_key)):
			issues.append(context + ": missing item localization key")
		if item.category == null or known_categories.get(item.category.id) != item.category:
			issues.append(context + ": category must reference a registered definition")
		if not item.slot_footprint.is_finite() or item.slot_footprint.x <= 0.0 or item.slot_footprint.y <= 0.0 or item.slot_footprint.z <= 0.0:
			issues.append(context + ": footprint must be finite and positive")
		if item.max_stack < 1:
			issues.append(context + ": maximum stack must be positive")
		if item.subcategory.is_empty():
			issues.append(context + ": missing subcategory")
		if not ItemDef.SizeClass.values().has(item.size_class) or not ItemDef.MaterialSound.values().has(item.material_sound):
			issues.append(context + ": invalid item enum")
		if not is_finite(item.weight_feel) or item.weight_feel <= 0.0:
			issues.append(context + ": weight feel must be finite and positive")
		if item.scene == null or not item.scene.can_instantiate():
			issues.append(context + ": missing visual scene")
		else:
			var visual: Node = item.scene.instantiate()
			if not visual is Node3D or (not visual is MeshInstance3D and visual.find_children("*", "MeshInstance3D", true, false).is_empty()):
				issues.append(context + ": visual must contain a 3D mesh")
			visual.free()
		if item.collision_shape == null:
			issues.append(context + ": missing collision shape")
		if item.render_data == null or not item.render_data.valid():
			issues.append(context + ": missing or invalid baked render data; run item render baker")
		elif item.atlas_enabled and item.render_data.atlas == null:
			issues.append(context + ": atlas rendering requested but not baked; rebake or explicitly disable atlas")
		if item.icon == null:
			issues.append(context + ": missing icon")
	issues.sort()
	return issues

func _context(resource: Resource, id: StringName) -> String:
	return "%s [%s]" % [resource.resource_path if not resource.resource_path.is_empty() else "catalog", id]
