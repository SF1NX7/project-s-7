extends Node
## Проигрывает заранее рассчитанные события BattleCombat без повторного RNG.
## Первый этап интеграции: не рассчитывает и не изменяет HP.
## Добавить как Node с именем FightPreviewBridge непосредственно в BattleMap.

@export_group("Ссылки")
## Существующая нода BattleCombat в той же боевой сцене.
@export var combat_path: NodePath = ^"../BattleCombat"
## Готовая визуальная сцена с HeroAnchor, EnemyAnchor и BattleText.
@export var fight_scene: PackedScene = preload("res://scene/battle/FightScene.tscn")
## Единый ресурс всех текстов боевого окна. Меняется через Inspector.
@export var battle_text_rules: BattleTextRules = preload("res://data/battle_rules/BattleTextRules.tres")

@export_group("Показ столкновения")
## Включить показ FightScene после физической атаки.
@export var preview_enabled: bool = true
## Если включено, каждое сообщение ожидает подтверждения клавишей или кнопкой геймпада.
## Отключи для автоматического показа с заданными ниже паузами.
@export var advance_on_input: bool = true
## Автоматическая пауза после объявления атаки (если Advance On Input выключен).
@export_range(0.1, 5.0, 0.1, "suffix:s") var announcement_seconds: float = 1.0
## Автоматическая пауза после сообщения об уроне (если Advance On Input выключен).
@export_range(0.1, 10.0, 0.1, "suffix:s") var result_hold_seconds: float = 2.0
## Сколько длится визуальная реакция на попадание.
@export_range(0.1, 2.0, 0.05, "suffix:s") var hit_seconds: float = 0.3
## Амплитуда дрожания спрайта при попадании.
@export_range(0.0, 12.0, 0.5, "suffix:px") var hit_shake_pixels: float = 3.0
## Блокировать тактическую карту во время показа FightScene.
@export var freeze_battle_during_preview: bool = true
## Слой интерфейса поверх BattleMap.
@export_range(1, 120, 1) var overlay_layer: int = 80
## Печатать диагностические сообщения в Output.
@export var debug_preview: bool = false

@export_group("Печатающая машинка")
## Показывать объявления, урон и сообщение о победе посимвольно.
@export var typewriter_enabled: bool = true
## Скорость появления текста в символах в секунду.
@export_range(5.0, 120.0, 1.0, "suffix:симв/с") var typewriter_chars_per_second: float = 35.0
## Во время печати нажатие любой клавиши показывает строку целиком.
## Следующее нажатие подтверждает сообщение.
@export var press_to_reveal_full_text: bool = true

@export_group("Звук боевого текста")
## Короткий звук на букву или цифру. Очистите поле для отключения.
@export var typing_sound: AudioStream = preload("res://audio/battle/text_tick.wav")
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var typing_volume_db := -15.0
@export_range(0.5, 2.0, 0.01) var typing_pitch := 1.0
@export_range(0.0, 0.4, 0.01) var typing_pitch_variation := 0.04
@export_group("LEVEL UP")
## Один сигнал на каждый новый уровень. На страницах прибавок не повторяется.
@export var level_up_sound: AudioStream = preload("res://audio/battle/level_up.wav")
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var level_up_volume_db := -7.0
@export_range(0.5, 2.0, 0.01) var level_up_pitch := 1.0

@export_group("LEVEL UP Animation")
## Кадры эффекта. Пустое поле отключает только анимацию.
@export var level_up_frames: SpriteFrames
## Имя анимации внутри SpriteFrames.
@export var level_up_animation: StringName = &"default"
## Смещение относительно центра спрайта героя.
@export var level_up_offset := Vector2.ZERO
@export_range(0.1, 8.0, 0.05) var level_up_scale := 1.0
@export_range(0.1, 5.0, 0.05) var level_up_speed := 1.0

@export_group("Переходы FightScene")
## Включить плавное затемнение при входе в FightScene и выходе из неё.
@export var fade_enabled: bool = true
## Время закрытия экрана перед сменой представления, в секундах.
@export_range(0.05, 2.0, 0.05, "suffix:s") var fade_out_seconds: float = 0.3
## Время открытия нового представления, в секундах.
@export_range(0.05, 2.0, 0.05, "suffix:s") var fade_in_seconds: float = 0.3
## Цвет затемнения; обычно чёрный.
@export var fade_color: Color = Color.BLACK

@export_group("Критический удар — вспышки")
## Включить две вспышки при заранее рассчитанном критическом попадании.
@export var critical_flash_enabled: bool = true
## Цвет обеих вспышек. По умолчанию ярко-красный.
@export var critical_flash_color: Color = Color(1.0, 0.08, 0.08, 1.0)
## Максимальная непрозрачность первой короткой вспышки (0–1).
@export_range(0.0, 1.0, 0.05) var critical_flash_one_alpha: float = 0.8
## Скорость появления первой вспышки.
@export_range(0.01, 0.5, 0.01, "suffix:s") var critical_flash_one_in: float = 0.04
## Длительность затухания первой вспышки.
@export_range(0.01, 1.0, 0.01, "suffix:s") var critical_flash_one_out: float = 0.07
## Пауза между двумя вспышками.
@export_range(0.0, 0.5, 0.01, "suffix:s") var critical_flash_gap: float = 0.06
## Максимальная непрозрачность второй, более долгой вспышки (0–1).
@export_range(0.0, 1.0, 0.05) var critical_flash_two_alpha: float = 0.45
## Скорость появления второй вспышки.
@export_range(0.01, 0.5, 0.01, "suffix:s") var critical_flash_two_in: float = 0.08
## Длительность затухания второй вспышки.
@export_range(0.01, 1.0, 0.01, "suffix:s") var critical_flash_two_out: float = 0.2

@export_group("Критический удар — встряска")
## Включить лёгкую встряску FightScene при критическом попадании.
@export var critical_shake_enabled: bool = true
## Амплитуда встряски в экранных пикселях; 0 полностью убирает смещение.
@export_range(0.0, 10.0, 0.5, "suffix:px") var critical_shake_pixels: float = 2.0
## Число коротких колебаний при критическом ударе.
@export_range(1, 12, 1) var critical_shake_steps: int = 6
## Общая длительность встряски.
@export_range(0.02, 1.0, 0.01, "suffix:s") var critical_shake_seconds: float = 0.22

var _combat: Node
var _queue: Array[Dictionary] = []
var _showing: bool = false
var _overlay: CanvasLayer
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _critical_layer: CanvasLayer
var _critical_rect: ColorRect
var _waiting_for_advance: bool = false
var _typing_message: bool = false
var _skip_typing: bool = false
var _pause_before_exchange: bool = false

signal advance_requested
signal preview_finished


func _ready() -> void:
	# Обрабатываем подтверждение даже при приостановленной BattleMap.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_combat = get_node_or_null(combat_path)
	if _combat == null:
		push_error("FightPreviewBridge: BattleCombat не найден. Проверь Combat Path.")
		return
	if not _combat.has_signal("exchange_planned"):
		push_error("FightPreviewBridge: нужен новый BattleCombat со сигналом exchange_planned.")
		return
	_combat.connect("exchange_planned", Callable(self, "_on_exchange_planned"))


func _input(event: InputEvent) -> void:
	if not _waiting_for_advance and not _typing_message:
		return
	var accepted: bool = false
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		accepted = key.pressed and not key.echo
	elif event is InputEventJoypadButton:
		var button: InputEventJoypadButton = event as InputEventJoypadButton
		accepted = button.pressed
	if not accepted:
		return
	get_viewport().set_input_as_handled()
	if _typing_message:
		if press_to_reveal_full_text:
			_skip_typing = true
		# Первое нажатие во время печати никогда не пропускает сообщение.
		return
	if _waiting_for_advance:
		_waiting_for_advance = false
		advance_requested.emit()


## Подставляет именованные параметры из карточки BattleTextRules.
func _battle_text(template: String, values: Dictionary = {}) -> String:
	return template.format(values)


var _audible_char := RegEx.create_from_string(r"[\p{L}\p{N}]")
var _text_rng := RandomNumberGenerator.new()


