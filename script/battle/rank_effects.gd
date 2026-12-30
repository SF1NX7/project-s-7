extends Node2D
const BOOK = preload("res://data/battle_rules/enemy_ranks.tres")
const SHADER = preload("res://shader/enemy_rank.gdshader")
const LETTERS = "EDCBAS"
var sprite: AnimatedSprite2D
var style: Resource
var mode: int
var program: ShaderMaterial
var old_material: Material
var old_scale: Vector2
var old_position: Vector2
var badge: Label
var feet: Vector2
var dims: Vector2
var elapsed := 0.0

static func settings(card: Resource, override_id: int = -1) -> Resource:
	if not card is EnemyData or not card.use_rank_visuals:
		return null
	var id: int = card.default_rank if override_id == -1 else override_id
	if id < 0: return null
	return BOOK.get("rank_" + LETTERS[id].to_lower())

static func ranked(card: EnemyData, override_id: int) -> EnemyData:
	var copy := card.duplicate(false) as EnemyData
	if override_id != -1:
		copy.default_rank = override_id
	if copy.default_rank < 0: return copy
	var r: Resource = BOOK.get("rank_" + LETTERS[copy.default_rank].to_lower())
	if r == null: return copy
	if copy.use_rank_stats:
		for key in ["max_hp","max_mp","attack","defense","speed","magic","resistance","luck"]:
			copy.set(key,roundi(float(card.get(key))*float(r.get(key+"_multiplier"))))
		copy.max_hp = maxi(1,copy.max_hp)
		copy.set_meta("critical_bonus",r.critical_bonus)
		copy.set_meta("dodge_bonus",r.dodge_bonus)
	if copy.use_rank_rewards:
		copy.experience = roundi(card.experience*r.experience_multiplier)
		for key in ["gold","bonus_gold_min","bonus_gold_max"]:
			copy.set(key,roundi(float(card.get(key))*r.gold_multiplier))
	if copy.use_rank_ai and r.intelligence >= 0:
		copy.set_meta("rank_ai",r.intelligence)
	return copy

static func label_for(parent: Node, size: int, ink: Color) -> Label:
	var l := Label.new()
	l.name = "RankLetter"
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",ink)
	l.add_theme_color_override("font_outline_color",Color.BLACK)
	l.add_theme_constant_override("outline_size",3)
	l.z_index = 3
	parent.add_child(l)
	return l

static func portrait(pic: TextureRect, title: Label, card: Resource, view: int, choice: int = -1) -> void:
	var r := settings(card,choice)
	if title:
		if not title.has_meta("base_rank_color"): title.set_meta("base_rank_color",title.self_modulate)
		title.self_modulate = r.rank_color if r and r.color_name & view else title.get_meta("base_rank_color")
	if not pic: return
	var frame := pic.get_node_or_null("RankFrame") as TextureRect
	var l := pic.get_node_or_null("RankLetter") as Label
	if frame: frame.hide()
	if l: l.hide()
	if not r: return
	if r.frame & view and r.portrait_frame:
		if not frame:
			frame = TextureRect.new()
			frame.name = "RankFrame"
			frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.z_index = 2
			pic.add_child(frame)
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,-r.frame_margin)
		frame.texture = r.portrait_frame
		frame.self_modulate = r.rank_color if r.tint_frame else Color.WHITE
		frame.show()
	if r.portrait_letter & view:
		if not l: l = label_for(pic,r.letter_size,r.rank_color)
		l.text = LETTERS[choice if choice >= 0 else card.default_rank]
		l.add_theme_font_size_override("font_size",r.letter_size)
		l.add_theme_color_override("font_color",r.rank_color)
		l.position = Vector2(3,0)
		l.show()

static func _stance(actor: AnimatedSprite2D) -> Vector2:
	var shadow := actor.get_node_or_null("S7Shadow")
	if shadow and shadow.bounds.has_area():
		var pivot := Vector2(shadow.feet_x,shadow.bounds.position.y if actor.flip_v else shadow.bounds.end.y)
		if actor.centered: pivot -= shadow.frame_size * 0.5
		if actor.flip_h: pivot.x = -pivot.x
		if actor.flip_v: pivot.y = -pivot.y
		return actor.offset + pivot
	return actor.offset

