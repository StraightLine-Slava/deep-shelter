class_name CatalogFixtureFactory
extends RefCounted

const KEYS: PackedStringArray = ["CATEGORY_FOOD", "ITEM_CAN"]

static func valid_catalog() -> ContentCatalog:
	var category: CategoryDef = CategoryDef.new()
	category.id = &"food"
	category.name_key = &"CATEGORY_FOOD"
	category.floor_zone = &"lower"
	var item: ItemDef = ItemDef.new()
	item.id = &"can"
	item.display_name_key = &"ITEM_CAN"
	item.category = category
	item.subcategory = &"can"
	item.slot_footprint = Vector3(0.1, 0.15, 0.1)
	item.max_stack = 4
	item.collision_shape = BoxShape3D.new()
	item.icon = GradientTexture2D.new()
	var visual: MeshInstance3D = MeshInstance3D.new()
	visual.mesh = CylinderMesh.new()
	item.scene = PackedScene.new()
	var error: Error = item.scene.pack(visual)
	visual.free()
	assert(error == OK)
	item.render_data = ItemRenderBaker.extract(item.scene)
	item.atlas_enabled = false
	var catalog: ContentCatalog = ContentCatalog.new()
	catalog.categories = [category]
	catalog.items = [item]
	return catalog