func _message_player(output: RichTextLabel, channel: String, clip: AudioStream, volume: float) -> AudioStreamPlayer:
	var player := output.get_node_or_null(NodePath(channel)) as AudioStreamPlayer
	if player == null:
		player = AudioStreamPlayer.new()
		player.name = channel
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		output.add_child(player)
	player.stop()
	player.stream = clip
	player.volume_db = volume
	return player


func _show_message(output: RichTextLabel, message: String, tree: SceneTree, hold_seconds: float) -> void:
	if output != null:
		output.text = message
		output.visible_characters = -1
		if typewriter_enabled:
			var parsed := output.get_parsed_text()
			var voice: AudioStreamPlayer
			if typing_sound != null:
				voice = _message_player(output, "TypingVoice", typing_sound, typing_volume_db)
				voice.max_polyphony = 6
			output.visible_characters = 0
			_typing_message = true
			_skip_typing = false
			var total: int = output.get_total_character_count()
			var interval: float = 1.0 / maxf(typewriter_chars_per_second, 1.0)
			for character_index in range(total):
				if _skip_typing or not is_instance_valid(output):
					break
				await tree.create_timer(interval, true).timeout
				if _skip_typing or not is_instance_valid(output):
					break
				output.visible_characters = character_index + 1
				if voice != null and character_index < parsed.length() and _audible_char.search(parsed[character_index]) != null:
					voice.pitch_scale = typing_pitch + _text_rng.randf_range(-typing_pitch_variation, typing_pitch_variation)
					voice.play()
			if _skip_typing and is_instance_valid(voice):
				voice.stop()
			if is_instance_valid(output):
				output.visible_characters = -1
			_typing_message = false
			_skip_typing = false
	await _wait_for_message(tree, hold_seconds)


## Show confirmed gold/items in FightScene's existing dialogue, never over BattleMap.
func _show_fight_loot(output: RichTextLabel, tree: SceneTree, enemy_unit: Node2D, hero_name: String) -> void:
	if not is_instance_valid(enemy_unit) or not is_instance_valid(_combat):
		return
	if not _combat.has_method("claim_enemy_rewards_for_fight"):
		return
	var rewards: Dictionary = _combat.call("claim_enemy_rewards_for_fight", enemy_unit)
	if rewards.is_empty():
		return
	var gold_amount: int = int(rewards.get("gold", 0))
	if gold_amount > 0:
		await _show_message(output, _battle_text(battle_text_rules.gold_received, {"hero": hero_name, "gold": gold_amount}), tree, result_hold_seconds)
	var counts: Dictionary = {}
	for value in rewards.get("items", []):
		var item: Resource = value as Resource
		if item == null:
			continue
		var item_name: String = str(item.get("title"))
		if item_name.strip_edges().is_empty():
			item_name = item.resource_path.get_file().get_basename()
		if item_name.is_empty():
			item_name = "Предмет"
		counts[item_name] = int(counts.get(item_name, 0)) + 1
	for item_name in counts:
		await _show_message(output, _battle_text(battle_text_rules.item_found, {"hero": hero_name, "item": str(item_name), "count": int(counts[item_name])}), tree, result_hold_seconds)


## Level-ups appear in the SAME FightScene dialogue, after actual XP is claimed.
## Level-up header stays separate; stat changes are paged in groups of two lines.
func _play_level_up_effect(body: AnimatedSprite2D) -> void:
	if level_up_frames == null or not is_instance_valid(body) or not body.is_inside_tree():
		return
	var clip := level_up_animation
	if not level_up_frames.has_animation(clip):
		var names := level_up_frames.get_animation_names()
		if names.size() != 1:
			push_warning("LEVEL UP: нет анимации " + str(clip))
			return
		clip = names[0]
	if level_up_frames.get_frame_count(clip) == 0 or level_up_frames.get_animation_speed(clip) <= 0.0:
		return
	var old := body.get_node_or_null("LevelUpEffect") as AnimatedSprite2D
	if old != null:
		old.free()
	var effect := AnimatedSprite2D.new()
	effect.name = "LevelUpEffect"
	effect.process_mode = Node.PROCESS_MODE_ALWAYS
	effect.sprite_frames = level_up_frames.duplicate() as SpriteFrames
	effect.sprite_frames.set_animation_loop(clip, false)
	effect.position = level_up_offset
	effect.scale = Vector2.ONE * level_up_scale
	effect.speed_scale = level_up_speed
	effect.z_index = 10
	effect.animation_finished.connect(effect.queue_free)
	body.add_child(effect)
	effect.play(clip)


func _show_level_up_events(output: RichTextLabel, tree: SceneTree, events: Array, body: AnimatedSprite2D = null) -> void:
	if battle_text_rules == null:
		return
	for value in events:
		if not (value is Dictionary):
			continue
		var event: Dictionary = value
		var hero_name: String = str(event.get("hero", "Герой"))
		var hero_level: int = int(event.get("level", 1))
		_play_level_up_effect(body)
		if is_instance_valid(output) and level_up_sound != null:
			var fanfare := _message_player(output, "LevelUpSignal", level_up_sound, level_up_volume_db)
			fanfare.pitch_scale = level_up_pitch
			fanfare.play()
		await _show_message(output, _battle_text(battle_text_rules.level_up, {"hero": hero_name, "level": hero_level}), tree, result_hold_seconds)
		var changes: Dictionary = event.get("stats", {})
		var stat_names: Dictionary = {
			"hp": "HP", "mp": "MP", "attack": "Атака", "magic": "Магия",
			"defense": "Защита", "resistance": "Сопротивление",
			"speed": "Скорость", "luck": "Удача"
		}
		var lines: Array[String] = []
		for stat in ["hp", "mp", "attack", "magic", "defense", "resistance", "speed", "luck"]:
			var amount: int = int(changes.get(stat, 0))
			if amount <= 0:
				continue
			var template: String = battle_text_rules.stat_increase
			if stat == "hp":
				template = battle_text_rules.max_hp_increase
			elif stat == "mp":
				template = battle_text_rules.max_mp_increase
			lines.append(_battle_text(template, {
				"hero": hero_name, "stat": stat_names[stat], "amount": amount
			}))
		for index in range(0, lines.size(), 2):
			var page: String = lines[index]
			if index + 1 < lines.size():
				page += "\n" + lines[index + 1]
			await _show_message(output, page, tree, result_hold_seconds)


## Displays actual EXP granted by BattleCombat, including counters and dodges.
## This does not calculate or grant EXP; avoids double counting on multi-target magic.
func _show_fight_xp(output: RichTextLabel, tree: SceneTree) -> void:
	if not is_instance_valid(_combat) or not _combat.has_method("take_fight_xp_messages"):
		return
	var awards: Array = _combat.call("take_fight_xp_messages")
	if awards.is_empty():
		return
	var totals: Dictionary = {}
	var order: Array[String] = []
	for award_value in awards:
		if not (award_value is Dictionary):
			continue
		var award: Dictionary = award_value
		var name: String = str(award.get("hero", "Герой"))
		var amount: int = int(award.get("xp", 0))
		if amount <= 0:
			continue
		if not totals.has(name):
			totals[name] = 0
			order.append(name)
		totals[name] = int(totals[name]) + amount
	for hero_name in order:
		var earned: int = int(totals[hero_name])
		# The existing healing and magic text templates are retained.
		var template: String = battle_text_rules.action_xp
		await _show_message(output, _battle_text(template, {"hero": hero_name, "xp": earned}), tree, result_hold_seconds)


func _wait_for_message(tree: SceneTree, automatic_seconds: float) -> void:
	if not advance_on_input:
		await tree.create_timer(automatic_seconds, true).timeout
		return
	_waiting_for_advance = true
	await advance_requested


func _on_exchange_planned(exchange: Dictionary) -> void:
	if not preview_enabled or fight_scene == null:
		if fight_scene == null:
			push_warning("FightPreviewBridge: Fight Scene не назначена — применяем результат без показа.")
		if _combat != null and _combat.has_method("commit_pending_exchange"):
			_combat.call_deferred("commit_pending_exchange")
		return
	_queue.append(exchange)
	if not _showing:
		_showing = true
		# Синхронно блокируем карту до выхода из physical_attack().
		_pause_before_exchange = get_tree().paused
		if freeze_battle_during_preview:
			get_tree().paused = true
		call_deferred("_drain_preview_queue")


