class_name OpenHallPlan
extends Resource
## Bank center X/Z and inward yaw in degrees. The room ID remains the reward key.
@export var banks: Dictionary[StringName, Vector3] = {}
@export var seed_value: int
@export var field: Rect2
@export var patches: Vector2i
@export var cells: Vector2i
@export var per_patch: int
@export var terminal: Vector3
@export var cart: Vector3
@export var cabinet: Vector3
@export var readers: Vector3
@export var start: Vector3

func face(id: StringName) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(banks[id].z))

func center(wing: BunkerRoomDef) -> Vector3:
	var bank: Vector3 = banks[wing.room.id]
	return Vector3(bank.x, wing.origin.y, bank.y)

func nearest(wings: Array[BunkerRoomDef], point: Vector3) -> BunkerRoomDef:
	var best: BunkerRoomDef
	var distance: float = INF
	for wing: BunkerRoomDef in wings:
		if absf(point.y - wing.origin.y) > 2.5:
			continue
		var offset: Vector3 = face(wing.room.id).inverse() * (point - center(wing))
		var score: float = Vector2(maxf(0.0, absf(offset.x) - 1.45 * wing.shelf_groups.size()), offset.z).length_squared()
		if score < distance:
			distance = score
			best = wing
	return best

static func bank_key(wing: BunkerRoomDef) -> StringName:
	return &"HALLS_BENCH" if wing.room.id == &"workshop" else wing.room.sections[0].accepted_category.name_key

## Route around the stair rectangle. A shortest detour uses at most two corners.
const BARRIER: AABB = AABB(Vector3(-2.06, -10, -12.23), Vector3(4.12, 20, 20.46))
const CORNERS: Array[Vector3] = [Vector3(-2.55, 0, -13.6), Vector3(2.55, 0, -13.6), Vector3(-2.55, 0, 9.6), Vector3(2.55, 0, 9.6)]

func waypoint(start_point: Vector3, goal: Vector3, upper: bool) -> Vector3:
	var entry: float = -13.6 if upper else 9.6
	var exit_z: float = 9.6 if upper else -13.6
	var crossing: bool = (start_point.y < -2.5) == upper
	var on_flight: bool = absf(start_point.x) < 1.78 and start_point.z >= -12.15 and start_point.z <= 8.15
	if on_flight or (crossing and absf(start_point.x) < .95 and (start_point.z <= -12 if upper else start_point.z >= 8)):
		return Vector3(0, start_point.y, exit_z)
	var target: Vector3 = Vector3(0, start_point.y, entry) if crossing else goal
	var from_point: Vector3 = Vector3(start_point.x, 0, start_point.z)
	var end: Vector3 = Vector3(target.x, 0, target.z)
	if BARRIER.intersects_segment(from_point, end) == null:
		return target
	var best: float = INF
	var turn: Vector3 = target
	for a: Vector3 in CORNERS:
		if BARRIER.intersects_segment(from_point, a) != null:
			continue
		for b: Vector3 in CORNERS:
			if BARRIER.intersects_segment(b, end) != null or (a.x != b.x and a.z != b.z):
				continue
			# Once the second corner is visible, skip the first even on a distance tie.
			if a != b and BARRIER.intersects_segment(from_point, b) == null:
				continue
			var distance: float = from_point.distance_to(a) + a.distance_to(b) + b.distance_to(end)
			if distance < best:
				best = distance
				turn = a
	return turn
