@tool
extends Resource

@export_group("Оформление")
## Общий цвет эффектов и интерфейса этого ранга.
@export_color_no_alpha var rank_color := Color.WHITE
## PNG с прозрачным центром. Рисуется поверх любой эмоции.
@export var portrait_frame: Texture2D
@export var tint_frame := false
@export_range(-20,40,1) var frame_margin := 0
@export_range(8,48,1) var letter_size := 14
@export var tactical_letter_offset := Vector2.ZERO
@export var fight_letter_offset := Vector2.ZERO
@export_group("Где показывать")
## Рамка. Можно выбрать оба режима или снять обе галочки.
@export_flags("Карта:1","Бой:2") var frame: int = 3
## Цвет имени. Можно выбрать оба режима или снять обе галочки.
@export_flags("Карта:1","Бой:2") var color_name: int = 3
## Буква на портрете. Можно выбрать оба режима или снять обе галочки.
@export_flags("Карта:1","Бой:2") var portrait_letter: int = 3
## Буква над головой. Можно выбрать оба режима или снять обе галочки.
@export_flags("Карта:1","Бой:2") var overhead_letter: int = 0
## Тонирование. Можно выбрать оба режима или снять обе галочки.
@export_flags("Карта:1","Бой:2") var tint: int = 0
## Контур. Можно выбрать оба режима или снять обе галочки.
@export_flags("Карта:1","Бой:2") var outline: int = 0
## Свечение. Можно выбрать оба режима или снять обе галочки.
@export_flags("Карта:1","Бой:2") var glow: int = 0
## Пульсация цвета. Можно выбрать оба режима или снять обе галочки.
@export_flags("Карта:1","Бой:2") var pulse: int = 0
## Сдвиг оттенка. Можно выбрать оба режима или снять обе галочки.
@export_flags("Карта:1","Бой:2") var palette_shift: int = 0
## Замена выбранного цвета. Можно выбрать оба режима или снять обе галочки.
@export_flags("Карта:1","Бой:2") var selective_color: int = 0
## Аура. Можно выбрать оба режима или снять обе галочки.
@export_flags("Карта:1","Бой:2") var aura: int = 0
## Свет под ногами. Можно выбрать оба режима или снять обе галочки.
@export_flags("Карта:1","Бой:2") var ground_glow: int = 0
## Частицы. Можно выбрать оба режима или снять обе галочки.
@export_flags("Карта:1","Бой:2") var particles: int = 0
@export_group("Спрайт")
@export_range(0,1,0.01) var tint_strength := 0.15
@export_range(1,4,1) var outline_width := 1
@export_range(0,1,0.01) var glow_strength := 0.35
@export_range(0,1,0.01) var pulse_strength := 0.25
@export_range(0,8,0.1) var pulse_speed := 1.5
@export_range(-180,180,1) var hue_degrees := 35.0
## Цвет на исходном спрайте, до тонировки.
@export_color_no_alpha var source_color := Color("#719637")
@export_range(0,1,0.01) var tolerance := 0.18
@export_range(0,1,0.01) var replace_strength := 1.0
@export_range(1,12,1) var aura_radius := 5
@export_range(0,1,0.01) var aura_opacity := 0.35
@export_range(0.5,2,0.01) var tactical_scale := 1.0
@export_range(0.5,2,0.01) var fight_scale := 1.0
@export_group("Свет под ногами")
@export_range(0.1,4,0.05) var glow_size := 1.0
@export_range(0,1,0.01) var glow_opacity := 0.35
@export var ground_offset := Vector2.ZERO
@export_group("Частицы")
@export_range(1,80,1) var amount := 8
@export_range(1,100,1) var speed := 12.0
@export_range(0,1,0.01) var opacity := 0.45
@export_range(1,5,1) var particle_size := 1
@export_group("Множители")
@export_range(0,20,0.05) var max_hp_multiplier := 1.0
@export_range(0,20,0.05) var max_mp_multiplier := 1.0
@export_range(0,20,0.05) var attack_multiplier := 1.0
@export_range(0,20,0.05) var defense_multiplier := 1.0
@export_range(0,20,0.05) var speed_multiplier := 1.0
@export_range(0,20,0.05) var magic_multiplier := 1.0
@export_range(0,20,0.05) var resistance_multiplier := 1.0
@export_range(0,20,0.05) var luck_multiplier := 1.0
@export_range(0,20,0.05) var experience_multiplier := 1.0
@export_range(0,20,0.05) var gold_multiplier := 1.0
@export_group("Бой")
## Прибавка к шансу в процентных пунктах.
@export_range(-100,100,0.5) var critical_bonus := 0.0
@export_range(-100,100,0.5) var dodge_bonus := 0.0
## Меняет только интеллект, сохраняя роль и дальность.
@export_enum("Как в карточке:-1","Basic:0","Tactical:1","Advanced:2","Elite:3") var intelligence := -1