func _unit_display_name(unit: Node2D) -> String:
	if not is_instance_valid(unit):
		return "Персонаж"
	if unit.has_meta("enemy_data"):
		var data: Variant = unit.get_meta("enemy_data")
		if data is Resource:
			var value: Variant = (data as Resource).get("display_name")
			if value != null and not str(value).is_empty():
				return str(value)
	return str(unit.name)


func _drain_preview_queue() -> void:
	while not _queue.is_empty():
		var entry: Dictionary = _queue.pop_front()
		await _show_one_preview(entry)
	_showing = false


func _show_one_preview(entry: Dictionary) -> void:
	if str(entry.get("kind", "")) == "item_heal":
		await _show_one_heal_preview(entry)
		return
	if fight_scene == null:
		push_warning("FightPreviewBridge: Fight Scene не назначена.")
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var was_paused: bool = _pause_before_exchange
	# Сначала блокируем боевую карту, чтобы курсор не двигался при переходе.
	if freeze_battle_during_preview:
		tree.paused = true

	# Затемнение — отдельный CanvasLayer под корнем SceneTree.
	# Он не зависит от FightScene и находится выше её HUD.
	if fade_enabled:
		_create_fade_overlay(tree)
		await _fade_to(1.0, fade_out_seconds, tree)

	_overlay = CanvasLayer.new()
	_overlay.name = "FightPreviewOverlay"
	_overlay.layer = overlay_layer
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(_overlay)

	var fight: Node = fight_scene.instantiate()
	# FightScene должна анимироваться даже при остановленной тактической карте.
	fight.process_mode = Node.PROCESS_MODE_ALWAYS
	# Тестовые горячие клавиши не должны срабатывать в реальном бою.
	if _has_property(fight, "test_keyboard"):
		fight.set("test_keyboard", false)
	_overlay.add_child(fight)
	# HUD — отдельный CanvasLayer, располагаем его выше FightScene.
	var fight_hud: CanvasLayer = fight.get_node_or_null("HUD") as CanvasLayer
	if fight_hud != null:
		fight_hud.layer = overlay_layer + 1
	var hero: AnimatedSprite2D = fight.get_node_or_null("HeroAnchor/HeroVisual/Body") as AnimatedSprite2D
	var enemy: AnimatedSprite2D = fight.get_node_or_null("EnemyAnchor/EnemyVisual/Body") as AnimatedSprite2D
	var output: RichTextLabel = fight.get_node_or_null("HUD/DialoguePanel/BattleText") as RichTextLabel
	var portraits: Node = fight.get_node_or_null("HUD/FightPanel")
	if portraits != null and portraits.has_method("reset_emotions"):
		portraits.call("reset_emotions")
	# Перед первым ударом читаем актуальные HP и MP обоих юнитов.
	# Оформление, портреты и рамки FightPanel не изменяем.
	_sync_fight_panel_stats(portraits, entry)
	if hero == null or enemy == null:
		push_warning("FightPreviewBridge: в FightScene отсутствует Body героя или врага.")
		_cleanup_preview()
		if _combat != null and _combat.has_method("commit_pending_exchange"):
			_combat.call("commit_pending_exchange")
		tree.paused = was_paused
		preview_finished.emit()
		return

	# Стороны обычного боя остаются прежними. Кадры берём из карточек
	# фактических участников, в том числе при контратаке.
	_configure_exchange_sprites(hero, enemy, entry)

	var result: Dictionary = entry.get("result", {})
	var actions: Array = result.get("actions", [])
	if output != null:
		output.text = ""

	if fade_enabled:
		await _fade_to(0.0, fade_in_seconds, tree)
	for action_value in actions:
		var action: Dictionary = action_value as Dictionary
		var attacking_enemy: bool = bool(action.get("source_is_enemy", false))
		var attacker_sprite: AnimatedSprite2D = enemy if attacking_enemy else hero
		var target_sprite: AnimatedSprite2D = hero if attacking_enemy else enemy
		var actor_name: String = str(action.get("source_name", "Атакующий"))
		var victim_name: String = str(action.get("target_name", "Цель"))
		var kind: String = str(action.get("kind", "attack"))
		var announcement: String = _battle_text(battle_text_rules.attack, {"hero": actor_name})
		if kind == "counter":
			announcement = _battle_text(battle_text_rules.counterattack, {"hero": actor_name})
		elif kind == "extra":
			announcement = _battle_text(battle_text_rules.extra_attack, {"hero": actor_name})
		# Сначала сообщение: портрет остаётся Idle.
		await _show_message(output, announcement, tree, announcement_seconds)
		# Эмоция Attack начинается вместе с анимацией самого удара.
		_set_portrait_emotion(portraits, &"trigger_attack", not attacking_enemy)
		var source_unit: Node2D = _audio_attack_unit(entry, attacking_enemy)
		var victim_unit: Node2D = _audio_target_unit(entry, attacking_enemy)
		_audio_from_card(source_unit, "audio_attack_voice")
		var weapon := _equipped_weapon_for_unit(source_unit)
		var shooting := weapon != null and weapon.projectile_texture != null and fight is Node2D
		if shooting:
			await _fire_weapon(fight as Node2D, source_unit, attacker_sprite, target_sprite, weapon, bool(action.get("dodged",false)), tree)
		else:
			_audio_weapon(source_unit, "audio_weapon_swing", "audio_default_swing")
			await _play_attack(attacker_sprite, tree)
		_set_portrait_emotion(portraits, &"trigger_idle", not attacking_enemy)
		if bool(action.get("dodged", false)):
			if not shooting:
				await _play_dodge(target_sprite, tree)
			await _show_message(output, _battle_text(battle_text_rules.dodge, {"target": victim_name}), tree, result_hold_seconds)
		else:
			# Реакция Hit не вызывается при уклонении.
			_set_portrait_emotion(portraits, &"trigger_hit", attacking_enemy)
			_audio_weapon(source_unit, "audio_weapon_critical" if bool(action.get("critical", false)) else "audio_weapon_impact", "audio_default_impact")
			_audio_from_card(victim_unit, "audio_hit_voice")
			_play_hit(target_sprite, tree)
			# Анимируем только визуальное HP жертвы по готовому damage.
			# Применение настоящего HP остаётся в commit_pending_exchange().
			if is_instance_valid(portraits) and portraits.has_method("animate_damage"):
				await portraits.call("animate_damage", attacking_enemy, int(action.get("damage", 0)))
			if bool(action.get("critical", false)):
				await _play_critical_effect(tree)
			var message: String = _battle_text(battle_text_rules.damage, {"target": victim_name, "damage": int(action.get("damage", 0))})
			if bool(action.get("critical", false)):
				message = _battle_text(battle_text_rules.critical_damage, {"target": victim_name, "damage": int(action.get("damage", 0))})
			await _show_message(output, message, tree, result_hold_seconds)
			if not bool(action.get("defeated", false)):
				_set_portrait_emotion(portraits, &"trigger_idle", attacking_enemy)
		if shooting and attacker_sprite.has_meta("s7_shot_timer"):
			var finish := attacker_sprite.get_meta("s7_shot_timer") as SceneTreeTimer
			if finish and finish.time_left > 0.0:
				await finish.timeout
		if bool(action.get("defeated", false)):
			_audio_from_card(victim_unit, "audio_death_voice")
			_set_portrait_emotion(portraits, &"trigger_defeat", attacking_enemy)
			_set_portrait_emotion(portraits, &"trigger_victory", not attacking_enemy)
			# Enemy is the victim when the attacking side is a hero (also on counterattacks).
			if not attacking_enemy and is_instance_valid(_combat) and _combat.has_method("play_enemy_pixel_death") and bool(_combat.get("pixel_death_enabled")) and bool(_combat.get("pixel_death_use_on_fight_scene")):
				var hit_tween: Tween = null
				if target_sprite.has_meta("s7_pending_hit_tween"):
					hit_tween = target_sprite.get_meta("s7_pending_hit_tween") as Tween
				if hit_tween != null and hit_tween.is_running():
					await hit_tween.finished
				await _combat.call("play_enemy_pixel_death", target_sprite, true)
			await _show_message(output, _battle_text(battle_text_rules.defeated, {"target": victim_name}), tree, result_hold_seconds)
			var exchange_attacker: Node2D = entry.get("attacker") as Node2D
			var exchange_target: Node2D = entry.get("target") as Node2D
			if is_instance_valid(exchange_attacker) and is_instance_valid(exchange_target):
				var original_enemy: bool = exchange_attacker.is_in_group(&"battle_enemies")
				var defeated_unit: Node2D = exchange_target if attacking_enemy == original_enemy else exchange_attacker
				if defeated_unit.is_in_group(&"battle_enemies"):
					var hero_name: String = actor_name
					await _show_fight_loot(output, tree, defeated_unit, hero_name)

	# XP/Level Up BEFORE leaving FightScene. BattleCombat will not grant XP twice.
	if is_instance_valid(_combat) and _combat.has_method("claim_pending_experience_for_fight"):
		var level_events: Array = _combat.call("claim_pending_experience_for_fight")
		await _show_fight_xp(output, tree)
		await _show_level_up_events(output, tree, level_events, hero)
	# Сначала закрываем FightScene затемнением, потом убираем её из дерева.
	if fade_enabled:
		await _fade_to(1.0, fade_out_seconds, tree)
	if is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null
	# HP, смерть и исход боя применяются только после всех показанных событий.
	if _combat != null and is_instance_valid(_combat) and _combat.has_method("commit_pending_exchange"):
		_combat.set_meta("s7_fight_preview_closing", true)
		_combat.call("commit_pending_exchange")
	# Прозрачная поверхность открывает прежнюю тактическую карту.
	if fade_enabled:
		await _fade_to(0.0, fade_in_seconds, tree)
	_cleanup_fade()
	_cleanup_critical_effect()
	tree.paused = was_paused
	if is_instance_valid(_combat) and _combat.has_meta("s7_fight_preview_closing"):
		_combat.remove_meta("s7_fight_preview_closing")
	preview_finished.emit()
	if debug_preview:
		print("S7 FIGHT PREVIEW: последовательность событий завершена")


