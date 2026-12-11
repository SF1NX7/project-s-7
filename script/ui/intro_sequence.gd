extends Control
class_name IntroSequence

signal sequence_finished(skipped: bool)

@export_group("Options")
@export var show_skip_hint: bool = true
@export var play_slide_audio: bool = true

@onready var content: Control = $Content
@onready var image_node: TextureRect = $Content/Picture
@onready var caption_node: Label = $Content/Caption
@onready var hint_node: Label = $SkipHint
@onready var player: AudioStreamPlayer = $AudioStreamPlayer

var _slides: Array[IntroSlide] = []
var _index: int = -1
var _elapsed: float = 0.0
var _playing: bool = false

func is_playing() -> bool:
	return _playing

func play_sequence(slides: Array[IntroSlide]) -> void:
	if slides.is_empty():
		return
	_slides = slides.duplicate()
	_index = 0
	_elapsed = 0.0
	_playing = true
	visible = true
	hint_node.visible = show_skip_hint
	_show_slide()

func skip() -> void:
	if _playing:
		_finish(true)

func _process(delta: float) -> void:
	if not _playing:
		return
	var slide: IntroSlide = _slides[_index]
	var total: float = maxf(slide.duration, 0.2)
	_elapsed += delta
	if _elapsed >= total:
		_index += 1
		_elapsed = 0.0
		if _index >= _slides.size():
			_finish(false)
			return
		_show_slide()
		slide = _slides[_index]
		total = maxf(slide.duration, 0.2)
	var fade_in_time: float = minf(slide.fade_in, total * 0.5)
	var fade_out_time: float = minf(slide.fade_out, total * 0.5)
	var alpha: float = 1.0
	if fade_in_time > 0.0:
		alpha = minf(alpha, _elapsed / fade_in_time)
	if fade_out_time > 0.0:
		alpha = minf(alpha, (total - _elapsed) / fade_out_time)
	content.modulate.a = clampf(alpha, 0.0, 1.0)

func _show_slide() -> void:
	if _index < 0 or _index >= _slides.size():
		return
	var slide: IntroSlide = _slides[_index]
	image_node.texture = slide.picture
	image_node.visible = slide.picture != null
	caption_node.text = slide.caption
	caption_node.add_theme_color_override("font_color", slide.caption_color)
	caption_node.visible = not slide.caption.is_empty()
	content.modulate.a = 0.0 if slide.fade_in > 0.0 else 1.0
	player.stop()
	if play_slide_audio and slide.sound != null:
		player.stream = slide.sound
		player.volume_db = slide.sound_volume_db
		player.play()

func _finish(skipped: bool) -> void:
	_playing = false
	visible = false
	player.stop()
	_slides.clear()
	_index = -1
	sequence_finished.emit(skipped)
