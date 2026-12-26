extends SceneTree
## Author a stable floor layout offline. Each packet contains spaced single items.
var plan: OpenHallPlan
var world: BunkerDef
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var definitions: Dictionary[int, ItemDef] = {}
var ids: Array[int] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	plan = load("res://data/bunker/halls.tres") as OpenHallPlan
	var source: BunkerDef = load("res://data/bunker/dispatch.res") as BunkerDef
	world = source.duplicate(false) as BunkerDef
	world.halls = plan
	world.rooms = []
	world.start_position = plan.start
	world.chute_positions = {}
	rng.seed = plan.seed_value
	for original: BunkerRoomDef in source.rooms:
		definitions.merge(original.instance_definitions())
		var wing: BunkerRoomDef = original.duplicate(false) as BunkerRoomDef
		wing.room = original.room.duplicate(false) as RoomDef
		wing.room.piles = []
		wing.origin = Vector3(0, original.origin.y, -7)
		wing.size = Vector3(44, 4.8, 46)
		world.rooms.append(wing)
		_racks(wing)
	ids = definitions.keys()
	_shuffle(ids)
	assert(ids.size() == 4 * plan.patches.x * plan.patches.y * plan.per_patch)
	for floor_y: float in [0.0, -5.0]:
		for side: int in [-1, 1]:
			for row: int in plan.patches.y:
				for col: int in plan.patches.x:
					_scatter(floor_y, side, Vector2i(col, row))
	var issues: PackedStringArray = BunkerValidator.validate(world)
	if not issues.is_empty() or not ids.is_empty():
		printerr(issues)
		quit(1)
		return
	var error: Error = ResourceSaver.save(world, "res://data/bunker/open.res", ResourceSaver.FLAG_COMPRESS)
	print("OPEN_HALL_BUILD ", error_string(error), " items=", definitions.size())
	quit(int(error != OK))

func _racks(wing: BunkerRoomDef) -> void:
	var facing: Basis = plan.face(wing.room.id)
	var center: Vector3 = plan.center(wing)
	var cursor: float = 0.0
	var upper: bool = false
	wing.shelf_poses = []
	for section: ShelfSectionDef in wing.room.sections:
		var wide: bool = section.grid_size.x > 8
		var width: float = section.grid_size.x * section.cell_size.x
		var high: bool = upper and not wide
		if high:
			cursor -= width + 0.22
		var local: Vector3 = Vector3(cursor, 1.97 if high else 0.16, 0)
		wing.shelf_poses.append(Transform3D(facing, local))
		cursor += width + 0.22
		upper = not high and not wide
	for i: int in wing.shelf_poses.size():
		var pose: Transform3D = wing.shelf_poses[i]
		pose.origin = center - wing.origin + facing * (pose.origin - Vector3.RIGHT * (cursor - 0.22) * 0.5)
		wing.shelf_poses[i] = pose
	var end: float = -1.0 if wing.room.id == &"pantry" else 1.0
	world.chute_positions[String(wing.room.id)] = center + facing * Vector3(end * (cursor * 0.5 + 0.65), 0, 0.35)

func _shuffle(values: Array[int]) -> void:
	for i: int in range(values.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var temp: int = values[i]
		values[i] = values[j]
		values[j] = temp

func _scatter(y: float, side: int, grid: Vector2i) -> void:
	var area: Vector2 = plan.field.size / Vector2(plan.patches)
	var step: Vector2 = area / Vector2(plan.cells)
	var point: Vector2 = plan.field.position + (Vector2(grid) + Vector2.ONE * 0.5) * area
	var origin: Vector3 = Vector3(point.x * side, y, point.y)
	var wing: BunkerRoomDef = plan.nearest(world.rooms, origin)
	var placement: PilePlacement = PilePlacement.new()
	placement.transform.origin = origin - wing.origin
	var pile: PileData = PileData.new()
	placement.data = pile
	pile.pile_id = StringName("field_%d_%d_%d_%d" % [int(y), side, grid.x, grid.y])
	pile.seed_value = plan.seed_value
	pile.engine_version = Engine.get_version_info().string
	var cells: Array[int] = []
	for cell: int in plan.cells.x * plan.cells.y:
		cells.append(cell)
	_shuffle(cells)
	for i: int in plan.per_patch:
		var slot: int = cells[i]
		var offset: Vector2 = Vector2(slot % plan.cells.x, floorf(float(slot) / plan.cells.x)) + Vector2.ONE * 0.5
		offset = offset * step - area * 0.5
		var id: int = ids.pop_back()
		var item: ItemDef = definitions[id]
		var rotation: Basis = Basis(Vector3.UP, rng.randf_range(-PI, PI))
		if rng.randf() < 0.42:
			rotation *= Basis(Vector3.RIGHT, PI * 0.5)
		var size: Vector3 = (Transform3D(rotation, Vector3.ZERO) * AABB(-item.slot_footprint * 0.5, item.slot_footprint)).size
		assert(size.x < step.x and size.z < step.y)
		var jitter: Vector2 = (step - Vector2(size.x, size.z)) * 0.47
		offset += Vector2(rng.randf_range(-jitter.x, jitter.x), rng.randf_range(-jitter.y, jitter.y))
		if not pile.items.has(item):
			pile.items.append(item)
		pile.ids.append(id)
		pile.types.append(pile.items.find(item))
		pile.poses.append(Transform3D(rotation, Vector3(offset.x, size.y * 0.5 + 0.001, offset.y)))
	wing.room.piles.append(placement)
