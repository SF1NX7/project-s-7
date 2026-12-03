@tool
extends Control
## Screen-space decorative marks. No collision, input, navigation or gameplay changes.

var ambient_root: Node

var _birds: Array[Dictionary] = []
var _dust: Array[Dictionary] = []
var _stars: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _size := Vector2(640.0, 360.0)
var _clock: float = 0.0


func reset(seed_value: int, viewport_size: Vector2) -> void:
    _size = viewport_size
    _rng.seed = seed_value
    _birds.clear()
    _dust.clear()
    _stars.clear()
    if ambient_root == null:
        return
    for i in range(int(ambient_root.get("bird_count"))):
        _birds.append(_spawn_bird(true))
    for i in range(int(ambient_root.get("dust_count"))):
        _dust.append(_spawn_dust(true))
    for i in range(int(ambient_root.get("star_count"))):
        _stars.append({
            "pos": Vector2(_rng.randf_range(0.0, _size.x), _rng.randf_range(0.0, _size.y)),
            "phase": _rng.randf_range(0.0, TAU),
            "speed": _rng.randf_range(0.5, 1.6)
        })
    queue_redraw()


func _spawn_bird(anywhere: bool) -> Dictionary:
    var x: float = _rng.randf_range(0.0, _size.x) if anywhere else -40.0
    var from_left: bool = _rng.randf() > 0.5
    if not anywhere:
        x = -40.0 if from_left else _size.x + 40.0
    return {
        "pos": Vector2(x, _rng.randf_range(8.0, maxf(12.0, _size.y - 8.0))),
        "dir": 1.0 if from_left else -1.0,
        "phase": _rng.randf_range(0.0, TAU),
        "speed": _rng.randf_range(0.55, 1.35),
        "wing": _rng.randf_range(0.0, TAU)
    }


func _spawn_dust(anywhere: bool) -> Dictionary:
    return {
        "pos": Vector2(
            _rng.randf_range(0.0, _size.x),
            _rng.randf_range(0.0, _size.y) if anywhere else _size.y + 10.0
        ),
        "phase": _rng.randf_range(0.0, TAU),
        "speed": _rng.randf_range(0.3, 1.5),
        "alpha": _rng.randf_range(0.35, 1.0)
    }


func advance(delta: float, elapsed: float, view_size: Vector2) -> void:
    if ambient_root == null:
        return
    _size = view_size
    _clock = elapsed
    var scatter: bool = bool(ambient_root.get("random_movement"))
    var power: float = float(ambient_root.get("random_strength")) if scatter else 0.0
    var frequency: float = float(ambient_root.get("random_frequency"))
    var b_speed: float = float(ambient_root.get("bird_speed"))
    for i in range(_birds.size()):
        var b: Dictionary = _birds[i]
        var p: Vector2 = b["pos"]
        var direction: float = b["dir"]
        var v: float = b_speed * float(b["speed"])
        p.x += direction * v * delta
        p.y += (sin(elapsed * frequency * 1.8 + float(b["phase"])) * power * v * 0.65) * delta
        b["pos"] = p
        if p.x < -60.0 or p.x > _size.x + 60.0 or p.y < -40.0 or p.y > _size.y + 40.0:
            _birds[i] = _spawn_bird(false)

    var base_direction: Vector2 = ambient_root.get("cloud_direction")
    if base_direction.length_squared() < 0.0001:
        base_direction = Vector2(1.0, 0.0)
    base_direction = base_direction.normalized()
    var d_speed: float = float(ambient_root.get("dust_speed"))
    for i in range(_dust.size()):
        var d: Dictionary = _dust[i]
        var dp: Vector2 = d["pos"]
        var drift := Vector2(
            sin(elapsed * frequency + float(d["phase"])),
            cos(elapsed * frequency * 1.31 + float(d["phase"]))
        ) * power
        dp += (base_direction + drift) * d_speed * float(d["speed"]) * delta
        dp.x = fposmod(dp.x, _size.x + 20.0) - 10.0
        dp.y = fposmod(dp.y, _size.y + 20.0) - 10.0
        d["pos"] = dp


