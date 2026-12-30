extends Node
## Tactical enemy turns: Inspector-configurable behavior and intelligence.
## Keeps the existing BattleCursor camera, HUD and movement timing.

@export_group("References")
@export var turn_path: NodePath = ^"../BattleTurn"
@export var units_path: NodePath = ^"../Units"
@export var cursor_path: NodePath = ^"../BattleCursor"
@export var blocked_path: NodePath = ^"../Blocked"
@export var combat_path: NodePath = ^"../BattleCombat"

@export_group("AI")
@export var enable_ai: bool = true
## Уровень для всей карты. Profile оставляет индивидуальные настройки.
@export_enum("Profile:-1","Basic:0","Tactical:1","Advanced:2","Elite:3") var difficulty_override: int = -1
## Профиль карты для врагов без собственного AI Profile.
@export var fallback_profile: EnemyAIProfile
@export_range(0, 24, 1) var fallback_mov: int = 4
@export_range(1, 24, 1) var fallback_detection_range: int = 8
@export_range(1, 12, 1) var fallback_attack_range: int = 1
@export_range(0.03, 0.8, 0.01) var step_duration: float = 0.17
@export_range(0.0, 2.0, 0.05) var think_delay: float = 0.25
@export var debug_attack_in_output: bool = true

@export_group("Turn Presentation")
@export_range(0.0, 3.0, 0.05) var camera_arrival_delay: float = 0.75
@export_range(0.0, 3.0, 0.05) var end_turn_pause: float = 0.50

@export_group("Debug Provocation")
@export var debug_provoke_on_first_turn: bool = false
@export var debug_provoke_hero_name: String = "Max"

var _turn: Node
var _units: Node2D
var _cursor: Node2D
var _blocked: TileMapLayer
var _combat: Node
var _busy: bool = false
var _directions: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
# instance_id -> {"post": Vector2i, "target": WeakRef, "turns": int}
var _enemy_state: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_turn = get_node_or_null(turn_path)
	_units = get_node_or_null(units_path) as Node2D
	_cursor = get_node_or_null(cursor_path) as Node2D
	_blocked = get_node_or_null(blocked_path) as TileMapLayer
	_combat = get_node_or_null(combat_path)
	if _turn == null or _units == null or _cursor == null or _blocked == null or _combat == null:
		push_error("BattleEnemyAI: invalid reference paths.")
		return
	if _turn.has_signal("enemy_turn_started"):
		_turn.connect("enemy_turn_started", Callable(self, "_on_enemy_turn"))
	else:
		push_error("BattleEnemyAI: enemy_turn_started missing in BattleTurn.")

## Called by BattleCombat after the exchange.
func notify_enemy_attacked(enemy: Node2D, attacker: Node2D) -> void:
	if not is_instance_valid(enemy) or not is_instance_valid(attacker):
		return
	var state: Dictionary = _state_for(enemy)
	var profile: EnemyAIProfile = _profile_for(enemy)
	if not profile.enabled or not profile.remember_attacker:
		return
	var old_ref: WeakRef = state.get("target") if int(state.turns)>0 else null
	if profile != null and not profile.retarget_on_hit and old_ref != null and old_ref.get_ref() != null:
		return
	state["target"] = weakref(attacker)
	state["turns"] = profile.memory_turns if profile != null else 3
	_enemy_state[enemy.get_instance_id()] = state

func _on_enemy_turn(unit: Node2D, data: Resource) -> void:
	if not _busy:
		_run_enemy_turn.call_deferred(unit, data)