## Лечебное действие использует ту же FightScene и HUD, что и обычная атака.
## Оба участника могут быть союзниками. HP изменяет только BattleCombat.commit_pending_exchange().
func _show_one_heal_preview(entry: Dictionary) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var was_paused: bool = _pause_before_exchange
	if freeze_battle_during_preview:
		tree.paused = true
	if fade_enabled:
		_create_fade_overlay(tree)
		await _fade_to(1.0, fade_out_seconds, tree)

	_overlay = CanvasLayer.new()
	_overlay.name = "FightHealOverlay"
	_overlay.layer = overlay_layer
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(_overlay)
	var fight: Node = fight_scene.instantiate()
	fight.process_mode = Node.PROCESS_MODE_ALWAYS
	if _has_property(fight, "test_keyboard"):
		fight.set("test_keyboard", false)
	_overlay.add_child(fight)
	var hud: CanvasLayer = fight.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.layer = overlay_layer + 1

	var left_sprite: AnimatedSprite2D = fight.get_node_or_null("HeroAnchor/HeroVisual/Body") as AnimatedSprite2D
	var right_sprite: AnimatedSprite2D = fight.get_node_or_null("EnemyAnchor/EnemyVisual/Body") as AnimatedSprite2D
	var output: RichTextLabel = fight.get_node_or_null("HUD/DialoguePanel/BattleText") as RichTextLabel
	var panel: Node = fight.get_node_or_null("HUD/FightPanel")
	var actor: Node2D = entry.get("attacker") as Node2D
	var recipient: Node2D = entry.get("target") as Node2D
	var result: Dictionary = entry.get("result", {})
	var actions: Array = result.get("actions", [])
	var action: Dictionary = actions[0] if not actions.is_empty() else {}
	# Для лечения врагом врага актёр справа (EnemyAnchor), цель слева (HeroAnchor).
	var enemy_actor: bool = is_instance_valid(actor) and actor.is_in_group(&"battle_enemies")
	var actor_sprite: AnimatedSprite2D = right_sprite if enemy_actor else left_sprite
	var self_heal: bool = actor == recipient
	# При самолечении показываем только лечащего, не создавая его двойника.
	var recipient_sprite: AnimatedSprite2D = actor_sprite if self_heal else (left_sprite if enemy_actor else right_sprite)

	if not is_instance_valid(actor) or not is_instance_valid(recipient) or actor_sprite == null or recipient_sprite == null:
		push_warning("FightPreviewBridge: нет пары юнитов для лечебного действия.")
		_cleanup_preview()
		if _combat != null and _combat.has_method("commit_pending_exchange"):
			_combat.call("commit_pending_exchange")
		tree.paused = was_paused
		preview_finished.emit()
		return

	# Сохраняем исходные кадры до изменения любой стороны.
	var max_frames: SpriteFrames = left_sprite.sprite_frames
	var goblin_frames: SpriteFrames = right_sprite.sprite_frames
	_configure_heal_sprite(actor_sprite, actor, max_frames, goblin_frames)
	if not self_heal:
		_configure_heal_sprite(recipient_sprite, recipient, max_frames, goblin_frames)
	else:
		# Вторая сторона сцены скрыта только для этого экземпляра FightScene.
		var unused_visual: Node2D
		if enemy_actor:
			unused_visual = fight.get_node_or_null("HeroAnchor/HeroVisual") as Node2D
		else:
			unused_visual = fight.get_node_or_null("EnemyAnchor/EnemyVisual") as Node2D
		if unused_visual != null:
			unused_visual.hide()
	_configure_heal_panel_side(panel, not enemy_actor, actor)
	if self_heal:
		var unused_side: Control
		if enemy_actor:
			unused_side = panel.get_node_or_null("HeroSide") as Control
		else:
			unused_side = panel.get_node_or_null("EnemySide") as Control
		if unused_side != null:
			unused_side.hide()
	else:
		_configure_heal_panel_side(panel, enemy_actor, recipient)
	if panel != null and panel.has_method("reset_emotions"):
		panel.call("reset_emotions")
	if output != null:
		output.text = ""
	if fade_enabled:
		await _fade_to(0.0, fade_in_seconds, tree)

	var actor_name: String = str(action.get("source_name", actor.name))
	var recipient_name: String = str(action.get("target_name", recipient.name))
	var item_name: String = str(action.get("item_name", "предмет"))
	var healed: int = int(action.get("heal", 0))
	var xp: int = int(action.get("xp_gain", 0))
	await _show_message(output, _battle_text(battle_text_rules.item_use, {"hero": actor_name, "item": item_name}), tree, announcement_seconds)
	_set_portrait_emotion(panel, &"trigger_attack", not enemy_actor)
	await _play_heal_actor_animation(actor_sprite, tree)
	_set_portrait_emotion(panel, &"trigger_idle", not enemy_actor)
	await _play_heal_flash(recipient_sprite, tree)
	if panel != null and panel.has_method("animate_heal"):
		# При самолечении анимируем HP на стороне самого лечащего.
		await panel.call("animate_heal", (not enemy_actor) if self_heal else enemy_actor, healed)
	var result_text: String = _battle_text(battle_text_rules.heal, {"target": recipient_name, "heal": healed})
	if xp > 0:
		result_text += "\n" + _battle_text(battle_text_rules.heal_xp, {"hero": actor_name, "xp": xp})
	await _show_message(output, result_text, tree, result_hold_seconds)
	if is_instance_valid(_combat) and _combat.has_method("claim_pending_experience_for_fight"):
		var level_events: Array = _combat.call("claim_pending_experience_for_fight")
		if _combat.has_method("take_fight_xp_messages"):
			_combat.call("take_fight_xp_messages") # Healing already shows EXP beside recovered HP.
		await _show_level_up_events(output, tree, level_events, actor_sprite if not enemy_actor else null)

	if fade_enabled:
		await _fade_to(1.0, fade_out_seconds, tree)
	if is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null
	# Только теперь применяются реальные HP, XP и расходуется предмет.
	if _combat != null and is_instance_valid(_combat) and _combat.has_method("commit_pending_exchange"):
		_combat.call("commit_pending_exchange")
	if fade_enabled:
		await _fade_to(0.0, fade_in_seconds, tree)
	_cleanup_fade()
	_cleanup_critical_effect()
	tree.paused = was_paused
	preview_finished.emit()


