extends GutTest

func test_restoration_thresholds_and_profile_contract() -> void:
	var profile: RestorationProfile = load("res://data/restoration/pantry.tres") as RestorationProfile
	assert_true(profile.validate().is_empty())
	for pair: Vector2 in [Vector2(0, 0), Vector2(0.2999, 0), Vector2(0.3, 1), Vector2(0.6999, 1), Vector2(0.7, 2), Vector2(0.9999, 2), Vector2(1, 3)]:
		assert_eq(profile.stage_for(pair.x), int(pair.y))
	var broken: RestorationProfile = profile.duplicate(true) as RestorationProfile
	broken.stages[2].threshold = broken.stages[1].threshold
	assert_false(broken.validate().is_empty())

func test_quality_profiles_have_distinct_valid_budgets() -> void:
	for id: String in ["low", "medium", "high", "ultra", "deck"]:
		var profile: QualityProfile = QualityController.load_profile(id)
		assert_eq(profile.id, id)
		assert_true(profile.validate().is_empty())
	var deck: QualityProfile = QualityController.load_profile("deck")
	assert_false(deck.ssr)
	assert_false(deck.volumetric_fog)
	assert_true(deck.fsr)
	assert_lt(deck.render_scale, 1.0)

func test_graphics_preferences_roundtrip_and_validation() -> void:
	var prefs: UserPreferences = UserPreferences.new()
	prefs.quality = "deck"
	prefs.msaa = true
	prefs.sharpness = 0.4
	var store: SettingsStore = SettingsStore.new(prefs)
	assert_eq(store.write_file("user://m3-test.cfg"), OK)
	var restored: SettingsStore = SettingsStore.new(UserPreferences.new())
	assert_true(restored.read_file("user://m3-test.cfg").is_empty())
	assert_eq(restored.preferences.quality, "deck")
	assert_true(restored.preferences.msaa)
	assert_almost_eq(restored.preferences.sharpness, 0.4, 0.001)
	prefs.quality = "invalid"
	assert_false(prefs.validate().is_empty())
	DirAccess.remove_absolute("user://m3-test.cfg")

func test_deck_detection_does_not_misclassify_other_handhelds() -> void:
	assert_eq(QualityProfile.detected_default("1", "", ""), "deck")
	assert_eq(QualityProfile.detected_default("", "Valve\n", "Galileo\n"), "deck")
	assert_eq(QualityProfile.detected_default("", "Other", "Jupiter"), "high")
	assert_eq(QualityProfile.detected_default("0", "", ""), "high")

func test_restoration_rejects_null_and_nonfinite_content() -> void:
	var profile: RestorationProfile = (load("res://data/restoration/pantry.tres") as RestorationProfile).duplicate(true) as RestorationProfile
	profile.stages[1] = null
	assert_false(profile.validate().is_empty())
	profile = (load("res://data/restoration/pantry.tres") as RestorationProfile).duplicate(true) as RestorationProfile
	profile.stages[1].light_energy[0] = NAN
	assert_false(profile.validate().is_empty())
