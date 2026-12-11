extends Node2D

## Add character_audio.tscn as a child of a hero or enemy.
## The movement controller calls play_footstep() once per real step.
## The dialogue typewriter can call play_voice_tick(character).

@export var profile: CharacterAudioProfile

@onready var _footsteps: AudioStreamPlayer2D = $Footsteps
@onready var _voice: AudioStreamPlayer = $Voice

var _previous_step_index: int = -1
var _previous_voice_index: int = -1
var _last_voice_ms: int = -1000000


func set_audio_profile(new_profile: CharacterAudioProfile) -> void:
    profile = new_profile
    _previous_step_index = -1
    _previous_voice_index = -1
    _last_voice_ms = -1000000


func play_footstep() -> void:
    if profile == null:
        return

    var chosen: AudioStream = _choose_stream(profile.footstep_sounds, true)
    if chosen == null:
        return

    _footsteps.stream = chosen
    _footsteps.volume_db = profile.footstep_volume_db
    _footsteps.pitch_scale = maxf(
        0.01, 1.0 + randf_range(
            -profile.footstep_pitch_variation,
            profile.footstep_pitch_variation
        )
    )
    _footsteps.play()


func play_voice_tick(character: String = "") -> void:
    if profile == null or not _is_audible_character(character):
        return

    var now_ms: int = Time.get_ticks_msec()
    if now_ms - _last_voice_ms < int(profile.voice_interval * 1000.0):
        return

    var chosen: AudioStream = _choose_stream(profile.voice_sounds, false)
    if chosen == null:
        return

    _last_voice_ms = now_ms
    _voice.stream = chosen
    _voice.volume_db = profile.voice_volume_db
    _voice.pitch_scale = maxf(
        0.01, profile.voice_pitch + randf_range(
            -profile.voice_pitch_variation,
            profile.voice_pitch_variation
        )
    )
    _voice.play()


func stop_voice() -> void:
    _voice.stop()


func stop_all() -> void:
    _footsteps.stop()
    _voice.stop()


func _choose_stream(streams: Array[AudioStream], footstep: bool) -> AudioStream:
    var valid_indices: Array[int] = []
    for index in range(streams.size()):
        if streams[index] != null:
            valid_indices.append(index)
    if valid_indices.is_empty():
        return null

    var previous: int = _previous_step_index if footstep else _previous_voice_index
    var choices: Array[int] = valid_indices.duplicate()
    if choices.size() > 1:
        choices.erase(previous)

    var selected: int = choices[randi_range(0, choices.size() - 1)]
    if footstep:
        _previous_step_index = selected
    else:
        _previous_voice_index = selected
    return streams[selected]


func _is_audible_character(character: String) -> bool:
    if character.is_empty():
        return true
    if character.strip_edges().is_empty():
        return false
    const SILENT_CHARACTERS: String = ".,!?…:;—-()[]{}\"'«»"
    return not SILENT_CHARACTERS.contains(character)
