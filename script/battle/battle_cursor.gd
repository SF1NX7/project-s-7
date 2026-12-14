extends Node2D

const MENU_AUDIO = preload("res://audio/ui/battle_menu.tres")

@export_group("Grid")
@export_range(1, 128, 1) var cell_size: int = 32
@export var grid_origin: Vector2 = Vector2.ZERO
@export var first_cell: Vector2i = Vector2i(0, 0)
@export var grid_size: Vector2i = Vector2i(20, 15)
@export var starting_cell: Vector2i = Vector2i(0, 0)

@export_group("Appearance")
@export var border_color: Color = Color(1.0, 0.95, 0.35, 1.0)
@export var fill_color: Color = Color(1.0, 0.95, 0.35, 0.18)
@export_range(1.0, 8.0, 0.5) var border_width: float = 2.0
@export var cursor_visible: bool = true

@export_group("Attack Targeting")
## Включает красный диагональный прицел. На этом этапе переключается вручную через Inspector.
@export var attack_targeting: bool = false:
	set(value):
		attack_targeting = value
		queue_redraw()
## Цвет диагонального прицела при выборе цели.
@export var attack_cursor_color: Color = Color(1.0, 0.12, 0.16, 1.0)
## Толщина красных диагональных линий.
@export_range(1.0, 6.0, 0.5) var attack_cursor_line_width: float = 3.0
## Размер срезанных диагональных углов красной рамки, в пикселях.
@export_range(0.0, 12.0, 1.0) var attack_corner_cut: float = 7.0
## Дополнительное смещение красной рамки внутри клетки. (0, 0) совпадает с обычным курсором.
@export var attack_frame_offset: Vector2 = Vector2.ZERO
## Полупрозрачная заливка клетки в режиме выбора цели.
@export var attack_fill_color: Color = Color(1.0, 0.05, 0.10, 0.08)

@export_group("Smooth Movement")
@export var smooth_movement: bool = true
@export_range(1.0, 40.0, 0.5) var slide_speed: float = 18.0

@export_group("Controls")
@export var allow_arrow_keys: bool = true
@export_range(0.05, 1.0, 0.01) var first_repeat_delay: float = 0.25
@export_range(0.03, 0.5, 0.01) var repeat_interval: float = 0.10

signal cell_changed(cell: Vector2i)

var selected_cell: Vector2i
var _held_direction: Vector2i = Vector2i.ZERO
var _repeat_timer: float = 0.0
var _target_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	grid_size = Vector2i(maxi(1, grid_size.x), maxi(1, grid_size.y))
	selected_cell = _clamp_cell(starting_cell)
	_update_cursor()
	position = _target_position


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	var direction: Vector2i = _key_to_direction(event)
	if direction == Vector2i.ZERO:
		return

	if event.pressed:
		if event.echo:
			get_viewport().set_input_as_handled()
			return
		_held_direction = direction
		_repeat_timer = maxf(0.05, first_repeat_delay)
		_move(direction)
	else:
		if _held_direction == direction:
			_held_direction = Vector2i.ZERO
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if smooth_movement:
		var weight: float = 1.0 - exp(-slide_speed * delta)
		position = position.lerp(_target_position, weight)
		if position.distance_squared_to(_target_position) < 0.04:
			position = _target_position
	else:
		position = _target_position

	if _held_direction == Vector2i.ZERO:
		return

	_repeat_timer -= delta
	if _repeat_timer <= 0.0:
		_move(_held_direction)
		_repeat_timer = maxf(0.03, repeat_interval)


func _key_to_direction(event: InputEventKey) -> Vector2i:
	var code: Key = event.physical_keycode
	if code == KEY_NONE:
		code = event.keycode
	match code:
		KEY_W:
			return Vector2i.UP
		KEY_S:
			return Vector2i.DOWN
		KEY_A:
			return Vector2i.LEFT
		KEY_D:
			return Vector2i.RIGHT
		KEY_UP:
			if allow_arrow_keys:
				return Vector2i.UP
		KEY_DOWN:
			if allow_arrow_keys:
				return Vector2i.DOWN
		KEY_LEFT:
			if allow_arrow_keys:
				return Vector2i.LEFT
		KEY_RIGHT:
			if allow_arrow_keys:
				return Vector2i.RIGHT
	return Vector2i.ZERO


func _move(direction: Vector2i) -> void:
	var next_cell: Vector2i = _clamp_cell(selected_cell + direction)
	if next_cell == selected_cell:
		return
	selected_cell = next_cell
	MENU_AUDIO.move(self)
	_update_cursor()
	cell_changed.emit(selected_cell)


func _clamp_cell(cell: Vector2i) -> Vector2i:
	return Vector2i(
		clampi(cell.x, first_cell.x, first_cell.x + grid_size.x - 1),
		clampi(cell.y, first_cell.y, first_cell.y + grid_size.y - 1)
	)


func _update_cursor() -> void:
	_target_position = grid_origin + Vector2((selected_cell - first_cell) * cell_size)
	if not smooth_movement:
		position = _target_position
	queue_redraw()


func _draw() -> void:
	if not cursor_visible:
		return
	var rect: Rect2 = Rect2(Vector2.ZERO, Vector2.ONE * float(cell_size))
	if attack_targeting:
		# Полная клетка: размер и начало совпадают с обычным курсором.
		var size_px: float = float(cell_size)
		var cut: float = clampf(attack_corner_cut, 0.0, size_px * 0.35)
		var o: Vector2 = attack_frame_offset
		var p: PackedVector2Array = PackedVector2Array([
			o + Vector2(cut, 0.0),
			o + Vector2(size_px - cut, 0.0),
			o + Vector2(size_px, cut),
			o + Vector2(size_px, size_px - cut),
			o + Vector2(size_px - cut, size_px),
			o + Vector2(cut, size_px),
			o + Vector2(0.0, size_px - cut),
			o + Vector2(0.0, cut),
			o + Vector2(cut, 0.0),
		])
		draw_rect(Rect2(o, Vector2.ONE * size_px), attack_fill_color, true)
		draw_polyline(p, attack_cursor_color, attack_cursor_line_width, true)
		return
	draw_rect(rect, fill_color, true)
	draw_rect(rect, border_color, false, border_width)
