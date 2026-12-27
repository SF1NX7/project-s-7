@tool
extends Control
## Decorative screen-space objects. No collision, navigation or input.

var ambient_root: Node
var _birds: Array[Dictionary] = []
var _dust: Array[Dictionary] = []
var _stars: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _size := Vector2(640.0, 360.0)
var _clock: float = 0.0
var _visual_layers: Array[Control] = []
var _last_blend_modes: Array[int] = [-1, -1, -1]




## Backward-compatible Inspector reads. Missing properties return null.
## Casting null via int()/float() causes an error every editor frame.
func _property(name: String, default_value: Variant) -> Variant:
	if not is_instance_valid(ambient_root):
		return default_value
	var value: Variant = ambient_root.get(name)
	return default_value if value == null else value


func _number(name: String, default_value: float) -> float:
	var value: Variant = _property(name, default_value)
	if value is float or value is int:
		return float(value)
	return default_value


func _integer(name: String, default_value: int) -> int:
	var value: Variant = _property(name, default_value)
	if value is float or value is int:
		return int(value)
	return default_value


func _flag(name: String, default_value: bool) -> bool:
	var value: Variant = _property(name, default_value)
	return value if value is bool else default_value

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_create_visual_layers()


## Each effect needs its own CanvasItem for independent blend mode.
func _create_visual_layers() -> void:
	if not _visual_layers.is_empty():
		return
	for i in range(3):
		var item := Control.new()
		item.name = ["BirdLayer", "DustLayer", "StarLayer"][i]
		item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var mat := CanvasItemMaterial.new()
		item.material = mat
		add_child(item)
		item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		item.draw.connect(_draw_group.bind(item, i))
		_visual_layers.append(item)
	sync_blend_modes()


func sync_blend_modes() -> void:
	if _visual_layers.size() != 3:
		return
	var properties: Array[String] = ["bird_blend_mode", "dust_blend_mode", "star_blend_mode"]
	for i in range(3):
		var mode: int = clampi(_integer(properties[i], 0), 0, 3)
		if _last_blend_modes[i] != mode:
			var mat: CanvasItemMaterial = _visual_layers[i].material as CanvasItemMaterial
			mat.blend_mode = mode
			_last_blend_modes[i] = mode


func request_redraw() -> void:
	for item in _visual_layers:
		if is_instance_valid(item):
			item.queue_redraw()


func _base_direction(mode: int) -> Vector2:
	match mode:
		0:
			return Vector2.RIGHT
		1:
			return Vector2.LEFT
		2:
			return Vector2.UP
		3:
			return Vector2.DOWN
		_:
			return Vector2.ZERO


func _random_heading(t: float, phase: float, frequency: float) -> Vector2:
	var angle: float = sin(t * frequency * 0.82 + phase) * PI
	angle += cos(t * frequency * 0.43 + phase * 1.53) * PI
	return Vector2(cos(angle), sin(angle))


func _direction(mode: int, random_enabled: bool, strength: float, freq: float, phase: float) -> Vector2:
	var direction: Vector2 = _base_direction(mode)
	if mode == 4:
		direction = _random_heading(_clock, phase, freq)
	if random_enabled:
		direction += Vector2(
			sin(_clock * freq * 1.17 + phase),
			cos(_clock * freq * 0.87 + phase * 1.4)
		) * strength
	if direction.length_squared() < 0.00001:
		return Vector2.ZERO
	return direction.normalized()


func _new_particle() -> Dictionary:
	return {
		"pos": Vector2(_rng.randf_range(0.0, _size.x), _rng.randf_range(0.0, _size.y)),
		"phase": _rng.randf_range(0.0, TAU),
		"speed": _rng.randf_range(0.6, 1.4),
		"opacity": _rng.randf_range(0.5, 1.0),
		"wing": _rng.randf_range(0.0, TAU),
		"twinkle": _rng.randf_range(0.5, 1.6)
	}


func reset(seed_value: int, viewport_size: Vector2) -> void:
	_size = viewport_size
	_rng.seed = seed_value
	_birds.clear()
	_dust.clear()
	_stars.clear()
	if ambient_root == null:
		return
	for i in range(_integer("bird_count", 4)):
		_birds.append(_new_particle())
	for i in range(_integer("dust_count", 22)):
		_dust.append(_new_particle())
	for i in range(_integer("star_count", 30)):
		_stars.append(_new_particle())
	request_redraw()


func _wrap(p: Vector2, margin: float) -> Vector2:
	var w: float = maxf(1.0, _size.x + margin * 2.0)
	var h: float = maxf(1.0, _size.y + margin * 2.0)
	return Vector2(
		fposmod(p.x + margin, w) - margin,
		fposmod(p.y + margin, h) - margin
	)


