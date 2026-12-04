extends Node
## Reusable footsteps for a 2D actor. Add FootstepAudio as a child of Player/NPC.
## No movement script replacement. Assign Actor Data card in Inspector.

@export_group("References")
@export var actor_path: NodePath = ^".."
@export var actor_data: Resource
@export_group("Footsteps")
@export_range(1.0, 96.0, 1.0) var distance_per_step_px: float = 20.0
@export_range(0.05, 1.0, 0.01) var minimum_step_interval: float = 0.18
@export var only_when_visible: bool = true

var _actor: Node2D
var _last_position: Vector2
var _distance: float = 0.0
var _seconds: float = 0.0

func _ready() -> void:
    _actor = get_node_or_null(actor_path) as Node2D
    if _actor == null:
        set_process(false)
        return
    _last_position = _actor.global_position

func _process(delta: float) -> void:
    if not is_instance_valid(_actor):
        return
    var current: Vector2 = _actor.global_position
    var displacement: float = current.distance_to(_last_position)
    _last_position = current
    # Reset on teleport / scene entry.
    if displacement > distance_per_step_px * 5.0:
        _distance = 0.0
        return
    _seconds += delta
    _distance += displacement
    if _distance < distance_per_step_px or _seconds < minimum_step_interval:
        return
    if only_when_visible and not _actor.is_visible_in_tree():
        return
    _seconds = 0.0
    _distance = 0.0
    if actor_data == null:
        return
    var cue: SoundCue = actor_data.get("audio_footstep") as SoundCue
    var service: Node = get_node_or_null("/root/Sound_Manager")
    if service != null:
        service.call("play_cue", cue)