func _draw() -> void:
    if ambient_root == null or not bool(ambient_root.get("effects_enabled")):
        return
    var amount: float = float(ambient_root.get("intensity"))

    if bool(ambient_root.get("stars_enabled")):
        var star_col: Color = ambient_root.get("star_color")
        var star_px: float = maxf(1.0, roundf(float(ambient_root.get("star_size"))))
        var twinkle: float = float(ambient_root.get("star_twinkle_speed"))
        for s in _stars:
            var a: float = 0.55 + 0.45 * sin(_clock * twinkle * float(s["speed"]) + float(s["phase"]))
            var c: Color = star_col
            c.a = clampf(star_col.a * amount * (0.3 + a * 0.7), 0.0, 1.0)
            var sp: Vector2 = Vector2(s["pos"])
            if bool(ambient_root.get("random_movement")):
                var sway_power: float = float(ambient_root.get("random_strength"))
                var sway_freq: float = float(ambient_root.get("random_frequency"))
                sp += Vector2(
                    sin(_clock * sway_freq + float(s["phase"])),
                    cos(_clock * sway_freq * 0.83 + float(s["phase"]))
                ) * sway_power * star_px * 3.0
            draw_rect(Rect2(sp.round(), Vector2(star_px, star_px)), c)

    if bool(ambient_root.get("dust_enabled")):
        var dust_col: Color = ambient_root.get("dust_color")
        var dust_px: float = maxf(1.0, roundf(float(ambient_root.get("dust_size"))))
        var dust_tex: Texture2D = ambient_root.get("dust_texture")
        for d in _dust:
            var dc: Color = dust_col
            dc.a = clampf(dust_col.a * amount * float(d["alpha"]), 0.0, 1.0)
            var dp: Vector2 = Vector2(d["pos"]).round()
            if dust_tex != null:
                var rect := Rect2(dp, Vector2(dust_px * 3.0, dust_px * 3.0))
                draw_texture_rect(dust_tex, rect, false, dc)
            else:
                draw_rect(Rect2(dp, Vector2(dust_px, dust_px)), dc)

    if bool(ambient_root.get("birds_enabled")):
        var bird_col: Color = ambient_root.get("bird_color")
        bird_col.a = clampf(bird_col.a * amount, 0.0, 1.0)
        var size_value: float = maxf(4.0, float(ambient_root.get("bird_size")))
        var frames: SpriteFrames = ambient_root.get("bird_sprite_frames")
        var animation: StringName = ambient_root.get("bird_animation")
        var bird_fps: float = float(ambient_root.get("bird_fps"))
        var use_frames: bool = frames != null and frames.has_animation(animation) and frames.get_frame_count(animation) > 0
        for b in _birds:
            var bp: Vector2 = Vector2(b["pos"]).round()
            if use_frames:
                var count: int = frames.get_frame_count(animation)
                var frame_index: int = int(floor(_clock * bird_fps + float(b["wing"]))) % count
                var tex: Texture2D = frames.get_frame_texture(animation, frame_index)
                if tex != null:
                    var aspect: float = float(tex.get_height()) / maxf(1.0, float(tex.get_width()))
                    var rect := Rect2(bp - Vector2(size_value * 0.5, size_value * aspect * 0.5),
                        Vector2(size_value, size_value * aspect))
                    draw_texture_rect(tex, rect, false, bird_col)
            else:
                # Minimal pixel-bird silhouette. Wing flaps without requiring textures.
                var half: float = maxf(2.0, roundf(size_value * 0.5))
                var flap: float = sin(_clock * bird_fps + float(b["wing"])) * half * 0.48
                var left := bp + Vector2(-half, -flap)
                var right := bp + Vector2(half, -flap)
                draw_line(left.round(), bp, bird_col, 2.0, false)
                draw_line(bp, right.round(), bird_col, 2.0, false)
