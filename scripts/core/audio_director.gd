extends Node

const BUS_FIELDS: Dictionary[StringName, StringName] = {
	&"Master": &"master_volume", &"Music": &"music_volume",
	&"Ambience": &"ambience_volume", &"SFX": &"sfx_volume", &"UI": &"ui_volume",
}

var initialized: bool = false

func initialize() -> PackedStringArray:
	initialized = false
	for bus: StringName in BUS_FIELDS:
		if AudioServer.get_bus_index(bus) < 0:
			return ["audio: missing bus %s in default_bus_layout.tres" % bus]
	if not EventBus.settings_changed.is_connected(_apply_preferences):
		EventBus.settings_changed.connect(_apply_preferences)
	_apply_preferences()
	initialized = true
	return []

func _apply_preferences() -> void:
	var preferences: UserPreferences = Settings.snapshot()
	for bus: StringName in BUS_FIELDS:
		var index: int = AudioServer.get_bus_index(bus)
		var gain: float = float(preferences.get(BUS_FIELDS[bus]))
		AudioServer.set_bus_mute(index, is_zero_approx(gain))
		AudioServer.set_bus_volume_linear(index, gain)
