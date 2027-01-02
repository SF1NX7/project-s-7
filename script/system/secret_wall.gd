extends Node2D
class_name SecretWall
@export_group("Persistent State")
## Уникальный постоянный код тайника. Например crypt.01.cache. Пустое поле привязывает сохранение к пути узла.
@export var secret_id: String = ""
## При включении награда выдаётся один раз. Отключите для повторяемого прохода без награды.
@export var one_time: bool = true
## Начальное состояние. Включённый одноразовый тайник считается уже открытым.
@export var opened: bool = false

@export_group("Hidden Room")
## Убрать стену даже без маски. При наличии нарисованной маски проход открывается автоматически.
@export var remove_wall_tile := false
## Эффект при первом открытии. После загрузки открытый проход появляется сразу.
@export_enum("Без эффекта", "Дрожание", "Распад", "Дрожание и распад") var wall_effect: int = 3
## Длительность всего эффекта в секундах.
@export_range(0.1, 1.5, 0.05) var wall_effect_time := 0.45
## Клетки относительно центра стены. Рисуйте кнопкой «Маска комнаты» на панели 2D.
@export var hidden_cells: Array[Vector2i] = []
@export_storage var mask_16 := false
## Отдельный TileMapLayer с разметкой комнаты. Любой занятый тайл закрывается сплошным цветом до открытия. Не назначайте рабочие слои карты.
@export_node_path("TileMapLayer") var room_mask: NodePath
## Непрозрачный цвет скрытых клеток. По умолчанию совпадает с фоном подземелья.
@export_color_no_alpha var cover_color := Color("060606")

