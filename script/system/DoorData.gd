extends Resource
class_name DoorData

@export_group("Behavior")
## Interacting again can close an open door.
@export var allow_close: bool = false

@export_group("Audio")
@export var audio_open: SoundCue = preload("res://audio/objects/door_open.tres")
@export var audio_close: SoundCue = preload("res://audio/objects/door_close.tres")
