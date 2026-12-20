extends SecretWall
class_name PuzzleController

enum Rule { SEQUENCE, ALL_ACTIVE, COMBINATION, DIRECTIONS, MOVEMENT, STEP_COUNT, RHYTHM, PATTERN, COUNTER, DIALS, BOXES }
@export_group("Rules")
## Sequence — порядок входов. All Active — все входы. Combination — переключатели. Directions — повороты. Movement — шаги. Step Count — число шагов. Rhythm — ритм. Pattern — маршрут. Counter — счётчик. Dials — статуи. Boxes — камни.
@export var rule := Rule.SEQUENCE
## Номера входов или направления шагов и поворотов. 1 вверх, 2 вправо, 3 вниз, 4 влево. Для Dials укажите число четвертей оборота от 0 до 3 для каждой статуи.
@export var sequence: Array[int] = [1,2,3,4]
## Координаты клеток относительно контроллера. Pattern проверяет каждый шаг по порядку. Boxes проверяет конечные позиции камней в любом порядке.
@export var pattern: Array[Vector2i] = []
## Сколько шагов нужно сделать в Step Count или сколько сигналов получить в Counter.
@export_range(1,999) var count := 3
## Ошибка обнуляет последовательность. При отключении неверный ввод пропускается.
@export var reset_on_mistake := true
## Сбрасывать начатую загадку при выходе за пределы Radius.
@export var reset_on_exit := true
## Разрешить повтор одного ввода подряд. Отключение запретит и два одинаковых шага подряд.
@export var allow_repetition := true
## Запоминать промежуточный прогресс через Save_Manager. Запись на диск происходит при сохранении игры.
@export var save_progress := false
## Сбрасывать текущую попытку при запуске стандартного триггера боя.
@export var reset_on_battle := false
## Радиус квадратной зоны в клетках. 4 даёт область 9×9. Отрицательное значение охватывает всю карту.
@export var radius := -1
## Начать попытку только на клетке контроллера. Рекомендуется для маршрутов.
@export var start_on_center := false
## Координаты относительно центра. Наступив на такую клетку во время попытки, игрок сбрасывает загадку.
@export var forbidden_cells: Array[Vector2i] = []
@export_group("Time")
## Лимит в секундах от первого верного ввода или старта в центре. Ноль отключает таймер.
@export var time_limit := 0.0
## Минимальная длительность решения в секундах. Более быстрое решение сбрасывает попытку.
@export var minimum_time := 0.0
## Максимальная пауза между вводами в секундах. Ноль отключает ограничение.
@export var max_step_gap := 0.0
## Минимальная пауза между вводами в секундах. Более быстрый ввод считается ошибкой.
@export var min_step_gap := 0.0
## Интервалы между ударами в секундах. Два значения по 1 означают три удара с паузами по секунде.
@export var beats: Array[float] = [1.0,1.0]
## Допустимое отклонение ритма в секундах в обе стороны.
@export var tolerance := 0.18
## Перетащите узел Label для обратного отсчёта. Оставьте пустым для скрытого таймера.
@export var timer_label: Label
## Приостанавливать таймер во время диалога.
@export var pause_during_dialogue := true
## Приостанавливать таймер при открытом игровом меню.
@export var pause_during_menu := true
@export_group("Feedback")
## Действия при сбросе, например погасить свет. Переход и бой здесь пропускаются.
@export var reset_actions: Array[SecretAction] = []
signal progress_changed(progress: int)
signal failed
var progress := 0
var running := false
var elapsed := 0.0
var gap := 0.0
var switches: Array[int] = []
var dials: Array[int] = []
var last := -1
var boxes: Array[PuzzleBlock] = []
var inputs: Array[Node] = []

func _init() -> void:
	activation_mode = Mode.EXTERNAL
	opened_text = ""
	cooldown = 0

func _bind() -> void:
	super()
	add_to_group("secret_puzzles")
	dials.resize(sequence.size())
	for n in get_children():
		if n is PuzzleBlock: boxes.append(n)
		if n is SecretWall and n.get_node_or_null(n.controller) == self:
			inputs.append(n)
	if timer_label: timer_label.hide()
	if save_progress and not pending and not opened:
		var s: Dictionary = Save_Manager.puzzle_state.get(_key,{})
		if s.get("rule",-1) == int(rule):
			progress = int(s.progress)
			running = bool(s.running)
			elapsed = float(s.elapsed)
			gap = float(s.gap)
			switches.assign(s.switches)
			if s.dials.size() == sequence.size(): dials.assign(s.dials)
			last = int(s.last)
	var layout: Array = Save_Manager.puzzle_state.get(_key,{}).get("boxes",[])
	if boxes.size() == layout.size():
		for i in boxes.size(): boxes[i].global_position = Vector2(layout[i][0],layout[i][1])
	_update()

func _positions() -> Array:
	var layout := []
	for box in boxes: layout.append([box.global_position.x,box.global_position.y])
	return layout

func before_battle() -> void:
	if reset_on_battle and running:
		_clear()
		_update()

func _store() -> void:
	if save_progress and not pending and not opened:
		Save_Manager.puzzle_state[_key] = {"boxes":_positions(),"rule":int(rule),"progress":progress,"running":running,"elapsed":elapsed,"gap":gap,"switches":switches.duplicate(),"dials":dials.duplicate(),"last":last}

