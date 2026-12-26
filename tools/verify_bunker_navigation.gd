extends Node
## Actual CharacterBody movement through the authored hub, doors and stairs.
## Begin at the production spawn and carry the first targeted supply across both floors.
var room: BunkerRoom
var checkpoints: Array[Dictionary] = []
var failed: bool = false

var root: Window

func _ready() -> void:
	root = get_tree().root
	_run.call_deferred()

func _run() -> void:
	room = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
	root.add_child(room)
	if not room.initialized:
		get_tree().quit(1)
		return
	room.player.controls_enabled = true
	for frame: int in range(4):
		await get_tree().physics_frame
	await _walk(Vector3(2.15, 0, 24), "spawn-aisle")
	await _walk(Vector3(2.15, 0, 20.5), "first-pile")
	await _pick_supply()
	await _walk(Vector3(2.15, 0, 16.25), "airlock-aisle")
	await _walk(Vector3(0, 0, 16.25), "airlock-exit")
	await _walk(Vector3(0, 0, 11), "upper-landing")
	await _walk(Vector3(0, -5, -14), "stairs-down")
	await _walk(Vector3(-3.8, -5, -14), "lower-west")
	await _walk(Vector3(-3.8, -5, -20), "armory-junction")
	await _walk(Vector3(-11, -5, -20), "armory-door")
	await _walk(Vector3(-3.8, -5, -20), "armory-return")
	await _walk(Vector3(-3.8, -5, 0), "pantry-junction")
	await _walk(Vector3(-11, -5, 0), "pantry-door")
	await _walk(Vector3(-3.8, -5, 0), "pantry-return")
	# Cross the hub behind the stair foot, not through its solid treads.
	await _walk(Vector3(-3.8, -5, -15), "lower-cross-west")
	await _walk(Vector3(3.8, -5, -15), "lower-cross-east")
	await _walk(Vector3(3.8, -5, 0), "cold-junction")
	await _walk(Vector3(11, -5, 0), "cold-door")
	await _walk(Vector3(3.8, -5, 0), "cold-return")
	await _walk(Vector3(3.8, -5, -20), "generator-junction")
	await _walk(Vector3(11, -5, -20), "generator-door")
	await _walk(Vector3(3.8, -5, -20), "generator-return")
	await _walk(Vector3(0, -5, -28), "vault-approach")
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(0, -3, -31), Vector3(0, -3, -33), 1)
	_check(not room.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "vault blocks passage before completion")
	await _walk(Vector3(0, -5, -14), "stair-foot")
	await _walk(Vector3(0, 0, 11), "stairs-up")
	await _walk(Vector3(3.8, 0, 11), "upper-east")
	await _walk(Vector3(3.8, 0, 0), "library-junction")
	await _walk(Vector3(11, 0, 0), "library-door")
	await _walk(Vector3(3.8, 0, 0), "library-return")
	await _walk(Vector3(3.8, 0, -20), "living-junction")
	await _walk(Vector3(11, 0, -20), "living-door")
	await _walk(Vector3(3.8, 0, -20), "living-return")
	await _walk(Vector3(3.8, 0, -24), "upper-cross-east")
	await _walk(Vector3(-3.8, 0, -24), "upper-cross-west")
	await _walk(Vector3(-3.8, 0, -20), "infirmary-junction")
	await _walk(Vector3(-11, 0, -20), "infirmary-door")
	await _walk(Vector3(-3.8, 0, -20), "infirmary-return")
	await _walk(Vector3(-3.8, 0, 0), "workshop-junction")
	await _walk(Vector3(-11, 0, 0), "workshop-door")
	await _walk(Vector3(-3.8, 0, 0), "workshop-return")
	await _walk(Vector3(-3.8, 0, 11), "airlock-junction")
	await _walk(Vector3(0, 0, 11), "airlock-spine")
	await _walk(Vector3(0, 0, 15), "airlock-door")
	_check(room.model.inventory.size() == 1 and room.model.conserved_count() == room.model.instances.size(), "hands retained supply during route")
	await _cart_stairs()
	Input.action_release("move_forward")
	DirAccess.make_dir_recursive_absolute("res://.artifacts/m5")
	var file: FileAccess = FileAccess.open("res://.artifacts/m5/navigation.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"checkpoints": checkpoints, "passed": not failed}, "\t"))
	file.close()
	print("BUNKER_NAVIGATION_", "FAILED" if failed else "OK", " checkpoints=", checkpoints.size())
	room.queue_free()
	for frame: int in range(4):
		await get_tree().process_frame
	get_tree().quit(1 if failed else 0)

func _pick_supply() -> void:
	if failed:
		return
	var eye: Vector3 = room.player.camera.global_position
	for record: PileRecord in room.piles.records.values():
		if eye.distance_to(record.global_position) > room.tuning.reach or room.bunker.optional_ids.has(record.instance_id):
			continue
		room.player.camera.look_at(record.global_position)
		await get_tree().physics_frame
		room._update_target(0.0)
		var hit: PileRecord = room.piles.record_for(room._target)
		if hit != null and not room.bunker.optional_ids.has(hit.instance_id):
			room.interact()
			_check(room.model.inventory.has(hit.instance_id), "first ray pickup")
			room.player.camera.rotation = Vector3.ZERO
			return
	_check(false, "no supply reachable from spawn aisle")

func _walk(target: Vector3, label: String) -> void:
	if failed:
		return
	var frames: int = 0
	while frames < 1800:
		var offset: Vector3 = target - room.player.global_position
		offset.y = 0
		if offset.length() < 0.18:
			break
		room.player.rotation.y = atan2(-offset.x, -offset.z)
		Input.action_press("move_forward")
		await get_tree().physics_frame
		frames += 1
	Input.action_release("move_forward")
	for frame: int in range(6):
		await get_tree().physics_frame
	var distance: float = room.player.global_position.distance_to(target)
	checkpoints.append({"name":label, "frames":frames, "error_m":distance, "position":str(room.player.global_position)})
	_check(distance < 0.6, label + " at " + str(room.player.global_position))
	print("WALK ", label, " error=", distance)

func _check(condition: bool, message: String) -> void:
	if not condition:
		printerr("NAVIGATION_FAILED ", message)
		failed = true

func _cart_stairs() -> void:
	if failed:
		return
	room.player.tuning.walk_speed = 1.5
	room.props.set_cart_available(true)
	for descending: bool in [false, true]:
		room.player.position = Vector3(0, 0.05, 11) if descending else Vector3(0, -4.95, -15)
		room.player.rotation.y = 0.0 if descending else PI
		room.props.cart.position = room.player.position - room.player.global_basis.z * room.progression_tuning.cart_follow_distance
		room.props.cart.velocity = Vector3.ZERO
		room.player.velocity = Vector3.ZERO
		for frame: int in range(12):
			await get_tree().physics_frame
		room.props.pushing = true
		await _walk(Vector3(0, -5, -15) if descending else Vector3(0, 0, 11), "cart-stairs-down" if descending else "cart-stairs-up")
		_check(room.props.pushing, "cart remained within pushing distance")
		_check(absf(room.props.cart.position.y - room.player.position.y) < 0.25, "cart reached same landing")
		room.props.pushing = false
