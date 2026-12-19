extends GutTest

func _bunker() -> BunkerRoom:
	var room: BunkerRoom = (load("res://scenes/rooms/bunker.tscn") as PackedScene).instantiate() as BunkerRoom
	add_child_autofree(room)
	room.set_physics_process(false)
	room.player.set_physics_process(false)
	return room

func test_rejected_candidates_leave_scene_intact_then_v1_can_resume() -> void:
	var room: BunkerRoom = _bunker()
	var original: OrganizingSession = room.model
	var data: Dictionary = SaveFile.read("res://tests/fixtures/saves/v1.json")
	for mutation: Dictionary in [{"inventory":[0,0]}, {"inventory":[]}, {"archive":[0]}, {"stars":999}, {"ended":true}, {"built":["pantry"]}, {"player":[0, NAN, 0]}, {"upgrades":{"missing":1}}, {"removed":{}}, {"stages":{}}]:
		var invalid: Dictionary = data.duplicate(true)
		invalid.merge(mutation, true)
		assert_false(BunkerRestore.new().restore(room, invalid))
		assert_same(room.model, original)
		assert_eq(room.piles.records.size(), 7752)
	assert_true(BunkerRestore.new().restore(room, data))
	assert_eq(room.model.inventory.size(), 1)
	assert_eq(room.model.storage[&"archive"].ids.size(), 1)
	assert_eq(room.model.conserved_count(), 7752)
	assert_eq(room.progression.stars, 1)
	assert_eq(GameState.session.playtime_seconds, 321.0)
	assert_false(room.piles.records.has(0))
	assert_false(room.piles.records.has(3))
	assert_same(room.panel.state, room.progression)
	assert_true(room.bunker.record_pickup(0))
	assert_eq(room.progression.stars, 1, "resumed pickup cannot earn duplicate discovery credit")

func test_roundtrip_while_flying_settled_and_moving() -> void:
	var room: BunkerRoom = _bunker()
	var ids: Array[int] = room.bunker.model.item_rooms.keys()
	var placed: int = ids[0]
	assert_true(room._pickup_record(room.piles.records[placed]))
	var target: StringName
	for key: StringName in room.model.sections:
		if room.model.preview(key) != null:
			target = key
			break
	room.place_into(room.shelves[target])
	assert_eq(room.model.placed_count, 1)
	room.grant_test_stars()
	room.purchase_upgrade(&"capacity", 0)
	for index: int in [1,2]:
		var id: int = ids[index]
		assert_true(room._pickup_record(room.piles.records[id]))
		room.model.drop_all()
		assert_true(room.piles.drop(id, room.model.definitions[room.model.instances[id]], Transform3D(Basis.IDENTITY, Vector3(index, 1, 23))))
		if index == 1:
			room.piles._recycle(room.piles.records[id])
		else:
			room.piles.records[id].body.linear_velocity = Vector3.DOWN
	var moved: int = ids[3]
	var pose: Transform3D = room.piles.records[moved].pose
	pose.origin.x += 0.1
	room.piles._move(pose, moved)
	assert_true(room._pickup_record(room.piles.records[ids[4]]))
	for id: int in room.bunker.optional_ids:
		assert_true(room._pickup_record(room.piles.records[id]))
	var snapshot: Dictionary = BunkerSnapshot.capture(room)
	var bytes: PackedByteArray = SaveFile.encode(snapshot, true)
	var stars: int = room.progression.stars
	room.model.inventory.clear()
	assert_eq(snapshot.inventory.size(), 1, "capture must be detached")
	room.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	var loaded: BunkerRoom = _bunker()
	var restored: bool = BunkerRestore.new().restore(loaded, SaveFile.decode(bytes))
	assert_true(restored, "valid snapshot")
	if not restored:
		return
	assert_eq(loaded.model.conserved_count(), 7752)
	assert_eq(loaded.model.inventory[0], ids[4])
	assert_eq(loaded.model.sections[target].instances[0], placed)
	assert_eq(loaded.model.placed_count, 1)
	assert_eq(loaded.progression.placements.size(), 1)
	assert_eq(loaded.progression.stars, stars)
	assert_eq(loaded.progression.level(&"capacity"), 1)
	assert_eq(loaded.progression.collectibles.size(), 48)
	assert_eq(loaded.progression.lore.size(), 24)
	assert_eq(loaded._displayed.size(), 48)
	assert_eq(loaded.piles.records[ids[1]].global_position, Vector3(1, 1, 23))
	assert_eq(loaded.piles.records[ids[2]].body.linear_velocity, Vector3.DOWN)
	assert_true(loaded.piles.records[moved].pose.is_equal_approx(pose))
	assert_false(loaded.bunker.record_placement(target, placed))
