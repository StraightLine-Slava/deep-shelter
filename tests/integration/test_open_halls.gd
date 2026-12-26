extends GutTest

func test_even_floor_coverage_and_free_central_aisle() -> void:
	var world: BunkerDef = load("res://data/bunker/open.res") as BunkerDef
	assert_true(BunkerValidator.validate(world).is_empty())
	var plan: OpenHallPlan = world.halls
	var counts: Array[int] = [0, 0]
	var deliveries: Array[int] = [0, 0]
	var used: Dictionary[Vector3i, bool] = {}
	var floors: Dictionary[StringName, int] = {}
	for wing: BunkerRoomDef in world.rooms:
		floors[wing.room.id] = wing.floor_index
	var valid: bool = true
	var step: Vector2 = plan.field.size / Vector2(plan.patches * plan.cells)
	for wing: BunkerRoomDef in world.rooms:
		for packet: PilePlacement in wing.room.piles:
			var pile: PileData = packet.data
			assert_eq(pile.ids.size(), plan.per_patch)
			for index: int in pile.ids.size():
				var pose: Transform3D = packet.transform * pile.poses[index]
				pose.origin += wing.origin
				var item: ItemDef = pile.items[pile.types[index]]
				var box: AABB = pose * AABB(-item.slot_footprint * 0.5, item.slot_footprint)
				var point: Vector2 = Vector2(absf(pose.origin.x), pose.origin.z)
				var cell: Vector2i = Vector2i(((point - plan.field.position) / step).floor())
				var key: Vector3i = Vector3i(signi(int(pose.origin.x)) * (cell.x + 1), wing.floor_index, cell.y)
				var rect: Rect2 = Rect2(plan.field.position + Vector2(cell) * step, step)
				var extent: Vector2 = Vector2(box.size.x, box.size.z)
				valid = valid and not used.has(key) and plan.field.has_point(point) and rect.encloses(Rect2(point - extent * .5, extent))
				valid = valid and absf(box.position.y - wing.origin.y) < .003
				used[key] = true
				counts[wing.floor_index] += 1
				if not item.is_collectible and item.lore == null and floors[world.destinations[item.category.id]] != wing.floor_index:
					deliveries[wing.floor_index] += 1
	assert_true(valid, "One item per cell with a floor contact and clear central aisle")
	assert_eq(counts, [4452, 4452])
	assert_gt(deliveries[0], 1000)
	assert_gt(deliveries[1], 1000)
	print("OPEN_HALL_COUNTS ", counts, " opposite_floor=", deliveries)

func test_guide_walks_around_rails_and_stays_on_the_staircase() -> void:
	var plan: OpenHallPlan = load("res://data/bunker/halls.tres") as OpenHallPlan
	var upstairs: Vector3 = Vector3(20, 0, 2)
	var downstairs: Vector3 = Vector3(-20, -5, 3)
	assert_almost_eq(plan.waypoint(Vector3(0, -5, -14), upstairs, true).z, 9.6, .001)
	assert_almost_eq(plan.waypoint(Vector3(0, -1, 4), upstairs, true).z, 9.6, .001)
	assert_almost_eq(plan.waypoint(Vector3(0, -4, -8), downstairs, false).z, -13.6, .001)
	for start: Vector3 in [Vector3(0, 0, -21), Vector3(-12, 0, -3), Vector3(15, -5, -6), Vector3(0, -5, 12)]:
		for goal: Vector3 in [upstairs, downstairs]:
			var point: Vector3 = start
			for i: int in 5:
				var next: Vector3 = plan.waypoint(point, goal, goal.y == 0)
				if next.x == 0 and absf(point.x) < .95 and point.y != goal.y:
					break
				assert_null(OpenHallPlan.BARRIER.intersects_segment(point, next))
				point = next
				if point == goal:
					break
			assert_true(point == goal or (point.x == 0 and point.y != goal.y))
