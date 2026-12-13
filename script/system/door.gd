extends Area2D

@export var closed_texture: Texture2D
@export var open_texture: Texture2D
@export var is_open: bool = false
@export var data: DoorData = DoorData.new()

@onready var sprite = $Sprite2D

func _ready() -> void:
	update_visual()

func interact() -> void:
	if is_open:
		if data == null or not data.allow_close:
			return
		for body in get_overlapping_bodies():
			if body.is_in_group("player") or body.is_in_group("npcs"):
				return

	is_open = not is_open
	update_visual()
	if data != null:
		var cue := data.audio_open if is_open else data.audio_close
		if cue != null:
			cue.play_one_shot(self)

func update_visual() -> void:
	if is_open:
		sprite.texture = open_texture
	else:
		sprite.texture = closed_texture
