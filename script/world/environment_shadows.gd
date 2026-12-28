@tool
extends Node2D

## Включить контактные тени на полу.
@export var enabled := true:
	set(v):
		enabled = v
		refresh()
## Слой только со стенами. Каждая занятая клетка считается стеной.
@export var wall_layer: TileMapLayer:
	set(v):
		wall_layer = v
		refresh()
## Пол, на который ложится тень. Сетка должна совпадать со стенами.
@export var floor_layer: TileMapLayer:
	set(v):
		floor_layer = v
		refresh()
## Оттенок тени.
@export_color_no_alpha var shadow_color := Color("#080a14"):
	set(v):
		shadow_color = v
		refresh()
## Непрозрачность у основания стены.
@export_range(0,1,0.01) var shadow_opacity := 0.55:
	set(v):
		shadow_opacity = v
		refresh()
## Длина тени в пикселях карты.
@export_range(1,32) var shadow_length := 8:
	set(v):
		shadow_length = v
		refresh()
## Чем выше значение, тем плавнее исчезает край.
@export_range(0,1,0.01) var shadow_softness := 0.7:
	set(v):
		shadow_softness = v
		refresh()
## Дополнительное затемнение при встрече двух теней.
@export_range(0,1,0.01) var corner_darkening := 0.75:
	set(v):
		corner_darkening = v
		refresh()
## Показывать результат при рисовании карты.
@export var preview_in_editor := true:
	set(v):
		preview_in_editor = v
		refresh()
## Оставить тень только под нижними гранями стен.
@export var bottom_only := false:
	set(v):
		bottom_only = v
		refresh()

## Для разрушаемых стен. На статичных картах оставьте выключенным.
@export var track_runtime_changes := false:
	set(v):
		track_runtime_changes = v
		refresh()

@export_group("Light Blocking")
## Создавать препятствия для источников с включённым Shadows.
@export var block_light := true:
	set(value):
		block_light = value
		refresh()
## Solid — вся стена. Top Edge — только верхняя кромка каждого вертикального ряда, для факелов на фасаде.
@export_enum("Solid", "Top Edge") var blocker_mode := 0:
	set(value):
		blocker_mode = value
		refresh()
## Толщина верхней кромки в пикселях. Источник должен находиться ниже этой полосы.
@export_range(1,32,1) var edge_depth := 4:
	set(value):
		edge_depth = value
		refresh()
## Маска должна пересекаться с Shadow Item Cull Mask источника.
@export_flags_2d_render var blocker_mask := 1:
	set(value):
		blocker_mask = value
		refresh()
## Подсветить границы препятствий в редакторе. В игре не отображается.
@export var show_blockers := false:
	set(value):
		show_blockers = value
		refresh()

var _blockers: Node2D
var _boxes: Array[Rect2] = []

func _clear_blockers() -> void:
	_boxes.clear()
	if is_instance_valid(_blockers):
		_blockers.hide()
		_blockers.queue_free()
	_blockers = null

func _build_blockers() -> void:
	if not block_light or blocker_mask == 0:
		return
	var cells := {}
	for cell in wall_layer.get_used_cells():
		if blocker_mode == 0 or wall_layer.get_cell_source_id(cell + Vector2i.UP) == -1:
			cells[cell] = true
	if cells.is_empty():
		return
	_blockers = Node2D.new()
	add_child(_blockers, false, Node.INTERNAL_MODE_BACK)
	if Engine.is_editor_hint() and show_blockers:
		_blockers.z_index = 100
		_blockers.draw.connect(_debug_boxes)
	_blockers.transform = global_transform.affine_inverse() * wall_layer.global_transform
	# Merge horizontal runs and stack runs with the same endpoints.
	var runs := {}
	for cell: Vector2i in cells:
		if cells.has(cell + Vector2i.LEFT):
			continue
		var width := 1
		while cells.has(cell + Vector2i(width,0)):
			width += 1
		runs[cell] = width
	var unit := Vector2(_size)
	for start: Vector2i in runs:
		var width: int = runs[start]
		if runs.get(start + Vector2i.UP,0) == width:
			continue
		var height := 1
		while runs.get(start + Vector2i(0,height),0) == width:
			height += 1
		var extent := unit * Vector2(width,height)
		if blocker_mode == 1:
			extent.y = minf(edge_depth,unit.y)
		var origin := wall_layer.map_to_local(start) - unit * 0.5
		_boxes.append(Rect2(origin,extent))
		var poly := OccluderPolygon2D.new()
		poly.closed = true
		poly.cull_mode = OccluderPolygon2D.CULL_DISABLED
		poly.polygon = PackedVector2Array([Vector2.ZERO,Vector2(extent.x,0),extent,Vector2(0,extent.y)])
		var obstacle := LightOccluder2D.new()
		obstacle.occluder = poly
		obstacle.occluder_light_mask = blocker_mask
		obstacle.position = origin
		_blockers.add_child(obstacle)

