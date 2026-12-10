extends GutTest

func test_new_session_resets_progress_and_playtime() -> void:
	var session: SessionState = SessionState.new()
	session.advance(5.0)
	assert_eq(session.playtime_seconds, 0.0)
	session.start()
	session.stars = 10
	session.placed_items = 20
	session.completed_sections = 2
	session.advance(3.0)
	session.advance(-1.0)
	session.advance(NAN)
	assert_eq(session.playtime_seconds, 3.0)
	session.stop()
	session.advance(2.0)
	assert_eq(session.playtime_seconds, 3.0)
	session.start()
	assert_eq(session.generation, 2)
	assert_eq(session.stars, 0)
	assert_eq(session.placed_items, 0)
	assert_eq(session.completed_sections, 0)
	assert_eq(session.playtime_seconds, 0.0)

func test_save_slots_are_bounded_and_persistence_is_honestly_unavailable() -> void:
	SaveManager.initialize()
	assert_true(SaveManager.initialized)
	assert_false(SaveManager.is_available())
	assert_eq(SaveManager.slot_path(1), "user://saves/slot_1.save")
	assert_ne(SaveManager.slot_path(2), SaveManager.slot_path(3))
	assert_eq(SaveManager.slot_path(0), "")
	assert_eq(SaveManager.slot_path(4), "")