func _run_enemy_turn(unit: Node2D, data: Resource) -> void:
	if _busy:
		return
	_busy = true
	if camera_arrival_delay > 0.0:
		await get_tree().create_timer(camera_arrival_delay).timeout
	if not enable_ai or not is_instance_valid(unit):
		await _finish()
		return
	if think_delay > 0.0:
		await get_tree().create_timer(think_delay).timeout
	if not is_instance_valid(unit):
		await _finish()
		return
	var start: Vector2i = _cell(unit.global_position)
	var state: Dictionary = _state_for(unit)
	var profile := _profile_for(unit,data)
	if not profile.enabled or not _combat or _combat.get_current_hp(unit)<=0:
		await _finish()
		return
	var mov := clampi(data.get_movement(),0,24) if data and data.has_method("get_movement") else fallback_mov
	_prepare(unit,profile)
	var distances := {}
	var previous := {}
	_flood(start,unit,distances,previous,mov,profile)
	var plan := _decide(unit,profile,mov,distances,state)
	var destination: Vector2i = plan.cell
	var target: Node2D = plan.target
	var route: Array[Vector2i] = []
	if destination != start:
		var current: Vector2i = destination
		while current != start and previous.has(current):
			route.push_front(current)
			current = previous[current]
	_debug_plan(plan,profile,route)
	if profile.show_planned_movement or profile.show_selected_target or profile.show_threat_map:
		await get_tree().create_timer(0.65).timeout
	if is_instance_valid(unit):
		for tile in route:
			if not is_instance_valid(unit):
				break
			var origin: Vector2i = _cell(unit.global_position)
			var direction: Vector2i = tile - origin
			if unit.has_method("play_walk"):
				unit.call("play_walk", direction)
			var tween := create_tween()
			tween.tween_property(unit, "global_position", unit.global_position + Vector2(direction) * float(_cell_size()), step_duration)
			await tween.finished
	if is_instance_valid(unit):
		if unit.has_method("play_idle"):
			unit.call("play_idle")
		if is_instance_valid(target) and _combat.get_current_hp(target)>0:
			if target != unit: _face_acting_unit(unit,target)
			if plan.action == "attack" and _combat.can_strike(unit,target):
				var hit: Dictionary = _combat.physical_attack(unit,target)
				if not hit.ok: push_warning(str(hit.reason))
			elif plan.action in ["spell","potion"]:
				await _resolve(unit,plan,profile,state)
	if is_instance_valid(_overlay): _overlay.queue_free()
	if int(state.get("turns", 0)) > 0:
		state["turns"] = int(state["turns"]) - 1
		_enemy_state[unit.get_instance_id()] = state
	await _finish()

func _finish() -> void:
	if end_turn_pause > 0.0:
		await get_tree().create_timer(end_turn_pause).timeout
	_busy = false
	if is_instance_valid(_turn) and _turn.has_method("finish_enemy_turn"):
		_turn.call("finish_enemy_turn")

func _state_for(unit: Node2D) -> Dictionary:
	var id: int = unit.get_instance_id()
	if not _enemy_state.has(id):
		_enemy_state[id] = {"post": _cell(unit.global_position), "target": null, "turns": 0, "debugged": false}
	return _enemy_state[id]

func _memory_target(state: Dictionary) -> Node2D:
	if int(state.get("turns", 0)) <= 0:
		return null
	var ref: WeakRef = state.get("target")
	if ref == null:
		return null
	return ref.get_ref() as Node2D

func _profile_for(unit: Node2D, data: Resource = null) -> EnemyAIProfile:
	if not data: data = unit.get_meta("enemy_data",null)
	var profile := _base_profile(data)
	if data and data.has_meta("rank_ai"):
		profile = profile.duplicate(false) as EnemyAIProfile
		profile.intelligence_level = data.get_meta("rank_ai")
	return profile

func _base_profile(data: Resource) -> EnemyAIProfile:
	if data and data.get("ai_profile"): return data.ai_profile
	if fallback_profile: return fallback_profile
	var p := EnemyAIProfile.new()
	p.behavior = EnemyAIProfile.Behavior.AGGRESSIVE
	p.attack_range = _data_int(data,["attack_range"],fallback_attack_range)
	p.detection_range = _data_int(data,["detection_range"],fallback_detection_range)
	p.leash_range = _data_int(data,["leash_range"],8)
	match _data_int(data,["ai_style"],0):
		1: p.behavior = EnemyAIProfile.Behavior.SENTRY
		2: p.detection_range = 0
		3: p.role = EnemyAIProfile.Role.ARCHER
		4: p.role = EnemyAIProfile.Role.SUPPORT
	return p

