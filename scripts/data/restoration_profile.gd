@tool
class_name RestorationProfile
extends Resource

@export var stages: Array[RestorationStage] = []
@export var transition_seconds: float = 4.0
@export var relay_spacing: float = 0.3
@export var flicker_light: int = 1
@export var flicker_amount: float = 0.045
@export var fog_size: Vector3 = Vector3(7, 2, 7)
@export var fog_position: Vector3 = Vector3(0, 2.3, 0)
@export var fan_speed: float = 2.5
@export var practical_colors: PackedColorArray = []
@export var practical_range: float = 7.5
@export var shadow_channel: int = -1
@export var task_light_color: Color = Color(1.0, 0.77, 0.46)
@export_range(0.0, 16.0) var task_light_energy: float = 4.0
@export var radio_position: Vector3 = Vector3.ZERO
@export var ambience_position: Vector3 = Vector3.ZERO
@export var relay_position: Vector3 = Vector3.ZERO
@export var audio_distance: float = 15.0
@export var surface_dust: float = 0.5
@export var relay_sound: AudioStream
@export var ambience: AudioStream
@export var radio: AudioStream
@export var room_ambience: Dictionary[String, AudioStream] = {}
@export_range(1.0, 15.0) var radio_blend_distance: float = 6.0

func stage_for(completion: float) -> int:
	var result: int = 0
	for index: int in range(stages.size()):
		if completion >= stages[index].threshold or (stages[index].threshold < 1.0 and is_equal_approx(completion, stages[index].threshold)):
			result = index
	return result

func validate() -> PackedStringArray:
	if stages.size() != 4 or not is_finite(transition_seconds) or transition_seconds < 3.0 or transition_seconds > 5.0:
		return ["Restoration requires four stages and a 3–5 second transition"]
	for stage: RestorationStage in stages:
		if stage == null:
			return ["Restoration stage cannot be null"]
	var previous: float = -1.0
	var lights: int = stages[0].light_energy.size()
	if not practical_colors.is_empty() and (practical_colors.size() != lights or practical_range <= 0.0 or shadow_channel < -1 or shadow_channel >= lights):
		return ["Practical light settings must match restoration channels"]
	for stage: RestorationStage in stages:
		if not is_finite(stage.threshold) or stage.threshold < 0.0 or stage.threshold <= previous or stage.threshold > 1.0 or stage.light_energy.size() != lights or lights == 0:
			return ["Restoration thresholds and light channels must be consistent"]
		for energy: float in stage.light_energy:
			if not is_finite(energy) or energy < 0.0:
				return ["Restoration light energy must be finite and nonnegative"]
		for field: String in ["ambient_energy", "fog_density", "saturation", "exposure", "dust", "crt", "life"]:
			if not is_finite(float(stage.get(field))) or float(stage.get(field)) < 0.0:
				return ["Invalid restoration field: " + field]
		previous = stage.threshold
	if flicker_light < -1 or flicker_light >= lights or relay_spacing < 0.0 or relay_spacing * float(lights - 1) >= transition_seconds:
		return ["Invalid restoration light sequencing"]
	if not is_zero_approx(stages[0].threshold) or not is_equal_approx(stages[-1].threshold, 1.0):
		return ["Restoration must cover zero through full completion"]
	return []
