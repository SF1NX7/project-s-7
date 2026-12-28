extends Node
## Attach to FightScene. Link both AnimatedSprite2D nodes in the Inspector.
## Plays a sword whoosh on an attack animation frame; does NOT affect damage timing.

@export_group("Sprite Paths")
@export var hero_sprite: NodePath
@export var enemy_sprite: NodePath

@export_group("Hero Sword")
@export var hero_swing: AudioStream
@export var hero_attack_animation: StringName = &"attack"
@export_range(0, 60, 1) var hero_sound_frame: int = 1
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var hero_volume_db: float = -7.0

@export_group("Enemy Sword")
@export var enemy_swing: AudioStream
@export var enemy_attack_animation: StringName = &"attack"
@export_range(0, 60, 1) var enemy_sound_frame: int = 1
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var enemy_volume_db: float = -7.0

@export_group("Variation")
@export_range(0.0, 0.3, 0.01) var pitch_variation: float = 0.06

var _rng := RandomNumberGenerator.new()
var _hero_player: AudioStreamPlayer
var _enemy_player: AudioStreamPlayer


func _ready() -> void:
    _rng.randomize()
    _hero_player = AudioStreamPlayer.new()
    _hero_player.name = "HeroSwingPlayer"
    add_child(_hero_player)
    _enemy_player = AudioStreamPlayer.new()
    _enemy_player.name = "EnemySwingPlayer"
    add_child(_enemy_player)

    var h: AnimatedSprite2D = null
    var e: AnimatedSprite2D = null
    if not hero_sprite.is_empty():
        h = get_node_or_null(hero_sprite) as AnimatedSprite2D
    if not enemy_sprite.is_empty():
        e = get_node_or_null(enemy_sprite) as AnimatedSprite2D
    if h != null:
        h.frame_changed.connect(_on_hero_frame.bind(h))
        h.animation_changed.connect(_on_hero_frame.bind(h))
    else:
        push_warning("FightSwingAudio: Hero Sprite path is empty or invalid.")
    if e != null:
        e.frame_changed.connect(_on_enemy_frame.bind(e))
        e.animation_changed.connect(_on_enemy_frame.bind(e))
    else:
        push_warning("FightSwingAudio: Enemy Sprite path is empty or invalid.")


func _on_hero_frame(sprite: AnimatedSprite2D) -> void:
    if sprite.animation == hero_attack_animation and sprite.frame == hero_sound_frame:
        _play(_hero_player, hero_swing, hero_volume_db)


func _on_enemy_frame(sprite: AnimatedSprite2D) -> void:
    if sprite.animation == enemy_attack_animation and sprite.frame == enemy_sound_frame:
        _play(_enemy_player, enemy_swing, enemy_volume_db)


func _play(player: AudioStreamPlayer, sound: AudioStream, volume_db: float) -> void:
    if sound == null:
        return
    player.stream = sound
    player.volume_db = volume_db
    player.pitch_scale = 1.0 + _rng.randf_range(-pitch_variation, pitch_variation)
    player.play()
