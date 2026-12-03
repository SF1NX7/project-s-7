@tool
extends CanvasLayer
## Drop this scene into World_1, World_2, BattleMap or another 2D scene.
## Every instance has independent Inspector values. Visual only.

@export_group("General")
@export var effects_enabled: bool = true
@export var preview_in_editor: bool = true
@export_range(0.0, 2.0, 0.05) var intensity: float = 1.0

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
var _cloud_offset: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _last_seed: int = -2147483648
var _last_view_size: Vector2 = Vector2.ZERO
var _last_counts: Vector3i = Vector3i(-1, -1, -1)

@onready var _cloud_rect: ColorRect = $CloudOverlay
@onready var _objects: Control = $ObjectsOverlay


func _ready() -> void:
    # Always draw in fixed screen coordinates: ignore the world's Camera2D.
    follow_viewport_enabled = false
    transform = Transform2D.IDENTITY
    process_mode = Node.PROCESS_MODE_ALWAYS
    _shader_material = ShaderMaterial.new()
    _shader_material.shader = preload("res://shader/ambient/ambient_clouds.gdshader")
    _cloud_rect.material = _shader_material
    _cloud_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _objects.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _objects.set("ambient_root", self)
    _reset_objects()
    set_process(true)


func _process(delta: float) -> void:
    if _shader_material == null or not is_instance_valid(_objects):
        return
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
    # The shader uses TIME for cloud motion. This works in the 2D editor viewport
    # as well as at runtime, and cannot be affected by Camera2D movement.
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
    _shader_material.set_shader_parameter("viewport_size", view_size)
    _shader_material.set_shader_parameter("cloud_texture_enabled", cloud_texture != null)
    _shader_material.set_shader_parameter("cloud_texture", cloud_texture)
    _shader_material.set_shader_parameter("cloud_texture_tiles", cloud_texture_tiles)
    _shader_material.set_shader_parameter("cloud_texture_alpha_cutoff", cloud_texture_alpha_cutoff)
    _objects.call("advance", delta, _elapsed, view_size)
    _objects.queue_redraw()


func _reset_objects() -> void:
    if is_instance_valid(_objects):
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
