@tool
extends RefCounted

const HERO = preload("res://script/player/HeroData.gd")
const ENEMY = preload("res://script/system/EnemyData.gd")
const STATS = preload("res://script/system/stats_bonus.gd")
const ITEM = preload("res://script/system/ItemData.gd")
const SPELL = preload("res://script/system/SpellData.gd")
var error := ""
var copies := {}

func clone(v: Variant) -> Variant:
	if v is Array:
		var arr: Array = v.duplicate()
		for i in v.size(): arr[i] = clone(v[i])
		return arr
	if v is Dictionary:
		var dict: Dictionary = v.duplicate()
		for k in v: dict[k] = clone(v[k])
		return dict
	if not v is Resource or v is Script or v is PackedScene: return v
	if v is AudioStream and not v.resource_path.is_empty() and not v.is_built_in(): return v
	if v is Texture2D and not v is AtlasTexture and not v.is_built_in(): return v
	if v.get_script() in [ITEM,SPELL]: return v
	if copies.has(v): return copies[v]
	var r: Resource = v.duplicate(false)
	copies[v] = r
	for p in v.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and p.name not in ["script","resource_path","resource_scene_unique_id"]:
			if p.type in [TYPE_ARRAY,TYPE_DICTIONARY,TYPE_OBJECT]:
				r.set(p.name,clone(v.get(p.name)))
	return r

func frames(walk: bool) -> SpriteFrames:
	var f := SpriteFrames.new()
	f.remove_animation("default")
	var names := ["Up","Right","Down","Left","Idle_up","Idle_right","Idle_down","Idle_left"] if walk else ["idle","attack","evasion"]
	for n in names:
		f.add_animation(n)
		f.set_animation_speed(n,8 if walk else 6)
		f.set_animation_loop(n,walk or n=="idle")
	return f

func make(hero: bool, title: String, code: String, source: Resource = null) -> Resource:
	error = ""
	copies.clear()
	code = code.strip_edges().to_lower()
	title = title.strip_edges()
	if not code.is_valid_ascii_identifier() or title.is_empty() or title.validate_node_name()!=title or title.contains("/") or title.contains("%"):
		error = "Укажите имя без спецсимволов и ID латиницей, например birn_03."
		return null
	var kind: Script = HERO if hero else ENEMY
	if source and source.get_script()!=kind:
		error = "Тип шаблона не совпадает с типом персонажа."
		return null
	var folder := "res://data/heroes/" if hero else "res://scene/battle/enemies/"
	var path := folder+("hero_" if hero else "")+code+".tres"
	if FileAccess.file_exists(path):
		error = "Такой файл уже существует. Выберите другой ID."
		return null
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".tres"): continue
		var existing := load(folder+file)
		if existing and existing.get_script()==kind:
			if str(existing.get("hero_id" if hero else "enemy_id")).to_lower()==code or (hero and str(existing.get("hero_name")).to_lower()==title.to_lower()):
				error = "ID или имя героя уже занято."
				return null
	if source and str(source.get("hero_id" if hero else "enemy_id")).to_lower()==code:
		error = "ID должен отличаться от шаблона."
		return null
	if source and hero and str(source.hero_name).to_lower()==title.to_lower():
		error = "Укажите другое имя героя."
		return null
	var card: Resource = clone(source) if source else kind.new()
	if hero:
		card.hero_name = title
		card.hero_id = StringName(code)
		if not card.base_stats: card.base_stats = STATS.new()
		if not source:
			card.base_stats.hp = 10
			card.level = 1
			card.xp_to_next = 100
		card.hp_current = maxi(1,card.base_stats.hp)
		card.mp_current = card.base_stats.mp
		card.xp = 0
		if code in ["birn","birn_03","03_birn"] and ResourceLoader.exists("res://scene/characters/birn_walk.tres"):
			card.tactical_sprite_frames = clone(load("res://scene/characters/birn_walk.tres"))
	else:
		card.display_name = title
		card.enemy_id = StringName(code)
		if source and not card.tactical_sprite_frames and card.scene:
			var state: SceneState = card.scene.get_state()
			for i in state.get_node_count():
				if state.get_node_name(i) != &"AnimatedSprite2D": continue
				for j in state.get_node_property_count(i):
					if state.get_node_property_name(i,j)==&"sprite_frames":
						card.tactical_sprite_frames = clone(state.get_node_property_value(i,j))
		card.scene = preload("res://scene/battle/BattleUnit.tscn")
	if not card.tactical_sprite_frames: card.tactical_sprite_frames = frames(true)
	if not card.battle_sprite_frames: card.battle_sprite_frames = frames(false)
	var result := ResourceSaver.save(card,path,ResourceSaver.FLAG_CHANGE_PATH)
	if result != OK:
		error = error_string(result)
		return null
	return load(path)
