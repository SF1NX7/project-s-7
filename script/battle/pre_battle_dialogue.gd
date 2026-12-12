extends Control

## Pre-battle story scene: events (storyboard) or legacy lines.
## Reuses DialogueUI and the original battle transition.
const MAX_AUDIO: CharacterAudioProfile = preload("res://audio/character_audio/max_audio.tres")
const INTRO_FADE: PackedScene = preload("res://scene/battle/PreBattleFadeOverlay.tscn")

@export_group("Тест сцены (F6)")
@export var test_sequence: PreBattleDialogueSequence
@export_file("*.tscn") var test_battle_scene: String = "res://scene/battle/BattleTest.tscn"

@onready var dialogue_ui: DialogueUI = $DialogueUI
@onready var fade_layer: FadeLayer = $FadeLayer
@onready var backdrop: TextureRect = $Backdrop
@onready var backdrop_color: ColorRect = $BackdropColor
@onready var backdrop_dim: ColorRect = $BackdropDim

var _max_audio: CharacterAudioProfile
var _sequence: PreBattleDialogueSequence
var _battle_scene: String = ""
var _running: bool = false
var _waiting_for_image_input: bool = false

signal image_advanced

func _ready() -> void:
    var root: Window = get_tree().root
    if root.has_meta("pre_battle_player_voice"):
        _max_audio = root.get_meta("pre_battle_player_voice") as CharacterAudioProfile
        root.remove_meta("pre_battle_player_voice")
    if _max_audio == null:
        _max_audio = MAX_AUDIO
    _sequence = root.get_meta("pre_battle_sequence", null) as PreBattleDialogueSequence
    _battle_scene = str(root.get_meta("pre_battle_destination", ""))
    if root.has_meta("pre_battle_sequence"):
        root.remove_meta("pre_battle_sequence")
    if root.has_meta("pre_battle_destination"):
        root.remove_meta("pre_battle_destination")
    if _sequence == null:
        _sequence = test_sequence
    if _battle_scene.is_empty():
        _battle_scene = test_battle_scene
    if _sequence != null:
        backdrop_color.color = _sequence.background_color
        backdrop.texture = _sequence.background_texture
        backdrop.visible = backdrop.texture != null
        backdrop_dim.color = Color(0, 0, 0, _sequence.background_dim)
    set_process_input(true)
    call_deferred("_run")

func _input(event: InputEvent) -> void:
    if not _waiting_for_image_input:
        return
    if event.is_action_pressed("ui_accept") or event.is_action_pressed("action"):
        _waiting_for_image_input = false
        image_advanced.emit()
        get_viewport().set_input_as_handled()

func _run() -> void:
    if _running:
        return
    _running = true
    if _sequence == null:
        push_warning("PreBattleDialogue: sequence not assigned; opening battle.")
        await _finish_and_enter_battle()
        return

    if not _sequence.events.is_empty():
        for step in _sequence.events:
            if step == null:
                continue
            match step.kind:
                PreBattleEvent.Kind.DIALOGUE:
                    await _display_dialogue(step)
                PreBattleEvent.Kind.IMAGE:
                    _set_image(step)
                    if step.hold_seconds > 0.0:
                        await get_tree().create_timer(step.hold_seconds).timeout
                    else:
                        _waiting_for_image_input = true
                        await image_advanced
                PreBattleEvent.Kind.IMAGE_AND_DIALOGUE:
                    _set_image(step)
                    await _display_dialogue(step)
                PreBattleEvent.Kind.FADE:
                    if step.fade_to_black:
                        await fade_layer.fade_out(step.fade_seconds)
                    else:
                        await fade_layer.fade_in(step.fade_seconds)
                PreBattleEvent.Kind.WAIT:
                    if step.wait_seconds > 0.0:
                        await get_tree().create_timer(step.wait_seconds).timeout
                PreBattleEvent.Kind.BATTLE:
                    break
    else:
        # Legacy sequence resources remain fully compatible.
        for entry in _sequence.lines:
            if entry != null:
                await _display_dialogue(entry)

    await _finish_and_enter_battle()

func _set_image(step: PreBattleEvent) -> void:
    if step.clear_image:
        backdrop.texture = null
        backdrop.visible = false
    elif step.image != null:
        backdrop.texture = step.image
        backdrop.visible = true

func _display_dialogue(entry: Resource) -> void:
    var spoken: String = str(entry.get("text"))
    if spoken.strip_edges().is_empty():
        return
    var speaker: Resource = entry.get("speaker_data") as Resource
    if speaker is EnemyCatalog:
        speaker = speaker.find_enemy(entry.get("speaker_enemy_id"))
    var name: String = _speaker_name(entry, speaker) if bool(entry.get("show_speaker_name")) else ""
    var silent_prefix_length: int = 0
    if not name.is_empty():
        # Prevent resource names from injecting BBCode.
        var safe_name: String = name.replace("[", "［").replace("]", "］")
        spoken = "[b]%s[/b]\n%s" % [safe_name, spoken]
        silent_prefix_length = safe_name.length() + 1
    var show_picture: bool = bool(entry.get("show_portrait"))
    var portrait_tex: Texture2D = _speaker_portrait(entry, speaker) if show_picture else null
    var lines: Array[String] = [spoken]
    _apply_dialogue_layout(show_picture)
    var voice_profile: CharacterAudioProfile
    if speaker is HeroData and speaker.hero_name == "Max":
        voice_profile = _max_audio
    dialogue_ui.start_dialogue(lines, portrait_tex, speaker, silent_prefix_length, voice_profile)
    await dialogue_ui.finished