@export_group("Reward")
## Основной предмет награды. Оставьте пустым для секрета без предмета.
@export var item_data: ItemData
## Дополнительная добыча. Для двух одинаковых предметов добавьте карточку дважды.
@export var extra_items: Array[ItemData] = []
## Количество золота за успешную активацию.
@export_range(0,9999999) var gold := 0
## Столько опыта получит каждый подходящий герой. Для одного получателя заполните Required Hero.
@export_range(0,999999) var experience := 0
## Действия после выдачи награды. Добавьте SecretAction для двери, света или перехода. Допустим один переход или бой.
@export var actions: Array[SecretAction] = []
@export_group("Dialogue")
## Первая строка при успехе. Пустая строка скрывает заголовок, сообщения о добыче остаются.
@export_multiline var opened_text: String = "Вы нашли тайник."
## Сообщение при повторном осмотре одноразового тайника.
@export_multiline var already_opened_text: String = "Здесь больше ничего нет."
## Шаблон строки добычи. Оставьте %s на месте названия предмета.
@export var item_line_template: String = "Вы нашли: %s"
## Размер шрифта заголовка и уведомлений в пикселях. Ноль использует размер диалога.
@export var header_font_size: int = 36
## Размер текста предметов, золота и опыта в пикселях. Ноль использует размер диалога.
@export var loot_font_size: int = 36
## Сообщение при невыполненных условиях или сбросе загадки. Оставьте пустым для скрытой проверки.
@export_multiline var failure_text := ""
## Сообщение при нехватке места. После освобождения места повторите активацию для выдачи награды.
@export_multiline var full_text := "Инвентарь полон. Освободите место и вернитесь за наградой."
@export_group("Activation")
enum Mode { INTERACT, ENTER, EXIT, STAY, HOLD, FACING, MOVEMENT, EXTERNAL }
enum Dir { ANY, UP, RIGHT, DOWN, LEFT }
const DIRECTIONS := [Vector2i.ZERO, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
## Разрешает активацию. Отключённый объект можно включить действием Enable.
@export var enabled := true
## Interact — кнопка действия. Enter и Movement — шаг на клетку. Exit — уход. Stay — стоять на клетке. Hold — удерживать кнопку. Facing — смотреть на объект. External — внешний запуск.
@export var activation_mode := Mode.INTERACT
## Куда должен смотреть герой при активации. Any допускает любое направление.
@export var required_facing := Dir.ANY
## Направление шага. Right означает вход слева. Для Exit проверяется направление ухода.
@export var entry_direction := Dir.ANY
## Сколько секунд нужно стоять, удерживать кнопку или смотреть на объект.
@export_range(0.0,600.0) var duration := 3.0
## Число активаций в серии. Для тройного стука укажите 3.
@export_range(1,100) var interactions_required := 1
## Максимальная пауза между нажатиями в секундах. Ноль отключает ограничение.
@export_range(0.0,60.0) var interaction_interval := 1.5
## Пауза в секундах после завершения серии до следующей активации.
@export_range(0.0,60.0) var cooldown := 0.25
@export_group("Cycle")
## Длина повторяющегося цикла в секундах. Ноль отключает проверку. Например 30 для окна каждые полминуты.
@export_range(0.0,3600.0) var period := 0.0
## С какой секунды цикла разрешена активация. Например 12 при периоде 30.
@export var active_from := 0.0
## На какой секунде окно закрывается. Например 17 при начале на 12. Ноль оставляет окно до конца цикла.
@export var active_until := 0.0
var cycle := 0.0
@export_group("Requirements")
## Карточка предмета, который нужно иметь в инвентаре.
@export var required_item: ItemData
## Списать один требуемый предмет после проверки места для всей награды.
@export var consume_item := false
## Карточка предмета, который должен быть надет на подходящего героя.
@export var required_equipment: ItemData
## Точное имя героя в отряде, например Max. Также ограничивает получателя опыта.
@export var required_hero: String
## Минимальный уровень подходящего героя. Ноль снимает ограничение.
@export var minimum_level := 0
## Имя сюжетного флага Game_State, который должен быть включён.
@export var required_flag: String
## Включённый флаг с этим именем запрещает активацию.
@export var forbidden_flag: String
## Secret ID другого одноразового секрета, который нужно завершить.
@export var required_secret: String
## Все перечисленные одноразовые секреты должны быть завершены. Подходит для входа в Закулисье.
@export var required_secrets: Array[String] = []
## Требуется вызов cast_spell с этой карточкой. Применение магии из меню карты пока не подключено.
@export var required_spell: SpellData
## Сколько раз должна создаться сцена с этим узлом. Возврат из боя тоже может засчитываться.
@export_range(1,999) var visits_required := 1
@export_group("Puzzle Input")
## Путь к PuzzleController. Для прямого родителя укажите две точки. Для самостоятельного тайника оставьте пустым.
@export var controller: NodePath
## Номер входа для Sequence. Разным плитам назначьте разные номера, начиная с 1.
@export_range(1,999) var input_id := 1
## Путь к визуальному узлу относительно триггера. У плит меняется видимость, у статуй угол.
@export var indicator: NodePath
## В режиме Combination вместе с этим входом переключаются перечисленные номера соседних входов.
@export var toggle_also: Array[int] = []
@export_group("Audio")
## Звук каждой принятой активации, например нажатия плиты.
@export var activation_sound: SoundCue
## Звук успешного получения награды или решения загадки.
@export var success_sound: SoundCue
## Звук при невыполненном условии или ошибке.
@export var failure_sound: SoundCue
## Звук сброса головоломки. При пустом поле используется Failure Sound.
@export var reset_sound: SoundCue

signal solved
signal activated
var player: Node2D
var busy := false
var pending := false
var _elapsed := 0.0
var _wait := 0.0
var _hits := 0
var _window := 0.0
var _held := false
var _latched := false
var _entry := 0
var _dialogue: Node
var _menu: Node
var _key: String
var _controller: Node
var _cast: SpellData

func _ready() -> void:
	_key = _get_state_id()
	if secret_id.strip_edges() != "":
		var group := "secret_id_"+_key.sha256_text()
		if get_tree().has_group(group):
			push_error("Duplicate Secret ID in scene: "+_key)
			enabled = false
			set_process(false)
			return
		add_to_group(group)
	if one_time and Save_Manager.is_secret_opened(_key): opened = true
	pending = Save_Manager.puzzle_state.get(_key,{}).get("pending",false)
	if visits_required > 1 and not opened:
		var visit_key := "@visits:"+_key
		Save_Manager.puzzle_state[visit_key] = int(Save_Manager.puzzle_state.get(visit_key,0))+1
	_setup_room()
	_bind.call_deferred()

func _bind() -> void:
	player = get_tree().get_first_node_in_group("player") as Node2D
	_dialogue = _find_dialogue_ui()
	_menu = get_tree().current_scene.get_node_or_null("Menu_ui")
	_controller = get_node_or_null(controller)
	if not controller.is_empty() and (not _controller or not _controller.has_method("submit")):
		push_error("Missing PuzzleController: "+_key)
	if player and player.has_signal("secret_step"):
		player.connect("secret_step",_step)
		player.connect("secret_turn",_turn)
	if opened and one_time:
		for a in actions:
			if a and a.kind not in [SecretAction.Kind.FLAG,SecretAction.Kind.TELEPORT,SecretAction.Kind.BATTLE]:
				a.apply(self,true)
		set_process(false)

func _paused() -> bool:
	return not player or not player.get("can_move") or (_dialogue != null and _dialogue.is_active) or (_menu != null and _menu.has_method("is_ui_blocking") and _menu.is_ui_blocking())

func _here() -> bool:
	return player.world_to_cell(player.global_position) == player.world_to_cell(global_position)

func _facing() -> bool:
	return required_facing == Dir.ANY or Vector2i(player.get("last_direction")) == DIRECTIONS[required_facing]

func _step(direction: Vector2i) -> void:
	if not enabled or busy or (opened and one_time) or activation_mode not in [Mode.ENTER,Mode.EXIT,Mode.MOVEMENT,Mode.STAY] or _paused(): return
	var d := DIRECTIONS.find(direction)
	_entry = d if _here() else 0
	var left: bool = player.world_to_cell(player.global_position - Vector2(direction)*32) == player.world_to_cell(global_position)
	if activation_mode == Mode.EXIT and left and (entry_direction == 0 or d == entry_direction):
		activate()
	elif activation_mode in [Mode.ENTER,Mode.MOVEMENT] and _entry and (entry_direction == 0 or d == entry_direction):
		activate()

func _turn(_direction: Vector2i) -> void:
	_elapsed = 0
	_held = false

func _process(delta: float) -> void:
	if not enabled or busy: return
	if period > 0 and not _paused(): cycle = fmod(cycle+delta,period)
	if _wait == 0 and _window == 0 and activation_mode not in [Mode.STAY,Mode.FACING,Mode.HOLD]: return
	if _paused(): return
	_wait = maxf(0,_wait-delta)
	_window = maxf(0,_window-delta)
	if _window == 0 and interaction_interval > 0: _hits = 0
	if activation_mode not in [Mode.STAY,Mode.FACING,Mode.HOLD]: return
	var valid := not bool(player.get("moving")) and _facing()
	if activation_mode == Mode.STAY:
		valid = valid and _here() and (entry_direction == 0 or _entry == entry_direction)
	else:
		valid = valid and player.is_in_front_of_player(global_position)
	if activation_mode == Mode.HOLD:
		valid = valid and _held and Input.is_action_pressed("action")
	if not valid:
		_elapsed = 0
		_held = false
		_latched = false
	elif not _latched:
		_elapsed += delta
		if _elapsed >= duration:
			_latched = true
			activate()

func accepts_interaction(_p: Node) -> bool:
	return not (_passage_open and one_time) and enabled and (activation_mode in [Mode.INTERACT, Mode.HOLD] or pending)

func interact(p: Node = null) -> void:
	if p is Node2D: player = p
	if not accepts_interaction(p) or busy: return
	if opened and one_time:
		if already_opened_text != "": _show_already_opened_message()
	elif activation_mode == Mode.HOLD and not pending:
		_held = true
	else:
		activate()

func _heroes() -> Array:
	var selected := []
	var party := Save_Manager._find_party_data()
	if party:
		for h in party.heroes:
			if not h or (required_hero != "" and h.hero_name != required_hero) or h.level < minimum_level: continue
			if required_equipment and not Inventory_Service.get_equipped_items(h.hero_name).values().has(required_equipment) and Inventory_Service.get_equipped_weapon(h.hero_name) != required_equipment: continue
			selected.append(h)
	return selected

func cast_spell(spell: SpellData) -> void:
	if spell and spell == required_spell and player and player.is_in_front_of_player(global_position):
		_cast = spell
		activate()
		_cast = null

func _allowed() -> bool:
	if period > 0 and (cycle < active_from or (active_until > 0 and cycle > active_until)): return false
	if required_spell and _cast != required_spell: return false
	if visits_required > 1 and Save_Manager.puzzle_state.get("@visits:"+_key,0) < visits_required: return false
	for key in required_secrets:
		if not Save_Manager.is_secret_opened(key): return false
	if required_flag != "" and not Game_State.get_flag(required_flag): return false
	if forbidden_flag != "" and Game_State.get_flag(forbidden_flag): return false
	if required_secret != "" and not Save_Manager.is_secret_opened(required_secret): return false
	if required_item and not Inventory_Service.has_item_id(Inventory_Service._get_item_id(required_item)): return false
	if required_hero != "" or minimum_level > 0 or required_equipment or experience > 0:
		return not _heroes().is_empty()
	return true

func _notice(msg: String) -> void:
	if not msg.is_empty() and _dialogue and not _dialogue.is_active:
		var lines: Array[String] = [_center_size(msg,header_font_size)]
		_dialogue.start_dialogue(lines,null)

func activate() -> void:
	if not enabled or busy or _wait > 0 or (opened and one_time) or _paused(): return
	if not _facing() or not _allowed():
		if failure_sound: failure_sound.play_one_shot(self)
		_notice(failure_text)
		return
	if activation_sound: activation_sound.play_one_shot(self)
	if not pending:
		_hits += 1
		_window = interaction_interval
		if _hits < interactions_required: return
	_hits = 0
	_wait = cooldown
	activated.emit()
	if not controller.is_empty():
		if _controller and _controller.has_method("submit"): _controller.submit(input_id,toggle_also)
		return
	_claim()

func _claim() -> void:
	var loot: Array = []
	if item_data: loot.append(item_data)
	for item in extra_items:
		if item: loot.append(item)
	var exit_action: SecretAction
	for a in actions:
		if not a or not a.valid(self):
			push_error("Invalid secret action: "+_key)
			return
		if a.kind in [SecretAction.Kind.BATTLE,SecretAction.Kind.TELEPORT]:
			if exit_action:
				push_error("Only one scene transition: "+_key)
				return
			exit_action = a
	var needs_slots := loot.duplicate()
	if required_item and consume_item and not needs_slots.is_empty(): needs_slots.pop_back()
	if not Inventory_Service.can_accept_items(needs_slots):
		pending = true
		Save_Manager.puzzle_state[_key] = {"pending":true}
		_notice(full_text)
		return
	busy = true
	if required_item and consume_item and not Inventory_Service.remove_item_id(Inventory_Service._get_item_id(required_item)):
		busy = false
		return
	Inventory_Service.add_items(loot)
	if gold: Inventory_Service.add_gold(gold)
	var lines: Array[String] = []
	if opened_text != "" and not (_is_door() and opened_text.strip_edges() == "Вы нашли тайник."): lines.append(_center_size_bold(opened_text,header_font_size))
	for item in loot:
		lines.append(_center_size(item_line_template.replace("%s",item.title),loot_font_size))
	if gold: lines.append(_center_size("Золото +%d" % gold,loot_font_size))
	if experience:
		var rules: ExperienceRules = preload("res://data/battle_rules/ExperienceRules.tres")
		for h in _heroes():
			var old_events: Array = h.get_meta("s7_level_up_events",[]).duplicate()
			var levels := rules.grant_experience(h,experience)
			h.set_meta("s7_level_up_events",old_events)
			lines.append(_center_size("%s +%d XP" % [h.hero_name,experience] + ("  Ур. %d" % h.level if levels else ""),loot_font_size))
	pending = false
	Save_Manager.puzzle_state.erase(_key)
	if one_time:
		opened = true
		Save_Manager.mark_secret_opened(_key)
		set_process(false)
	if not _passage_open and wall_effect != 0 and not _door_layers.is_empty():
		await _animate_wall()
	_reveal_room()
	for a in actions: a.apply(self)
	if success_sound: success_sound.play_one_shot(self)
	solved.emit()
	if _dialogue and not lines.is_empty():
		_dialogue.start_dialogue(lines,null)
		await _dialogue.finished
	if exit_action: exit_action.depart(self,player)
	busy = false

func _get_state_id() -> String:
	var id_text: String = secret_id.strip_edges()
	if id_text != "":
		return id_text

	var scene_path: String = ""
	if get_tree().current_scene != null:
		scene_path = get_tree().current_scene.scene_file_path
	return "%s::%s" % [scene_path, str(get_path())]


func _show_already_opened_message() -> void:
	var dlg: Node = _find_dialogue_ui()
	if dlg == null or not dlg.has_method("start_dialogue"):
		return

	var lines: Array[String] = []
	lines.append(_center_size_bold(already_opened_text, header_font_size))
	dlg.call("start_dialogue", lines, null)


func _find_dialogue_ui() -> Node:
	var scene: Node = get_tree().current_scene
	if scene != null:
		var dlg: Node = scene.find_child("DialogueUI", true, false)
		if dlg != null:
			return dlg
	return get_tree().root.find_child("DialogueUI", true, false)


func _center_size(text: String, px: int) -> String:
	if px <= 0:
		return "[center]%s[/center]" % text
	return "[center][font_size=%d]%s[/font_size][/center]" % [px, text]


func _center_size_bold(text: String, px: int) -> String:
	if px <= 0:
		return "[center][b]%s[/b][/center]" % text
	return "[center][font_size=%d][b]%s[/b][/font_size][/center]" % [px, text]

var _room_cover: Node2D
var _door_layers: Array[TileMapLayer] = []
var _passage_open := false

func _is_door() -> bool:
	return remove_wall_tile or not hidden_cells.is_empty()

func _setup_room() -> void:
	if _is_door():
		var ancestor := get_parent()
		while ancestor and not (ancestor.get_node_or_null("Walls") is TileMapLayer):
			ancestor = ancestor.get_parent()
		if ancestor:
			_door_layers.append(ancestor.get_node("Walls"))
			var blocks := ancestor.get_node_or_null("Blocked") as TileMapLayer
			if blocks: _door_layers.append(blocks)
		else:
			push_error("SecretWall: отсутствует слой Walls для " + _key)
	var mask := get_node_or_null(room_mask) as TileMapLayer if not room_mask.is_empty() else null
	if mask and mask.name in ["Walls","Ground","Blocked","Roof","Roof2","Water","Rocks","GroundDecor"]:
		push_error("SecretWall: нужен отдельный слой разметки для " + _key)
		mask = null
	if mask:
		mask.enabled = false
		mask.hide()
	if opened and one_time:
		_reveal_room()
		return
	if hidden_cells.is_empty() and not (mask and mask.tile_set): return
	_room_cover = Node2D.new()
	add_child(_room_cover)
	_room_cover.z_as_relative = false
	_room_cover.z_index = 4095
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_room_cover.material = mat
	_room_cover.draw.connect(_draw_room.bind(mask))
	_room_cover.queue_redraw()

func _draw_room(mask: TileMapLayer) -> void:
	if not is_instance_valid(_room_cover): return
	var step := 16.0 if mask_16 else 32.0
	for cell in hidden_cells:
		_room_cover.draw_rect(Rect2(Vector2(cell)*step - Vector2(16,16),Vector2(step,step)),cover_color)
	if is_instance_valid(mask) and mask.tile_set:
		_room_cover.draw_set_transform_matrix(global_transform.affine_inverse() * mask.global_transform)
		var size := Vector2(mask.tile_set.tile_size)
		for cell in mask.get_used_cells():
			_room_cover.draw_rect(Rect2(mask.map_to_local(cell) - size * 0.5, size), cover_color)

func _reveal_room() -> void:
	if is_instance_valid(_room_cover):
		_room_cover.hide()
		_room_cover.queue_free()
		_room_cover = null
	for layer in _door_layers:
		layer.erase_cell(layer.local_to_map(layer.to_local(global_position)))
	_passage_open = _is_door() and not _door_layers.is_empty()

# The original tile stays solid until the last frame.
var _wall_progress := 0.0

func _animate_wall() -> void:
	var layer := _door_layers[0]
	var cell := layer.local_to_map(layer.to_local(global_position))
	var source := layer.get_cell_source_id(cell)
	if source < 0 or not layer.tile_set.has_source(source): return
	var atlas := layer.tile_set.get_source(source) as TileSetAtlasSource
	if not atlas or not atlas.texture: return
	var region := atlas.get_tile_texture_region(layer.get_cell_atlas_coords(cell))
	if region.size != Vector2i(32,32): return
	var data := layer.get_cell_tile_data(cell)
	var fx := Node2D.new()
	fx.name = "WallOpening"
	add_child(fx)
	fx.global_transform = layer.global_transform * Transform2D(0.0,layer.map_to_local(cell))
	fx.z_as_relative = false
	fx.z_index = 4095
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var alt := layer.get_cell_alternative_tile(cell)
	var flip_x := data.flip_h != bool(alt & TileSetAtlasSource.TRANSFORM_FLIP_H)
	var flip_y := data.flip_v != bool(alt & TileSetAtlasSource.TRANSFORM_FLIP_V)
	var trans := data.transpose != bool(alt & TileSetAtlasSource.TRANSFORM_TRANSPOSE)
	var basis := Transform2D.IDENTITY
	if trans:
		basis = Transform2D(Vector2.DOWN,Vector2.RIGHT,Vector2.ZERO)
	if flip_x: basis = basis.scaled(Vector2(-1,1))
	if flip_y: basis = basis.scaled(Vector2(1,-1))
	_wall_progress = 0.0
	fx.draw.connect(_draw_opening.bind(fx,atlas.texture,Vector2(region.position),basis,data.modulate * layer.self_modulate))
	var tween := create_tween()
	tween.tween_method(func(t: float):
		_wall_progress = t
		fx.queue_redraw()
	,0.0,1.0,wall_effect_time)
	await tween.finished
	fx.hide()
	fx.queue_free()

func _draw_opening(fx: Node2D, tex: Texture2D, origin: Vector2, basis: Transform2D, tint: Color) -> void:
	var t := _wall_progress
	var split := 0.36 if wall_effect == 3 else (1.0 if wall_effect == 1 else 0.0)
	var shake := Vector2.ZERO
	if t < split:
		var offsets := [0,-1,1,-2,2,-1,1,0]
		shake.x = offsets[mini(7,int(t / split * 8))]
	fx.draw_rect(Rect2(-16,-16,32,32), Color.BLACK)
	var collapse := clampf((t-split)/maxf(0.001,1.0-split),0.0,1.0)
	for i in 64:
		var src := Vector2(i%8, i>>3)*4.0
		var center := basis * (src - Vector2(14,14))
		var delay := (center.y+14.0)*0.009 + float((i*37+11)%61)*0.005
		var k := clampf((collapse-delay)/0.44,0.0,1.0)
		if k >= 1.0: continue
		var fall := Vector2(((i*13)%9-4)*k, 10.0*k*k).round()
		var half := 2.0 if k < 0.52 else 1.0
		var transform := basis
		transform.origin = center + shake + fall
		fx.draw_set_transform_matrix(transform)
		fx.draw_texture_rect_region(tex,Rect2(-half,-half,2*half,2*half),Rect2(origin+src,Vector2(4,4)),tint)
