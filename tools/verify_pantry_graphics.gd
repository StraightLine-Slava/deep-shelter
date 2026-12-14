extends SceneTree
## Real renderer state transitions; headless mocks cannot validate these modes.
var _issues: PackedStringArray = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Graphics verification requires a display")
		quit(1)
		return
	root.set_meta("automated_capture", true)
	var room: Node3D = (load("res://scenes/rooms/pantry_room.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(room)
	var atmosphere: Node3D = room.get_node("Atmosphere") as Node3D
	atmosphere.call("force_stage", 3, true)
	var environment: Environment = atmosphere.get("environment") as Environment
	var settings: Node = root.get_node("Settings")
	var preferences: UserPreferences = UserPreferences.new()
	var forward: bool = RenderingServer.get_current_rendering_method() == "forward_plus"
	preferences.quality = "deck"
	settings.call("apply", preferences)
	_check(not root.use_taa, "Deck disables TAA")
	_check(root.scaling_3d_mode == (Viewport.SCALING_3D_MODE_FSR2 if forward else Viewport.SCALING_3D_MODE_BILINEAR), "renderer-aware FSR2")
	await process_frame
	preferences.msaa = true
	preferences.graphics_effects = false
	settings.call("apply", preferences)
	_check(root.msaa_3d == Viewport.MSAA_2X and not root.use_taa, "MSAA replaces temporal AA")
	_check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR, "MSAA replaces FSR2")
	_check(not environment.ssao_enabled and not environment.glow_enabled and not environment.volumetric_fog_enabled, "effects switch disables expensive effects")
	await process_frame
	preferences.quality = "high"
	preferences.msaa = false
	preferences.graphics_effects = true
	preferences.motion_reduction = true
	settings.call("apply", preferences)
	_check(root.use_taa == forward and root.msaa_3d == Viewport.MSAA_DISABLED, "High restores renderer-aware TAA")
	_check(float((atmosphere.get("crt_material") as ShaderMaterial).get_shader_parameter("motion")) == 0.0, "reduced motion disables CRT animation")
	await process_frame
	preferences.experimental_sdfgi = true
	settings.call("apply", preferences)
	_check(environment.sdfgi_enabled == forward, "experimental SDFGI is Forward+ only")
	_check((room.get_node("Kit/LightmapGI") as LightmapGI).visible != forward, "SDFGI replaces baked GI")
	await process_frame
	await RenderingServer.frame_post_draw
	preferences.experimental_sdfgi = false
	settings.call("apply", preferences)
	_check((room.get_node("Kit/LightmapGI") as LightmapGI).visible and not environment.sdfgi_enabled, "return to baked GI")
	room.queue_free()
	for frame: int in range(5):
		await process_frame
	if _issues.is_empty():
		print("PANTRY_GRAPHICS_SETTINGS_OK renderer=", RenderingServer.get_current_rendering_method())
	else:
		printerr("\n".join(_issues))
	quit(0 if _issues.is_empty() else 1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		_issues.append(message)
