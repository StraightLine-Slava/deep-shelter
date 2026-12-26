class_name QualityController
extends RefCounted

static func load_profile(id: String) -> QualityProfile:
	var safe_id: String = id if ["low", "medium", "high", "ultra", "deck"].has(id) else "high"
	return load("res://data/rendering/%s.tres" % safe_id) as QualityProfile

static func apply(room: Node3D, environment: Environment, profile: QualityProfile, preferences: UserPreferences) -> void:
	var viewport: Viewport = room.get_viewport()
	var graphics: bool = DisplayServer.get_name() != "headless"
	var forward: bool = RenderingServer.get_current_rendering_method() == "forward_plus" and graphics
	var modern: bool = RenderingServer.get_current_rendering_method() != "gl_compatibility" and graphics
	environment.ssao_enabled = forward and profile.ssao and preferences.graphics_effects
	environment.ssil_enabled = forward and profile.ssil and preferences.graphics_effects
	environment.ssr_enabled = forward and profile.ssr and preferences.graphics_effects
	environment.volumetric_fog_enabled = forward and profile.volumetric_fog and preferences.graphics_effects
	environment.fog_enabled = not environment.volumetric_fog_enabled
	environment.glow_enabled = forward and profile.glow and preferences.graphics_effects
	# Remove the previous temporal/MSAA mode before switching the render buffers.
	viewport.use_taa = false
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.scaling_3d_scale = profile.render_scale
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if forward and profile.fsr and not preferences.msaa else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.use_taa = forward and profile.taa and not profile.fsr and not preferences.msaa
	viewport.msaa_3d = Viewport.MSAA_2X if preferences.msaa else Viewport.MSAA_DISABLED
	viewport.fsr_sharpness = preferences.sharpness
	viewport.mesh_lod_threshold = profile.lod_threshold
	viewport.positional_shadow_atlas_size = profile.shadow_atlas
	if forward:
		RenderingServer.environment_set_volumetric_fog_volume_size(profile.fog_size, profile.fog_depth)
	var atmospheres: Array[RoomAtmosphere] = []
	for child: Node in room.find_children("*", "Node3D", true, false):
		if child is RoomAtmosphere:
			atmospheres.append(child as RoomAtmosphere)
	for atmosphere: RoomAtmosphere in atmospheres:
		if atmosphere.fog_volume != null:
			atmosphere.fog_volume.visible = environment.volumetric_fog_enabled
		for light: Light3D in atmosphere.lights:
			if not light.has_meta("authored_shadows"):
				light.set_meta("authored_shadows", light.shadow_enabled)
			light.shadow_enabled = bool(light.get_meta("authored_shadows")) and profile.practical_shadows
		atmosphere.particle_ratio = profile.particle_ratio
		atmosphere.reduced_motion = preferences.motion_reduction
		atmosphere.advance(0.0)
	for node: Node in room.find_children("*", "MultiMeshInstance3D", true, false):
		configure_batch(node as MultiMeshInstance3D, profile)
	for node: Node in room.find_children("*", "Decal", true, false):
		(node as Decal).visible = modern
	var lightmap: LightmapGI = room.get_node("Kit/LightmapGI") as LightmapGI
	for child: Node in room.get_node("Kit").find_children("*", "Light3D", true, false):
		if child is Light3D and (child as Light3D).light_bake_mode == Light3D.BAKE_STATIC:
			(child as Light3D).visible = (forward and preferences.experimental_sdfgi) or lightmap.light_data == null
	lightmap.visible = not (forward and preferences.experimental_sdfgi)
	environment.sdfgi_enabled = forward and preferences.experimental_sdfgi

static func configure_batch(batch: MultiMeshInstance3D, profile: QualityProfile) -> void:
	# This batch spans both floors. Its center can be far away even under a lamp.
	if batch is ServiceLights:
		return
	batch.visibility_range_end = profile.item_distance
	batch.visibility_range_end_margin = 3.0
	batch.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF if RenderingServer.get_current_rendering_method() == "forward_plus" else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
