@tool
extends "res://script/audio/clip_levels.gd"
class_name CharacterAudioProfile

## Reusable per-character audio settings. Save one .tres per hero or enemy.

@export_group("Footsteps")
@export var footstep_sounds: Array[AudioStream] = []:
    set(value):
        footstep_sounds = value
        notify_property_list_changed()
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var footstep_volume_db: float = -8.0
@export_range(0.0, 0.5, 0.01) var footstep_pitch_variation: float = 0.06

@export_group("Dialogue Voice")
@export var voice_sounds: Array[AudioStream] = []:
    set(value):
        voice_sounds = value
        notify_property_list_changed()
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var voice_volume_db: float = -10.0
@export_range(0.5, 2.0, 0.01) var voice_pitch: float = 1.0
@export_range(0.0, 0.5, 0.01) var voice_pitch_variation: float = 0.03
@export_range(0.0, 1.0, 0.01, "suffix:s") var voice_interval: float = 0.07


func _banks() -> Dictionary:
    return {"step":footstep_sounds,"voice":voice_sounds}