## Один способ чтения карточек для героев, врагов и будущих боссов.
## Card-based audio. No sound logic is stored in character scenes.
func _audio_play(cue: SoundCue) -> void:
	if cue != null:
		cue.play_one_shot(get_tree().root)


func _audio_from_card(unit: Node2D, property_name: String) -> void:
	var card: Resource = _unit_visual_data(unit)
	if card != null and _has_property(card, property_name):
		_audio_play(card.get(property_name) as SoundCue)


func _audio_weapon(unit: Node2D, property_name: String, fallback_name: String) -> void:
	if not is_instance_valid(unit):
		return
	var card: Resource = _unit_visual_data(unit)
	if unit.is_in_group(&"battle_enemies"):
		var enemy_property: String = property_name
		if property_name == "audio_weapon_critical":
			enemy_property = "audio_weapon_impact"
		_audio_from_card(unit, enemy_property)
		return
	var weapon: ItemData = _equipped_weapon_for_unit(unit)
	if weapon != null and _has_property(weapon, property_name):
		var weapon_cue: SoundCue = weapon.get(property_name) as SoundCue
		if weapon_cue != null:
			_audio_play(weapon_cue)
			return
	if card != null and _has_property(card, fallback_name):
		_audio_play(card.get(fallback_name) as SoundCue)


func _equipped_weapon_for_unit(unit: Node2D) -> ItemData:
	if not is_instance_valid(unit) or unit.is_in_group(&"battle_enemies"):
		return null
	var hero: HeroData = _unit_visual_data(unit) as HeroData
	if hero == null:
		return null
	var service: Node = get_node_or_null("/root/Inventory_Service")
	if service != null and service.has_method("has_equipped_weapon_state"):
		if bool(service.call("has_equipped_weapon_state", hero.hero_name)):
			return service.call("get_equipped_weapon", hero.hero_name) as ItemData
	# Explicit existing fallback for starting BattleMap directly without world UI.
	return hero.audio_weapon_card


func _configure_weapon_overlay(sprite: AnimatedSprite2D, unit: Node2D) -> void:
	if sprite == null:
		return
	preload("res://script/battle/character_shadow.gd").attach(sprite, _unit_visual_data(unit))
	preload("res://script/battle/rank_effects.gd").attach(sprite,_unit_visual_data(unit),2)
	var layer: Node = sprite.get_node_or_null("EquippedWeapon")
	var weapon: ItemData = _equipped_weapon_for_unit(unit)
	if layer == null and weapon != null and weapon.battle_sprite_frames != null:
		layer = preload("res://script/battle/weapon_overlay.gd").new()
		layer.name = "EquippedWeapon"
		sprite.add_child(layer)
	if layer != null:
		layer.call("setup", sprite, weapon.battle_sprite_frames if weapon != null else null)


func _audio_attack_unit(entry: Dictionary, attacking_enemy: bool) -> Node2D:
	var first: Node2D = entry.get("attacker") as Node2D
	var second: Node2D = entry.get("target") as Node2D
	if is_instance_valid(first) and first.is_in_group(&"battle_enemies") == attacking_enemy:
		return first
	return second


func _audio_target_unit(entry: Dictionary, attacking_enemy: bool) -> Node2D:
	var first: Node2D = entry.get("attacker") as Node2D
	var second: Node2D = entry.get("target") as Node2D
	if is_instance_valid(first) and first.is_in_group(&"battle_enemies") == attacking_enemy:
		return second
	return first


func _unit_visual_data(unit: Node2D) -> Resource:
	if not is_instance_valid(unit):
		return null
	if unit.is_in_group(&"battle_enemies"):
		return unit.get_meta("enemy_data", null) as Resource
	if is_instance_valid(_combat) and _combat.has_method("_hero_data"):
		return _combat.call("_hero_data", unit) as Resource
	return null


## Не изменяем общий SpriteFrames и не заменяем рабочие кадры неполным набором.
func _apply_card_battle_frames(sprite: AnimatedSprite2D, unit: Node2D) -> bool:
	var data: Resource = _unit_visual_data(unit)
	if data == null or not _has_property(data, "battle_sprite_frames"):
		return false
	var frames: SpriteFrames = data.get("battle_sprite_frames") as SpriteFrames
	if frames == null:
		return false
	for animation_name: StringName in [&"idle", &"attack", &"evasion"]:
		if not frames.has_animation(animation_name) or frames.get_frame_count(animation_name) == 0:
			push_warning("FightPreviewBridge: неполные боевые кадры у %s (%s)." % [_unit_display_name(unit), animation_name])
			return false
	sprite.stop()
	sprite.sprite_frames = frames
	sprite.play(&"idle")
	return true


func _configure_exchange_sprites(hero: AnimatedSprite2D, enemy: AnimatedSprite2D, entry: Dictionary) -> void:
	var attacker: Node2D = entry.get("attacker") as Node2D
	var target: Node2D = entry.get("target") as Node2D
	for unit in [attacker, target]:
		if not is_instance_valid(unit):
			continue
		var sprite: AnimatedSprite2D = enemy if unit.is_in_group(&"battle_enemies") else hero
		_apply_card_battle_frames(sprite, unit)
		_configure_weapon_overlay(sprite, unit)


## Общие боевые кадры имеют приоритет также при лечении.
## Если карточка пока не настроена, оставляем прежний fallback.
func _configure_heal_sprite(sprite: AnimatedSprite2D, unit: Node2D, max_frames: SpriteFrames, goblin_frames: SpriteFrames) -> void:
	if _apply_card_battle_frames(sprite, unit):
		_configure_weapon_overlay(sprite, unit)
		return
	if unit.name == "Sara":
		sprite.sprite_frames = preload("res://scene/characters/sara_walk.tres")
		sprite.scale = Vector2(3.0, 3.0)
		sprite.animation = &"Idle_right"
	elif unit.is_in_group(&"battle_enemies"):
		if goblin_frames != null:
			sprite.sprite_frames = goblin_frames
		sprite.animation = &"idle"
	else:
		if max_frames != null:
			sprite.sprite_frames = max_frames
		sprite.animation = &"idle"
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(sprite.animation):
		sprite.play(sprite.animation)
	_configure_weapon_overlay(sprite, unit)


func _configure_heal_panel_side(panel: Node, left_side: bool, unit: Node2D) -> void:
	if not is_instance_valid(panel) or not is_instance_valid(_combat) or not is_instance_valid(unit):
		return
	var resource: Resource = _unit_visual_data(unit)
	var character_name: String = _unit_display_name(unit)
	var level: int = 1
	if resource != null:
		for property_info: Dictionary in resource.get_property_list():
			if str(property_info.get("name", "")) == "level":
				level = int(resource.get("level"))
				break
	var hp: int = int(_combat.call("get_current_hp", unit))
	var max_hp: int = int(_combat.call("get_max_hp", unit))
	var mp: int = int(_combat.call("get_current_mp", unit))
	var max_mp: int = int(_combat.call("get_max_mp", unit))
	if panel.has_method("set_side_portraits_from_data"):
		panel.call("set_side_portraits_from_data", left_side, resource)
	if panel.has_method("set_side_data"):
		panel.call("set_side_data", left_side, character_name, level, hp, max_hp, mp, max_mp)


func _play_heal_actor_animation(sprite: AnimatedSprite2D, tree: SceneTree) -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"attack"):
		await _play_attack(sprite, tree)
	elif sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"Right"):
		# Для Sara отсутствует отдельная battle-attack анимация в исходных ресурсах.
		sprite.play(&"Right")
		await tree.create_timer(0.55, true).timeout
		if is_instance_valid(sprite) and sprite.sprite_frames.has_animation(&"Idle_right"):
			sprite.play(&"Idle_right")
	else:
		await tree.create_timer(0.45, true).timeout


