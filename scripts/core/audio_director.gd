extends Node

const BUS_FIELDS: Dictionary[StringName, StringName] = {
	&"Master": &"master_volume", &"Music": &"music_volume",
	&"Ambience": &"ambience_volume", &"SFX": &"sfx_volume", &"UI": &"ui_volume",
}

var initialized: bool = false
var tape_active: bool = false
var _ui_voice: AudioStreamPlayer
var _palette: AudioPalette
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()

func initialize() -> PackedStringArray:
	initialized = false
	for bus: StringName in BUS_FIELDS:
		if AudioServer.get_bus_index(bus) < 0:
			return ["audio: missing bus %s in default_bus_layout.tres" % bus]
	if not EventBus.settings_changed.is_connected(_apply_preferences):
		EventBus.settings_changed.connect(_apply_preferences)
	tape_active = false
	_apply_preferences()
	if _palette == null:
		_palette = load("res://data/tuning/audio_palette.tres") as AudioPalette
		_ui_voice = AudioStreamPlayer.new()
		_ui_voice.process_mode = Node.PROCESS_MODE_ALWAYS
		_ui_voice.bus = &"UI"
		_ui_voice.stream = _palette.completion
		_ui_voice.volume_linear = _palette.ui_gain
		add_child(_ui_voice)
		_random.randomize()
		for index: int in range(_palette.voices):
			var voice: AudioStreamPlayer = AudioStreamPlayer.new()
			voice.bus = &"SFX"
			add_child(voice)
			_voices.append(voice)
	initialized = true
	return []

func play_item(material: ItemDef.MaterialSound, placing: bool, streak: int = 0) -> void:
	if not initialized:
		return
	for bank: MaterialSoundBank in _palette.banks:
		if bank.material_sound == material:
			var streams: Array[AudioStream] = bank.place if placing else bank.pickup
			if not streams.is_empty():
				_play(streams[_random.randi_range(0, streams.size() - 1)], minf(1.0 + float(streak) * _palette.place_pitch_step, _palette.place_pitch_limit))
			return

func play_feedback(completed: bool) -> void:
	if initialized:
		_play(_palette.completion if completed else _palette.rejection, 1.0)

func feedback_playing() -> bool:
	for voice: AudioStreamPlayer in _voices:
		if voice.playing:
			return true
	return false

func stop_feedback() -> void:
	for voice: AudioStreamPlayer in _voices:
		voice.stop()
		voice.stream = null

func _play(stream: AudioStream, pitch: float) -> void:
	var voice: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = stream
	voice.pitch_scale = pitch * _random.randf_range(1.0 - _palette.pitch_variation, 1.0 + _palette.pitch_variation)
	voice.play()

func play_ui() -> void:
	if initialized:
		_ui_voice.play()

func set_tape_active(active: bool) -> void:
	if initialized and tape_active != active:
		tape_active = active
		_apply_preferences()

func _apply_preferences() -> void:
	var preferences: UserPreferences = Settings.snapshot()
	for bus: StringName in BUS_FIELDS:
		var index: int = AudioServer.get_bus_index(bus)
		var gain: float = float(preferences.get(BUS_FIELDS[bus]))
		if tape_active and bus in [&"Music", &"Ambience"]:
			gain *= _palette.tape_duck_gain
		AudioServer.set_bus_mute(index, is_zero_approx(gain))
		AudioServer.set_bus_volume_linear(index, gain)
