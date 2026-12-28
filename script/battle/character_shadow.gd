extends Sprite2D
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
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	frame_size = Vector2.ZERO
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
	if not bounds.has_area() and frame_size.x > 0:
		var base := Vector2(25,32) if prefix == "tactical_shadow_" else Vector2(90,96)
		base = base.min(frame_size)
		feet_x = frame_size.x * 0.5
		bounds = Rect2(Vector2(feet_x-base.x*0.5,frame_size.y-base.y),base)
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
		_build_texture()

# Parent modulate is inherited automatically. Only copy local alpha.
var _dissolve: Node

func sync_dissolve(effect: Node, progress: float) -> void:
	_dissolve = effect
	self_modulate.a = clampf(1.0 - progress, 0.0, 1.0)

func _process(delta: float) -> void:
	if not is_instance_valid(_dissolve) or body.self_modulate.a > 0.0:
		_dissolve = null
		self_modulate.a = body.self_modulate.a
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

	scale = factor

func _build_texture() -> void:
	var w := clampi(roundi(dimensions.x), 1, 2048)
	var h := clampi(roundi(dimensions.y), 1, 512)
	var img := Image.create(w,h,false,Image.FORMAT_RGBA8)
	var step := mini(int(settings.pixel_size),maxi(1,floori(h/3.0))) if settings.pixelated else 1
	var layers: int = maxi(1,int(settings.layers))
	var tint: Color = settings.color
	var soft: float = settings.softness if settings.soft_edges and layers>1 else 0.0
	for y in range(0,h,step):
		var dy := (2.0*y+mini(step,h-y))/h-1.0
		for x in range(0,w,step):
			var dx := (2.0*x+mini(step,w-x))/w-1.0
			var radius := sqrt(dx*dx+dy*dy)
			if radius > 1.0: continue
			var strength := 1.0
			if soft > 0:
				strength = ceilf(clampf((1.0-radius)/soft,0,1)*layers)/layers
			if settings.inner_shadow and radius < 0.5: strength *= 1.32
			tint.a = clampf(settings.opacity*strength,0,1)
			img.fill_rect(Rect2i(x,y,mini(step,w-x),mini(step,h-y)),tint)
	texture = ImageTexture.create_from_image(img)
