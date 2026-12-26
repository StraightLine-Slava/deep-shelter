class_name RoomAtmosphere
extends Node3D
## Baked base plus interruptible, staggered practical-light restoration.

@export var profile: RestorationProfile
@export var environment: Environment
@export var lights: Array[Light3D] = []
@export var bulbs: Array[MeshInstance3D] = []
@export var dust: GPUParticles3D
@export var fan: Node3D
@export var crt_material: ShaderMaterial
@export var fog_volume: FogVolume
@export var dust_material: ShaderMaterial
var stage: int = -1
var forced_stage: int = -1
var completion: float = 0.0
var elapsed: float = 0.0
var _from: RestorationStage
var _current: RestorationStage
var _relays: int = 0
var shared_radio: bool = false
var _radio: AudioStreamPlayer3D
var _hum: AudioStreamPlayer3D
var _relay: AudioStreamPlayer3D
var particle_ratio: float = 1.0
var reduced_motion: bool = false
var _forward: bool = false
var _phase: float = 0.0

func _ready() -> void:
	assert(profile.validate().is_empty())
	assert(lights.size() == profile.stages[0].light_energy.size())
	if not profile.practical_colors.is_empty():
		for index: int in lights.size():
			var light: OmniLight3D = lights[index] as OmniLight3D
			light.light_color = profile.practical_colors[index].lerp(light.light_color, 0.18)
			light.omni_range = profile.practical_range
			light.shadow_enabled = index == profile.shadow_channel
			light.distance_fade_enabled = true
			light.distance_fade_begin = 14.0
			light.distance_fade_shadow = 9.0
			light.distance_fade_length = 5.0
	_forward = RenderingServer.get_current_rendering_method() == "forward_plus" and DisplayServer.get_name() != "headless"
	if _forward:
		fog_volume = FogVolume.new()
		fog_volume.size = profile.fog_size
		fog_volume.position = profile.fog_position
		fog_volume.material = FogMaterial.new()
		add_child(fog_volume)
	_radio = _audio(profile.radio, "Music", profile.radio_position)
	_hum = _audio(profile.ambience, "Ambience", profile.ambience_position)
	_relay = _audio(profile.relay_sound, "SFX", profile.relay_position)
	if DisplayServer.get_name() != "headless":
		if not shared_radio:
			_radio.play()
		_hum.play()
	set_stage(0, true)

func _audio(stream: AudioStream, bus: String, point: Vector3) -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = bus
	if bus != "SFX":
		player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.position = point
	player.max_distance = profile.audio_distance
	add_child(player)
	return player

func update_progress(ratio: float) -> void:
	completion = clampf(ratio, 0.0, 1.0)
	set_stage(forced_stage if forced_stage >= 0 else profile.stage_for(completion))

func force_stage(value: int, immediate: bool = false) -> void:
	forced_stage = clampi(value, -1, 3)
	set_stage(forced_stage if forced_stage >= 0 else profile.stage_for(completion), immediate)

func set_stage(value: int, immediate: bool = false) -> void:
	value = clampi(value, 0, profile.stages.size() - 1)
	if value == stage and not immediate:
		return
	stage = value
	_from = (_current if _current != null else profile.stages[stage]).duplicate() as RestorationStage
	_current = profile.stages[stage].duplicate() as RestorationStage
	elapsed = profile.transition_seconds if immediate else 0.0
	_relays = lights.size() if immediate else 0
	advance(0.0)

func _process(delta: float) -> void:
	if not get_tree().paused:
		if elapsed < profile.transition_seconds:
			advance(delta)
		else:
			_animate(delta)

func advance(delta: float) -> void:
	if stage < 0:
		return
	elapsed = minf(elapsed + delta, profile.transition_seconds)
	var target: RestorationStage = profile.stages[stage]
	var blend: float = smoothstep(0.0, profile.transition_seconds, elapsed)
	_current.light_energy.resize(lights.size())
	for index: int in range(lights.size()):
		var start: float = float(index) * profile.relay_spacing
		var amount: float = smoothstep(start, profile.transition_seconds, elapsed)
		var energy: float = lerpf(_from.light_energy[index], target.light_energy[index], amount)
		_current.light_energy[index] = energy
		lights[index].light_energy = energy
		sync_bulb(index)
		if index == _relays and elapsed >= start and elapsed < profile.transition_seconds:
			if DisplayServer.get_name() != "headless":
				_relay.play()
			_relays += 1
	_current.ambient_color = _from.ambient_color.lerp(target.ambient_color, blend)
	_current.fog_color = _from.fog_color.lerp(target.fog_color, blend)
	for property: String in ["ambient_energy", "fog_density", "saturation", "exposure", "dust", "crt", "life"]:
		_current.set(property, lerpf(float(_from.get(property)), float(target.get(property)), blend))
	environment.ambient_light_color = _current.ambient_color
	environment.ambient_light_energy = _current.ambient_energy
	environment.fog_light_color = _current.fog_color
	environment.fog_density = _current.fog_density
	environment.volumetric_fog_albedo = _current.fog_color
	environment.volumetric_fog_density = _current.fog_density * 0.5
	environment.adjustment_saturation = _current.saturation
	environment.tonemap_exposure = _current.exposure
	if fog_volume != null and _forward:
		(fog_volume.material as FogMaterial).density = _current.fog_density
	if dust != null:
		dust.amount_ratio = maxf(0.01, _current.dust * particle_ratio)
		dust.visible = _current.dust > 0.01
		dust.emitting = _current.dust > 0.01 and DisplayServer.get_name() != "headless"
	if dust_material != null:
		dust_material.set_shader_parameter("dust_amount", _current.dust * profile.surface_dust)
	if crt_material != null:
		crt_material.set_shader_parameter("power", _current.crt)
		crt_material.set_shader_parameter("motion", 0.0 if reduced_motion else 1.0)
	if not shared_radio:
		_radio.volume_db = linear_to_db(maxf(0.00001, _current.life * 0.22))
	_hum.volume_db = linear_to_db(0.12 + _current.dust * 0.08)

	_animate(delta)

func sync_bulb(index: int) -> void:
	if index < bulbs.size():
		var material: StandardMaterial3D = bulbs[index].material_override as StandardMaterial3D
		material.emission = lights[index].light_color
		material.emission_energy_multiplier = lights[index].light_energy

func _animate(delta: float) -> void:
	_phase += delta
	if stage < 2 and profile.flicker_light >= 0:
		var flicker: float = 1.0
		if not reduced_motion:
			flicker -= profile.flicker_amount * (0.5 + 0.5 * sin(_phase * 39.0) * sin(_phase * 13.0))
		lights[profile.flicker_light].light_energy = _current.light_energy[profile.flicker_light] * flicker
		sync_bulb(profile.flicker_light)
	if fan != null:
		fan.rotate_z(profile.fan_speed * _current.life * delta)
