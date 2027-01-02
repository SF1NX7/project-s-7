@tool
extends EditorPlugin

var wall: Node2D
var brush: Button
var stroke := 0
var cells: Array[Vector2i] = []
var last := Vector2i.ZERO
var hover := Vector2i.ZERO
var pointing := false

func _enter_tree() -> void:
	brush = Button.new()
	brush.text = "Маска комнаты 16×16"
	brush.tooltip_text = "ЛКМ — скрыть клетку, ПКМ — стереть. Esc — выйти. Ctrl+Z — отменить мазок."
	brush.toggle_mode = true
	brush.hide()
	add_control_to_container(CONTAINER_CANVAS_EDITOR_MENU, brush)
	brush.toggled.connect(_toggle)
	get_undo_redo().version_changed.connect(update_overlays)

func _exit_tree() -> void:
	_finish()
	remove_control_from_container(CONTAINER_CANVAS_EDITOR_MENU, brush)
	brush.queue_free()

func _handles(obj: Object) -> bool:
	return obj is Node2D and obj.get_script() != null and obj.get_script().resource_path == "res://script/system/secret_wall.gd"

func _edit(obj: Object) -> void:
	_finish()
	brush.button_pressed = false
	wall = obj as Node2D if obj and _handles(obj) else null
	pointing = false
	update_overlays()

func _make_visible(on: bool) -> void:
	if not on:
		_finish()
		brush.button_pressed = false
	brush.visible = on
	update_overlays()

func _toggle(_on: bool) -> void:
	_finish()
	pointing = false
	update_overlays()

func _active() -> bool:
	return brush.visible and is_instance_valid(wall) and wall.is_inside_tree() and wall.is_visible_in_tree()

func _transform() -> Transform2D:
	return EditorInterface.get_editor_viewport_2d().get_final_transform() * wall.get_global_transform_with_canvas()

func _read_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if wall.get("mask_16"):
		result.assign(wall.get("hidden_cells"))
	else:
		for c: Vector2i in wall.get("hidden_cells"):
			for d: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE]:
				result.append(c*2+d)
	return result

func _finish() -> void:
	if stroke == 0: return
	stroke = 0
	if not is_instance_valid(wall): return
	var old: Array = wall.get("hidden_cells")
	if _read_cells() == cells: return
	var history := get_undo_redo()
	history.create_action("Маска комнаты 16×16",UndoRedo.MERGE_DISABLE,wall)
	history.add_do_property(wall,"hidden_cells",cells.duplicate())
	history.add_undo_property(wall,"hidden_cells",old.duplicate())
	history.add_do_property(wall,"mask_16",true)
	history.add_undo_property(wall,"mask_16",wall.get("mask_16"))
	history.commit_action()
	update_overlays()

func _paint(target: Vector2i) -> void:
	var diff := (target-last).abs()
	var steps := maxi(1,maxi(diff.x,diff.y))
	for i in range(1,steps+1):
		var c := Vector2i(Vector2(last).lerp(Vector2(target),float(i)/steps).round())
		if stroke == MOUSE_BUTTON_LEFT:
			if not cells.has(c): cells.append(c)
		else:
			cells.erase(c)
	last = target

func _forward_canvas_gui_input(event: InputEvent) -> bool:
	if not _active() or not brush.button_pressed: return false
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		brush.button_pressed = false
		return true
	if not event is InputEventMouse: return false
	var local: Vector2 = _transform().affine_inverse() * event.position
	hover = Vector2i(((local+Vector2(16,16))/16.0).floor())
	pointing = true
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		if event.pressed:
			if event.alt_pressed or event.ctrl_pressed or Input.is_key_pressed(KEY_SPACE): return false
			_finish()
			cells = _read_cells()
			stroke = event.button_index
			last = hover
			_paint(hover)
		elif stroke == event.button_index:
			_finish()
		else:
			return false
		update_overlays()
		return true
	if event is InputEventMouseMotion:
		if stroke:
			if event.button_mask & (1 << (stroke-1)): _paint(hover)
			else: _finish()
		update_overlays()
		return stroke != 0
	return false

func _forward_canvas_draw_over_viewport(canvas: Control) -> void:
	if not _active(): return
	var tr := _transform()
	canvas.draw_set_transform_matrix(tr)
	var drawn: Array = cells if stroke else _read_cells()
	var width := 1.0 / maxf(0.01,tr.x.length())
	for c: Vector2i in drawn:
		var r := Rect2(Vector2(c)*16.0-Vector2(16,16),Vector2(16,16))
		canvas.draw_rect(r,Color(0.22,0.7,1,0.35))
		canvas.draw_rect(r,Color(0.38,0.85,1,0.8),false,width)
	canvas.draw_rect(Rect2(-16,-16,32,32),Color.GOLD,false,2*width)
	if pointing and brush.button_pressed:
		canvas.draw_rect(Rect2(Vector2(hover)*16.0-Vector2(16,16),Vector2(16,16)),Color.WHITE,false,2*width)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
