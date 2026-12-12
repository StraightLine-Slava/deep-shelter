class_name ProximityScan
extends RefCounted
## Incremental nearest-K query. A bounded max heap avoids sorting thousands of IDs.

var complete: bool = true
var center: Vector3
var revision: int = -1
var _spatial: SpatialHash
var _radius_squared: float
var _capacity: int
var _cells: Array[Vector3i] = []
var _cell_cursor: int = 0
var _entries: Array[int] = []
var _entry_cursor: int = 0
var _ids: Array[int] = []
var _distances: Array[float] = []
var matched: int = 0
var _seen: Dictionary[int, bool] = {}

func begin(spatial: SpatialHash, point: Vector3, radius: float, capacity: int) -> void:
	_spatial = spatial
	center = point
	revision = spatial.revision
	_radius_squared = radius * radius
	_capacity = capacity
	_cells.clear()
	_entries.clear()
	_ids.clear()
	_distances.clear()
	_cell_cursor = 0
	_entry_cursor = 0
	matched = 0
	_seen.clear()
	# Cell count scales with occupied space, not the item count or empty volume.
	for key: Vector3i in spatial.cells:
		var low: Vector3 = Vector3(key) * spatial.cell_size
		var nearest: Vector3 = point.clamp(low, low + Vector3.ONE * spatial.cell_size)
		if nearest.distance_squared_to(point) <= _radius_squared:
			_cells.append(key)
	complete = _cells.is_empty()

func step(entry_budget: int, cell_budget: int = 32) -> void:
	var visited: int = 0
	var cells_visited: int = 0
	while visited < entry_budget and not complete:
		if _entry_cursor >= _entries.size():
			if _cell_cursor >= _cells.size():
				complete = true
				break
			if cells_visited >= cell_budget:
				break
			var key: Vector3i = _cells[_cell_cursor]
			_cell_cursor += 1
			cells_visited += 1
			_entries.clear()
			if _spatial.cells.has(key):
				_entries.assign(_spatial.cells[key].keys())
			_entry_cursor = 0
			continue
		var id: int = _entries[_entry_cursor]
		_entry_cursor += 1
		visited += 1
		if not _spatial.positions.has(id) or _seen.has(id):
			continue
		_seen[id] = true
		var distance: float = _spatial.positions[id].distance_squared_to(center)
		if distance <= _radius_squared:
			matched += 1
			_offer(id, distance)

func nearest_ids() -> Array[int]:
	return _ids.duplicate()

func _offer(id: int, distance: float) -> void:
	if _ids.size() < _capacity:
		_ids.append(id)
		_distances.append(distance)
		var index: int = _ids.size() - 1
		while index > 0:
			var parent: int = (index - 1) >> 1
			if _distances[parent] >= _distances[index]:
				break
			_swap(index, parent)
			index = parent
	elif distance < _distances[0]:
		_ids[0] = id
		_distances[0] = distance
		var index: int = 0
		while index * 2 + 1 < _ids.size():
			var largest: int = index * 2 + 1
			if largest + 1 < _ids.size() and _distances[largest + 1] > _distances[largest]:
				largest += 1
			if _distances[index] >= _distances[largest]:
				break
			_swap(index, largest)
			index = largest

func _swap(a: int, b: int) -> void:
	var id: int = _ids[a]
	var distance: float = _distances[a]
	_ids[a] = _ids[b]
	_distances[a] = _distances[b]
	_ids[b] = id
	_distances[b] = distance
