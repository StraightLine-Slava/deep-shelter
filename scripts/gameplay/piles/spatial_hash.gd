class_name SpatialHash
extends RefCounted

var cell_size: float = 1.0
var cells: Dictionary[Vector3i, Dictionary] = {}
var locations: Dictionary[int, Vector3i] = {}
var positions: Dictionary[int, Vector3] = {}
var revision: int = 0

func _init(size: float = 1.0) -> void:
	cell_size = maxf(size, 0.01)

func cell(point: Vector3) -> Vector3i:
	return Vector3i((point / cell_size).floor())

func put(id: int, point: Vector3) -> void:
	revision += 1
	var key: Vector3i = cell(point)
	if locations.has(id) and locations[id] != key:
		remove(id)
	if not cells.has(key):
		cells[key] = {}
	cells[key][id] = true
	locations[id] = key
	positions[id] = point

func remove(id: int) -> void:
	if not locations.has(id):
		return
	revision += 1
	var key: Vector3i = locations[id]
	cells[key].erase(id)
	if cells[key].is_empty():
		cells.erase(key)
	locations.erase(id)
	positions.erase(id)

func query(center: Vector3, radius: float) -> Array[int]:
	var result: Array[int] = []
	var low: Vector3i = cell(center - Vector3.ONE * radius)
	var high: Vector3i = cell(center + Vector3.ONE * radius)
	var squared: float = radius * radius
	for x: int in range(low.x, high.x + 1):
		for y: int in range(low.y, high.y + 1):
			for z: int in range(low.z, high.z + 1):
				var key: Vector3i = Vector3i(x, y, z)
				if cells.has(key):
					for id: int in cells[key]:
						if positions[id].distance_squared_to(center) <= squared:
							result.append(id)
	return result
