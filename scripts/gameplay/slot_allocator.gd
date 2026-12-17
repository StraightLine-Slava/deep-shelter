class_name SlotAllocator
extends RefCounted

## Canonical layout: lexical type order; front row then depth then height.
## Positions are section-local, +X right, +Y up, -Z into the shelf.
static func plan(section: ShelfSectionDef, counts: Dictionary[StringName, int], definitions: Dictionary[StringName, ItemDef]) -> SlotLayout:
	var result: SlotLayout = SlotLayout.new()
	if not section.validate().is_empty():
		result.error = &"INVALID_SECTION"
		return result
	var ids: Array[StringName] = counts.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var occupied: Dictionary[Vector3i, bool] = {}
	for id: StringName in ids:
		var item: ItemDef = definitions.get(id)
		if item == null or counts[id] < 0:
			result.error = &"INVALID_CONTENT"
			return result
		if counts[id] > section.capacity():
			result.error = &"SHELF_FULL"
			return result
		if not section.accepts(item):
			result.error = &"WRONG_CATEGORY"
			return result
		# Within one type the span is constant and occupancy only grows. Earlier
		# rejected cells cannot become valid, so resume after the previous slot.
		var previous: Vector3i = Vector3i(-1, 0, 0)
		for ordinal: int in range(counts[id]):
			var angle: float = deg_to_rad(section.lean_degrees) if section.fill_pattern == ShelfSectionDef.FillPattern.LEANING_BOOKS and ordinal == counts[id] - 1 else 0.0
			var rotation: Basis = Basis(Vector3.FORWARD, angle)
			var conservative: Vector3 = _rotated_size(item.slot_footprint, deg_to_rad(section.lean_degrees)) if section.fill_pattern == ShelfSectionDef.FillPattern.LEANING_BOOKS else item.slot_footprint
			if not conservative.is_finite() or conservative.x <= 0.0 or conservative.y <= 0.0 or conservative.z <= 0.0:
				result.error = &"INVALID_FOOTPRINT"
				return result
			var section_size: Vector3 = Vector3(section.grid_size) * section.cell_size
			if conservative.x > section_size.x + 0.00001 or conservative.y > section_size.y + 0.00001 or conservative.z > section_size.z + 0.00001:
				result.error = &"SHELF_FULL"
				return result
			var span: Vector3i = Vector3i(ceili(conservative.x / section.cell_size.x - 0.00001), ceili(conservative.y / section.cell_size.y - 0.00001), ceili(conservative.z / section.cell_size.z - 0.00001))
			span = span.max(Vector3i.ONE)
			var cell: Vector3i = _find_cell(section, span, occupied, previous)
			if cell.x < 0:
				result.error = &"SHELF_FULL"
				return result
			previous = cell
			var slot: SlotPlacement = SlotPlacement.new()
			slot.item_id = id
			slot.ordinal = ordinal
			slot.cell = cell
			slot.span = span
			var size: Vector3 = _rotated_size(item.slot_footprint, angle)
			var taper: float = float(cell.y) * 0.5 if section.fill_pattern == ShelfSectionDef.FillPattern.STACKED else 0.0
			var center: Vector3 = Vector3((float(cell.x) + float(span.x) * 0.5 + taper) * section.cell_size.x, float(cell.y) * section.cell_size.y + size.y * 0.5, -(float(cell.z) + float(span.z) * 0.5) * section.cell_size.z)
			if section.fill_pattern == ShelfSectionDef.FillPattern.HANGING_HOOKS:
				center.y = float(cell.y + span.y) * section.cell_size.y - size.y * 0.5
			if section.fill_pattern == ShelfSectionDef.FillPattern.CRATE_BIN:
				var base: float = 0.0
				for existing: SlotPlacement in result.slots:
					if center.x + size.x * 0.5 > existing.bounds.position.x + 0.00001 and center.x - size.x * 0.5 < existing.bounds.end.x - 0.00001 and center.z + size.z * 0.5 > existing.bounds.position.z + 0.00001 and center.z - size.z * 0.5 < existing.bounds.end.z - 0.00001:
						base = maxf(base, existing.bounds.end.y)
				center.y = base + size.y * 0.5
				if base + size.y > section_size.y + 0.00001:
					result.error = &"SHELF_FULL"
					return result
			slot.transform = Transform3D(rotation, center)
			slot.bounds = AABB(center - size * 0.5, size)
			result.slots.append(slot)
			for x: int in range(span.x):
				for y: int in range(span.y):
					for z: int in range(span.z):
						occupied[cell + Vector3i(x, y, z)] = true
	result.occupied_cells = occupied.size()
	return result

static func _rotated_size(size: Vector3, angle: float) -> Vector3:
	return Vector3(absf(cos(angle)) * size.x + absf(sin(angle)) * size.y, absf(sin(angle)) * size.x + absf(cos(angle)) * size.y, size.z)

static func _find_cell(section: ShelfSectionDef, span: Vector3i, occupied: Dictionary[Vector3i, bool], previous: Vector3i) -> Vector3i:
	if section.fill_pattern == ShelfSectionDef.FillPattern.CRATE_BIN:
		return _find_crate_cell(section, span, occupied, previous)
	for y: int in range(previous.y, section.grid_size.y - span.y + 1):
		var start_z: int = previous.z if y == previous.y else 0
		for z: int in range(start_z, section.grid_size.z - span.z + 1):
			var start_x: int = previous.x + 1 if y == previous.y and z == previous.z else 0
			for x: int in range(start_x, section.row_width(y + span.y - 1) - span.x + 1):
				var free: bool = true
				for dx: int in range(span.x):
					for dy: int in range(span.y):
						for dz: int in range(span.z):
							if occupied.has(Vector3i(x + dx, y + dy, z + dz)):
								free = false
				if free:
					return Vector3i(x, y, z)
	return Vector3i(-1, -1, -1)

static func _find_crate_cell(section: ShelfSectionDef, span: Vector3i, occupied: Dictionary[Vector3i, bool], previous: Vector3i) -> Vector3i:
	# Each column fills bottom-to-top before the next column; all slots remain
	# axis aligned and reserve the complete footprint, including larger items.
	var start: int = 0 if previous.x < 0 else previous.y + section.grid_size.y * (previous.x + section.grid_size.x * previous.z) + 1
	for index: int in range(start, section.capacity()):
		var column: int = floori(float(index) / float(section.grid_size.y))
		var cell: Vector3i = Vector3i(column % section.grid_size.x, index % section.grid_size.y, floori(float(column) / float(section.grid_size.x)))
		if cell.x + span.x > section.grid_size.x or cell.y + span.y > section.grid_size.y or cell.z + span.z > section.grid_size.z:
			continue
		var free: bool = true
		for x: int in range(span.x):
			for y: int in range(span.y):
				for z: int in range(span.z):
					if occupied.has(cell + Vector3i(x, y, z)):
						free = false
		if free:
			return cell
	return Vector3i(-1, -1, -1)
