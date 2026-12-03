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


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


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
    for i in range(int(ambient_root.get("bird_count"))):
        _birds.append(_new_particle())
    for i in range(int(ambient_root.get("dust_count"))):
        _dust.append(_new_particle())
    for i in range(int(ambient_root.get("star_count"))):
        _stars.append(_new_particle())
    queue_redraw()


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
    var mode: int = int(ambient_root.get(prefix + "_direction_mode"))
    var random_enabled: bool = bool(ambient_root.get(prefix + "_random_movement"))
    var strength: float = float(ambient_root.get(prefix + "_random_strength"))
    var frequency: float = float(ambient_root.get(prefix + "_random_frequency"))
    var speed: float = float(ambient_root.get(prefix + "_speed"))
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
    if bool(ambient_root.get("birds_enabled")):
        _advance_group(_birds, "bird", delta, 40.0)
    if bool(ambient_root.get("dust_enabled")):
        _advance_group(_dust, "dust", delta, 20.0)
    if bool(ambient_root.get("stars_enabled")):
        _advance_group(_stars, "star", delta, 20.0)


func _quantize(p: Vector2, pixel_size: float) -> Vector2:
    var block: float = maxf(1.0, roundf(pixel_size))
    return (p / block).round() * block


func _draw_textured(tex: Texture2D, pos: Vector2, size_px: float, col: Color, pixel_size: float) -> void:
    if tex == null:
        return
    var block: float = maxf(1.0, roundf(pixel_size))
    var w: float = maxf(block, roundf(size_px / block) * block)
    var ratio: float = float(tex.get_height()) / maxf(1.0, float(tex.get_width()))
    var h: float = maxf(block, roundf((w * ratio) / block) * block)
    var at: Vector2 = _quantize(pos, block)
    draw_texture_rect(tex, Rect2(at - Vector2(w, h) * 0.5, Vector2(w, h)), false, col)


func _draw() -> void:
    if ambient_root == null or not bool(ambient_root.get("effects_enabled")):
        return
    var amount: float = float(ambient_root.get("intensity"))

    if bool(ambient_root.get("stars_enabled")):
        var tint: Color = ambient_root.get("star_color")
        var star_size: float = maxf(1.0, float(ambient_root.get("star_size")))
        var tex: Texture2D = ambient_root.get("star_texture")
        var pix: float = float(ambient_root.get("star_pixel_size"))
        var twinkle: float = float(ambient_root.get("star_twinkle_speed"))
        for star in _stars:
            var alpha: float = 0.55 + 0.45 * sin(_clock * twinkle * float(star["twinkle"]) + float(star["phase"]))
            var col: Color = tint
            col.a = clampf(tint.a * amount * (0.3 + 0.7 * alpha), 0.0, 1.0)
            var pos: Vector2 = _quantize(star["pos"], pix)
            if tex != null:
                _draw_textured(tex, pos, star_size, col, pix)
            else:
                draw_rect(Rect2(pos, Vector2.ONE * maxf(pix, star_size)), col)

    if bool(ambient_root.get("dust_enabled")):
        var tint: Color = ambient_root.get("dust_color")
        var dust_size: float = maxf(1.0, float(ambient_root.get("dust_size")))
        var tex: Texture2D = ambient_root.get("dust_texture")
        var pix: float = float(ambient_root.get("dust_pixel_size"))
        for dust in _dust:
            var col: Color = tint
            col.a = clampf(tint.a * amount * float(dust["opacity"]), 0.0, 1.0)
            var pos: Vector2 = _quantize(dust["pos"], pix)
            if tex != null:
                _draw_textured(tex, pos, dust_size * 3.0, col, pix)
            else:
                draw_rect(Rect2(pos, Vector2.ONE * maxf(pix, dust_size)), col)

    if bool(ambient_root.get("birds_enabled")):
        var tint: Color = ambient_root.get("bird_color")
        tint.a = clampf(tint.a * amount, 0.0, 1.0)
        var bird_size: float = maxf(4.0, float(ambient_root.get("bird_size")))
        var pix: float = float(ambient_root.get("bird_pixel_size"))
        var frames: SpriteFrames = ambient_root.get("bird_sprite_frames")
        var animation: StringName = ambient_root.get("bird_animation")
        var bird_fps: float = float(ambient_root.get("bird_fps"))
        var image_tex: Texture2D = ambient_root.get("bird_texture")
        var use_frames: bool = frames != null and frames.has_animation(animation) and frames.get_frame_count(animation) > 0
        for bird in _birds:
            var pos: Vector2 = _quantize(bird["pos"], pix)
            if use_frames:
                var count: int = frames.get_frame_count(animation)
                var idx: int = int(floor(_clock * bird_fps + float(bird["wing"]))) % count
                var frame: Texture2D = frames.get_frame_texture(animation, idx)
                _draw_textured(frame, pos, bird_size, tint, pix)
            elif image_tex != null:
                _draw_textured(image_tex, pos, bird_size, tint, pix)
            else:
                var half: float = maxf(pix * 2.0, roundf(bird_size * 0.5 / pix) * pix)
                var flap: float = roundf((sin(_clock * bird_fps + float(bird["wing"])) * half * 0.48) / pix) * pix
                draw_line(pos + Vector2(-half, -flap), pos, tint, maxf(1.0, pix), false)
                draw_line(pos, pos + Vector2(half, -flap), tint, maxf(1.0, pix), false)
