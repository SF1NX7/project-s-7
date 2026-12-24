@tool
extends Resource
class_name EnemyAIProfile
## Configuration only. Runtime memory lives in BattleEnemyAI, never in this resource.

enum Behavior { SENTRY, PATROL, AGGRESSIVE, PURSUER, TACTICAL }
enum Intelligence { BASIC, TACTICAL, ADVANCED, ELITE }

enum Role { WARRIOR, ARCHER, MAGE, HEALER, TANK, ASSASSIN, SUPPORT, BOSS }

@export_group("Decision Making")
## Отключите, чтобы юнит пропускал ход.
@export var enabled := true
## Охрана поста, патруль, наступление, преследование или тактика. Последняя задаёт минимум Tactical.
@export var behavior : Behavior = Behavior.PATROL
## Basic ищет ближайшую цель. Tactical оценивает урон. Advanced учитывает угрозы. Elite оценивает ответ и окружение.
@export var intelligence_level : Intelligence = Intelligence.ADVANCED
## Специализация задаёт приоритеты. Дальность оружия и набор заклинаний настраиваются отдельно.
@export var role : Role = Role.WARRIOR
## Разброс оценки вариантов. Для воспроизводимых решений установите 0.
@export_range(0,1,0.01) var randomness := 0.1

@export_group("Personality")
## Стремление к атаке.
@export_range(0,100) var aggression := 60
## Готовность рискнуть здоровьем.
@export_range(0,100) var courage := 50
## Важность ухода из зоны удара.
@export_range(0,100) var self_preservation := 60
## Приоритет общей цели и окружения.
@export_range(0,100) var cooperation := 60
## Желание прикрывать союзников и лечить их.
@export_range(0,100) var loyalty := 50
## Приоритет последнего нападавшего.
@export_range(0,100) var revenge := 65
## Стремление держать строй и не уходить от поста.
@export_range(0,100) var discipline := 60

@export_group("Vision And Territory")
## Дальность обнаружения в клетках.
@export_range(0,64) var detection_range := 8
## Ближняя граница включительно. Для лука без выстрела в упор задайте 2.
@export_range(1,32) var min_attack_range: int = 1
## Предельная дальность включительно. Если меньше минимума, используется минимум.
@export_range(1,32) var attack_range: int = 1
## Diamond — сумма шагов по осям. Cross — прямые. Diagonal — диагонали. Square — квадрат. Custom — заданные клетки.
@export_enum("Diamond","Cross","Diagonal","Square","Custom") var range_shape: int = 0
## Только Custom. Смещения от атакующего в клетках карты. Вправо +X, вниз +Y. Минимум и максимум не применяются.
@export var custom_cells: Array[Vector2i] = []
## Граница перемещения часового и патруля от поста.
@export_range(0,64) var leash_range := 10
## Препятствия Blocked перекрывают обзор и прямую атаку.
@export var require_line_of_sight := false

@export_group("Patrol")
## Максимальное удаление патруля без цели.
@export_range(0,32) var patrol_radius := 3
## Число шагов при патрулировании.
@export_range(0,24) var patrol_max_steps := 3
## Вероятность движения патруля без цели.
@export_range(0,1,0.05) var patrol_move_chance := 0.75
## Возвращаться на пост после потери цели в режиме охраны.
@export var return_to_post := true

@export_group("Aggro Memory")
## Запоминать напавшего на несколько ходов.
@export var remember_attacker := true
## Срок памяти в собственных ходах.
@export_range(0,20) var memory_turns := 3
## Максимальная дальность преследования от поста по памяти.
@export_range(0,64) var pursuit_range := 14
## Заменять запомненную цель новым нападающим.
@export var retarget_on_hit := true

@export_group("Combat Decisions")
## Желаемая дистанция до цели в клетках.
@export_range(1,32) var preferred_distance := 1
## При таком проценте здоровья повышается ценность отступления.
@export_range(0,100) var retreat_hp_percent := 25
## Лечить при этом проценте здоровья и ниже.
@export_range(0,100) var heal_hp_percent := 65
## Разрешить отступление при малом здоровье.
@export var can_retreat := true
## Поощрять прикрытие уязвимых союзников.
@export var can_protect_allies := true
## Разрешить заклинания из списка при наличии MP.
@export var can_use_magic := true
## Карточки Damage и Heal. Расход MP и радиус берутся из карточки.
@export var spells : Array[SpellData] = []
## Использовать личное лечебное средство.
@export var can_use_items := false
## Предмет с Use Effect и положительным HP Restore.
@export var potion : ItemData
## Отдельный запас каждого экземпляра врага на бой.
@export_range(0,20) var potion_count := 1
## Радиус оповещения союзников и согласования общей цели. Ноль отключает.
@export_range(0,32) var alert_range := 4
## Босс переходит к наступлению при этом проценте HP.
@export_range(0,100) var boss_phase_hp := 50

@export_group("Target Priorities")
## Вес недостающего здоровья цели.
@export_range(0,10,0.1) var low_hp_weight := 3.0
## Приоритет сильных противников.
@export_range(0,10,0.1) var threat_weight := 1.0
## Вес расстояния до цели.
@export_range(0,10,0.1) var distance_weight := 1.0
## Бонус за вероятное добивание.
@export_range(0,10,0.1) var kill_priority := 5.0
## Вес ожидаемого входящего урона.
@export_range(0,10,0.1) var safety_weight := 1.0
## Дополнительный приоритет героев из списка лекарей.
@export_range(0,10,0.1) var healer_priority := 2.0
## Приоритет героев с магией выше атаки.
@export_range(0,10,0.1) var mage_priority := 1.0
## Точные имена лекарей из Hero Name.
@export var healer_names : PackedStringArray = []

@export_group("Debug")
## Выводить лучшие варианты и оценки в Output.
@export var print_decisions := false
## Показать зоны физической атаки героев, для Elite также доступную боевую магию.
@export var show_threat_map := false
## Обвести выбранную цель.
@export var show_selected_target := false
## Нарисовать маршрут до начала движения.
@export var show_planned_movement := false