static func attach(actor: AnimatedSprite2D, card: Resource, view: int, choice: int = -1) -> void:
	if not actor: return
	var old := actor.get_node_or_null("RankEffects")
	if old:
		actor.scale = old.old_scale
		actor.position = old.old_position
		if actor.material == old.program: actor.material = old.old_material
		old.free()
	var r := settings(card,choice)
	if not r: return
	var fx := new()
	fx.name = "RankEffects"
	fx.sprite = actor
	fx.style = r
	fx.mode = view
	fx.old_scale = actor.scale
	fx.old_position = actor.position
	fx.old_material = actor.material
	# Keep the idle stance fixed, including transparent padding and mirrored art.
	var pivot := _stance(actor)
	var anchor := actor.transform * pivot
	actor.scale *= r.tactical_scale if view == 1 else r.fight_scale
	actor.position += anchor - actor.transform * pivot
	actor.add_child(fx)
	fx.setup(LETTERS[choice if choice >= 0 else card.default_rank])

func setup(letter: String) -> void:
	show_behind_parent = true
	var r := style
	if r.overhead_letter & mode:
		badge = label_for(self,r.letter_size,r.rank_color)
		badge.text = letter
	if (r.tint|r.outline|r.glow|r.pulse|r.palette_shift|r.selective_color|r.aura) & mode:
		program = ShaderMaterial.new()
		program.shader = SHADER
		var params := {
			"ink":r.rank_color,"source_color_key":r.source_color,"tolerance":r.tolerance,
			"replace_amount":r.replace_strength if r.selective_color & mode else 0.0,
			"angle":deg_to_rad(r.hue_degrees) if r.palette_shift & mode else 0.0,
			"tone":r.tint_strength if r.tint & mode else 0.0,
			"edge":float(r.outline_width) if r.outline & mode else 0.0,
			"light":r.glow_strength if r.glow & mode else 0.0,
			"pulse":r.pulse_strength if r.pulse & mode else 0.0,"rate":r.pulse_speed,
			"aura":r.aura_opacity if r.aura & mode else 0.0,"radius":float(r.aura_radius),
			"pad":float(maxi(r.outline_width if r.outline & mode else 0,maxi(3 if r.glow & mode else 0,r.aura_radius if r.aura & mode else 0)))}
		for key in params: program.set_shader_parameter(key,params[key])
		sprite.material = program
	sprite.frame_changed.connect(sync)
	sprite.animation_changed.connect(sync)
	sprite.sprite_frames_changed.connect(sync)
	set_process(bool((r.particles | r.ground_glow | r.overhead_letter) & mode))
	sync()

func sync() -> void:
	var frames := sprite.sprite_frames
	if not frames or not frames.has_animation(sprite.animation) or sprite.frame >= frames.get_frame_count(sprite.animation): return
	var tex := frames.get_frame_texture(sprite.animation,sprite.frame)
	if not tex: return
	dims = tex.get_size()
	var mid := sprite.offset + (Vector2.ZERO if sprite.centered else dims*0.5)
	var shadow := sprite.get_node_or_null("S7Shadow")
	var top := mid - Vector2(0,dims.y*0.5)
	feet = mid + Vector2(0,dims.y*0.5)
	if shadow and shadow.bounds.has_area():
		var origin: Vector2 = mid - shadow.frame_size*0.5
		feet = _stance(sprite)
		top.y = origin.y + shadow.bounds.position.y
		dims = shadow.bounds.size
	feet += style.ground_offset
	if badge:
		badge.position = top - Vector2(badge.get_minimum_size().x*0.5,badge.get_minimum_size().y) + (style.tactical_letter_offset if mode==1 else style.fight_letter_offset)
	if program:
		var rect := Vector4(0,0,1,1)
		if tex is AtlasTexture and tex.atlas:
			var p: Vector2 = tex.region.position / tex.atlas.get_size()
			var q: Vector2 = tex.region.end / tex.atlas.get_size()
			rect = Vector4(p.x,p.y,q.x,q.y)
		program.set_shader_parameter("bounds",rect)
		program.set_shader_parameter("center",mid)
	queue_redraw()

func _process(delta: float) -> void:
	modulate.a = sprite.self_modulate.a
	if not (style.particles & mode): return
	elapsed += delta
	queue_redraw()

func _draw() -> void:
	if dims.y <= 0: return
	if style.ground_glow & mode:
		draw_set_transform(feet,0,Vector2(1,0.28))
		for i in range(1,13):
			draw_circle(Vector2.ZERO,dims.x*style.glow_size*0.04*i,Color(style.rank_color,style.glow_opacity/12.0))
		draw_set_transform(Vector2.ZERO)
	if style.particles & mode:
		for i in range(style.amount):
			var t := fposmod(i*0.618+elapsed*style.speed/dims.y,1.0)
			var at := feet + Vector2(sin(i*13.2+t*1.8)*dims.x*0.38,-t*dims.y)
			draw_rect(Rect2(at.round(),Vector2.ONE*style.particle_size),Color(style.rank_color,style.opacity*sin(t*PI)))