var _signature := 0
var _elapsed := 0.0

func _snapshot() -> int:
	var state := []
	for layer in _watch:
		if is_instance_valid(layer):
			state.append(hash(layer.get_used_cells()))
			state.append(layer.global_transform)
			state.append(layer.enabled)
	return hash(state)

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= 0.2:
		_elapsed = 0.0
		if _signature != _snapshot():
			refresh()
const DIRS := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
var _watch: Array[TileMapLayer] = []
var _pending := false
var _tiles := {}
var _textures := {}
var _size := Vector2i.ZERO

func _enter_tree() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	refresh()

func _exit_tree() -> void:
	_disconnect_layers()

func _disconnect_layers() -> void:
	for layer in _watch:
		if is_instance_valid(layer):
			layer.changed.disconnect(refresh)
			layer.visibility_changed.disconnect(refresh)
	_watch.clear()

func refresh() -> void:
	if is_inside_tree() and not _pending:
		_pending = true
		_rebuild.call_deferred()

func _rebuild() -> void:
	_clear_blockers()
	set_process(false)
	_pending = false
	_disconnect_layers()
	_tiles.clear()
	_textures.clear()
	if not is_inside_tree():
		return
	queue_redraw()
	if not enabled or (Engine.is_editor_hint() and not preview_in_editor):
		return
	if not is_instance_valid(wall_layer) or not is_instance_valid(floor_layer) or wall_layer == floor_layer:
		return
	for layer in [wall_layer, floor_layer]:
		_watch.append(layer)
		layer.changed.connect(refresh)
		layer.visibility_changed.connect(refresh)
	if Engine.is_editor_hint() or track_runtime_changes:
		_signature = _snapshot()
		set_process(true)
	for layer in _watch:
		if not layer.tile_set or not layer.enabled or not layer.is_visible_in_tree():
			return
	_size = floor_layer.tile_set.tile_size
	if _size != wall_layer.tile_set.tile_size:
		return
	_build_blockers()
	var shift := floor_layer.local_to_map(floor_layer.to_local(wall_layer.to_global(wall_layer.map_to_local(Vector2i.ZERO))))
	for cell in wall_layer.get_used_cells():
		for i in range(1 if bottom_only else 4):
			var neighbor: Vector2i = cell - DIRS[i]
			var pos := neighbor + shift
			if wall_layer.get_cell_source_id(neighbor) != -1 or floor_layer.get_cell_source_id(pos) == -1:
				continue
			_tiles[pos] = int(_tiles.get(pos,0)) | (1 << i)
	for mask in _tiles.values():
		if not _textures.has(mask):
			_textures[mask] = _make_texture(mask)

func _make_texture(mask: int) -> ImageTexture:
	var img := Image.create(_size.x,_size.y,false,Image.FORMAT_RGBA8)
	var length_px := mini(shadow_length,mini(_size.x,_size.y))
	for y in _size.y:
		for x in _size.x:
			var dx := mini(x if mask & 8 else length_px, _size.x-1-x if mask & 2 else length_px)
			var dy := mini(y if mask & 1 else length_px, _size.y-1-y if mask & 4 else length_px)
			var a := pow(maxf(0,1.0-float(dx)/length_px),1.0+shadow_softness)
			var b := pow(maxf(0,1.0-float(dy)/length_px),1.0+shadow_softness)
			var alpha := shadow_opacity * maxf(a,b)
			alpha += (1.0-alpha)*shadow_opacity*minf(a,b)*corner_darkening
			img.set_pixel(x,y,Color(shadow_color,alpha))
	return ImageTexture.create_from_image(img)

func _draw() -> void:
	if not is_instance_valid(floor_layer):
		return
	draw_set_transform_matrix(global_transform.affine_inverse()*floor_layer.global_transform)
	for pos in _tiles:
		draw_texture(_textures[_tiles[pos]],floor_layer.map_to_local(pos)-Vector2(_size)*0.5)

func _debug_boxes() -> void:
	for box in _boxes:
		_blockers.draw_rect(box,Color(0.2,1,0.85,0.85),false,1.0)
