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
	if _tiles.is_empty() or not is_instance_valid(floor_layer):
		return
	draw_set_transform_matrix(global_transform.affine_inverse()*floor_layer.global_transform)
	for pos in _tiles:
		draw_texture(_textures[_tiles[pos]],floor_layer.map_to_local(pos)-Vector2(_size)*0.5)
