extends RefCounted
class_name TalentEngine

## Shared event calculations. Does not change permanent hero stats or award loot.
## Instance is owned by BattleCombat and resets automatically for each battle.

var _used_spell_discount: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func get_stat_bonus(hero: Resource, actor: Node2D, units: Node2D, effect: int, hp_percent: float = 100.0) -> int:
	var rule: HeroTalentRule = _rule_for(hero)
	if rule == null or rule.effect != effect:
		return 0
	if not _conditions_met(rule, actor, units, hp_percent):
		return 0
	return maxi(0, rule.power)


func peek_spell_discount(hero: Resource, actor: Node2D, units: Node2D, hp_percent: float, base_cost: int = 0) -> int:
	var rule: HeroTalentRule = _rule_for(hero)
	if rule == null:
		return 0
	if rule.effect != HeroTalentRule.Effect.SPELL_MP_DISCOUNT and rule.effect != HeroTalentRule.Effect.SPELL_MP_DISCOUNT_PERCENT:
		return 0
	if rule.once_per_battle and _used_spell_discount.has(hero.get_instance_id()):
		return 0
	if not _conditions_met(rule, actor, units, hp_percent):
		return 0
	var saved: int = maxi(0, rule.power)
	if rule.effect == HeroTalentRule.Effect.SPELL_MP_DISCOUNT_PERCENT:
		if base_cost <= 0 or saved <= 0:
			return 0
		saved = maxi(1, ceili(float(base_cost) * float(saved) / 100.0))
	# A spell with positive MP cost must still cost at least 1 MP.
	if base_cost > 0:
		return mini(saved, base_cost - 1)
	# Preserves compatibility with older four-argument fixed-MP callers.
	if rule.effect == HeroTalentRule.Effect.SPELL_MP_DISCOUNT:
		return saved
	return 0


func consume_spell_discount(hero: Resource, used_amount: int) -> void:
	if hero == null or used_amount <= 0:
		return
	_used_spell_discount[hero.get_instance_id()] = true


func gold_bonus_percent(hero: Resource, actor: Node2D, units: Node2D, hp_percent: float) -> int:
	return get_stat_bonus(hero, actor, units, HeroTalentRule.Effect.GOLD_BONUS_PERCENT, hp_percent)


func drop_bonus_points(hero: Resource, actor: Node2D, units: Node2D, hp_percent: float) -> int:
	return get_stat_bonus(hero, actor, units, HeroTalentRule.Effect.DROP_CHANCE_POINTS, hp_percent)


func roll_bonus_gold(hero: Resource, actor: Node2D, units: Node2D, hp_percent: float) -> int:
	var rule: HeroTalentRule = _rule_for(hero)
	if rule == null or rule.effect != HeroTalentRule.Effect.BONUS_GOLD_CHANCE:
		return 0
	if not _conditions_met(rule, actor, units, hp_percent):
		return 0
	if _rng.randf() * 100.0 >= float(rule.proc_chance_percent):
		return 0
	return maxi(0, rule.power)


func _rule_for(hero: Resource) -> HeroTalentRule:
	if hero == null:
		return null
	# Also supports old hero cards with no new Talent Rule property.
	for property in hero.get_property_list():
		if str(property.get("name", "")) == "talent_rule":
			var rule: HeroTalentRule = hero.get("talent_rule") as HeroTalentRule
			if rule != null and rule.enabled:
				return rule
			break
	return null


func _conditions_met(rule: HeroTalentRule, actor: Node2D, units: Node2D, hp_percent: float) -> bool:
	if rule.condition == HeroTalentRule.Condition.ALWAYS:
		return true
	if rule.condition == HeroTalentRule.Condition.HP_BELOW_PERCENT:
		return hp_percent < float(rule.hp_threshold_percent)
	if not is_instance_valid(actor) or not is_instance_valid(units):
		return false
	var nearby_allies: int = 0
	var nearby_enemies: int = 0
	var owner_is_enemy: bool = actor.is_in_group("battle_enemies")
	var cell_size: float = float(maxi(1, rule.cell_size))
	var owner_cell: Vector2i = Vector2i(floori(actor.global_position.x / cell_size), floori(actor.global_position.y / cell_size))
	for other_node in units.get_children():
		var other: Node2D = other_node as Node2D
		if other == null or other == actor or not other.is_inside_tree():
			continue
		if bool(other.get_meta("battle_defeated", false)):
			continue
		var other_cell: Vector2i = Vector2i(floori(other.global_position.x / cell_size), floori(other.global_position.y / cell_size))
		var dx: int = absi(other_cell.x - owner_cell.x)
		var dy: int = absi(other_cell.y - owner_cell.y)
		var dist: int = maxi(dx, dy) if rule.count_diagonals else dx + dy
		if dist > maxi(1, rule.radius_cells):
			continue
		if other.is_in_group("battle_enemies") == owner_is_enemy:
			nearby_allies += 1
		else:
			nearby_enemies += 1
	match rule.condition:
		HeroTalentRule.Condition.ALLY_WITHIN_RADIUS:
			return nearby_allies > 0
		HeroTalentRule.Condition.NO_ALLY_WITHIN_RADIUS:
			return nearby_allies == 0
		HeroTalentRule.Condition.ENEMY_WITHIN_RADIUS:
			return nearby_enemies > 0
		HeroTalentRule.Condition.NO_ENEMY_WITHIN_RADIUS:
			return nearby_enemies == 0
	return false


## A passive aura owned by a different hero. The recipient never benefits
## from their own aura. Both must be allied, alive (checked by BattleCombat),
## and on orthogonally adjacent cells when radius=1 and diagonals=false.
func get_defense_aura_for_ally(
		owner_hero: Resource,
		owner: Node2D,
		recipient: Node2D,
		units: Node2D
) -> int:
	if owner_hero == null or not is_instance_valid(owner) or not is_instance_valid(recipient):
		return 0
	if owner == recipient or not is_instance_valid(units):
		return 0
	if owner.get_parent() != units or recipient.get_parent() != units:
		return 0
	if owner.is_in_group(&"battle_enemies") or recipient.is_in_group(&"battle_enemies"):
		return 0

	var rule: HeroTalentRule = _rule_for(owner_hero)
	if rule == null or rule.effect != HeroTalentRule.Effect.ALLY_DEFENSE_AURA:
		return 0

	var cell_size: float = float(maxi(1, rule.cell_size))
	var from_cell := Vector2i(
		floori(owner.global_position.x / cell_size),
		floori(owner.global_position.y / cell_size)
	)
	var to_cell := Vector2i(
		floori(recipient.global_position.x / cell_size),
		floori(recipient.global_position.y / cell_size)
	)
	var dx: int = absi(from_cell.x - to_cell.x)
	var dy: int = absi(from_cell.y - to_cell.y)
	var distance: int = maxi(dx, dy) if rule.count_diagonals else dx + dy
	if distance == 0 or distance > maxi(1, rule.radius_cells):
		return 0
	return maxi(0, rule.power)
