class_name AudioPalette
extends Resource

@export var banks: Array[MaterialSoundBank] = []
@export var rejection: AudioStream
@export var completion: AudioStream
@export var voices: int = 8
@export var pitch_variation: float = 0.08
@export var place_pitch_step: float = 0.025
@export var place_pitch_limit: float = 1.3
