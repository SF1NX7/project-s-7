@tool
extends Resource
class_name EnemyData
## One enemy archetype. Set everything in Inspector.

enum AIStyle { AGGRESSIVE, DEFENSIVE, PASSIVE, RANGED, SUPPORT }

@export_group("Identity")
@export var enemy_id: StringName = &"goblin"
@export var display_name: String = "Гоблин"
@export var scene: PackedScene
@export var portrait: Texture2D

@export_group("Боевые эмоции")
## Idle использует стандартный portrait из раздела Identity.
## Если слот пуст, FightPanel показывает обычный портрет.
@export var portrait_attack: Texture2D
@export var portrait_hit: Texture2D
@export var portrait_victory: Texture2D
@export var portrait_defeat: Texture2D

@export_group("Tactical Animations")
## Ходьба и ожидание в четырёх направлениях. При пустом поле используется старая сцена.
@export var tactical_sprite_frames: SpriteFrames
## Смещение изображения относительно центра клетки.
@export var tactical_offset := Vector2(0,-16)
## Скорость анимации шага в кадрах в секунду.
@export_range(1,30,0.5) var tactical_fps := 8.0

@export_group("Battle Animations")
## Кадры крупного плана FightScene: idle, attack, evasion.
## Пустой ресурс оставляет прежний механизм отображения.
@export var battle_sprite_frames: SpriteFrames

@export_group("Magic Attachment Points")
## Local pixels relative to the battle sprite offset. Zero preserves the previous trajectory.
@export var magic_cast_point: Vector2 = Vector2.ZERO
@export var magic_impact_point: Vector2 = Vector2.ZERO

@export_group("Base Stats")
@export_range(1, 9999, 1) var max_hp: int = 8
@export_range(0, 9999, 1) var max_mp: int = 0
@export_range(0, 999, 1) var attack: int = 3
@export_range(0, 999, 1) var defense: int = 1
@export_range(0, 999, 1) var speed: int = 1
@export_range(0, 999, 1) var magic: int = 0
@export_range(0, 999, 1) var resistance: int = 0
@export_range(0, 999, 1) var luck: int = 0

@export_group("Tactical Movement")
@export_range(0, 24, 1) var base_movement: int = 4
@export_range(-24, 24, 1) var movement_modifier: int = 0

@export_group("Artificial Intelligence")
## Назначьте New EnemyAIProfile для индивидуального поведения. Пустое поле использует BattleEnemyAI → Fallback Profile.
@export var ai_profile: EnemyAIProfile
# Сохраняем старые данные для карт без обоих профилей.
@export_storage var ai_style: AIStyle = AIStyle.AGGRESSIVE
@export_storage var detection_range: int = 8
@export_storage var attack_range: int = 1
@export_storage var leash_range: int = 8

@export_group("Rewards")
## Level for XP diminishing returns. Each spawned unit may use its own copy of this EnemyData.
@export_range(1, 999, 1) var level: int = 1
@export_range(0, 999999, 1) var experience: int = 5
@export_range(0, 999999, 1) var gold: int = 2

@export_group("Bonus Gold")
## Existing 'gold' field above is guaranteed; bonus coins are rolled on death.
@export_range(0.0, 1.0, 0.01) var bonus_gold_chance: float = 0.0
@export_range(0, 999999, 1) var bonus_gold_min: int = 0
@export_range(0, 999999, 1) var bonus_gold_max: int = 0

@export_group("Item Drops")
## Independent rolls for each entry. Items go to the existing Inventory_Service autoload.
@export var item_drops: Array[EnemyDropEntry] = []
## Legacy single-drop fields remain available for old cards.
@export var drop_item: Resource
@export_range(0.0, 1.0, 0.01) var drop_chance: float = 0.0


func get_movement() -> int:
	return maxi(0, base_movement + movement_modifier)


@export_group("Audio - Voice")
@export var audio_attack_voice: SoundCue
@export var audio_cast_voice: SoundCue
@export var audio_hit_voice: SoundCue
@export var audio_death_voice: SoundCue
## Short clip played on every letter in a dialogue line. Dialogue ignores cue cooldown.
@export var audio_dialogue_voice: SoundCue

@export_group("Audio - Movement")
@export var audio_footstep: SoundCue

@export_group("Audio - Weapon")
@export var audio_weapon_swing: SoundCue
@export var audio_weapon_impact: SoundCue
