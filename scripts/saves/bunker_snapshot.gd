class_name BunkerSnapshot
extends RefCounted
## Detached primitive data only. Commit ownership precedes flight animations.
static func vector(value: Vector3) -> Array[float]:
	return [value.x, value.y, value.z]

static func pose(value: Transform3D) -> Array[float]:
	return vector(value.origin) + vector(value.basis.x) + vector(value.basis.y) + vector(value.basis.z)

static func stages(session: BunkerSession) -> Dictionary:
	var result: Dictionary = {}
	for key: StringName in session.rooms:
		var view: OrganizingSession = session.rooms[key]
		result[String(key)] = session.room_defs[key].room.restoration.stage_for(float(view.placed_count) / view.instances.size())
	return result

static func capture(room: BunkerRoom) -> Dictionary:
	var model: OrganizingSession = room.model
	var progress: ProgressionState = room.progression
	var removed: Dictionary = {}
	var moved: Dictionary = {}
	var loose: Dictionary = {}
	for placement: PilePlacement in room.definition.piles:
		var pile: PileData = placement.data
		var mask: PackedByteArray = PackedByteArray()
		mask.resize((pile.ids.size() + 7) >> 3)
		for index: int in range(pile.ids.size()):
			var id: int = pile.ids[index]
			var record: PileRecord = room.piles.records.get(id)
			if record == null or record.pile_id != pile.pile_id:
				mask[index >> 3] |= 1 << (index & 7)
				if record != null:
					var state: Dictionary = {"pose":pose(record.pose)}
					if record.body != null:
						state = {"pose":pose(record.body.global_transform),"linear":vector(record.body.linear_velocity),"angular":vector(record.body.angular_velocity)}
					loose[str(id)] = state
			elif record.pose != placement.transform * pile.poses[index]:
				moved[str(id)] = pose(record.pose)
		removed[String(pile.pile_id)] = mask.hex_encode()
	var sections: Dictionary = {}
	for key: StringName in model.sections:
		var section: SectionState = model.sections[key]
		if not section.instances.is_empty():
			sections[String(key)] = {"ids":section.instances.duplicate(),"counts":section.counts.duplicate()}
	var storage: Dictionary = {}
	for key: StringName in model.storage:
		if key != &"archive" and not model.storage[key].ids.is_empty():
			storage[String(key)] = model.storage[key].ids.duplicate()
	var built: Array[String] = []
	for key: StringName in room._chutes:
		if room._chutes[key].visible:
			built.append(String(key))
	var utilities: Dictionary = {}
	for key: StringName in [&"cart", &"scanner", &"chute"]:
		utilities[String(key)] = progress.stats.get(key, 0)
	return {
		"version":SaveFile.VERSION, "content":room.content_id(),
		"play_ms":roundi(GameState.session.playtime_seconds * 1000.0),
		"removed":removed, "moved":moved, "loose":loose, "sections":sections,
		"inventory":model.inventory.duplicate(), "storage":storage, "archive":model.storage[&"archive"].ids.duplicate(),
		"stars":progress.stars, "grant":progress.test_grant, "upgrades":progress.levels.duplicate(),
		"utilities":utilities, "stages":stages(room.bunker), "ended":room.bunker.ended,
		"player":vector(room.player.position), "yaw":room.player.rotation.y, "pitch":room.player.camera.rotation.x,
		"crouched":room.player._height < room.player.tuning.standing_height,
		"cart":pose(room.props.cart.transform), "pushing":room.props.pushing, "built":built,
		"radio":room._radio_choice, "lamps":room._lamp_choice, "poster":room.props.poster.visible,
		"cat":room.props.cat.visible, "flashlight":room.props.flashlight.visible,
		"scanner":room.scanner_remaining, "cooldown":room.scanner_cooldown
	}
