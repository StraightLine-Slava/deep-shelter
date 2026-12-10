class_name ItemDatabase
extends Node

var initialized: bool = false
var _items: Dictionary[StringName, ItemDef] = {}

func initialize(catalog: ContentCatalog, localization_keys: PackedStringArray) -> PackedStringArray:
	initialized = false
	_items.clear()
	if catalog == null:
		return ["catalog: missing ContentCatalog resource"]
	var issues: PackedStringArray = catalog.validate(localization_keys)
	if not issues.is_empty():
		return issues
	var sorted_items: Array[ItemDef] = catalog.items.duplicate()
	sorted_items.sort_custom(func(a: ItemDef, b: ItemDef) -> bool: return String(a.id) < String(b.id))
	for item: ItemDef in sorted_items:
		_items[item.id] = item
	initialized = true
	return []

func find_item(id: StringName) -> ItemDef:
	return _items.get(id)

func item_ids() -> Array[StringName]:
	return _items.keys()
