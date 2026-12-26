class_name BunkerRestore
extends RefCounted
## Stage a new domain model. No node or autoload changes until every invariant passes.
var model: BunkerOrganizingSession
var session: BunkerSession
var progress: ProgressionState
var _remaining: Dictionary[int, bool] = {}
var _removed: Dictionary[int, bool] = {}
var _moved: Dictionary[int, Transform3D] = {}
var _loose: Dictionary[int, Transform3D] = {}

static func _number(value: Variant, limit: float = 10000.0) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and absf(float(value)) <= limit

static func _vector(data: Variant, size: int = 3) -> bool:
	if not data is Array or data.size() != size:
		return false
	for component: Variant in data:
		if not _number(component):
			return false
	return true

static func _vec(data: Array, offset: int = 0) -> Vector3:
	return Vector3(data[offset], data[offset + 1], data[offset + 2])

static func _pose(data: Array) -> Transform3D:
	return Transform3D(Basis(_vec(data, 3), _vec(data, 6), _vec(data, 9)), _vec(data))

static func _valid_pose(data: Variant) -> bool:
	if not _vector(data, 12):
		return false
	var basis: Basis = _pose(data).basis
	return is_equal_approx(basis.determinant(), 1.0) and basis.is_equal_approx(basis.orthonormalized())

func restore(room: BunkerRoom, data: Dictionary) -> bool:
	if not validate(room, data):
		return false
	_commit(room, data)
	return true

func validate(room: BunkerRoom, data: Dictionary) -> bool:
	if not room.initialized or room.piles.records.size() != room.model.instances.size():
		return false
	if data.get("version") != SaveFile.VERSION or data.get("content") != room.content_id():
		return false
	for key: String in ["removed", "moved", "loose", "sections", "storage", "upgrades", "utilities", "stages"]:
		if not data.get(key) is Dictionary:
			return false
	for key: String in ["inventory", "archive", "built"]:
		if not data.get(key) is Array:
			return false
	for key: String in ["ended", "pushing", "crouched", "poster", "cat", "flashlight"]:
		if not data.get(key) is bool:
			return false
	if not SaveFile.whole(data.get("play_ms"), 9007199254740991) or not SaveFile.whole(data.get("stars")):
		return false
	if not _vector(data.get("player")) or not _number(data.get("yaw")) or not _number(data.get("pitch"), PI / 2) or not _valid_pose(data.get("cart")):
		return false
	if not _number(data.get("scanner"), room.progression_tuning.scanner_duration) or not _number(data.get("cooldown"), room.progression_tuning.scanner_cooldown) or data.scanner < 0 or data.cooldown < 0:
		return false
	_remaining.clear()
	_removed.clear()
	_loose.clear()
	_moved.clear()
	model = BunkerOrganizingSession.new(room.tuning.carry_capacity)
	model.instances = room.model.instances.duplicate()
	model.definitions = room.model.definitions
	for id: int in model.instances:
		model.world[id] = true
	for section: ShelfSectionDef in room.definition.sections:
		if not model.register_section(section):
			return false
	session = BunkerSession.new()
	if not session.configure(model, room.bunker_definition.rooms, room.bunker_definition.progression_catalog, room.bunker_definition.destinations).is_empty():
		return false
	progress = session.progression
	if not _piles(room, data) or not _sections(data) or not _economy(room, data) or not _containers(room, data):
		return false
	if not _remaining.is_empty() or model.conserved_count() != model.instances.size():
		return false
	if data.ended and not session.enter_daylight():
		return false
	return true

