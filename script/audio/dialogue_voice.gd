extends Node

## Place dialogue_voice.tscn inside the dialogue UI.
## Assign the current speaker's CharacterAudioProfile with set_speaker().
## Call play_character(letter) only when a new text letter becomes visible.

@export var speaker_profile: CharacterAudioProfile

@onready var _player: AudioStreamPlayer = $Voice

var _last_voice_ms: int = -1000000
var _previous_index: int = -1


func set_speaker(new_profile: CharacterAudioProfile) -> void:
    speaker_profile = new_profile
    _previous_index = -1
    _last_voice_ms = -1000000
    _player.stop()


func play_character(character: String = "") -> void:
    if speaker_profile == null:
        return
    if not character.is_empty():
        if character.strip_edges().is_empty():
            return
        const SILENT_CHARACTERS: String = ".,!?…:;—-()[]{}\"'«»"
        if SILENT_CHARACTERS.contains(character):
            return

    var now_ms: int = Time.get_ticks_msec()
    if now_ms - _last_voice_ms < int(speaker_profile.voice_interval * 1000.0):
        return

    var valid_indices: Array[int] = []
    for index in range(speaker_profile.voice_sounds.size()):
        if speaker_profile.voice_sounds[index] != null:
            valid_indices.append(index)
    if valid_indices.is_empty():
        return

    if valid_indices.size() > 1:
        valid_indices.erase(_previous_index)

    var index: int = valid_indices[randi_range(0, valid_indices.size() - 1)]
    _previous_index = index
    _last_voice_ms = now_ms

    _player.stream = speaker_profile.voice_sounds[index]
    _player.volume_db = speaker_profile.voice_volume_db
    _player.pitch_scale = maxf(
        0.01, speaker_profile.voice_pitch + randf_range(
            -speaker_profile.voice_pitch_variation,
            speaker_profile.voice_pitch_variation
        )
    )
    _player.play()


func stop_voice() -> void:
    _player.stop()
