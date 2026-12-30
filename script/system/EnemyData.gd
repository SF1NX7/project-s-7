@tool
extends Resource
class_name EnemyData
## One enemy archetype. Set everything in Inspector.

@export_group("Enemy Rank")
## Базовый ранг. У отдельного маркера можно задать другой.
@export_enum("Без ранга:-2","E:0","D:1","C:2","B:3","A:4","S:5") var default_rank := -2
## Применять множители характеристик и бонусы шансов.
@export var use_rank_stats := true
## Применять настройку интеллекта из таблицы рангов.
@export var use_rank_ai := true
## Отображать эффекты и рамку ранга.
@export var use_rank_visuals := true
## Менять золото и опыт за убийство.
@export var use_rank_rewards := true
@export_group("")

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

@export_group("Fight Shadow", "fight_shadow_")
## Включить тень.
@export var fight_shadow_enabled := true
## Auto измеряет непрозрачную часть первого кадра покоя. Manual использует ширину и высоту ниже.
@export_enum("Auto", "Manual") var fight_shadow_size_mode := 0
## Ширина в пикселях в режиме Manual.
@export_range(1, 2048, 1) var fight_shadow_width := 80.0
## Высота в пикселях в режиме Manual.
@export_range(1, 512, 1) var fight_shadow_height := 14.0
## Множитель ширины после расчёта размера.
@export_range(0.05, 4, 0.05) var fight_shadow_width_multiplier := 1.0
## Множитель высоты после расчёта размера.
@export_range(0.05, 4, 0.05) var fight_shadow_height_multiplier := 1.0
## Смещение от нижнего края видимого силуэта. Положительный Y опускает тень.
@export var fight_shadow_offset := Vector2.ZERO
## Учитывать масштаб персонажа при расчёте размера тени.
@export var fight_shadow_follow_sprite_scale := true
## Цвет тени. Прозрачность задаётся отдельно.
@export_color_no_alpha var fight_shadow_color := Color("#211628")
## Непрозрачность центра от 0 до 1.
@export_range(0, 1, 0.01) var fight_shadow_opacity := 0.35
## Ступенчатый контур вместо гладкого овала.
@export var fight_shadow_pixelated := true
## Шаг пиксельного контура.
@export_range(1, 8, 1) var fight_shadow_pixel_size := 2
## Постепенное ослабление тени к краям.
@export var fight_shadow_soft_edges := true
## Доля радиуса для перехода прозрачности.
@export_range(0, 0.95, 0.01) var fight_shadow_softness := 0.48
## Число градаций мягкого края.
@export_range(1, 12, 1) var fight_shadow_layers := 3
## Дополнительная тёмная область в центре.
@export var fight_shadow_inner_shadow := false
## Слегка менять форму при ходьбе и перемещении.
@export var fight_shadow_dynamic_shadow := false
## Расширять тень во время атаки.
@export var fight_shadow_attack_reaction := false
## Менять форму при уклонении.
@export var fight_shadow_evasion_reaction := false
## Слабая пульсация в покое.
@export var fight_shadow_breathing := false

@export_group("Tactical Shadow", "tactical_shadow_")
## Включить тень.
@export var tactical_shadow_enabled := true
## Auto измеряет непрозрачную часть первого кадра покоя. Manual использует ширину и высоту ниже.
@export_enum("Auto", "Manual") var tactical_shadow_size_mode := 0
## Ширина в пикселях в режиме Manual.
@export_range(1, 2048, 1) var tactical_shadow_width := 22.0
## Высота в пикселях в режиме Manual.
@export_range(1, 512, 1) var tactical_shadow_height := 6.0
## Множитель ширины после расчёта размера.
@export_range(0.05, 4, 0.05) var tactical_shadow_width_multiplier := 1.0
## Множитель высоты после расчёта размера.
@export_range(0.05, 4, 0.05) var tactical_shadow_height_multiplier := 1.0
## Смещение от нижнего края видимого силуэта. Положительный Y опускает тень.
@export var tactical_shadow_offset := Vector2.ZERO
## Учитывать масштаб персонажа при расчёте размера тени.
@export var tactical_shadow_follow_sprite_scale := true
## Цвет тени. Прозрачность задаётся отдельно.
@export_color_no_alpha var tactical_shadow_color := Color("#211628")
## Непрозрачность центра от 0 до 1.
@export_range(0, 1, 0.01) var tactical_shadow_opacity := 0.35
## Ступенчатый контур вместо гладкого овала.
@export var tactical_shadow_pixelated := true
## Шаг пиксельного контура.
@export_range(1, 8, 1) var tactical_shadow_pixel_size := 1
## Постепенное ослабление тени к краям.
@export var tactical_shadow_soft_edges := true
## Доля радиуса для перехода прозрачности.
@export_range(0, 0.95, 0.01) var tactical_shadow_softness := 0.48
## Число градаций мягкого края.
@export_range(1, 12, 1) var tactical_shadow_layers := 3
## Дополнительная тёмная область в центре.
@export var tactical_shadow_inner_shadow := false
## Слегка менять форму при ходьбе и перемещении.
@export var tactical_shadow_dynamic_shadow := false
## Расширять тень во время атаки.
@export var tactical_shadow_attack_reaction := false
## Менять форму при уклонении.
@export var tactical_shadow_evasion_reaction := false
## Слабая пульсация в покое.
@export var tactical_shadow_breathing := false