func _choose_patrol_destination(start: Vector2i, post: Vector2i, distances: Dictionary, mov: int, profile: EnemyAIProfile) -> Vector2i:
	var candidates: Array[Vector2i] = []
	for key in distances.keys():
		var cell: Vector2i = key
		if cell == start:
			continue
		if int(distances[cell]) <= mini(mov, profile.patrol_max_steps) and _manhattan(cell, post) <= profile.patrol_radius:
			candidates.append(cell)
	if candidates.is_empty():
		return start
	return candidates[_rng.randi_range(0, candidates.size() - 1)]

func _closest_to_post(start: Vector2i, post: Vector2i, distances: Dictionary, mov: int) -> Vector2i:
	var best: Vector2i = start
	var best_dist: int = _manhattan(start, post)
	for key in distances.keys():
		var cell: Vector2i = key
		if int(distances[cell]) <= mov and _manhattan(cell, post) < best_dist:
			best = cell
			best_dist = _manhattan(cell, post)
	return best

func _is_hero(unit: Node2D) -> bool:
	var party: Variant = _turn.get("party")
	if party == null:
		return false
	for hero in party.heroes:
		if hero != null and hero.hero_name == unit.name:
			return true
	return false

func _flood(start: Vector2i, mover: Node2D, dist: Dictionary, prev: Dictionary, limit := -1, profile: EnemyAIProfile=null) -> void:
	var queue: Array[Vector2i] = [start]
	dist[start] = 0
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		if limit>=0 and dist[cell]>=limit: continue
		for direction in _directions:
			var next: Vector2i = cell + direction
			if profile and profile.behavior<=1 and not _rage:
				var post: Vector2i = _state_for(mover).post
				if _manhattan(next,post)>maxi(profile.leash_range,_manhattan(start,post)): continue
			if dist.has(next) or not _free(next, mover):
				continue
			dist[next] = int(dist[cell]) + 1
			prev[next] = cell
			queue.append(next)

func _free(cell: Vector2i, mover: Node2D) -> bool:
	if not _in_grid(cell):
		return false
	if not _terrain.has(cell):
		_terrain[cell]=_blocked.get_cell_source_id(_blocked.local_to_map(_blocked.to_local(_cell_center(cell))))==-1
	return _terrain[cell] and (not _occupied.has(cell) or _occupied[cell]==mover)

func _in_grid(cell: Vector2i) -> bool:
	var first: Vector2i = _cursor.get("first_cell")
	var size: Vector2i = _cursor.get("grid_size")
	return cell.x >= first.x and cell.y >= first.y and cell.x < first.x + size.x and cell.y < first.y + size.y

func _cell_size() -> int:
	return maxi(1, int(_cursor.get("cell_size")))

func _cell(world: Vector2) -> Vector2i:
	var origin: Vector2 = _cursor.get_parent().to_global(_cursor.get("grid_origin"))
	var first: Vector2i = _cursor.get("first_cell")
	var relative: Vector2 = world - origin
	return first + Vector2i(floori(relative.x / float(_cell_size())), floori(relative.y / float(_cell_size())))

func _cell_center(cell: Vector2i) -> Vector2:
	var first: Vector2i = _cursor.get("first_cell")
	var origin: Vector2 = _cursor.get_parent().to_global(_cursor.get("grid_origin"))
	return origin + Vector2(cell - first) * float(_cell_size()) + Vector2.ONE * (float(_cell_size()) * 0.5)

func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

func _data_int(data: Resource, names: Array[String], fallback: int) -> int:
	if data == null:
		return fallback
	for name in names:
		for property in data.get_property_list():
			if String(property["name"]) == name:
				var value: Variant = data.get(name)
				if value is int or value is float:
					return int(value)
	return fallback


