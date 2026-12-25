extends Node2D
## A shadow belongs to the body, so it inherits visibility and fade, never weapon frames.
var body: AnimatedSprite2D
var card: Resource
var prefix: String
var bounds: Rect2
var feet_x := 0.0
var frame_size: Vector2
var clock := 0.0
var last_position: Vector2
var motion := 0.0
var dimensions := Vector2.ZERO
var settings := {}

static func attach(sprite: AnimatedSprite2D, data: Resource, tactical := false) -> void:
	if sprite == null: return
	var node := sprite.get_node_or_null("S7Shadow")
	if node == null:
		node = new()
		node.name = "S7Shadow"
		node.show_behind_parent = true
		sprite.add_child(node)
	node.configure(sprite, data, tactical)

func configure(sprite: AnimatedSprite2D, data: Resource, tactical: bool) -> void:
	body = sprite
	card = data
	prefix = "tactical_shadow_" if tactical else "fight_shadow_"
	if not body.sprite_frames_changed.is_connected(measure):
		body.sprite_frames_changed.connect(measure)
	measure()

func measure() -> void:
	bounds = Rect2()
	var frames := body.sprite_frames
	if frames:
		for anim: StringName in [&"idle", &"Idle_down", &"Idle_right", body.animation]:
			if not frames.has_animation(anim) or frames.get_frame_count(anim) == 0: continue
			var tex := frames.get_frame_texture(anim,0)
			if tex == null: continue
			frame_size = tex.get_size()
			var img := tex.get_image()
			if img and not img.is_empty():
				if img.is_compressed() and img.decompress() != OK: continue
				_silhouette(img)
			if bounds.has_area(): break
	if is_inside_tree(): last_position = body.global_position
	refresh()

func _silhouette(img: Image) -> void:
	# Ignore stray nearly transparent pixels, including atlas fringes.
	var used := img.get_used_rect()
	if not used.has_area(): return
	var lo := used.end
	var hi := used.position
	for y in range(used.position.y,used.end.y):
		for x in range(used.position.x,used.end.x):
			if img.get_pixel(x,y).a < 0.4: continue
			lo = lo.min(Vector2i(x,y))
			hi = hi.max(Vector2i(x+1,y+1))
	if hi.x <= lo.x or hi.y <= lo.y:
		bounds = Rect2(used)
		feet_x = bounds.get_center().x
		return
	bounds = Rect2(Rect2i(lo,hi-lo))
	var left := hi.x
	var right := lo.x
	for y in range(maxi(lo.y,hi.y-maxi(2,roundi(bounds.size.y*0.06))),hi.y):
		for x in range(lo.x,hi.x):
			if img.get_pixel(x,y).a >= 0.4:
				left = mini(left,x)
				right = maxi(right,x+1)
	feet_x = (left+right)*0.5

func refresh() -> void:
	settings.clear()
	if card:
		for prop in card.get_property_list():
			var key := String(prop.name)
			if key.begins_with(prefix): settings[key.trim_prefix(prefix)] = card.get(key)
	visible = bounds.has_area() and settings.get("enabled",false)
	set_process(visible)
	if visible:
		_process(0)
		queue_redraw()

func _process(delta: float) -> void:
	clock += delta
	var dir := Vector2(-1 if body.flip_h else 1, -1 if body.flip_v else 1)
	var point := bounds.get_center()
	point.x = feet_x
	point.y = bounds.position.y if body.flip_v else bounds.end.y
	if body.centered: point -= frame_size * 0.5
	position = ((point + body.offset) * dir + Vector2(settings.offset)).round()
	var factor := Vector2.ONE
	if not settings.follow_sprite_scale:
		var extent := body.global_transform.get_scale().abs()
		factor = Vector2.ONE / extent.max(Vector2(0.001,0.001))
	var anim := String(body.animation).to_lower()
	if settings.breathing and anim.begins_with("idle"):
		factor *= 1.0 + 0.035 * sin(clock * 3.0)
	if settings.dynamic_shadow:
		if body.global_position.distance_squared_to(last_position) > 0.01 or anim in ["up","down","left","right"]:
			motion = 1.0
		else: motion = maxf(0.0,motion-delta*7.0)
		factor *= Vector2(1.0+motion*0.09,1.0-motion*0.08)
		last_position = body.global_position
	if settings.attack_reaction and anim == "attack": factor *= Vector2(1.14,0.94)
	if settings.evasion_reaction and anim == "evasion": factor *= Vector2(1.18,0.77)
	var size_px := Vector2(settings.width,settings.height)
	if settings.size_mode == 0:
		size_px = Vector2(bounds.size.x*0.8,maxf(4,bounds.size.x*0.15))
	size_px *= Vector2(settings.width_multiplier,settings.height_multiplier)
	if size_px != dimensions:
		dimensions = size_px
		queue_redraw()
	scale = factor

func _draw() -> void:
	if not visible: return
	var layers: int = settings.layers if settings.soft_edges and settings.softness > 0 else 1
	var tint: Color = settings.color
	tint.a = 1.0 - pow(1.0-settings.opacity,1.0/layers)
	for i in layers:
		var ratio := 1.0 - float(settings.softness)*i/maxi(1,layers-1)
		_oval(dimensions*ratio,tint)
	if settings.inner_shadow:
		tint.a = settings.opacity*0.35
		_oval(dimensions*Vector2(0.55,0.42),tint)

func _oval(size_px: Vector2, tint: Color) -> void:
	if not settings.pixelated:
		draw_set_transform(Vector2.ZERO,0,Vector2(1,size_px.y/size_px.x))
		draw_circle(Vector2.ZERO,size_px.x*0.5,tint,true,-1,true)
		draw_set_transform(Vector2.ZERO)
		return
	var step := mini(int(settings.pixel_size),maxi(1,roundi(size_px.y/3)))
	var rows := maxi(1,roundi(size_px.y/step))
	for row in rows:
		var y := (row+0.5)*2.0/rows-1.0
		var width := maxi(1,roundi(size_px.x*sqrt(maxf(0.0,1-y*y))/step))*step
		draw_rect(Rect2(floorf(-width*0.5),floorf(-rows*step*0.5)+row*step,width,step),tint)
