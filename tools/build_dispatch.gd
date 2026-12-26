extends SceneTree
## Compile the second content revision offline. Keep the original rooms and IDs intact.
var world: BunkerDef
var manifest: Dictionary
var rooms: Dictionary[StringName, BunkerRoomDef] = {}
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	manifest = JSON.parse_string(FileAccess.get_file_as_string("res://data/authoring/dispatch.json"))
	var original: BunkerDef = load("res://data/bunker/world.tres") as BunkerDef
	var extra: ContentCatalog = load("res://data/dispatch_catalog.tres") as ContentCatalog
	var issues: PackedStringArray = ItemValidator.validate(extra, ItemValidator.localized_keys(extra))
	if not issues.is_empty():
		printerr(issues)
		quit(1)
		return
	world = original.duplicate(false) as BunkerDef
	world.catalog = original.catalog.duplicate(false) as ContentCatalog
	world.catalog.items = original.catalog.items.duplicate()
	world.catalog.items.append_array(extra.items)
	world.rooms = []
	world.destinations = {}
	for base: BunkerRoomDef in original.rooms:
		var wing: BunkerRoomDef = base.duplicate(false) as BunkerRoomDef
		wing.room = base.room.duplicate(false) as RoomDef
		wing.room.sections = base.room.sections.duplicate()
		wing.shelf_groups = base.shelf_groups.duplicate(true)
		wing.shelf_poses = base.shelf_poses.duplicate()
		wing.room.piles = []
		for placement: PilePlacement in base.room.piles:
			var copy: PilePlacement = placement.duplicate(false) as PilePlacement
			copy.data = placement.data.duplicate(false) as PileData
			wing.room.piles.append(copy)
		for section: ShelfSectionDef in wing.room.sections:
			world.destinations[section.accepted_category.id] = wing.room.id
		rooms[wing.room.id] = wing
		world.rooms.append(wing)
	rng.seed = int(manifest.seed)
	var first_id: int = int(manifest.first_id)
	for load_spec: Array in manifest.loads:
		var destination: StringName = StringName(load_spec[1])
		var settings: PileBakeSettings = PileBakeSettings.new()
		settings.first_instance_id = first_id
		settings.pile_id = StringName("dispatch_" + String(destination))
		settings.seed_value = rng.randi()
		settings.area = _vector(manifest.pile_area)
		for item: ItemDef in extra.items:
			if item.category.id == destination:
				for n: int in int(manifest.copies_per_type):
					settings.type_sequence.append(settings.items.size())
				settings.items.append(item)
		settings.count = settings.type_sequence.size()
		var capacity: int = _rack(rooms[world.destinations[destination]], settings.items[0].category)
		if capacity != settings.count:
			printerr("Load does not match rack ", destination)
			quit(1)
			return
		var baker: PileBaker = PileBaker.new()
		var placement: PilePlacement = PilePlacement.new()
		placement.data = await baker.bake(root, settings)
		if placement.data == null:
			printerr(baker.error)
			quit(1)
			return
		placement.transform.origin = Vector3(load_spec[2], 0, load_spec[3])
		rooms[StringName(load_spec[0])].room.piles.append(placement)
		print("BAKED ", settings.pile_id, " count=", settings.count, " frames=", baker.last_frames)
		first_id += settings.count
		world.required_items += settings.count
	_mix()
	issues = BunkerValidator.validate(world)
	if not issues.is_empty():
		printerr(issues)
		quit(1)
		return
	var error: Error = ResourceSaver.save(world, "res://data/bunker/dispatch.res", ResourceSaver.FLAG_COMPRESS)
	print("DISPATCH_BUILD ", error_string(error), " total=", first_id)
	quit(int(error != OK))

func _vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])

func _rack(wing: BunkerRoomDef, category: CategoryDef) -> int:
	var ids: PackedStringArray = []
	var capacity: int = 0
	for level: int in 2:
		var shelf: ShelfSectionDef = ShelfSectionDef.new()
		shelf.id = StringName("dispatch_%s_%d" % [wing.room.id, level])
		shelf.accepted_category = category
		shelf.grid_size = Vector3i(_vector(manifest.rack_grid))
		shelf.cell_size = _vector(manifest.cell_size)
		shelf.interior_tiers = true
		shelf.frame_material = preload("res://assets/placeholder/shelf_material.tres")
		wing.room.sections.append(shelf)
		var point: Vector3 = _vector(manifest.rack_base) + Vector3.UP * level * float(manifest.upper_offset)
		wing.shelf_poses.append(Transform3D(Basis(Vector3.UP, PI), point))
		ids.append(shelf.id)
		capacity += shelf.capacity()
	wing.shelf_groups["dispatch"] = ids
	return capacity

func _mix() -> void:
	# Permute (ID, type) pairs only between equal-sized, equal-mass box bodies.
	# Each receiving pile keeps its original Jolt transforms and batch locality.
	var groups: Dictionary[Vector3, Array] = {}
	var definitions: Dictionary[int, ItemDef] = {}
	for wing: BunkerRoomDef in world.rooms:
		for placement: PilePlacement in wing.room.piles:
			var pile: PileData = placement.data
			for i: int in pile.ids.size():
				var item: ItemDef = pile.items[pile.types[i]]
				definitions[pile.ids[i]] = item
				if item.is_collectible or item.lore != null or rng.randf() < float(manifest.stay_fraction):
					continue
				assert(item.collision_shape is BoxShape3D and (item.collision_shape as BoxShape3D).size == item.slot_footprint)
				if not groups.has(item.slot_footprint):
					groups[item.slot_footprint] = []
				groups[item.slot_footprint].append([pile, i])
	for slots: Array in groups.values():
		for i: int in range(slots.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, i)
			var a: PileData = slots[i][0]
			var b: PileData = slots[j][0]
			var id: int = a.ids[slots[i][1]]
			a.ids[slots[i][1]] = b.ids[slots[j][1]]
			b.ids[slots[j][1]] = id
	for wing: BunkerRoomDef in world.rooms:
		for placement: PilePlacement in wing.room.piles:
			var pile: PileData = placement.data
			pile.items = []
			pile.types = PackedInt32Array()
			for id: int in pile.ids:
				var item: ItemDef = definitions[id]
				if not pile.items.has(item):
					pile.items.append(item)
				pile.types.append(pile.items.find(item))
