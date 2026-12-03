extends CanvasLayer

## This node lives directly under SceneTree.root, so the black screen survives
## scene replacement. It reveals the battle after the first scene frames.
var destination: String = ""
var reveal_seconds: float = 0.65
var _cover: ColorRect

func _ready() -> void:
    layer = 250
    process_mode = Node.PROCESS_MODE_ALWAYS
    _cover = ColorRect.new()
    _cover.name = "Blackout"
    _cover.set_anchors_preset(Control.PRESET_FULL_RECT)
    _cover.mouse_filter = Control.MOUSE_FILTER_STOP
    _cover.color = Color.BLACK
    add_child(_cover)
    call_deferred("_switch_scene")

func _switch_scene() -> void:
    if destination.is_empty():
        push_error("PreBattleFade: battle scene path is empty.")
        queue_free()
        return
    var error: Error = get_tree().change_scene_to_file(destination)
    if error != OK:
        push_error("PreBattleFade: cannot load battle scene: " + destination)
        queue_free()
        return
    await get_tree().process_frame
    await get_tree().process_frame
    var tween: Tween = create_tween()
    tween.tween_property(_cover, "color:a", 0.0, maxf(0.05, reveal_seconds))
    await tween.finished
    queue_free()
