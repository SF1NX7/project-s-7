extends Node
## One movement-based footsteps controller for every tactical unit.
## Reads SoundCue directly from the existing BattleTurn roster resources.

@export_group("References")
@export var units_path: NodePath = ^"../Units"
@export var turn_path: NodePath = ^"../BattleTurn"

@export_group("Footsteps")
@export_range(8.0, 64.0, 1.0) var distance_per_step_px: float = 24.0
@export var debug_footsteps: bool = true

var _units: Node2D
var _turn: Node
var _tracked: Dictionary = {}
var _reported: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _cue_last_ms: Dictionary = {}
var _sound_players: Array[AudioStreamPlayer] = []
const MAX_FOOTSTEP_VOICES: int = 16

func _ready() -> void:
    _units = get_node_or_null(units_path) as Node2D
    _turn = get_node_or_null(turn_path)
    if _units == null or _turn == null:
        push_error("BattleFootsteps: Units or BattleTurn not found.")
        set_process(false)
        return
    _rng.randomize()
    if debug_footsteps:
        print("BattleFootsteps: monitoring tactical movement.")

func _process(_delta: float) -> void:
    if not is_instance_valid(_units):
        return
    var alive: Dictionary = {}
    for child in _units.get_children():
        var unit: Node2D = child as Node2D
        if unit == null:
            continue
        var id: int = unit.get_instance_id()
        alive[id] = true
        var now: Vector2 = unit.global_position
        if not _tracked.has(id):
            _tracked[id] = {"position": now, "distance": 0.0}
            continue
        var state: Dictionary = _tracked[id]
        var last: Vector2 = state["position"]
        var moved: float = last.distance_to(now)
        state["position"] = now
        if moved > 160.0:
            # A teleport or a spawn reposition should not play footsteps.
            state["distance"] = 0.0
            _tracked[id] = state
            continue
        if moved < 0.001:
            _tracked[id] = state
            continue
        var distance: float = float(state["distance"]) + moved
        if distance >= distance_per_step_px:
            distance = fmod(distance, distance_per_step_px)
            _play_step(unit)
        state["distance"] = distance
        _tracked[id] = state
    for id in _tracked.keys():
        if not alive.has(id):
            _tracked.erase(id)
            _reported.erase(id)

func _play_step(unit: Node2D) -> void:
    var data: Resource = _card_for(unit)
    if data == null:
        _report_once(unit, "No hero/enemy card found in BattleTurn roster.")
        return
    var cue: SoundCue = data.get("audio_footstep") as SoundCue
    if cue == null:
        _report_once(unit, "Audio Footstep is empty in card: " + data.resource_path)
        return
    var sound_manager: Node = get_node_or_null("/root/Sound_Manager")
    var played: bool = false
    if sound_manager != null and sound_manager.has_method("play_cue"):
        played = bool(sound_manager.call("play_cue", cue))
    else:
        # Sound_Manager is not an autoload in some project configurations.
        # Play SoundCue locally without changing project.godot or the music manager.
        played = _play_cue_locally(cue)
    if played and debug_footsteps and not _reported.has(unit.get_instance_id()):
        print("BattleFootsteps: played ", unit.name, " / ", data.resource_path)
        _reported[unit.get_instance_id()] = true
    elif not played and cue.clips.is_empty():
        _report_once(unit, "SoundCue has no clips: " + data.resource_path)

func _play_cue_locally(cue: SoundCue) -> bool:
    var available: Array[AudioStream] = []
    for clip in cue.clips:
        if clip != null:
            available.append(clip)
    if available.is_empty():
        return false

    var now_ms: int = Time.get_ticks_msec()
    var cue_id: int = cue.get_instance_id()
    var last_ms: int = int(_cue_last_ms.get(cue_id, -1000000))
    if now_ms - last_ms < roundi(cue.cooldown_seconds * 1000.0):
        return false

    var output: AudioStreamPlayer = null
    for candidate in _sound_players:
        if not candidate.playing:
            output = candidate
            break
    if output == null:
        if _sound_players.size() >= MAX_FOOTSTEP_VOICES:
            return false
        output = AudioStreamPlayer.new()
        output.name = "FootstepPlayer_%d" % _sound_players.size()
        add_child(output)
        _sound_players.append(output)

    output.stream = available[_rng.randi_range(0, available.size() - 1)]
    output.volume_db = cue.level_for(output.stream)
    output.pitch_scale = maxf(0.1, 1.0 + _rng.randf_range(-cue.random_pitch, cue.random_pitch))
    output.bus = cue.bus if AudioServer.get_bus_index(cue.bus) >= 0 else &"Master"
    output.play()
    _cue_last_ms[cue_id] = now_ms
    return true

func _card_for(unit: Node2D) -> Resource:
    var roster_value: Variant = _turn.get("_roster")
    if not (roster_value is Array):
        return null
    for raw_entry in roster_value:
        if not (raw_entry is Dictionary):
            continue
        var entry: Dictionary = raw_entry
        if entry.get("unit") != unit:
            continue
        var hero: Resource = entry.get("hero") as Resource
        if hero != null:
            return hero
        return entry.get("enemy") as Resource
    return null

func _report_once(unit: Node2D, message: String) -> void:
    if not debug_footsteps or _reported.has(unit.get_instance_id()):
        return
    _reported[unit.get_instance_id()] = true
    push_warning("BattleFootsteps [" + unit.name + "]: " + message)