func _speaker_name(entry: Resource, speaker: Resource) -> String:
    var custom_name: String = str(entry.get("speaker_name")).strip_edges()
    if not custom_name.is_empty():
        return custom_name
    return _speaker_property(speaker, ["hero_name", "display_name", "npc_name", "name"])

func _speaker_portrait(entry: Resource, data: Resource) -> Texture2D:
    var custom_portrait: Texture2D = entry.get("speaker_portrait") as Texture2D
    if custom_portrait != null:
        return custom_portrait
    if data == null:
        return null
    for field in ["portrait", "portrait_idle", "portrait_normal"]:
        if _has_property(data, field):
            var texture: Texture2D = data.get(field) as Texture2D
            if texture != null:
                return texture
    return null

func _speaker_property(source: Resource, fields: Array) -> String:
    if source == null:
        return ""
    for field in fields:
        if _has_property(source, field):
            var value: String = str(source.get(field))
            if not value.strip_edges().is_empty():
                return value
    return ""

func _has_property(source: Resource, prop: String) -> bool:
    for info in source.get_property_list():
        if str(info.get("name", "")) == prop:
            return true
    return false

func _finish_and_enter_battle() -> void:
    _waiting_for_image_input = false
    dialogue_ui.set_process_input(false)
    var fade_duration: float = 0.65
    var reveal_duration: float = 0.65
    if _sequence != null:
        fade_duration = _sequence.fade_to_battle_seconds
        reveal_duration = _sequence.reveal_battle_seconds
    await fade_layer.fade_out(fade_duration)
    var overlay: CanvasLayer = INTRO_FADE.instantiate() as CanvasLayer
    overlay.set("destination", _battle_scene)
    overlay.set("reveal_seconds", reveal_duration)
    get_tree().root.add_child(overlay)


# Local layout override ONLY for the pre-battle DialogueUI instance.
# The global-map dialogue UI and its script stay untouched.
var _normal_text_frame_layout: Dictionary = {}
var _normal_text_layout: Dictionary = {}
var _layout_captured: bool = false

func _capture_layout(control: Control) -> Dictionary:
    return {
        "anchor_left": control.anchor_left,
        "anchor_top": control.anchor_top,
        "anchor_right": control.anchor_right,
        "anchor_bottom": control.anchor_bottom,
        "offset_left": control.offset_left,
        "offset_top": control.offset_top,
        "offset_right": control.offset_right,
        "offset_bottom": control.offset_bottom,
    }

func _restore_layout(control: Control, layout: Dictionary) -> void:
    if layout.is_empty():
        return
    control.anchor_left = float(layout["anchor_left"])
    control.anchor_top = float(layout["anchor_top"])
    control.anchor_right = float(layout["anchor_right"])
    control.anchor_bottom = float(layout["anchor_bottom"])
    control.offset_left = float(layout["offset_left"])
    control.offset_top = float(layout["offset_top"])
    control.offset_right = float(layout["offset_right"])
    control.offset_bottom = float(layout["offset_bottom"])

func _apply_dialogue_layout(show_portrait: bool) -> void:
    var portrait_control: TextureRect = dialogue_ui.portrait
    var text_control: RichTextLabel = dialogue_ui.dialogue_text
    if portrait_control == null or text_control == null:
        return
    var text_frame: Control = text_control.get_parent() as Control
    if text_frame == null:
        return
    if not _layout_captured:
        _normal_text_frame_layout = _capture_layout(text_frame)
        _normal_text_layout = _capture_layout(text_control)
        _layout_captured = true
    portrait_control.visible = show_portrait
    if show_portrait:
        _restore_layout(text_frame, _normal_text_frame_layout)
        _restore_layout(text_control, _normal_text_layout)
    else:
        # Expand the existing text frame into the portrait's former space.
        text_frame.anchor_left = 0.013
        text_frame.anchor_right = 0.987
        text_frame.offset_left = 0.0
        text_frame.offset_right = 0.0
        # The source dialogue UI has unusual text offsets; replace them
        # for portrait-free narration so the text starts near the left edge.
        text_control.anchor_left = 0.0
        text_control.anchor_top = 0.0
        text_control.anchor_right = 1.0
        text_control.anchor_bottom = 1.0
        text_control.offset_left = 18.0
        text_control.offset_top = 12.0
        text_control.offset_right = -18.0
        text_control.offset_bottom = -12.0
