extends Resource
class_name HeroData

@export_group("Identity")
## Постоянный код карточки. Имя героя также должно быть уникальным.
@export var hero_id: StringName
@export var hero_name: String = "Hero"
@export var profession_name: String = "Class"
@export var portrait: Texture2D

@export_group("Боевые эмоции")
## Idle = обычный portrait выше, его менять не нужно.
@export var portrait_attack: Texture2D
@export var portrait_hit: Texture2D
@export var portrait_victory: Texture2D
@export var portrait_defeat: Texture2D

@export_group("Equipment Permissions")
## Existing flag bits are preserved for saved hero and item resources.
## STAFF = two-handed staff; DAGGER = dual daggers.
## FIST = equipped fist weapons; THROWING = throwing knives and axes.
@export_flags(
	"AXE:1",
	"SWORD:2",
	"MACE:4",
	"BOW:8",
	"STAFF:16",
	"DAGGER:32",
	"ROBE:64",
	"LIGHT_ARMOR:128",
	"HEAVY_ARMOR:256",
	"SPEAR:512",
	"CROSSBOW:1024",
	"FIST:2048",
	"HALBERD:4096",
	"WAND:8192",
	"MAGIC_ORB:16384",
	"MAGIC_GLOVES:32768",
	"WHIP:65536",
	"FLAIL:131072",
	"THROWING:262144"
)
var allowed_profs_mask: int = 0

@export_group("Starting Equipment", "starting_")
## Оружие при новой игре и прямом запуске сцены. Перетащите карточку ItemData. Пустое поле оставляет слот свободным.
@export var starting_weapon: ItemData
## Головной убор героя при старте.
@export var starting_head: ItemData
## Броня или одежда героя при старте.
@export var starting_armor: ItemData
## Обувь героя при старте.
@export var starting_boots: ItemData
## Кольцо героя при старте. Загруженное сохранение имеет приоритет над всем стартовым комплектом.
@export var starting_ring: ItemData

@export_group("Tactical Animations")
## Ходьба и ожидание в четырёх направлениях. При пустом поле используется старая сцена.
@export var tactical_sprite_frames: SpriteFrames
## Смещение изображения относительно центра клетки.
@export var tactical_offset := Vector2(0,-16)
## Скорость анимации шага в кадрах в секунду.
@export_range(1,30,0.5) var tactical_fps := 8.0

@export_group("Battle Animations")
## Individual FightScene SpriteFrames: idle, attack, evasion.
## Keep empty only if the hero has no battle animation resource.
@export var battle_sprite_frames: SpriteFrames

@export_group("Base Stats")
@export var base_stats: StatsBonus = StatsBonus.new()

@export_group("Tactical Movement")
@export_range(0, 24, 1) var base_movement: int = 5
@export_range(-24, 24, 1) var movement_modifier: int = 0

@export_group("Progress")
@export var level: int = 1
@export var xp: int = 0
@export var xp_to_next: int = 100
@export var hp_current: int = 0
@export var mp_current: int = 0

@export_group("Talent")
@export var talent_icon: Texture2D
@export var talent_name: String = ""
@export_multiline var talent_desc: String = ""
## Runtime talent card; independent of the text/icon placeholders.
@export var talent_rule: HeroTalentRule

@export_group("Magic")
@export var magic_tree: HeroMagicTree


@export_group("Audio - Voice")
@export var audio_attack_voice: SoundCue
@export var audio_cast_voice: SoundCue
@export var audio_hit_voice: SoundCue
@export var audio_death_voice: SoundCue
## Short clip played on every letter in a dialogue line. Dialogue ignores cue cooldown.
@export var audio_dialogue_voice: SoundCue

@export_group("Audio - Movement")
@export var audio_footstep: SoundCue

@export_group("Audio - Unarmed Fallback")
## Only used if the equipped weapon has no swing/impact cue.
@export var audio_default_swing: SoundCue
@export var audio_default_impact: SoundCue

@export_group("Audio - Weapon Card Fallback")
## For direct BattleMap testing when EquipScreen was never created.
@export var audio_weapon_card: ItemData


## Calculated totals: never write equipment bonuses into growth/base stats.
func get_equipment_bonuses() -> StatsBonus:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null:
		var service: Node = tree.root.get_node_or_null("Inventory_Service")
		if service != null and service.has_method("get_equipment_bonuses"):
			return service.call("get_equipment_bonuses", hero_name) as StatsBonus
	return StatsBonus.new()

func get_total_stats() -> StatsBonus:
	var base: StatsBonus = base_stats if base_stats != null else StatsBonus.new()
	return base.add(get_equipment_bonuses())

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
