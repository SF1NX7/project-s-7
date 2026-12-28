extends Node
## Place SceneMusic.tscn once in a world/battle scene and assign a stream in Inspector.

@export_group("Scene Music")
@export var music: AudioStream
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var volume_db: float = -8.0
@export_range(0.0, 5.0, 0.05) var fade_seconds: float = 1.2


var _suspended_manager: Node


func _ready() -> void:
    if Engine.is_editor_hint() or music == null:
        return
    var manager: Node = get_node_or_null("/root/Audio_Manager")
    if get_parent().scene_file_path == "res://scene/battle/FightScene.tscn":
        if manager != null and manager.has_method("suspend_for_fight"):
            _suspended_manager = manager
            manager.call("suspend_for_fight")
        var player := AudioStreamPlayer.new()
        player.name = "FightMusic"
        player.process_mode = Node.PROCESS_MODE_ALWAYS
        player.stream = music
        player.volume_db = volume_db
        add_child(player)
        if fade_seconds > 0.0:
            player.volume_linear = 0.0
            var fade := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
            fade.tween_property(player, "volume_linear", db_to_linear(volume_db), fade_seconds)
        player.play()
        return
    if manager != null and manager.has_method("change_music"):
        manager.call("change_music", music, fade_seconds, volume_db)
    else:
        push_warning("SceneMusic: add Audio_Manager to Project Settings > Globals > Autoload.")


func _exit_tree() -> void:
    if is_instance_valid(_suspended_manager):
        _suspended_manager.call("resume_after_fight")
        _suspended_manager = null