## Вспышка лечения накладывается на цель без изменения её реального HP.
func _play_heal_flash(sprite: AnimatedSprite2D, tree: SceneTree) -> void:
	var original_color: Color = sprite.modulate
	var original_scale: Vector2 = sprite.scale
	var tween: Tween = tree.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(sprite, "modulate", Color(0.5, 1.0, 0.55, 1.0), 0.14)
	tween.parallel().tween_property(sprite, "scale", original_scale * 1.08, 0.14)
	tween.tween_property(sprite, "modulate", original_color, 0.24)
	tween.parallel().tween_property(sprite, "scale", original_scale, 0.24)
	await tween.finished


## Начальные HP/MP читаем из реальных юнитов, а не из Inspector.
## BattleCombat применит итоговый урон после завершения FightScene.
func _sync_fight_panel_stats(panel: Node, exchange: Dictionary) -> void:
	if not is_instance_valid(panel) or not panel.has_method("set_side_data"):
		return
	if not is_instance_valid(_combat):
		return
	if not _combat.has_method("get_current_hp") or not _combat.has_method("get_max_hp"):
		return
	if not _combat.has_method("get_current_mp") or not _combat.has_method("get_max_mp"):
		push_warning("FightPreviewBridge: BattleCombat не поддерживает синхронизацию MP.")
		return

	# Используем ту же синхронизацию HeroData/EnemyData, которая уже
	# работает для лечения: имя, уровень, HP/MP и все эмоции из ресурса.
	# Так при атаке Сары FightPanel не сохраняет портрет Макса из Inspector.
	var attacker: Node2D = exchange.get("attacker") as Node2D
	var target: Node2D = exchange.get("target") as Node2D
	for unit in [attacker, target]:
		if not is_instance_valid(unit):
			continue
		var left_side: bool = not unit.is_in_group(&"battle_enemies")
		_configure_heal_panel_side(panel, left_side, unit)


func _set_portrait_emotion(panel: Node, method: StringName, is_hero: bool) -> void:
	# Если FightPanel отсутствует, бой продолжает работать как раньше.
	if is_instance_valid(panel) and panel.has_method(method):
		panel.call(method, is_hero)


func _play_critical_effect(tree: SceneTree) -> void:
	# Визуализация использует готовый action.critical; здесь нет RNG.
	if not critical_flash_enabled and not critical_shake_enabled:
		return

	# Слой вспышки выше HUD, но ниже чёрного Fade-перехода.
	if critical_flash_enabled:
		_create_critical_overlay(tree)
	var flash_tween: Tween
	if critical_flash_enabled and is_instance_valid(_critical_rect):
		flash_tween = tree.create_tween()
		flash_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		flash_tween.tween_property(_critical_rect, "color:a", critical_flash_one_alpha, critical_flash_one_in)
		flash_tween.tween_property(_critical_rect, "color:a", 0.0, critical_flash_one_out)
		flash_tween.tween_interval(critical_flash_gap)
		flash_tween.tween_property(_critical_rect, "color:a", critical_flash_two_alpha, critical_flash_two_in)
		flash_tween.tween_property(_critical_rect, "color:a", 0.0, critical_flash_two_out)

	var shake_tween: Tween
	if critical_shake_enabled and is_instance_valid(_overlay) and critical_shake_pixels > 0.0:
		var original_offset: Vector2 = _overlay.offset
		shake_tween = tree.create_tween()
		shake_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		var steps: int = maxi(critical_shake_steps, 1)
		var step_duration: float = critical_shake_seconds / float(steps)
		for step in range(steps):
			var sign_x: float = 1.0 if step % 2 == 0 else -1.0
			var sign_y: float = -1.0 if step % 2 == 0 else 1.0
			var magnitude: float = critical_shake_pixels * (1.0 - float(step) / float(steps))
			shake_tween.tween_property(
				_overlay, "offset",
				original_offset + Vector2(sign_x * magnitude, sign_y * magnitude * 0.5),
				step_duration
			)
		shake_tween.tween_property(_overlay, "offset", original_offset, 0.02)

	# Ждём один раз по максимальной длительности. Нельзя последовательно
	# ожидать сигналы двух параллельных Tween: более короткий уже завершится
	# до второго await, и FightScene зависнет на старом сообщении.
	var flash_duration: float = 0.0
	if flash_tween != null:
		flash_duration = critical_flash_one_in + critical_flash_one_out + critical_flash_gap + critical_flash_two_in + critical_flash_two_out
	var shake_duration: float = 0.0
	if shake_tween != null:
		shake_duration = critical_shake_seconds + 0.02
	var effect_duration: float = maxf(flash_duration, shake_duration)
	if effect_duration > 0.0:
		await tree.create_timer(effect_duration + 0.04, true).timeout
	# Финальное состояние гарантировано, даже если параметры меняли в Inspector.
	if is_instance_valid(_overlay):
		_overlay.offset = Vector2.ZERO
	if is_instance_valid(_critical_rect):
		_critical_rect.color = Color(critical_flash_color.r, critical_flash_color.g, critical_flash_color.b, 0.0)


func _create_critical_overlay(tree: SceneTree) -> void:
	if is_instance_valid(_critical_layer):
		return
	_critical_layer = CanvasLayer.new()
	_critical_layer.name = "CriticalHitFX"
	_critical_layer.layer = overlay_layer + 3
	_critical_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(_critical_layer)
	_critical_rect = ColorRect.new()
	_critical_rect.name = "RedCriticalFlash"
	_critical_rect.color = Color(critical_flash_color.r, critical_flash_color.g, critical_flash_color.b, 0.0)
	_critical_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_critical_layer.add_child(_critical_rect)
	_critical_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _cleanup_critical_effect() -> void:
	if is_instance_valid(_overlay):
		_overlay.offset = Vector2.ZERO
	if is_instance_valid(_critical_layer):
		_critical_layer.queue_free()
	_critical_layer = null
	_critical_rect = null


func _create_fade_overlay(tree: SceneTree) -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "FightPreviewFade"
	_fade_layer.layer = overlay_layer + 4
	_fade_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.name = "BlackFade"
	_fade_rect.color = Color(fade_color.r, fade_color.g, fade_color.b, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade_layer.add_child(_fade_rect)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _fade_to(target_alpha: float, duration: float, tree: SceneTree) -> void:
	if not is_instance_valid(_fade_rect):
		return
	var tween: Tween = tree.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_fade_rect, "color:a", target_alpha, duration)
	await tween.finished


func _cleanup_fade() -> void:
	if is_instance_valid(_fade_layer):
		_fade_layer.queue_free()
	_fade_layer = null
	_fade_rect = null


func _cleanup_preview() -> void:
	_waiting_for_advance = false
	_typing_message = false
	_skip_typing = false
	if is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null
	_cleanup_fade()
	_cleanup_critical_effect()

func arrow_point(a: Vector2, b: Vector2, t: float, height: float) -> Vector2:
	return a.lerp(b,t) + Vector2.UP * (4.0 * height * t * (1.0-t))

func _arrow_step(t: float, arrow: Sprite2D, a: Vector2, b: Vector2, height: float) -> void:
	arrow.position = arrow_point(a,b,t,height)
	arrow.rotation = (b-a + Vector2.UP * (4.0 * height * (1.0-2.0*t))).angle()


