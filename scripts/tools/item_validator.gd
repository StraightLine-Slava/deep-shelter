@tool
class_name ItemValidator
extends RefCounted
## Shared by CLI, dock and imports; deliberately does not mutate source assets.
static func validate(catalog: ContentCatalog, keys: PackedStringArray) -> PackedStringArray:
	if catalog == null:
		return ["Missing content catalog"]
	var issues: PackedStringArray = catalog.validate(keys)
	var indices: Dictionary[int, bool] = {}
	for item: ItemDef in catalog.items:
		if item == null:
			continue
		if item.is_collectible:
			if item.collection_index < 0 or item.collection_index >= 48 or indices.has(item.collection_index):
				issues.append("Invalid/duplicate cabinet index: " + item.id)
			indices[item.collection_index] = true
		if item.lore != null:
			if item.lore.id.is_empty() or not LoreEntry.Medium.values().has(item.lore.medium) or not keys.has(String(item.lore.title_key)) or not keys.has(String(item.lore.transcript_key)):
				issues.append("Incomplete localized lore: " + item.id)
			if item.lore.medium == LoreEntry.Medium.CASSETTE and item.lore.recording == null:
				issues.append("Cassette has no recording: " + item.id)
		if item.render_data != null and item.render_data.valid():
			var bounds: AABB = visual_bounds(item.render_data)
			var declared: AABB = AABB(-item.slot_footprint * 0.5, item.slot_footprint).grow(0.002)
			if not declared.encloses(bounds):
				issues.append("Visual exceeds centered footprint: " + item.id)
	issues.sort()
	return issues

static func visual_bounds(data: ItemRenderData) -> AABB:
	var bounds: AABB = data.transforms[0] * data.meshes[0].get_aabb()
	for index: int in range(1, data.meshes.size()):
		bounds = bounds.merge(data.transforms[index] * data.meshes[index].get_aabb())
	return bounds

static func localized_keys(catalog: ContentCatalog) -> PackedStringArray:
	var keys: PackedStringArray = []
	for category: CategoryDef in catalog.categories:
		if category != null:
			keys.append(String(category.name_key))
	for item: ItemDef in catalog.items:
		if item != null:
			keys.append(String(item.display_name_key))
			if item.lore != null:
				keys.append(String(item.lore.title_key))
				keys.append(String(item.lore.transcript_key))
	var valid: PackedStringArray = []
	for key: String in keys:
		var translated: bool = not key.is_empty()
		for locale: String in ["en", "ru"]:
			var translation: Translation = TranslationServer.get_translation_object(locale)
			translated = translated and translation != null and not translation.get_message(key).is_empty()
		if translated:
			valid.append(key)
	return valid