func _advance_group(items: Array[Dictionary], prefix: String, delta: float, margin: float) -> void:
	if ambient_root == null:
		return
	var mode: int = _integer(prefix + "_direction_mode", 4)
	var random_enabled: bool = _flag(prefix + "_random_movement", true)
	var strength: float = _number(prefix + "_random_strength", 0.35)
	var frequency: float = _number(prefix + "_random_frequency", 0.15)
	var speed: float = _number(prefix + "_speed", 6.0)
	for i in range(items.size()):
		var item: Dictionary = items[i]
		var v: Vector2 = _direction(mode, random_enabled, strength, frequency, float(item["phase"]))
		var p: Vector2 = item["pos"]
		p += v * speed * float(item["speed"]) * delta
		item["pos"] = _wrap(p, margin)
		items[i] = item


func advance(delta: float, elapsed: float, view_size: Vector2) -> void:
	if ambient_root == null:
		return
	_clock = elapsed
	_size = view_size
	if _flag("birds_enabled", false):
		_advance_group(_birds, "bird", delta, 40.0)
	if _flag("dust_enabled", false):
		_advance_group(_dust, "dust", delta, 20.0)
	if _flag("stars_enabled", false):
		_advance_group(_stars, "star", delta, 20.0)


func _quantize(p: Vector2, pixel_size: float) -> Vector2:
	var block: float = maxf(1.0, roundf(pixel_size))
	return (p / block).round() * block


var _projection := Transform2D.IDENTITY
var _world := false
var _visible_rect := Rect2()