# Physical attacks use the equipped item's preview coordinates in FightScene space.
func _fire_weapon(stage: Node2D, source: Node2D, actor: AnimatedSprite2D, victim: AnimatedSprite2D, weapon: ItemData, missed: bool, tree: SceneTree, mirrored := false, swing := Callable(), dodge := Callable()) -> void:
	var frames := actor.sprite_frames
	var count := frames.get_frame_count(&"attack") if frames and frames.has_animation(&"attack") else 0
	if count > 0:
		var release := clampi(weapon.release_frame,0,count-1)
		actor.stop()
		actor.play(&"attack")
		var delay := 0.0
		for i in range(release):
			delay += frames.get_frame_duration(&"attack",i)
		if delay > 0:
			await tree.create_timer(delay / maxf(0.1,frames.get_animation_speed(&"attack") * actor.speed_scale),true).timeout
		if not is_instance_valid(actor): return
		actor.pause()
		actor.set_frame_and_progress(release,0.0)
	if swing.is_valid(): swing.call()
	else: _audio_weapon(source, "audio_weapon_swing", "audio_default_swing")
	var arrow := Sprite2D.new()
	arrow.name = "WeaponProjectile"
	arrow.texture = weapon.projectile_texture
	arrow.scale = Vector2.ONE * weapon.projectile_scale
	arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrow.z_index = 90
	if arrow.texture == null:
		arrow.draw.connect(func():
			arrow.draw_rect(Rect2(-13,-1,24,2),Color("eab976"))
			arrow.draw_colored_polygon(PackedVector2Array([Vector2(15,0),Vector2(8,-4),Vector2(8,4)]),Color.WHITE)
			for y in [-3,2]: arrow.draw_rect(Rect2(-14,y,6,2),Color("fb7347"))
		)
	stage.add_child(arrow)
	var direction := Vector2(-1,1) if mirrored else Vector2.ONE
	var a := stage.to_local(actor.to_global(actor.offset + direction * weapon.spawn_offset))
	var b := stage.to_local(victim.to_global(victim.offset + direction * weapon.target_offset))
	_arrow_step(0,arrow,a,b,weapon.arc_height)
	var flight := arrow.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	flight.tween_method(_arrow_step.bind(arrow,a,b,weapon.arc_height),0.0,1.0,weapon.flight_duration)
	if missed:
		await tree.create_timer(maxf(0.001,weapon.flight_duration-0.13),true).timeout
		if dodge.is_valid(): dodge.call()
		else: _play_dodge(victim,tree)
	if flight.is_running(): await flight.finished
	if not is_instance_valid(arrow): return
	if missed:
		var flyby := arrow.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		flyby.tween_property(arrow,"position",b+Vector2.RIGHT.rotated(arrow.rotation)*180.0,0.17)
		await flyby.finished
	arrow.queue_free()
	if count > 0 and is_instance_valid(actor):
		_finish_shot(actor,frames,count,tree)


func _finish_shot(actor: AnimatedSprite2D, frames: SpriteFrames, count: int, tree: SceneTree) -> void:
	var remaining := 0.0
	for i in range(actor.frame,count):
		remaining += frames.get_frame_duration(&"attack",i)
	actor.play(&"attack")
	var timer := tree.create_timer(remaining/maxf(0.1,frames.get_animation_speed(&"attack")*actor.speed_scale),true)
	actor.set_meta("s7_shot_timer",timer)
	await timer.timeout
	if is_instance_valid(actor) and actor.get_meta("s7_shot_timer",null) == timer:
		actor.remove_meta("s7_shot_timer")
		if actor.animation == &"attack" and frames.has_animation(&"idle"):
			actor.play(&"idle")


func _play_attack(sprite: AnimatedSprite2D, tree: SceneTree) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(&"attack"):
		await tree.create_timer(0.45, true).timeout
		return
	sprite.play(&"attack")
	# Таймер вместо бесконечного ожидания сигнала защищает от случайно включённого Loop.
	var frames: int = sprite.sprite_frames.get_frame_count(&"attack")
	var fps: float = sprite.sprite_frames.get_animation_speed(&"attack") * sprite.speed_scale
	var duration: float = clampf(float(frames) / maxf(fps, 0.01), 0.1, 3.0)
	await tree.create_timer(duration, true).timeout
	if is_instance_valid(sprite) and sprite.sprite_frames.has_animation(&"idle"):
		sprite.play(&"idle")


func _play_dodge(sprite: AnimatedSprite2D, tree: SceneTree) -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"evasion"):
		sprite.play(&"evasion")
		sprite.stop()
		sprite.frame = 0
	await tree.create_timer(0.4, true).timeout
	if is_instance_valid(sprite) and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"idle"):
		sprite.play(&"idle")


func _play_hit(sprite: AnimatedSprite2D, tree: SceneTree) -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"idle"):
		sprite.play(&"idle")
	var original_position: Vector2 = sprite.position
	var original_modulate: Color = sprite.modulate
	var tween: Tween = tree.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	sprite.set_meta("s7_pending_hit_tween", tween)
	var repeats: int = 4
	var interval: float = hit_seconds / float(repeats * 2)
	for i in range(repeats):
		tween.tween_property(sprite, "modulate:a", 0.35, interval)
		tween.parallel().tween_property(sprite, "position:x", original_position.x + hit_shake_pixels, interval)
		tween.tween_property(sprite, "modulate:a", original_modulate.a, interval)
		tween.parallel().tween_property(sprite, "position:x", original_position.x - hit_shake_pixels, interval)
	await tween.finished
	if is_instance_valid(sprite):
		sprite.position = original_position
		sprite.modulate = original_modulate
		sprite.remove_meta("s7_pending_hit_tween")


func _has_property(object: Object, property_name: String) -> bool:
	for prop: Dictionary in object.get_property_list():
		if str(prop.get("name", "")) == property_name:
			return true
	return false


func _exit_tree() -> void:
	_waiting_for_advance = false
	_typing_message = false
	_skip_typing = false
	# Страховка на случай остановки сцены во время показа.
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = false
	_cleanup_preview()


## Visual MP update inside FightScene. Never writes to HeroData.
## Uses BattleCombat's already planned mp_after, including personal talents.
func _show_magic_mp_cost_in_fight(panel: Node, caster: Node2D, result: Dictionary) -> void:
	if not is_instance_valid(panel) or not panel.has_method("set_side_data"):
		return
	if not is_instance_valid(_combat) or not is_instance_valid(caster):
		return
	if not result.has("mp_after"):
		return
	var resource: Resource = _unit_visual_data(caster)
	var level: int = 1
	if resource != null and _has_property(resource, "level"):
		level = int(resource.get("level"))
	var hp: int = int(_combat.call("get_current_hp", caster))
	var hp_max: int = int(_combat.call("get_max_hp", caster))
	var mp_max: int = int(_combat.call("get_max_mp", caster))
	var after: int = clampi(int(result["mp_after"]), 0, maxi(0, mp_max))
	# Do not call _configure_heal_panel_side: that could reset portraits.
	# Hero is always shown on the left in the magic presentation.
	panel.call("set_side_data", true, _unit_display_name(caster), level, hp, hp_max, after, mp_max)


## Stage 4: visual-only presentation. BattleTurn commits the plan afterwards.
func _magic_contact(enemy: AnimatedSprite2D, panel: Node, target: Node2D, dodged: bool, state: Dictionary) -> void:
	if dodged:
		await _play_dodge(enemy,get_tree())
	else:
		_set_portrait_emotion(panel, &"trigger_hit", false)
		_audio_from_card(target, "audio_hit_voice")
		await _play_hit(enemy,get_tree())
	state.done = true

