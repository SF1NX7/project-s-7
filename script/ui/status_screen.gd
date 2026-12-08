extends Control
class_name StatusScreen

signal closed

@export_group("Data")
@export var party: PartyData
@export var show_empty_message: bool = true

# Display tuning (you can tweak in Inspector)
@export_group("Layout")
@export var left_column_pad: int = 0
@export var right_column_pad: int = 0
@export var show_level_on_own_line: bool = true

# Final tree:
# StatusScreen/Background
#   InfoPanel/InfoText
#   TalentPanel/...
#   Portrait
#   NameLabel

@onready var name_label: Label = $Background/NameLabel
@onready var portrait: TextureRect = $Background/Portrait
@onready var info_text: RichTextLabel = $Background/InfoPanel/InfoText
@onready var exp_text: RichTextLabel = $Background/InfoPanel/ExpText
@onready var level_text: RichTextLabel = $Background/InfoPanel/LevelText
@onready var stat_hp: RichTextLabel = $Background/InfoPanel/StatHP
@onready var stat_def: RichTextLabel = $Background/InfoPanel/StatDEF
@onready var stat_mp: RichTextLabel = $Background/InfoPanel/StatMP
@onready var stat_res: RichTextLabel = $Background/InfoPanel/StatRES
@onready var stat_atk: RichTextLabel = $Background/InfoPanel/StatATK
@onready var stat_spd: RichTextLabel = $Background/InfoPanel/StatSPD
@onready var stat_mag: RichTextLabel = $Background/InfoPanel/StatMAG
@onready var stat_luk: RichTextLabel = $Background/InfoPanel/StatLUK
@onready var talent_icon: TextureRect = $Background/TalentPanel/TalentIconFrame/TalentIcon
@onready var talent_text: RichTextLabel = $Background/TalentPanel/TalentText

var _index: int = 0


func _ready() -> void:
	visible = false
	set_process_unhandled_input(false)


func open() -> void:
	visible = true
	set_process_unhandled_input(true)
	_index = clampi(_index, 0, max(_hero_count() - 1, 0))
	_refresh()


func close() -> void:
	visible = false
	set_process_unhandled_input(false)
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("move_up"):
		_step(-1)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("move_down"):
		_step(+1)
		get_viewport().set_input_as_handled()
		return


func _hero_count() -> int:
	if party == null:
		return 0
	return party.heroes.size()


func _step(dir: int) -> void:
	var n := _hero_count()
	if n <= 0:
		_refresh()
		return
	_index = (_index + dir) % n
	if _index < 0:
		_index += n
	_refresh()


func _get_hero() -> HeroData:
	if party == null:
		return null
	if _index < 0 or _index >= party.heroes.size():
		return null
	return party.heroes[_index]


func _clamp_current_to_max(cur: int, maxv: int) -> int:
	if maxv <= 0:
		return 0
	return clampi(cur, 0, maxv)


func _pad(n: int) -> String:
	# Add a little spacing using non-breaking spaces in BBCode.
	# RichTextLabel treats regular spaces normally; this helps align columns.
	var s := ""
	for i in range(max(n, 0)):
		s += " "
	return s


