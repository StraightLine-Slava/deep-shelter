extends Node
## Audit permanent obstructions. Movable supplies are considered cleared in turn.
var room: BunkerRoom
var query: PhysicsShapeQueryParameters3D
var failures: PackedStringArray = []
var stance: Dictionary[Vector3, bool] = {}

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	room = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
	add_child(room)
	if not room.initialized:
		get_tree().quit(1)
		return
	room.player.set_physics_process(false)
	room.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	query = PhysicsShapeQueryParameters3D.new()
	query.shape = room.player.collision.shape
	query.collision_mask = 1
	var devices: Dictionary[StringName, String] = {&"terminal":"CRT", &"logs":"LogReader", &"tapes":"TapePlayer"}
	for action: StringName in devices:
		var screen: Node3D = room.get_node("Kit/" + devices[action]) as Node3D
		var feet: Vector3 = screen.global_position + Vector3.BACK * 1.4
		feet.y = 0.01
		room.player.position = feet
		room.player.camera.look_at(screen.global_position)
		room._update_target(0.0)
		if room._utility_target != action or not _free(feet):
			failures.append("Blocked reader: " + action)
			continue
		room.interact()
		if not room.panel.visible or room.panel.mode != action:
			failures.append("Reader failed to open: " + action)
		room.close_panel()
	var checked: int = 0
	for data: BunkerRoomDef in room.bunker_definition.rooms:
		for section: ShelfSectionDef in data.room.sections:
			var shelf: ShelfView = room.shelves[section.id]
			if not _reachable(shelf.target_point(), data, shelf):
				failures.append("Blocked shelf: " + section.id)
		for id: int in data.instance_definitions():
			var item: PileRecord = room.piles.records[id]
			if not _reachable(item.global_position, data):
				failures.append("Blocked item %d in %s at %s" % [id, data.room.id, item.global_position])
			checked += 1
	if not failures.is_empty():
		printerr("ACCESS_FAILURES ", failures.size(), "\n", "\n".join(failures.slice(0, 20)))
	else:
		print("BUNKER_ACCESS_OK items=", checked, " shelves=", room.shelves.size(), " devices=", devices.size())
	room.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(int(not failures.is_empty()))

func _free(feet: Vector3) -> bool:
	if not stance.has(feet):
		query.transform = Transform3D(Basis.IDENTITY, feet + room.player.collision.position)
		stance[feet] = room.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
	return stance[feet]

func _reachable(target: Vector3, data: BunkerRoomDef, shelf: ShelfView = null) -> bool:
	var actor: PlayerTuning = room.player.tuning
	for radius: float in [1.25, 0.65, 1.95]:
		for step: int in range(12):
			var offset: Vector3 = Vector3.BACK.rotated(Vector3.UP, float(step) * TAU / 12.0) * radius
			var feet: Vector3 = target + offset
			feet.y = data.origin.y + 0.01
			if absf(feet.x - data.origin.x) > data.size.x * 0.5 - actor.radius or absf(feet.z - data.origin.z) > data.size.z * 0.5 - actor.radius or not _free(feet):
				continue
			var eye: Vector3 = feet + Vector3.UP * (actor.standing_height - actor.eye_offset)
			if eye.distance_to(target) > room.tuning.reach:
				continue
			var hit: Dictionary = room._ray(eye, target, 9)
			if shelf == null and hit.is_empty():
				return true
			if shelf != null and hit.get("collider") == shelf.target:
				return true
	return false
