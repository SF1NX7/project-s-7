@tool
extends Node2D

## Отключает свет, графику и звук вместе.
@export var active := true:
	set(v):
		active = v
		_refresh()
@export_group("Visual")
## Статичная текстура имеет приоритет над SpriteFrames.
@export var texture: Texture2D:
	set(v):
		texture = v
		_refresh()
## Для невидимого источника очистите оба поля графики.
@export var frames: SpriteFrames:
	set(v):
		frames = v
		_refresh()
@export var animation_name: StringName = &"default":
	set(v):
		animation_name = v
		_refresh()
@export_range(0.1, 5.0, 0.05) var animation_speed := 1.0:
	set(v):
		animation_speed = v
		_refresh()
@export_range(0.1, 8.0, 0.05) var sprite_scale := 1.0:
	set(v):
		sprite_scale = v
		_refresh()

@export_group("Light")
@export var light_color := Color("#ffad54"):
	set(v):
		light_color = v
		_refresh()
@export_range(0.0, 5.0, 0.05, "or_greater") var energy := 1.2:
	set(v):
		energy = v
		_refresh()
## Радиус в пикселях до затухания. 128 px = 4 клетки по 32 px.
@export_range(1.0, 1024.0, 1.0, "or_greater", "suffix:px") var radius := 128.0:
	set(v):
		radius = v
		_refresh()
@export var light_offset := Vector2(0, -6):
	set(v):
		light_offset = v
		_refresh()
@export var shadows := false:
	set(v):
		shadows = v
		_refresh()

@export_group("Flicker")
@export var flicker_enabled := true:
	set(v):
		flicker_enabled = v
		_refresh()
@export_range(0.0, 1.0, 0.01) var flicker_strength := 0.13
@export_range(0.1, 12.0, 0.1) var flicker_speed := 2.0

@export_group("Audio")
@export var sound_enabled := false:
	set(v):
		sound_enabled = v
		_refresh()
@export var sound: AudioStream:
	set(v):
		sound = v
		_refresh()
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var volume_db := -15.0:
	set(v):
		volume_db = v
		_refresh()
@export_range(1.0, 2048.0, 1.0, "or_greater", "suffix:px") var sound_radius := 192.0:
	set(v):
		sound_radius = v
		_refresh()
@export var sound_bus: StringName = &"Master":
	set(v):
		sound_bus = v
		_refresh()

var _phase := 0.0

func _ready() -> void:
	if not Engine.is_editor_hint():
		_phase = RandomNumberGenerator.new().randf_range(0.0, 500.0)
		$Audio.finished.connect(_repeat_sound)
		visibility_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	if not is_node_ready():
		return
	var editor := Engine.is_editor_hint()
	var light: PointLight2D = $Light
	light.enabled = active
	light.color = light_color
	light.energy = energy
	light.position = light_offset
	light.texture_scale = radius / 128.0
	light.shadow_enabled = shadows
	set_process(not editor and active and flicker_enabled and is_visible_in_tree())

	var image: Sprite2D = $Image
	image.texture = texture
	image.visible = active and texture != null
	image.scale = Vector2.ONE * sprite_scale
	var sprite: AnimatedSprite2D = $Animated
	sprite.scale = image.scale
	sprite.visible = active and texture == null and frames != null
	if sprite.visible:
		var clip := animation_name
		if not frames.has_animation(clip):
			var names := frames.get_animation_names()
			if names.is_empty():
				sprite.visible = false
			else:
				clip = names[0]
		if sprite.visible:
			if sprite.sprite_frames != frames:
				sprite.sprite_frames = frames
			sprite.animation = clip
			sprite.speed_scale = animation_speed
			if not editor and not sprite.is_playing():
				sprite.play(clip)
				var count := frames.get_frame_count(clip)
				if count > 1 and frames.get_animation_loop(clip):
					sprite.frame = int(_phase) % count
	if not sprite.visible or editor:
		sprite.stop()
	if editor:
		return
	var audio: AudioStreamPlayer2D = $Audio
	audio.position = light_offset
	audio.volume_db = volume_db
	audio.max_distance = sound_radius
	audio.bus = sound_bus if AudioServer.get_bus_index(sound_bus) >= 0 else &"Master"
	if not active or not sound_enabled or sound == null or not is_visible_in_tree():
		audio.stop()
		return
	if audio.stream != sound:
		audio.stream = sound
	if not audio.playing:
		audio.play()

func _repeat_sound() -> void:
	if active and sound_enabled and sound != null and is_visible_in_tree():
		$Audio.play()

func _process(delta: float) -> void:
	_phase += delta * flicker_speed * TAU
	var wave := sin(_phase) * 0.55 + sin(_phase * 1.73) * 0.3 + sin(_phase * 3.17) * 0.15
	var amount := wave * flicker_strength
	$Light.energy = energy * (1.0 + amount)
	$Light.texture_scale = radius / 128.0 * (1.0 + amount * 0.25)