# Repeat a field of particles in world space. Panning never changes simulation state.
func _positions(pos: Vector2, margin: float, extent: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if not _world:
		result.append(pos)
		return result
	var period := _size + Vector2.ONE * (2.0 * margin)
	var region := _visible_rect.grow(extent)
	var lo := ((region.position-pos)/period).ceil()
	var hi := ((region.end-pos)/period).floor()
	for y in range(int(lo.y),int(hi.y)+1):
		for x in range(int(lo.x),int(hi.x)+1):
			result.append(pos + Vector2(x,y)*period)
	return result

var _clip_tiles := false
var _map_layers: Array[TileMapLayer] = []
var _to_grid := Transform2D.IDENTITY
var _from_grid := Transform2D.IDENTITY

func _prepare_clip(canvas: Control, group: int) -> void:
	_clip_tiles = group != 0 and _flag("limit_to_tiles", false)
	_map_layers.clear()
	if not _clip_tiles:
		return
	var paths: Array = _property("particle_layers", []).duplicate()
	if paths.is_empty():
		paths = [ambient_root.get_node_or_null("../Ground"), ambient_root.get_node_or_null("../Walls")]
	for path in paths:
		var layer := path as TileMapLayer
		if not is_instance_valid(layer) or not layer.enabled or not layer.tile_set or not layer.is_visible_in_tree():
			continue
		if _map_layers.is_empty():
			_from_grid = _projection.affine_inverse() * canvas.get_global_transform_with_canvas().affine_inverse() * layer.get_global_transform_with_canvas()
			if is_zero_approx(_from_grid.determinant()):
				return
			_to_grid = _from_grid.affine_inverse()
		_map_layers.append(layer)

func _parts(rect: Rect2) -> Array[Rect2]:
	var parts: Array[Rect2] = []
	if not _clip_tiles:
		parts.append(rect)
		return parts
	if _map_layers.is_empty():
		return parts
	var grid := _map_layers[0]
	var local := _to_grid * rect
	var start := grid.local_to_map(local.position)
	var end := grid.local_to_map(local.end)
	var size := Vector2(grid.tile_set.tile_size)
	for y in range(start.y,end.y+1):
		for x in range(start.x,end.x+1):
			var cell := Vector2i(x,y)
			for layer in _map_layers:
				if layer.get_cell_source_id(cell) == -1:
					continue
				var box := Rect2(grid.map_to_local(cell)-size*0.5,size)
				var part := rect.intersection(_from_grid * box)
				if part.has_area():
					parts.append(part)
				break
	return parts

func _draw_textured(canvas: Control, tex: Texture2D, pos: Vector2, size_px: float, col: Color, pixel_size: float) -> void:
	if tex == null:
		return
	var block: float = maxf(1.0, roundf(pixel_size))
	var w: float = maxf(block, roundf(size_px / block) * block)
	var ratio: float = float(tex.get_height()) / maxf(1.0, float(tex.get_width()))
	var h: float = maxf(block, roundf((w * ratio) / block) * block)
	var at: Vector2 = _quantize(pos, block)
	var rect := Rect2(at - Vector2(w, h) * 0.5, Vector2(w, h))
	if not _clip_tiles:
		canvas.draw_texture_rect(tex, rect, false, col)
		return
	for part in _parts(rect):
		var ratio_px := tex.get_size() / rect.size
		canvas.draw_texture_rect_region(tex, part, Rect2((part.position-rect.position)*ratio_px,part.size*ratio_px),col)


func _draw_group(canvas: Control, group: int) -> void:
	if ambient_root == null or not _flag("effects_enabled", true):
		return
	_world = _flag("world_space",true)
	_projection = canvas.get_global_transform_with_canvas().affine_inverse() * get_viewport().get_canvas_transform() if _world else Transform2D.IDENTITY
	if is_zero_approx(_projection.determinant()):
		return
	_visible_rect = _projection.affine_inverse() * get_viewport().get_visible_rect()
	canvas.draw_set_transform_matrix(_projection)
	_prepare_clip(canvas, group)
	var amount: float = _number("intensity", 1.0)

	if group == 2 and _flag("stars_enabled", false):
		var tint: Color = _property("star_color", Color(1.0, 0.98, 0.76, 0.8))
		var star_size: float = maxf(1.0, _number("star_size", 2.0))
		var tex: Texture2D = _property("star_texture", null)
		var pix: float = _number("star_pixel_size", 1.0)
		var twinkle: float = _number("star_twinkle_speed", 1.3)
		for star in _stars:
			var alpha: float = 0.55 + 0.45 * sin(_clock * twinkle * float(star["twinkle"]) + float(star["phase"]))
			var col: Color = tint
			col.a = clampf(tint.a * amount * (0.3 + 0.7 * alpha), 0.0, 1.0)
			for projected in _positions(star["pos"], 20.0, maxf(pix, star_size)*4.0):
				var pos: Vector2 = _quantize(projected, pix)
				if tex != null:
					_draw_textured(canvas, tex, pos, star_size, col, pix)
				else:
					for part in _parts(Rect2(pos, Vector2.ONE * maxf(pix, star_size))):
						canvas.draw_rect(part, col)

	if group == 1 and _flag("dust_enabled", false):
		var tint: Color = _property("dust_color", Color(1.0, 0.95, 0.78, 0.35))
		var dust_size: float = maxf(1.0, _number("dust_size", 2.0))
		var tex: Texture2D = _property("dust_texture", null)
		var pix: float = _number("dust_pixel_size", 1.0)
		for dust in _dust:
			var col: Color = tint
			col.a = clampf(tint.a * amount * float(dust["opacity"]), 0.0, 1.0)
			for projected in _positions(dust["pos"], 20.0, maxf(pix, dust_size)*4.0):
				var pos: Vector2 = _quantize(projected, pix)
				if tex != null:
					_draw_textured(canvas, tex, pos, dust_size * 3.0, col, pix)
				else:
					for part in _parts(Rect2(pos, Vector2.ONE * maxf(pix, dust_size))):
						canvas.draw_rect(part, col)

	if group == 0 and _flag("birds_enabled", false):
		var tint: Color = _property("bird_color", Color(0.1, 0.13, 0.2, 0.62))
		tint.a = clampf(tint.a * amount, 0.0, 1.0)
		var bird_size: float = maxf(4.0, _number("bird_size", 12.0))
		var pix: float = _number("bird_pixel_size", 1.0)
		var frames: SpriteFrames = _property("bird_sprite_frames", null)
		var animation: StringName = _property("bird_animation", &"fly")
		var bird_fps: float = _number("bird_fps", 6.0)
		var image_tex: Texture2D = _property("bird_texture", null)
		var use_frames: bool = frames != null and frames.has_animation(animation) and frames.get_frame_count(animation) > 0
		for bird in _birds:
			for projected in _positions(bird["pos"], 40.0, maxf(pix, bird_size)*4.0):
				var pos: Vector2 = _quantize(projected, pix)
				if use_frames:
					var count: int = frames.get_frame_count(animation)
					var idx: int = int(floor(_clock * bird_fps + float(bird["wing"]))) % count
					var frame: Texture2D = frames.get_frame_texture(animation, idx)
					_draw_textured(canvas, frame, pos, bird_size, tint, pix)
				elif image_tex != null:
					_draw_textured(canvas, image_tex, pos, bird_size, tint, pix)
				else:
					var half: float = maxf(pix * 2.0, roundf(bird_size * 0.5 / pix) * pix)
					var flap: float = roundf((sin(_clock * bird_fps + float(bird["wing"])) * half * 0.48) / pix) * pix
					canvas.draw_line(pos + Vector2(-half, -flap), pos, tint, maxf(1.0, pix), false)
					canvas.draw_line(pos, pos + Vector2(half, -flap), tint, maxf(1.0, pix), false)