## Face only the acting enemy. Supports both BattleUnit animation scripts
## and standalone enemy scenes with just an AnimatedSprite2D.
func _face_acting_unit(actor: Node2D, target: Node2D) -> void:
	if not is_instance_valid(actor) or not is_instance_valid(target):
		return
	if actor.has_method("face_target"):
		actor.call("face_target", target)
	var sprite: AnimatedSprite2D = actor.get_node_or_null(^"AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null:
		for candidate in actor.find_children("*", "AnimatedSprite2D", true, false):
			sprite = candidate as AnimatedSprite2D
			break
	if sprite == null or sprite.sprite_frames == null:
		return
	var offset: Vector2 = target.global_position - actor.global_position
	if offset.length_squared() < 0.001:
		return
	var facing: String = ""
	if absf(offset.x) > absf(offset.y):
		facing = "right" if offset.x > 0.0 else "left"
	else:
		facing = "down" if offset.y > 0.0 else "up"
	var idle: StringName = StringName("Idle_" + facing)
	if sprite.sprite_frames.has_animation(idle) and sprite.sprite_frames.get_frame_count(idle) > 0:
		sprite.play(idle)
		return
	var walk: StringName = StringName(facing.capitalize())
	if sprite.sprite_frames.has_animation(walk) and sprite.sprite_frames.get_frame_count(walk) > 0:
		sprite.play(walk)
		sprite.pause()
		sprite.set_frame_and_progress(0, 0.0)

const Role = EnemyAIProfile.Role
var _overlay: Node2D
var _risk := {}
var _foes: Array[Node2D] = []
var _friends: Array[Node2D] = []
var _stats := {}
var _scores := {}
var _level := 0
var _actor_name := ""
var _rage := false
var _area_risk := {}
var _occupied := {}
var _terrain := {}

func _pos(n: Node2D) -> Vector2i:
	return _cell(n.global_position)

func _ratio(n: Node2D) -> float:
	return float(_combat.get_current_hp(n))/maxi(1,_combat.get_max_hp(n))

func _clear_ray(a: Vector2i,b: Vector2i) -> bool:
	var d := b-a
	var steps := maxi(absi(d.x),absi(d.y))
	for i in range(1,steps):
		var c := a+Vector2i((Vector2(d)*i/steps).round())
		if _blocked.get_cell_source_id(_blocked.local_to_map(_blocked.to_local(_cell_center(c))))!=-1: return false
	return true

func _physical(a: Node2D,b: Node2D) -> float:
	var rules: Resource = _combat.rules
	var value := maxi(rules.minimum_damage,roundi((_stats[a].atk-_stats[b].def)*rules.physical_multiplier))
	var dodge: float = _combat._effective_chance(_combat.dodge_chance,b,_combat.dodge_per_luck)
	return value*(1.0-dodge/100.0)

func _prepare(actor: Node2D,p: EnemyAIProfile) -> void:
	_actor_name = str(actor.name)
	_risk.clear()
	_foes.clear()
	_friends.clear()
	_stats.clear()
	_scores.clear()
	_occupied.clear()
	_area_risk.clear()
	_terrain.clear()
	_rage = p.role==Role.BOSS and _ratio(actor)*100<=p.boss_phase_hp
	_level = maxi(p.intelligence_level,1 if p.behavior==4 else 0)
	if difficulty_override>=0: _level=difficulty_override
	if _rage: _level=3
	var state := _state_for(actor)
	var remembered := _memory_target(state)
	for child in _units.get_children():
		var n := child as Node2D
		if not n or n.has_meta("battle_defeated") or _combat.get_current_hp(n)<=0: continue
		_occupied[_pos(n)] = n
		_stats[n]={"atk":_combat._stat(n,"attack"),"def":_combat._stat(n,"defense"),"mag":_combat._stat(n,"magic"),"res":_combat._stat(n,"resistance")}
		if _combat.enable_hero_talents:
			_stats[n].atk += _combat._talent_stat_bonus(n,HeroTalentRule.Effect.ATTACK_BONUS)
			_stats[n].def += _combat._talent_stat_bonus(n,HeroTalentRule.Effect.DEFENSE_BONUS)
		if n.is_in_group("battle_enemies"):
			_friends.append(n)
		elif _is_hero(n):
			var seen := _manhattan(_pos(actor),_pos(n))<=p.detection_range and (not p.require_line_of_sight or _clear_ray(_pos(actor),_pos(n)))
			if seen or (n==remembered and _manhattan(state.post,_pos(n))<=p.pursuit_range):
				_foes.append(n)
	if not _foes.has(remembered):
		state.target=null
		state.turns=0
	var alert: WeakRef = state.get("alert")
	if alert and _stats.has(alert.get_ref()) and not _foes.has(alert.get_ref()) and p.cooperation>0 and p.alert_range>0:
		var reported: Node2D = alert.get_ref()
		if _manhattan(_pos(actor),_pos(reported))<=p.pursuit_range: _foes.append(reported)
	state.erase("alert")
	if _level<2 and not p.show_threat_map: return
	var move = get_node_or_null("../BattleMove")
	for h in _foes:
		var hero: Resource = _combat._hero_data(h)
		var reach := int(hero.base_movement)+int(hero.movement_modifier)
		if move: reach=clampi(reach if move.use_hero_movement else move.movement_radius,move.movement_minimum,move.movement_maximum)
		var paths := {}
		_flood(_pos(h),h,paths,{},reach)
		var offsets: Dictionary = _combat.hero_offsets(h)
		var cells := {}
		for origin: Vector2i in paths:
			for offset: Vector2i in offsets:
				cells[origin+offset]=true
		var dmg := _physical(h,actor)
		var magic := {}
		if _level>=3 and hero.magic_tree:
			for slot in 16:
				var unlock: SpellUnlock = hero.magic_tree.get_unlock(slot/4,slot%4)
				if not unlock or not unlock.enabled or hero.level<unlock.required_level or unlock.required_item_id!="" or unlock.required_flag!="": continue
				var sp := unlock.spell
				if not sp or sp.effect_type!=SpellData.EffectType.DAMAGE or _combat.get_spell_mp_cost(h,sp)>_combat.get_current_mp(h): continue
				var amount := (sp.damage_min+maxi(sp.damage_max,sp.damage_min))*0.5
				if _combat.magic_use_stats: amount+=float(_stats[h].mag-_stats[actor].res)
				amount=maxf(0,amount)*clampf(sp.accuracy/100.0,0,1)
				var reach_spell := mini(64,maxi(0,sp.range_tiles)+(maxi(0,sp.area_radius) if sp.free_targeting else 0))
				if amount<=0: continue
				for origin: Vector2i in paths:
					for x in range(-reach_spell,reach_spell+1):
						var r := reach_spell-absi(x)
						for y in range(-r,r+1):
							var tile := origin+Vector2i(x,y)
							magic[tile]=maxf(amount,magic.get(tile,0.0))
							if sp.area_radius>0: _area_risk[tile]=true
		for tile in magic:
			if not _risk.has(tile): _risk[tile]={}
			_risk[tile][h]=magic[tile]
		for c in cells:
			if not _risk.has(c): _risk[c]={}
			_risk[c][h]=maxf(dmg,_risk[c].get(h,0.0))

func _option(action: String,c: Vector2i,target: Node2D,score: float,spell: SpellData=null,victims: Array=[]) -> Dictionary:
	var key := action+" "+(str(target.name) if target else "")+(" "+spell.title if spell else "")
	if score>_scores.get(key,-INF): _scores[key]=score
	return {"action":action,"cell":c,"target":target,"score":score,"spell":spell,"victims":victims}

func _path_costs(goal: Vector2i,actor: Node2D) -> Dictionary:
	var q: Array[Vector2i]=[goal]
	var costs := {goal:0}
	var head := 0
	while head<q.size():
		var cell := q[head]
		head+=1
		for direction in _directions:
			var n: Vector2i=cell+direction
			if costs.has(n) or not _free(n,actor): continue
			costs[n]=int(costs[cell])+1
			q.append(n)
	return costs

func nearest_hero(c: Vector2i) -> int:
	var result := 999
	for h in _foes: result=mini(result,_manhattan(c,_pos(h)))
	return result

func _decide(actor: Node2D,p: EnemyAIProfile,mov: int,dist: Dictionary,state: Dictionary) -> Dictionary:
	var start := _pos(actor)
	var post: Vector2i=state.post
	var retreat := p.can_retreat and not _rage and _ratio(actor)*100<=p.retreat_hp_percent
	var best := _option("wait",start,null,-INF)
	var mem := _memory_target(state)
	var target_info := {}
	var danger_scale := p.safety_weight*(p.self_preservation+100-p.courage)/100.0
	var hp := int(_combat.get_current_hp(actor))
	var mp := int(_combat.get_current_mp(actor))
	var zone := enemy_offsets(p)
	var preferred := p.preferred_distance
	if p.role==Role.ARCHER and preferred==1: preferred=p.attack_range
	if p.role in [Role.MAGE,Role.HEALER,Role.SUPPORT]: preferred=maxi(preferred,3)
	if _rage: preferred=1
	for h in _foes:
		var d := _manhattan(start,_pos(h))
		var value := -d*p.distance_weight
		if mem==h: value+=p.revenge*0.25+(30 if p.behavior==3 else 0)
		if _level>=1:
			value+=(1-_ratio(h))*p.low_hp_weight*(10 if p.role==Role.ASSASSIN else 5)
		if _level>=2:
			value+=minf(20,float(_stats[h].atk+_stats[h].mag)*p.threat_weight*0.25)
			if p.healer_names.has(str(h.name)): value+=p.healer_priority*4
			if _stats[h].mag>_stats[h].atk: value+=p.mage_priority*4
			for ally in _friends:
				if ally!=actor and _manhattan(start,_pos(ally))<=p.alert_range:
					var focus: WeakRef = _state_for(ally).get("focus")
					if focus and focus.get_ref()==h: value+=p.cooperation*0.1
		var damage := _physical(actor,h)
		var counter: float = _combat._effective_chance(_combat.counter_chance,h,_combat.counter_per_luck)/100.0
		target_info[h]=[value,damage,counter*_physical(h,actor),int(_combat.get_current_hp(h)),_path_costs(_pos(h),actor),_combat.hero_offsets(h)]
	var has_potion := p.can_use_items and p.potion!=null and p.potion.use_effect!=null and p.potion.use_effect.hp_restore>0 and int(state.get("potions",p.potion_count))>0
	for c: Vector2i in dist:
		if dist[c]>mov: continue
		var home := _manhattan(post,c)
		if not _rage and p.behavior<=1 and home>p.leash_range and home>=_manhattan(post,start): continue
		if mem and p.behavior==3 and home>p.pursuit_range: continue
		var risk: Dictionary=_risk.get(c,{})
		var total := 0.0
		for amount in risk.values(): total+=float(amount)
		var position_score := -0.35*float(dist[c])
		if p.behavior<=1: position_score-=home*p.discipline*0.004
		if _level>=2 and not _rage:
			position_score-=danger_scale*(minf(1.5,total/hp)*18+maxi(0,risk.size()-1)*6)
			if _level==3 and total>=hp:
				position_score-=danger_scale*22
				if p.role==Role.TANK and p.can_protect_allies and p.loyalty>=80:
					for ally in _friends:
						if ally!=actor and _ratio(ally)<0.3 and _manhattan(c,_pos(ally))==1 and nearest_hero(c)<nearest_hero(_pos(ally)):
							position_score+=p.loyalty*0.35
							break
		var nearest := nearest_hero(c)
		if retreat and nearest<999: position_score+=nearest*(5+p.self_preservation*0.05)
		if _level>=2 and not _foes.is_empty():
			for ally in _friends:
				if ally==actor: continue
				var ac := _pos(ally)
				if _manhattan(c,ac)==1 and p.can_protect_allies and (_ratio(ally)<0.6 or p.role==Role.TANK):
					for h in _foes:
						if _manhattan(c,_pos(h))<_manhattan(ac,_pos(h)):
							position_score+=p.loyalty*(0.16 if p.role==Role.TANK else 0.06)
							break
				if _level==3 and _area_risk.has(c) and _manhattan(c,ac)==1 and p.role!=Role.TANK: position_score-=6
		if p.randomness>0: position_score+=_rng.randf_range(-1,1)*p.randomness*4
		if retreat and not _foes.is_empty() and position_score>best.score:
			best=_option("retreat",c,null,position_score)
		if has_potion and _ratio(actor)*100<=p.heal_hp_percent:
			var restored := mini(p.potion.use_effect.hp_restore,_combat.get_max_hp(actor)-hp)
			var score := position_score+35+55.0*restored/maxi(1,_combat.get_max_hp(actor))
			if restored>0 and score>best.score: best=_option("potion",c,actor,score)
		for h in _foes:
			var gap := _manhattan(c,_pos(h))
			var info: Array=target_info[h]
			var attack: bool = _combat.enable_physical_attacks and in_attack_zone(c,_pos(h),p,zone)
			var score := position_score+float(info[0])-absf(gap-preferred)*(1+p.distance_weight)
			if attack:
				score+=30+p.aggression*0.2+(25 if _rage else 0)
				if _level>=1:
					score+=15*minf(1,float(info[1])/info[3])
					if roundi(info[1])>=info[3]:
						score+=p.kill_priority*8
						if _level==3:
							var avoided := float(risk.get(h,0))
							score+=minf(1.0,avoided/hp)*18*danger_scale
							if total>=hp and total-avoided<hp: score+=22*danger_scale
					elif _level>=2 and info[5].has(c-_pos(h)): score-=float(info[2])/hp*24*danger_scale
				if _level==3:
					for ally in _friends:
						if ally!=actor and _manhattan(_pos(ally),_pos(h))==1:
							score+=p.cooperation*(0.12 if _pos(ally)+c==2*_pos(h) else 0.05)
			elif retreat: continue
			else:
				var steps_left := int(info[4].get(c,gap))
				score-=maxi(0,steps_left-p.attack_range)*(2+p.aggression*0.02)
				if steps_left>gap: score-=(steps_left-gap)*(1+p.distance_weight)
			var candidate := _option("attack" if attack else "approach",c,h,score)
			if score>best.score: best=candidate
		if not p.can_use_magic: continue
		for spell in p.spells:
			if not spell or mp<maxi(0,spell.mp_cost) or spell.effect_type not in [SpellData.EffectType.DAMAGE,SpellData.EffectType.HEAL]: continue
			var heal := spell.effect_type==SpellData.EffectType.HEAL
			var pool := _friends if heal else _foes
			for h in pool:
				var center := c if h==actor else _pos(h)
				if _manhattan(c,center)>spell.range_tiles or (p.require_line_of_sight and not _clear_ray(c,center)): continue
				var victims := []
				var gain := 0.0
				for v in pool:
					if _manhattan(center,c if v==actor else _pos(v))>spell.area_radius: continue
					var current := int(_combat.get_current_hp(v))
					if heal:
						if _ratio(v)*100>p.heal_hp_percent or _ratio(v)>=1: continue
						var amount := minf(_combat.get_max_hp(v)-current,(spell.heal_min+maxi(spell.heal_min,spell.heal_max))*0.5)
						if amount<=0: continue
						gain+=amount*35/maxi(1,_combat.get_max_hp(v))+(1-_ratio(v))*p.loyalty*0.3
					else:
						var dmg := (spell.damage_min+maxi(spell.damage_min,spell.damage_max))*0.5
						if _combat.magic_use_stats: dmg+=float(_stats[actor].mag-_stats[v].res)
						if dmg<=0: continue
						gain+=(minf(1,dmg/current)*24+10+(p.kill_priority*8 if dmg>=current and _level>=1 else 0))*clampf(spell.accuracy/100.0,0,1)
					victims.append(v)
				if gain<=0: continue
				var role_bonus := 22 if (heal and p.role in [Role.HEALER,Role.SUPPORT]) or (not heal and p.role in [Role.MAGE,Role.BOSS]) else 0
				var score := position_score+25+gain+role_bonus-spell.mp_cost*0.4-absf(nearest-preferred if nearest<999 else 0)
				var candidate := _option("spell",c,h,score,spell,victims)
				if best.score<score: best=candidate
	if best.score==-INF:
		var to := start
		if p.behavior==1 and _rng.randf()<p.patrol_move_chance:
			to=_choose_patrol_destination(start,post,dist,mov,p)
			if _manhattan(to,post)>p.leash_range: to=start
		elif p.behavior==0 and p.return_to_post: to=_closest_to_post(start,post,dist,mov)
		best=_option("patrol" if to!=start else "wait",to,null,0)
	if _foes.has(best.target):
		state.focus=weakref(best.target)
		if p.behavior==3 and not mem and p.memory_turns>0:
			state.target=state.focus
			state.turns=p.memory_turns+1
		if _level>=2 and p.alert_range>0 and p.cooperation>0 and _manhattan(start,_pos(best.target))<=p.detection_range and (not p.require_line_of_sight or _clear_ray(start,_pos(best.target))):
			for ally in _friends:
				if ally!=actor and _manhattan(start,_pos(ally))<=p.alert_range:
					_state_for(ally).alert=state.focus
	else: state.erase("focus")
	return best

func _resolve(actor: Node2D,plan: Dictionary,p: EnemyAIProfile,state: Dictionary) -> void:
	if _combat._battle_finished or not _combat._pending_exchange.is_empty(): return
	var spell: SpellData=plan.spell
	if spell:
		var mp := int(_combat.get_current_mp(actor))
		if mp<maxi(0,spell.mp_cost): return
		actor.set_meta("mp_current",mp-maxi(0,spell.mp_cost))
		if spell.audio_cast: spell.audio_cast.play_one_shot(self)
		await get_tree().create_timer(0.2).timeout
		if not is_instance_valid(actor) or _combat._battle_finished: return
		if spell.audio_impact: spell.audio_impact.play_one_shot(self)
	else:
		state.potions=int(state.get("potions",p.potion_count))-1
		plan.victims=[actor]
	var dead := []
	for victim in plan.victims:
		if not is_instance_valid(victim) or _combat.get_current_hp(victim)<=0: continue
		var before := int(_combat.get_current_hp(victim))
		var delta_hp := 0
		if not spell: delta_hp=p.potion.use_effect.hp_restore
		elif spell.effect_type==SpellData.EffectType.HEAL: delta_hp=spell.get_heal_roll(_rng)
		elif _rng.randi_range(1,100)<=spell.accuracy:
			var raw := spell.get_damage_roll(_rng)
			if _combat.magic_use_stats: raw+=int(_stats[actor].mag-_stats[victim].res)
			delta_hp=-maxi(0,raw)
		_combat._set_current_hp(victim,before+delta_hp)
		var hp := int(_combat.get_current_hp(victim))
		if hp==0: dead.append(victim)
		var label := Label.new()
		label.text=(spell.title if spell else p.potion.title)+"  "+("%+d" % (hp-before) if hp!=before else "×")
		label.modulate=Color.GREEN_YELLOW if hp>before else Color.SALMON
		label.z_index=100
		label.add_theme_color_override("font_outline_color",Color.BLACK)
		label.add_theme_constant_override("outline_size",4)
		_units.get_parent().add_child(label)
		label.global_position=victim.global_position-Vector2(30,55)
		var tween := label.create_tween()
		tween.tween_property(label,"position:y",label.position.y-16,0.65)
		tween.tween_callback(label.queue_free)
	for victim in dead:
		if not _combat._battle_finished: _combat._handle_defeat(victim)
	await get_tree().create_timer(0.7).timeout

func _debug_plan(plan: Dictionary,p: EnemyAIProfile,route: Array[Vector2i]) -> void:
	if p.print_decisions:
		print("[S7 AI] ",_actor_name," level=",_level," ",plan.action," -> ",plan.target," ",plan.cell," score=",snappedf(plan.score,0.1)," alternatives=",_scores)
	if not (p.show_threat_map or p.show_selected_target or p.show_planned_movement): return
	_overlay=Node2D.new()
	_overlay.z_index=55
	add_child(_overlay)
	_overlay.draw.connect(func():
		var size := Vector2.ONE*_cell_size()
		if p.show_threat_map:
			for c in _risk:
				if _in_grid(c):
					_overlay.draw_rect(Rect2(_overlay.to_local(_cell_center(c))-size/2,size),Color(1,0.1,0.1,0.35) if _risk[c].size()>1 else Color(1,0.65,0,0.25))
		if p.show_planned_movement:
			for c in route: _overlay.draw_circle(_overlay.to_local(_cell_center(c)),5,Color.CYAN)
		if p.show_selected_target and is_instance_valid(plan.target):
			_overlay.draw_arc(_overlay.to_local(plan.target.global_position),15,0,TAU,24,Color.YELLOW,2)
	)

func enemy_offsets(profile: EnemyAIProfile) -> Dictionary:
	return ItemData.attack_offsets(profile.min_attack_range, profile.attack_range, profile.range_shape, profile.custom_cells)

func in_attack_zone(origin: Vector2i, dest: Vector2i, profile: EnemyAIProfile, zone: Dictionary) -> bool:
	return zone.has(dest-origin) and (not profile.require_line_of_sight or _clear_ray(origin,dest))