func _piles(room: BunkerRoom, data: Dictionary) -> bool:
	if data.removed.size() != room.definition.piles.size():
		return false
	for placement: PilePlacement in room.definition.piles:
		var pile: PileData = placement.data
		var hex: Variant = data.removed.get(String(pile.pile_id))
		if not hex is String or hex.length() != ((pile.ids.size() + 7) >> 3) * 2 or not hex.is_valid_hex_number(false):
			return false
		var mask: PackedByteArray = hex.hex_decode()
		if mask.hex_encode() != hex:
			return false
		for index: int in range(mask.size() * 8):
			if (mask[index >> 3] & (1 << (index & 7))) == 0:
				continue
			if index >= pile.ids.size():
				return false
			var id: int = pile.ids[index]
			_removed[id] = true
			_remaining[id] = true
			if not session.optional_ids.has(id):
				# Every relocated supply was picked up at least once, even if dropped.
				model.inventory.append(id)
				session.record_pickup(id)
				model.inventory.clear()
	for key: String in data.moved:
		var id: int = key.to_int()
		if key != str(id) or not model.instances.has(id) or _removed.has(id) or not _valid_pose(data.moved[key]):
			return false
		_moved[id] = _pose(data.moved[key])
	var moving: int = 0
	for key: String in data.loose:
		var id: int = key.to_int()
		var drop: Variant = data.loose[key]
		if key != str(id) or not _claim(id) or not drop is Dictionary or not _valid_pose(drop.get("pose")):
			return false
		if drop.has("linear") or drop.has("angular"):
			if not _vector(drop.get("linear")) or not _vector(drop.get("angular")):
				return false
			moving += 1
		_loose[id] = _pose(drop.pose)
	return moving <= room.piles.available_loose()

func _claim(value: Variant) -> bool:
	return SaveFile.whole(value, 9007199254740991) and model.item_rooms.has(int(value)) and _remaining.erase(int(value))

func _sections(data: Dictionary) -> bool:
	for key: String in data.sections:
		var section: StringName = StringName(key)
		var entry: Variant = data.sections[key]
		if not model.sections.has(section) or not entry is Dictionary or not entry.get("ids") is Array or not entry.get("counts") is Dictionary:
			return false
		var state: SectionState = model.sections[section]
		if entry.ids.is_empty() or entry.ids.size() > state.definition.capacity():
			return false
		for value: Variant in entry.ids:
			if not _claim(value) or model.item_rooms[int(value)] != model.section_rooms[section]:
				return false
			var id: int = int(value)
			var item: StringName = model.instances[id]
			state.instances.append(id)
			model.world.erase(id)
			state.counts[item] = state.counts.get(item, 0) + 1
		if state.counts.size() != entry.counts.size():
			return false
		for item: StringName in state.counts:
			if entry.counts.get(String(item)) != state.counts[item]:
				return false
		state.layout = SlotAllocator.plan(state.definition, state.counts, model.definitions)
		if not state.layout.is_valid():
			return false
		state.complete = state.layout.occupied_cells == state.definition.capacity()
		model.placed_count += state.instances.size()
		model.completed_sections += int(state.complete)
		for id: int in state.instances:
			if not session.record_placement(section, id):
				return false
	var expected: Dictionary = BunkerSnapshot.stages(session)
	if expected.size() != data.stages.size():
		return false
	for key: String in expected:
		if data.stages.get(key) != expected[key]:
			return false
	return true

func _economy(room: BunkerRoom, data: Dictionary) -> bool:
	if not SaveFile.whole(data.get("grant")) or (data.grant != 0 and data.grant != room.progression_tuning.test_budget):
		return false
	progress.grant_test_budget(int(data.grant))
	var wanted: Dictionary = data.upgrades.duplicate()
	while not wanted.is_empty():
		var previous: int = wanted.size()
		for key: String in wanted.keys():
			var id: StringName = StringName(key)
			var upgrade: UpgradeDef = progress.upgrade_definition(id)
			if upgrade == null or not SaveFile.whole(wanted[key], upgrade.levels.size()) or wanted[key] == 0:
				return false
			if progress.purchase_error(id, 0) == &"UPGRADE_PREREQUISITE":
				continue
			for level: int in range(int(wanted[key])):
				if not progress.purchase(id, level).is_empty():
					return false
			wanted.erase(key)
		if previous == wanted.size():
			return false
	for id: StringName in [&"cart", &"scanner", &"chute"]:
		var count: Variant = data.utilities.get(String(id))
		if not SaveFile.whole(count) or (count > 0 and progress.level(id) == 0):
			return false
		progress.record_utility(id, int(count))
	for id: StringName in [&"radio", &"lamps"]:
		if not SaveFile.whole(data.get(String(id)), progress.level(id)):
			return false
	for key: String in ["cat", "poster"]:
		if data[key] and progress.level(StringName(key)) == 0:
			return false
	if data.pushing and progress.level(&"cart") == 0:
		return false
	if (data.scanner > 0 or data.cooldown > 0) and progress.level(&"scanner") == 0:
		return false
	return progress.stars == int(data.stars)

