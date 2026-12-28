extends Node
class_name DialogueVoice

## Optional default for dialogue without a character card.
@export var speaker_profile: CharacterAudioProfile

@onready var _player: AudioStreamPlayer = $Voice

var _letters := RegEx.create_from_string("\\p{L}")
var _clips: Array[AudioStream] = []
var _levels: Array[float] = []
var _pitch: float
var _pitch_variation: float
var _bus: StringName
var _previous_index: int = -1
var _playback: AudioStreamPlaybackPolyphonic


func set_speaker(cue: SoundCue, use_default_profile: bool, voice_profile: CharacterAudioProfile = null) -> void:
    stop_voice()
    _clips.clear()
    _levels.clear()
    _previous_index = -1
    _bus = &"Master"
    _pitch = 1.0

    var clips: Array[AudioStream] = []
    var profile: CharacterAudioProfile
    if cue != null and cue.clips.any(func(clip: AudioStream) -> bool: return clip != null):
        clips = cue.clips
        _pitch_variation = cue.random_pitch
        if AudioServer.get_bus_index(cue.bus) >= 0:
            _bus = cue.bus
    else:
        profile = voice_profile
        if profile == null and use_default_profile:
            profile = speaker_profile
        if profile != null:
            clips = profile.voice_sounds
            _pitch = profile.voice_pitch
            _pitch_variation = profile.voice_pitch_variation

    for i in clips.size():
        var clip := clips[i]
        if clip != null:
            _clips.append(clip)
            _levels.append(profile.clip_db("voice",clip,profile.voice_volume_db,i) if profile != null else cue.level_for(clip))


func play_character(character: String) -> void:
    if _clips.is_empty() or _letters.search(character) == null:
        return

    if _playback == null:
        _player.play()
        _playback = _player.get_stream_playback() as AudioStreamPlaybackPolyphonic
    if _playback == null:
        return

    var index := 0
    if _clips.size() > 1:
        if _previous_index < 0:
            index = randi_range(0, _clips.size() - 1)
        else:
            index = randi_range(0, _clips.size() - 2)
            if index >= _previous_index:
                index += 1
    _previous_index = index
    var pitch := maxf(0.1, _pitch + randf_range(-_pitch_variation, _pitch_variation))
    _playback.play_stream(_clips[index], 0.0, _levels[index], pitch, AudioServer.PLAYBACK_TYPE_DEFAULT, _bus)


func stop_voice() -> void:
    _player.stop()
    _playback = null
