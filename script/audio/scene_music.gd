extends Node
## Place SceneMusic.tscn once in a world/battle scene and assign a stream in Inspector.

@export_group("Scene Music")
@export var music: AudioStream
@export_range(-60.0, 6.0, 0.5) var volume_db: float = -8.0
@export_range(0.0, 5.0, 0.05) var fade_seconds: float = 1.2


func _ready() -> void:
    if Engine.is_editor_hint() or music == null:
        return
    var manager: Node = get_node_or_null("/root/Audio_Manager")
    if manager != null and manager.has_method("change_music"):
        manager.call("change_music", music, fade_seconds, volume_db)
    else:
        push_warning("SceneMusic: add Audio_Manager to Project Settings > Globals > Autoload.")