func _refresh() -> void:
	var hero := _get_hero()
	if hero == null:
		if show_empty_message:
			name_label.text = ""
			portrait.texture = null
			info_text.bbcode_enabled = true
			info_text.text = "[center][b]Нет персонажей[/b][/center]\nНазначь PartyData в инспекторе StatusScreen."
			talent_icon.texture = null
			talent_text.bbcode_enabled = true
			talent_text.text = ""
		return

	# Left header above portrait
	name_label.text = hero.hero_name
	portrait.texture = hero.portrait

	var bs: StatsBonus = hero.base_stats if hero.base_stats != null else StatsBonus.new()
	var eb: StatsBonus = _get_equipment_bonus(_index)
	var ts: StatsBonus = _sum_stats(bs, eb)

	var level := hero.level if "level" in hero else 1
	var xp := hero.xp if "xp" in hero else 0
	var xp_to_next := hero.xp_to_next if "xp_to_next" in hero else 100
	var hp_current := hero.hp_current if "hp_current" in hero else bs.hp
	var mp_current := hero.mp_current if "mp_current" in hero else bs.mp

	var talent_name := hero.talent_name if "talent_name" in hero else ""
	var talent_desc := hero.talent_desc if "talent_desc" in hero else ""
	var talent_icon_tex := hero.talent_icon if "talent_icon" in hero else null

	var max_hp: int = ts.hp
	var max_mp: int = ts.mp
	var cur_hp := _clamp_current_to_max(hp_current, max_hp)
	var cur_mp := _clamp_current_to_max(mp_current, max_mp)

	# Header and stats use separate controls to prevent BBCode table wrapping.
	info_text.bbcode_enabled = true
	info_text.scroll_active = false
	info_text.text = "[center][b]%s (%s)[/b][/center]" % [hero.hero_name, hero.profession_name]
	exp_text.text = "EXP: %d / %d" % [xp, xp_to_next]
	level_text.text = "Level %d" % level

	# Every statistic has a dedicated one-line RichTextLabel.
	# The bonus stays green but can no longer increase the height of a row.
	stat_hp.text = "HP: %d / %d%s" % [cur_hp, max_hp, _fmt_bonus(eb.hp)]
	stat_def.text = "DEF: %d%s" % [ts.defense, _fmt_bonus(eb.defense)]
	stat_mp.text = "MP: %d / %d%s" % [cur_mp, max_mp, _fmt_bonus(eb.mp)]
	stat_res.text = "RES: %d%s" % [ts.resistance, _fmt_bonus(eb.resistance)]
	stat_atk.text = "ATK: %d%s" % [ts.attack, _fmt_bonus(eb.attack)]
	stat_spd.text = "SPD: %d%s" % [ts.speed, _fmt_bonus(eb.speed)]
	stat_mag.text = "MAG: %d%s" % [ts.magic, _fmt_bonus(eb.magic)]
	stat_luk.text = "LUK: %d%s" % [ts.luck, _fmt_bonus(eb.luck)]

	# Talent
	talent_icon.texture = talent_icon_tex
	talent_text.bbcode_enabled = true
	if str(talent_name).strip_edges() == "" and str(talent_desc).strip_edges() == "":
		talent_text.text = "[b]Особый талант:[/b]\n—"
	else:
		talent_text.text = "[b]Особый талант: %s[/b]\n%s" % [talent_name, talent_desc]


# ---------------- Equipment bonus helpers ----------------

func _sum_stats(a: StatsBonus, b: StatsBonus) -> StatsBonus:
	var s: StatsBonus = StatsBonus.new()
	s.hp = a.hp + b.hp
	s.mp = a.mp + b.mp
	s.attack = a.attack + b.attack
	s.magic = a.magic + b.magic
	s.defense = a.defense + b.defense
	s.resistance = a.resistance + b.resistance
	s.speed = a.speed + b.speed
	s.luck = a.luck + b.luck
	return s


func _item_bonus(item: Resource) -> StatsBonus:
	# Supports both 'bonus' and 'bonuses' naming (in case ItemData changed).
	if item == null:
		return StatsBonus.new()
	if ("bonuses" in item) and item.bonuses != null:
		return item.bonuses
	if ("bonus" in item) and item.bonus != null:
		return item.bonus
	return StatsBonus.new()


func _get_equipment_bonus(hero_idx: int) -> StatsBonus:
	if party == null or hero_idx < 0 or hero_idx >= party.heroes.size():
		return StatsBonus.new()
	var hero: HeroData = party.heroes[hero_idx]
	return hero.get_equipment_bonuses() if hero != null else StatsBonus.new()


func _fmt_bonus(v: int) -> String:
	if v == 0:
		return ""
	var sign: String = "+" if v > 0 else ""
	return " [color=#7CFF7C](%s%d)[/color]" % [sign, v]