func _update() -> void:
	for n in inputs:
		var marker = n.get_node_or_null(n.indicator)
		if marker:
			if rule == Rule.DIALS and n.input_id <= dials.size():
				marker.rotation_degrees = 90*(sequence[n.input_id-1] if opened or pending else dials[n.input_id-1])
			else:
				marker.visible = switches.has(n.input_id) or ((opened or pending) and sequence.has(n.input_id))
	progress_changed.emit(progress)

func _offset() -> Vector2i:
	return player.world_to_cell(player.global_position) - player.world_to_cell(global_position)

func _inside() -> bool:
	return radius < 0 or maxi(abs(_offset().x),abs(_offset().y)) <= radius

func _process(delta: float) -> void:
	if not player or not enabled or busy or opened: return
	if _wait > 0 and not _paused(): _wait = maxf(0,_wait-delta)
	if period > 0 and not _paused(): cycle = fmod(cycle+delta,period)
	if not running:
		if start_on_center and not pending and not _paused() and _here() and not player.get("moving") and _allowed():
			running = true
			_store()
		return
	if not player.get("can_move"): return
	if pause_during_dialogue and _dialogue and _dialogue.is_active: return
	if pause_during_menu and _menu and _menu.is_ui_blocking(): return
	elapsed += delta
	gap += delta
	if timer_label:
		timer_label.visible = time_limit > 0
		timer_label.text = "%.1f" % maxf(0,time_limit-elapsed)
	if (time_limit > 0 and elapsed > time_limit) or (max_step_gap > 0 and progress > 0 and gap > max_step_gap):
		reset_puzzle()
	elif save_progress and Save_Manager.puzzle_state.has(_key):
		Save_Manager.puzzle_state[_key].elapsed = elapsed
		Save_Manager.puzzle_state[_key].gap = gap

func _step(direction: Vector2i) -> void:
	if not enabled or opened or busy or _paused(): return
	if not _inside():
		if running and reset_on_exit: reset_puzzle()
		return
	if pending and _here():
		activate()
		return
	if rule == Rule.BOXES and not pending:
		if pattern.is_empty() or boxes.size() != pattern.size(): return
		var remaining := pattern.duplicate()
		for box in boxes: remaining.erase(player.world_to_cell(box.global_position)-player.world_to_cell(global_position))
		if remaining.is_empty():
			activate()
			if opened or pending:
				Save_Manager.puzzle_state.get_or_add(_key,{})["boxes"] = _positions()
		else: _store()
		return
	if running and forbidden_cells.has(_offset()):
		reset_puzzle()
		return
	if start_on_center and not running:
		if _here() and _allowed():
			running = true
			_store()
		return
	if rule in [Rule.MOVEMENT,Rule.STEP_COUNT,Rule.PATTERN]: submit(DIRECTIONS.find(direction))

func _turn(direction: Vector2i) -> void:
	if rule == Rule.DIRECTIONS: submit(DIRECTIONS.find(direction))

func submit(id: int, linked: Array[int] = []) -> void:
	if not enabled or opened or busy or _paused() or not _inside() or not _allowed() or _wait > 0: return
	if pending:
		activate()
		return
	if start_on_center and not running: return
	if progress and ((not allow_repetition and last == id) or gap < min_step_gap):
		_wrong()
		return
	var done := false
	match rule:
		Rule.SEQUENCE,Rule.DIRECTIONS,Rule.MOVEMENT:
			if progress >= sequence.size() or id != sequence[progress]:
				_wrong()
				return
			done = progress+1 == sequence.size()
			if not switches.has(id): switches.append(id)
		Rule.PATTERN:
			if progress >= pattern.size() or pattern[progress] != _offset():
				_wrong()
				return
			done = progress+1 == pattern.size()
		Rule.ALL_ACTIVE,Rule.COMBINATION:
			if switches.has(id):
				if rule == Rule.ALL_ACTIVE: return
				switches.erase(id)
			elif rule == Rule.ALL_ACTIVE and not sequence.has(id):
				_wrong()
				return
			else: switches.append(id)
			if rule == Rule.COMBINATION:
				for other in linked:
					if switches.has(other): switches.erase(other)
					else: switches.append(other)
			done = switches.size() == sequence.size()
			for x in sequence: done = done and switches.has(x)
		Rule.DIALS:
			if id < 1 or id > sequence.size(): return
			dials[id-1] = (dials[id-1]+1)%4
			done = dials == sequence
		Rule.RHYTHM:
			if progress > 0 and (progress > beats.size() or absf(gap-beats[progress-1]) > tolerance):
				_wrong()
				return
			done = progress == beats.size()
		_: done = progress+1 >= count
	running = true
	progress += 1
	last = id
	gap = 0
	_update()
	if done:
		if elapsed < minimum_time or not _facing():
			reset_puzzle()
			return
		_clear()
		activate()
		_update()
	else: _store()

func _wrong() -> void:
	if reset_on_mistake: reset_puzzle()
	elif failure_sound: failure_sound.play_one_shot(self)

func _clear() -> void:
	running = false
	progress = 0
	elapsed = 0
	gap = 0
	last = -1
	switches.clear()
	dials.fill(0)
	if timer_label: timer_label.hide()
	if not pending: Save_Manager.puzzle_state.erase(_key)

func reset_puzzle() -> void:
	if pending or opened: return
	for box in boxes: box.global_position = box.origin
	_clear()
	_update()
	if reset_sound: reset_sound.play_one_shot(self)
	elif failure_sound: failure_sound.play_one_shot(self)
	for a in reset_actions:
		if a and a.kind not in [SecretAction.Kind.TELEPORT,SecretAction.Kind.BATTLE] and a.valid(self): a.apply(self)
	failed.emit()
	_notice(failure_text)
