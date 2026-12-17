@tool
class_name LoreEntry
extends Resource

@export var id: StringName = &""
@export var title_key: StringName = &""
@export var transcript_key: StringName = &""

enum Medium { NOTE, CASSETTE, TERMINAL }
@export var medium: Medium = Medium.NOTE
@export var recording: AudioStream
