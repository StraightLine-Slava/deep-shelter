extends GutTest

func test_all_services_initialize_before_ready_event() -> void:
	watch_signals(EventBus)
	assert_true(FoundationBootstrap.initialize().is_empty())
	assert_true(Settings.initialized)
	assert_true(ItemDB.initialized)
	assert_true(GameState.initialized)
	assert_true(SaveManager.initialized)
	assert_true(AudioDirector.initialized)
	assert_signal_emitted(EventBus, "foundation_ready")
	assert_false(GameState.session.active)
	assert_eq(ItemDB.item_ids().size(), FoundationBootstrap.CATALOG.items.size())

func test_jolt_is_configured_and_advances_a_body() -> void:
	assert_eq(ProjectSettings.get_setting("physics/3d/physics_engine"), "Jolt Physics")
	var body: RigidBody3D = RigidBody3D.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = SphereShape3D.new()
	body.add_child(collision)
	body.position.y = 2.0
	add_child_autofree(body)
	await wait_physics_frames(5)
	assert_lt(body.position.y, 2.0)
