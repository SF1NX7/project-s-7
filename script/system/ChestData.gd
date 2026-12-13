extends Resource
class_name ChestData

@export_group("Contents")
@export var items: Array[ItemData] = []
@export var gold: int = 0

@export_group("Behavior")
@export var one_time: bool = true
@export var chest_id: String = ""

@export_group("Audio")
@export var audio_open: SoundCue = preload("res://audio/objects/chest_open.tres")
@export var audio_close: SoundCue = preload("res://audio/objects/chest_close.tres")
