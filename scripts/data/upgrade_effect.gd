@tool
class_name UpgradeEffect
extends Resource

enum Kind { CAPACITY, SWEEP, SPEED, JUMP, LABEL_RANGE, MAGNET, COMPASS, SCANNER, MIXED, CHUTE, CART, RADIO, LAMPS, POSTER, CAT, FLASHLIGHT, PHOTO }
@export var kind: Kind = Kind.CAPACITY
@export var amount: float = 1.0
@export var color: Color = Color.WHITE
@export var audio: AudioStream
