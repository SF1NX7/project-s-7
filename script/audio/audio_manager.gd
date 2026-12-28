extends Node
## Persistent music player. Register as Autoload named Audio_Manager.
## No changes to BattleTurn/FightScene or existing project.godot required.

@export_group("Music")
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var default_volume_db: float = -8.0
@export_range(0.0, 5.0, 0.05) var default_fade_seconds: float = 1.0

var _players: Array[AudioStreamPlayer] = []
var _active: int = 0
var _duration: float = 1.0
var _progress: float = 1.0
var _from_volumes: Array[float] = [0.0, 0.0]
var _target_db: float = -8.0


func _ready() -> void:
	for i in range(2):
		var player := AudioStreamPlayer.new()
		player.name = "Music%d" % i
		player.bus = &"Master"
		player.volume_db = -80.0
		add_child(player)
		_players.append(player)
	set_process(false)


func change_music(new_stream: AudioStream, fade_seconds: float = -1.0, music_volume_db: float = 999.0) -> void:
	if _players.size() < 2 or new_stream == null:
		return
	var fade: float = default_fade_seconds if fade_seconds < 0.0 else fade_seconds
	var volume: float = default_volume_db if music_volume_db > 100.0 else music_volume_db

	var current: AudioStreamPlayer = _players[_active]
	# Do not restart one track when entering another scene using the same resource.
	if current.stream == new_stream and current.playing:
		_target_db = volume
		_start_fade(fade, current.volume_db, -80.0, volume, false)
		return

	var next_index: int = 1 - _active
	var next: AudioStreamPlayer = _players[next_index]
	next.stop()
	next.stream = new_stream
	next.volume_db = -80.0
	next.play()
	_target_db = volume
	_active = next_index
	_start_fade(fade, current.volume_db, -80.0, volume, true)


func _start_fade(seconds: float, from_active_db: float, from_next_db: float, to_db: float, switching: bool) -> void:
	_duration = maxf(0.0, seconds)
	_progress = 0.0
	if switching:
		_from_volumes[_active] = from_next_db
		_from_volumes[1 - _active] = from_active_db
	else:
		_from_volumes[_active] = from_active_db
		_from_volumes[1 - _active] = _players[1 - _active].volume_db
	if _duration <= 0.001:
		_players[_active].volume_db = to_db
		_players[1 - _active].stop()
		set_process(false)
	else:
		set_process(true)


func _process(delta: float) -> void:
	_progress = minf(_progress + delta / maxf(_duration, 0.001), 1.0)
	var t: float = _progress * _progress * (3.0 - 2.0 * _progress)
	var current: AudioStreamPlayer = _players[_active]
	var previous: AudioStreamPlayer = _players[1 - _active]
	current.volume_db = lerpf(_from_volumes[_active], _target_db, t)
	previous.volume_db = lerpf(_from_volumes[1 - _active], -80.0, t)
	if _progress >= 1.0:
		previous.stop()
		set_process(false)


# Keep both tracks and any unfinished map crossfade at their current position.
var _fight_count := 0
var _previous_mode: ProcessMode = Node.PROCESS_MODE_INHERIT

func suspend_for_fight() -> void:
	if _fight_count == 0:
		_previous_mode = process_mode
		process_mode = Node.PROCESS_MODE_DISABLED
	_fight_count += 1


func resume_after_fight() -> void:
	if _fight_count == 0:
		return
	_fight_count -= 1
	if _fight_count == 0:
		process_mode = _previous_mode