func _containers(room: BunkerRoom, data: Dictionary) -> bool:
	for value: Variant in data.archive:
		if not SaveFile.whole(value, 9007199254740991) or not _remaining.erase(int(value)) or not session.discover_optional(int(value)):
			return false
	model.mixed_carry = progress.level(&"mixed") > 0
	if progress.level(&"capacity") > 0:
		model.carry_capacity = int(progress.effect(&"capacity").amount)
	for value: Variant in data.inventory:
		if not _claim(value) or not model.pickup(int(value)).succeeded():
			return false
	for key: StringName in room.model.storage:
		if key != &"archive":
			model.register_storage(key, room.model.storage[key].capacity)
	var allowed: Dictionary[StringName, bool] = {}
	if progress.level(&"cart") > 0:
		model.storage[&"cart"].capacity = int(progress.effect(&"cart").amount)
		allowed[&"cart"] = true
	for value: Variant in data.built:
		if not value is String or not room._chutes.has(StringName(value)) or progress.level(&"chute") == 0:
			return false
		var key: StringName = StringName("chute_" + value)
		if allowed.has(key):
			return false
		allowed[key] = true
	for key: String in data.storage:
		if not allowed.has(StringName(key)) or not data.storage[key] is Array:
			return false
		var container: ItemStorage = model.storage[StringName(key)]
		if data.storage[key].size() > container.capacity:
			return false
		for value: Variant in data.storage[key]:
			if not _claim(value):
				return false
			container.ids.append(int(value))
			model.world.erase(int(value))
	return true

func _commit(room: BunkerRoom, data: Dictionary) -> void:
	room.model = model
	room.bunker = session
	room.progression = progress
	room.panel.state = progress
	for id: int in _removed:
		room.piles.remove_baked(id)
	for id: int in _moved:
		room.piles._move(_moved[id], id)
	for id: int in _loose:
		var item: ItemDef = model.definitions[model.instances[id]]
		var drop: Dictionary = data.loose[str(id)]
		if drop.has("linear"):
			room.piles.drop(id, item, _loose[id])
			var body: WorldItem = room.piles.records[id].body
			body.linear_velocity = _vec(drop.linear)
			body.angular_velocity = _vec(drop.angular)
		else:
			room.piles.add_static(id, item, _loose[id])
	for key: StringName in model.sections:
		if not model.sections[key].instances.is_empty():
			room.shelves[key].refresh(model.sections[key], model)
	room.player.position = _vec(data.player)
	room.player.rotation.y = float(data.yaw)
	room.player.camera.rotation.x = float(data.pitch)
	if data.crouched:
		room.player._set_height(room.player.tuning.crouch_height)
	room.apply_upgrades()
	room.props.cart.transform = _pose(data.cart)
	room.props.pushing = data.pushing
	room.props.poster.visible = data.poster
	room.props.cat.visible = data.cat
	room.props.flashlight.visible = data.flashlight
	room._radio_choice = int(data.radio)
	room._lamp_choice = int(data.lamps)
	room._apply_radio()
	room._apply_lamp_theme()
	for key: String in data.built:
		room._select_chute(StringName(key))
		room.props.build_chute()
		for shelf: ShelfView in room._chute_shelves():
			room.props.connect_pipe(shelf.target_point())
		room._refresh_hud()
	room._select_chute(room.bunker_definition.living_room)
	if data.scanner > 0:
		room._scan_nearby()
	room.scanner_remaining = float(data.scanner)
	room.scanner_cooldown = float(data.cooldown)
	if session.vault_unlocked():
		room._vault_open = true
		(room.get_node("Kit/Vault/VaultDoor") as Node3D).position.x = 3.3
		(room.get_node("Kit/Vault/VaultLabel") as Label3D).text = room.tr("VAULT_OPEN")
	if session.ended:
		room._ending.text = room.tr("DAYLIGHT_ENDING")
		room._show_morning(room.player.position.z <= room.bunker_definition.daylight_position.z + 2.0)
	GameState.session.playtime_seconds = float(data.play_ms) / 1000.0
	GameState.session.placed_items = model.placed_count
	GameState.session.completed_sections = model.completed_sections
	room._update_room_context()
	room._update_cabinet()
	room._refresh_hud()
	for atmosphere: RoomAtmosphere in room.atmospheres.values():
		atmosphere.force_stage(-1, true)
