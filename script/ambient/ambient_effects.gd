@tool
extends CanvasLayer
## Drop this scene into World_1, World_2, BattleMap or another 2D scene.
## Every instance has independent Inspector values. Visual only.

@export_group("General")
## Привязать пыль, звёзды, птиц и облака к миру. Выключите для прежнего экранного режима.
@export var world_space := true
@export var effects_enabled: bool = true
@export var preview_in_editor: bool = true
@export_range(0.0, 2.0, 0.05) var intensity: float = 1.0

@export_group("Particle Bounds")
## Показывать пыль и светлячков только на занятых клетках выбранных слоёв.
@export var limit_to_tiles := false
## Пустой список использует Ground и Walls рядом с AmbientEffects. Для своего набора укажите слои с общей сеткой и одинаковым положением.
@export var particle_layers: Array[TileMapLayer] = []

@export_group("Layering / UI")
## Raise existing menu_ui / DialogueUI CanvasLayers above the atmosphere at runtime.
@export var keep_interface_above_effects: bool = true
@export var interface_canvas_names: PackedStringArray = PackedStringArray(["menu_ui", "DialogueUI"])

@export_group("Blend Modes")
## Normal (alpha), Add, Subtract, Multiply — independently per effect.
@export_enum("Normal", "Add", "Subtract", "Multiply") var cloud_blend_mode: int = 0
@export_enum("Normal", "Add", "Subtract", "Multiply") var bird_blend_mode: int = 0
@export_enum("Normal", "Add", "Subtract", "Multiply") var dust_blend_mode: int = 0
@export_enum("Normal", "Add", "Subtract", "Multiply") var star_blend_mode: int = 0


@export_group("Clouds")
@export var clouds_enabled: bool = true
@export var cloud_color: Color = Color(0.93, 0.95, 1.0, 1.0)
@export_range(0.0, 1.0, 0.01) var cloud_opacity: float = 0.22
@export_range(0.0, 1.0, 0.01) var cloud_coverage: float = 0.65
@export_range(0.3, 12.0, 0.1) var cloud_scale: float = 2.5
@export_range(0.01, 0.5, 0.01) var cloud_softness: float = 0.14
@export_range(1.0, 32.0, 1.0) var cloud_pixel_size: float = 2.0
@export_range(0.0, 1.0, 0.01) var cloud_edge_blur: float = 0.42
@export_range(0.0, 2.0, 0.05) var cloud_warp_strength: float = 0.65
## Cloud movement speed in cloud-pattern units per second.
@export_range(0.0, 2.0, 0.01) var cloud_speed: float = 0.055
@export var cloud_direction: Vector2 = Vector2(1.0, 0.15) # Legacy: retained for old scene compatibility
@export_enum("Right", "Left", "Up", "Down", "Random") var cloud_direction_mode: int = 0
@export var cloud_random_movement: bool = true
@export_range(0.0, 2.0, 0.05) var cloud_random_strength: float = 0.35
@export_range(0.01, 3.0, 0.01) var cloud_random_frequency: float = 0.15
## Optional RGBA PNG: when assigned, replaces generated cloud noise.
@export var cloud_texture: Texture2D
@export_range(0.2, 16.0, 0.1) var cloud_texture_tiles: float = 2.0
@export_range(0.0, 1.0, 0.01) var cloud_texture_alpha_cutoff: float = 0.02


@export_group("Random Motion")
## When enabled, clouds, birds and dust drift randomly without teleporting.
@export var random_movement: bool = true
@export_range(0.0, 2.0, 0.05) var random_strength: float = 0.35
@export_range(0.01, 2.0, 0.01) var random_frequency: float = 0.15
@export var random_seed: int = 12345

@export_group("Birds")
@export var birds_enabled: bool = false
@export_range(0, 30, 1) var bird_count: int = 4
@export_range(4.0, 40.0, 1.0) var bird_size: float = 12.0
@export_range(1.0, 160.0, 1.0) var bird_speed: float = 24.0
@export var bird_color: Color = Color(0.1, 0.13, 0.2, 0.62)
## Optional SpriteFrames: if set, choose an animation such as "fly".
@export var bird_sprite_frames: SpriteFrames
@export var bird_animation: StringName = &"fly"
@export_range(1.0, 30.0, 1.0) var bird_fps: float = 6.0
@export_enum("Right", "Left", "Up", "Down", "Random") var bird_direction_mode: int = 0
@export var bird_random_movement: bool = true
@export_range(0.0, 2.0, 0.05) var bird_random_strength: float = 0.35
@export_range(0.01, 3.0, 0.01) var bird_random_frequency: float = 0.15
@export var bird_texture: Texture2D
@export_range(1.0, 16.0, 1.0) var bird_pixel_size: float = 1.0