func present_magic(caster: Node2D, spell: SpellData, result: Dictionary) -> void:
	if not preview_enabled or fight_scene == null or _showing or not is_instance_valid(caster):
		return
	var actions: Array = result.get("actions", [])
	if actions.is_empty():
		return
	var tree: SceneTree = get_tree()
	var was_paused: bool = tree.paused
	_showing = true
	if freeze_battle_during_preview:
		tree.paused = true
	if fade_enabled:
		_create_fade_overlay(tree)
		await _fade_to(1.0, fade_out_seconds, tree)
	_overlay = CanvasLayer.new()
	_overlay.name = "FightMagicOverlay"
	_overlay.layer = overlay_layer
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(_overlay)
	var fight: Node2D = fight_scene.instantiate() as Node2D
	fight.process_mode = Node.PROCESS_MODE_ALWAYS
	if _has_property(fight, "test_keyboard"):
		fight.set("test_keyboard", false)
	_overlay.add_child(fight)
	var hud: CanvasLayer = fight.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.layer = overlay_layer + 1
	var hero: AnimatedSprite2D = fight.get_node_or_null("HeroAnchor/HeroVisual/Body") as AnimatedSprite2D
	var enemy: AnimatedSprite2D = fight.get_node_or_null("EnemyAnchor/EnemyVisual/Body") as AnimatedSprite2D
	var anchor: Node2D = fight.get_node_or_null("EnemyAnchor") as Node2D
	var output: RichTextLabel = fight.get_node_or_null("HUD/DialoguePanel/BattleText") as RichTextLabel
	var panel: Node = fight.get_node_or_null("HUD/FightPanel")
	if hero == null or enemy == null or anchor == null:
		_cleanup_preview()
		tree.paused = was_paused
		_showing = false
		return
	var hero_frames: SpriteFrames = hero.sprite_frames
	var enemy_frames: SpriteFrames = enemy.sprite_frames
	var enemy_scale: Vector2 = enemy.scale
	var enemy_modulate: Color = enemy.modulate
	var enemy_self_modulate: Color = enemy.self_modulate
	var enemy_position: Vector2 = enemy.position
	var enemy_material: Material = enemy.material
	var home: Vector2 = anchor.position
	var away: Vector2 = home + Vector2(fight.get_viewport_rect().size.x + 200.0, 0)
	_configure_heal_sprite(hero, caster, hero_frames, enemy_frames)
	_configure_heal_panel_side(panel, true, caster)
	var first: Dictionary = actions[0]
	var first_target: Node2D = first.get("target") as Node2D
	if is_instance_valid(first_target):
		_configure_heal_sprite(enemy, first_target, hero_frames, enemy_frames)
		_configure_heal_panel_side(panel, false, first_target)
	if panel != null and panel.has_method("reset_emotions"):
		panel.call("reset_emotions")
	if output != null:
		output.text = ""
	var visual = preload("res://script/battle/magic_spell_visual.gd").new()
	visual.setup(fight)
	if fade_enabled:
		await _fade_to(0.0, fade_in_seconds, tree)
	var caster_name: String = str(first.get("source_name", caster.name))
	await _show_message(output, _battle_text(battle_text_rules.spell_cast, {"hero": caster_name, "spell": spell.title}), tree, announcement_seconds)
	await visual.darken(spell.screen_darkness, spell.darken_duration)
	var cast_started: bool = false
	var primary_effect_played: bool = false
	for i in range(actions.size()):
		var action: Dictionary = actions[i]
		var target: Node2D = action.get("target") as Node2D
		if not is_instance_valid(target):
			continue
		if i > 0:
			if spell.has_lingering_effect and not spell.keep_effect_between_targets:
				visual.stop_lingering()
			enemy.stop()
			enemy.sprite_frames = enemy_frames
			enemy.scale = enemy_scale
			enemy.position = enemy_position
			enemy.modulate = enemy_modulate
			enemy.self_modulate = enemy_self_modulate
			enemy.material = enemy_material
			enemy.show()
			anchor.position = away
			_configure_heal_sprite(enemy, target, hero_frames, enemy_frames)
			_configure_heal_panel_side(panel, false, target)
			_set_portrait_emotion(panel, &"trigger_idle", false)
			await _magic_slide(anchor, home, spell.target_slide_duration)
		if not cast_started:
			_set_portrait_emotion(panel, &"trigger_attack", true)
			_audio_from_card(caster, "audio_cast_voice")
			_audio_play(spell.audio_cast)
			await _magic_cast_to_release(hero, panel, tree)
			# The real MP change is deferred until commit_pending_magic().
			# Display the ALREADY planned amount as soon as the spell is released.
			_show_magic_mp_cost_in_fight(panel, caster, result)
			cast_started = true
		var cast_point: Vector2 = preload("res://script/battle/magic_spell_visual.gd").attachment(hero, _unit_visual_data(caster), "magic_cast_point", spell.cast_offset)
		var hit_point: Vector2 = preload("res://script/battle/magic_spell_visual.gd").attachment(enemy, _unit_visual_data(target), "magic_impact_point", spell.impact_offset)
		# Meteor-style spells use their projectile and impact only once.
		# Following targets retain the looping ground effect and still take their
		# independently calculated damage and defeat animations.
		var dodged: bool = bool(action.get("dodged", false))
		var play_primary: bool = (not spell.play_main_effect_once) or (not primary_effect_played)
		var reaction := {"done":false}
		var contact := _magic_contact.bind(enemy,panel,target,dodged,reaction)
		if play_primary:
			visual.contact.connect(contact,CONNECT_ONE_SHOT)
			var destination := hit_point + Vector2(110,-24) if dodged else hit_point
			await visual.play_spell(spell, cast_point, destination, not dodged)
			primary_effect_played = true
		else:
			contact.call()
		var hold: SceneTreeTimer
		if not dodged and spell.has_lingering_effect and (play_primary or not spell.keep_effect_between_targets or not is_instance_valid(visual._lingering_sprite)):
			await visual.start_lingering(spell,hit_point)
			if spell.lingering_min_hold > 0 and spell.lingering_sheet != null:
				hold = tree.create_timer(spell.lingering_min_hold,true)
		while not reaction.done:
			await tree.process_frame
		var victim: String = str(action.get("target_name", target.name))
		if dodged:
			await _show_message(output, _battle_text(battle_text_rules.magic_dodge, {"target": victim}), tree, result_hold_seconds)
		else:
			if panel != null and panel.has_method("animate_damage"):
				await panel.call("animate_damage", false, int(action.get("damage", 0)))
			await _show_message(output, _battle_text(battle_text_rules.magic_damage, {"target": victim, "damage": int(action.get("damage", 0))}), tree, result_hold_seconds)
		if hold != null and hold.time_left > 0:
			await hold.timeout
		if bool(action.get("defeated", false)):
			_audio_from_card(target, "audio_death_voice")
			_set_portrait_emotion(panel, &"trigger_defeat", false)
			if is_instance_valid(_combat) and _combat.has_method("play_enemy_pixel_death"):
				await _combat.call("play_enemy_pixel_death", enemy, true)
			enemy.hide()
			await _show_message(output, _battle_text(battle_text_rules.defeated, {"target": victim}), tree, result_hold_seconds)
			await _show_fight_loot(output, tree, target, caster_name)
		elif i < actions.size() - 1:
			await _magic_slide(anchor, away, spell.target_slide_duration)
	visual.stop_lingering()
	await visual.darken(0.0, spell.darken_duration)
	if is_instance_valid(_combat) and _combat.has_method("claim_pending_magic_experience_for_fight"):
		var level_events: Array = _combat.call("claim_pending_magic_experience_for_fight")
		await _show_fight_xp(output, tree)
		await _show_level_up_events(output, tree, level_events, hero)
	if fade_enabled:
		await _fade_to(1.0, fade_out_seconds, tree)
	_overlay.queue_free()
	_overlay = null
	if fade_enabled:
		await _fade_to(0.0, fade_in_seconds, tree)
	_cleanup_fade()
	tree.paused = was_paused
	_showing = false


# Magic only: release at the beginning of the final attack frame.
# Keep that frame visible for its configured duration while the spell flies.
func _magic_cast_to_release(sprite: AnimatedSprite2D, panel: Node, tree: SceneTree) -> void:
	if not is_instance_valid(sprite) or sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(&"attack"):
		_set_portrait_emotion(panel, &"trigger_idle", true)
		return
	var frames: SpriteFrames = sprite.sprite_frames
	var count: int = frames.get_frame_count(&"attack")
	var fps: float = frames.get_animation_speed(&"attack") * sprite.speed_scale
	if count <= 0 or fps <= 0.0:
		_set_portrait_emotion(panel, &"trigger_idle", true)
		return
	var last: int = count - 1
	var lead_seconds: float = 0.0
	for index in range(last):
		lead_seconds += frames.get_frame_duration(&"attack", index) / fps
	sprite.stop()
	sprite.play(&"attack")
	sprite.set_frame_and_progress(0, 0.0)
	var deadline: int = Time.get_ticks_msec() + int(maxf(1.0, lead_seconds * 2.0 + 0.5) * 1000.0)
	while is_instance_valid(sprite) and sprite.animation == &"attack" and sprite.frame < last and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	if not is_instance_valid(sprite):
		return
	# Freeze the release pose even if attack accidentally has Loop enabled.
	sprite.pause()
	sprite.set_frame_and_progress(last, 0.0)
	var hold: float = frames.get_frame_duration(&"attack", last) / fps
	tree.create_timer(hold, true).timeout.connect(func() -> void:
		if is_instance_valid(sprite) and sprite.animation == &"attack":
			if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"idle"):
				sprite.play(&"idle")
			if is_instance_valid(panel):
				_set_portrait_emotion(panel, &"trigger_idle", true)
	)

func _magic_slide(anchor: Node2D, destination: Vector2, seconds: float) -> void:
	var tween: Tween = get_tree().create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(anchor, "position", destination, seconds)
	await tween.finished