@export_group("Dust / Floating Objects")
@export var dust_enabled: bool = false
@export_range(0, 150, 1) var dust_count: int = 22
@export_range(0.5, 10.0, 0.5) var dust_size: float = 2.0
@export_range(0.0, 70.0, 1.0) var dust_speed: float = 9.0
@export var dust_color: Color = Color(1.0, 0.95, 0.78, 0.35)
## For leaves/sparkles, assign a small pixel-art Texture2D.
@export var dust_texture: Texture2D
@export_enum("Right", "Left", "Up", "Down", "Random") var dust_direction_mode: int = 4
@export var dust_random_movement: bool = true
@export_range(0.0, 2.0, 0.05) var dust_random_strength: float = 0.35
@export_range(0.01, 3.0, 0.01) var dust_random_frequency: float = 0.15
@export_range(1.0, 16.0, 1.0) var dust_pixel_size: float = 1.0


@export_group("Stars / Fireflies")
@export var stars_enabled: bool = false
@export_range(0, 150, 1) var star_count: int = 30
@export_range(1.0, 8.0, 1.0) var star_size: float = 2.0
@export_range(0.0, 10.0, 0.1) var star_twinkle_speed: float = 1.3
@export var star_color: Color = Color(1.0, 0.98, 0.76, 0.8)
@export_enum("Right", "Left", "Up", "Down", "Random") var star_direction_mode: int = 4
@export_range(0.0, 100.0, 0.5) var star_speed: float = 3.0
@export var star_random_movement: bool = true
@export_range(0.0, 2.0, 0.05) var star_random_strength: float = 0.35
@export_range(0.01, 3.0, 0.01) var star_random_frequency: float = 0.15
@export var star_texture: Texture2D
@export_range(1.0, 16.0, 1.0) var star_pixel_size: float = 1.0


var _shader_material: ShaderMaterial
var _current_cloud_blend: int = -1
var _cloud_offset: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _last_seed: int = -2147483648
var _last_view_size: Vector2 = Vector2.ZERO
var _last_counts: Vector3i = Vector3i(-1, -1, -1)
var _ui_scan_elapsed: float = 0.0


@onready var _cloud_rect: ColorRect = $CloudOverlay
@onready var _objects: Control = $ObjectsOverlay


func _ready() -> void:
    # Keep the overlay full-screen. Project world coordinates inside each effect.
    process_priority = 100
    follow_viewport_enabled = false
    transform = Transform2D.IDENTITY
    process_mode = Node.PROCESS_MODE_ALWAYS
    _shader_material = ShaderMaterial.new()
    _update_cloud_blend()
    _cloud_rect.material = _shader_material
    _cloud_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _objects.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _objects.set("ambient_root", self)
    _reset_objects()
    if not Engine.is_editor_hint() and keep_interface_above_effects:
        _refresh_existing_ui_layers()
        get_tree().node_added.connect(_on_tree_node_added)
    set_process(true)


func _process(delta: float) -> void:
    if _shader_material == null or not is_instance_valid(_objects):
        return
    # UI scenes may be renamed/reparented or enabled after entering the map.
    # A small periodic check prevents decorative CanvasLayer from covering UI.
    if not Engine.is_editor_hint() and keep_interface_above_effects:
        _ui_scan_elapsed += delta
        if _ui_scan_elapsed >= 0.35:
            _ui_scan_elapsed = 0.0
            _refresh_existing_ui_layers()
    var draw_effects: bool = effects_enabled and (not Engine.is_editor_hint() or preview_in_editor)
    _cloud_rect.visible = draw_effects and clouds_enabled
    _objects.visible = draw_effects
    if not draw_effects:
        return

    var view_size: Vector2 = get_viewport().get_visible_rect().size
    if view_size.x <= 0.0 or view_size.y <= 0.0:
        return

    var current_counts := Vector3i(bird_count, dust_count, star_count)
    if random_seed != _last_seed or view_size != _last_view_size or current_counts != _last_counts:
        _reset_objects()
        _last_seed = random_seed
        _last_view_size = view_size
        _last_counts = current_counts

    _elapsed += delta
    _update_cloud_blend()
    if _objects.has_method("sync_blend_modes"):
        _objects.call("sync_blend_modes")
    _shader_material.set_shader_parameter("cloud_color", cloud_color)
    _shader_material.set_shader_parameter("cloud_opacity", cloud_opacity * intensity)
    _shader_material.set_shader_parameter("cloud_coverage", cloud_coverage)
    _shader_material.set_shader_parameter("cloud_scale", cloud_scale)
    _shader_material.set_shader_parameter("cloud_softness", cloud_softness)
    _shader_material.set_shader_parameter("cloud_pixel_size", cloud_pixel_size)
    _shader_material.set_shader_parameter("cloud_offset", Vector2.ZERO)
    _shader_material.set_shader_parameter("cloud_direction_mode", cloud_direction_mode)
    _shader_material.set_shader_parameter("cloud_speed", cloud_speed)
    _shader_material.set_shader_parameter("cloud_random_movement", cloud_random_movement)
    _shader_material.set_shader_parameter("cloud_random_strength", cloud_random_strength)
    _shader_material.set_shader_parameter("cloud_random_frequency", cloud_random_frequency)
    _shader_material.set_shader_parameter("cloud_edge_blur", cloud_edge_blur)
    _shader_material.set_shader_parameter("cloud_warp_strength", cloud_warp_strength)
    var camera_inverse := get_viewport().get_canvas_transform().affine_inverse() if world_space else Transform2D.IDENTITY
    _shader_material.set_shader_parameter("map_origin", camera_inverse.origin)
    _shader_material.set_shader_parameter("map_x", camera_inverse.x)
    _shader_material.set_shader_parameter("map_y", camera_inverse.y)
    _shader_material.set_shader_parameter("viewport_size", view_size)
    _shader_material.set_shader_parameter("cloud_texture_enabled", cloud_texture != null)
    _shader_material.set_shader_parameter("cloud_texture", cloud_texture)
    _shader_material.set_shader_parameter("cloud_texture_tiles", cloud_texture_tiles)
    _shader_material.set_shader_parameter("cloud_texture_alpha_cutoff", cloud_texture_alpha_cutoff)
    if _objects.has_method("advance"):
        _objects.call("advance", delta, _elapsed, view_size)
    if _objects.has_method("request_redraw"):
        _objects.call("request_redraw")


func _reset_objects() -> void:
    if is_instance_valid(_objects) and _objects.has_method("reset"):
        _objects.call("reset", random_seed, get_viewport().get_visible_rect().size)

## Shared direction indices used by Clouds, Birds, Dust and Stars.
func _mode_vector(mode: int) -> Vector2:
    match mode:
        0:
            return Vector2.RIGHT
        1:
            return Vector2.LEFT
        2:
            return Vector2.UP
        3:
            return Vector2.DOWN
        _:
            return Vector2.ZERO


## CanvasItem shader blend modes cannot be selected by a uniform.
## Copy the shader only when the Inspector mode changes.
func _update_cloud_blend() -> void:
    var mode: int = clampi(cloud_blend_mode, 0, 3)
    if _current_cloud_blend == mode and _shader_material.shader != null:
        return
    var source: Shader = preload("res://shader/ambient/ambient_clouds.gdshader")
    var blend_keywords: Array[String] = ["blend_mix", "blend_add", "blend_sub", "blend_mul"]
    var local_shader := Shader.new()
    local_shader.code = source.code.replace("blend_mix", blend_keywords[mode])
    _shader_material.shader = local_shader
    _current_cloud_blend = mode


## Only the existing UI layers are raised. No scene files or scripts are replaced.
## Identify existing project UI by its scene/script AND by typical node labels.
## Scene roots may be renamed in World_2, so exact name comparison alone is unsafe.
func _is_interface_node(node: Node) -> bool:
    var node_name: String = String(node.name).to_lower()
    for configured_name in interface_canvas_names:
        if node_name == String(configured_name).to_lower():
            return true
    for marker in ["dialogueui", "dialogue_ui", "menu_ui", "menuui", "inventoryscreen", "inventory_screen", "equipscreen", "equip_screen", "magicscreen", "magic_screen", "statusscreen", "status_screen"]:
        if node_name.contains(marker):
            return true

    var path: String = String(node.scene_file_path).to_lower()
    var scr: Script = node.get_script() as Script
    if scr != null:
        path += " " + String(scr.resource_path).to_lower()
    for marker in ["/scene/ui/menu_ui.tscn", "/script/ui/menu_ui.gd", "/scene/ui/dialogue_ui.tscn", "/script/ui/dialogue_ui.gd", "/scene/ui/inventoryscreen.tscn", "/script/ui/inventory_screen.gd"]:
        if path.contains(marker):
            return true
    return false


func _has_interface_in_subtree(node: Node) -> bool:
    # UI CanvasLayers may wrap the actual menu root in a generic named node.
    var pending: Array[Node] = [node]
    var searched: int = 0
    while not pending.is_empty() and searched < 600:
        var current: Node = pending.pop_back()
        searched += 1
        if _is_interface_node(current):
            return true
        # Nested CanvasLayers set their own order separately.
        for child in current.get_children():
            if child is CanvasLayer:
                continue
            pending.append(child)
    return false


func _protect_ui_layer(node: Node) -> void:
    if not keep_interface_above_effects or Engine.is_editor_hint():
        return
    if not is_instance_valid(node) or not node is CanvasLayer or node == self:
        return
    var ui_layer: CanvasLayer = node as CanvasLayer
    if ui_layer.get_viewport() != get_viewport():
        return
    if not _has_interface_in_subtree(ui_layer):
        return
    if ui_layer.layer <= layer:
        ui_layer.layer = layer + 1


func _on_tree_node_added(node: Node) -> void:
    if node is CanvasLayer and not Engine.is_editor_hint():
        call_deferred("_protect_ui_layer", node)


func _refresh_existing_ui_layers() -> void:
    if not is_inside_tree() or Engine.is_editor_hint():
        return
    var pending: Array[Node] = [get_tree().root]
    while not pending.is_empty():
        var node: Node = pending.pop_back()
        if node is CanvasLayer:
            _protect_ui_layer(node)
        for child in node.get_children():
            pending.append(child)
