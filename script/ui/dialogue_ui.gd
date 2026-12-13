extends CanvasLayer
class_name DialogueUI

# DialogueUI v3 (robust + typewriter)
# - Finds DialogueBox / Portrait / DialogueText even if you rearrange nodes
# - Typewriter reveal (printed text) with skip/advance on E
# Controls:
# - Press E (action) or Enter/Space (ui_accept) to:
#   * finish current line instantly (if still typing)
#   * otherwise go to next line / close

@export_group("Nodes (optional overrides)")
@export var dialogue_box_path: NodePath
@export var portrait_path: NodePath
@export var dialogue_text_path: NodePath

@export_group("Typewriter")
@export var chars_per_second: float = 40.0
@export var start_fully_revealed: bool = false

@export_group("Pagination")
@export var auto_pagination := true
@export_range(1, 8) var max_lines_per_page := 2
@export var show_continue_indicator := true
@export_range(0.1, 2.0, 0.05, "suffix:s") var indicator_blink_speed := 0.5

var _indicator: Polygon2D
var _blink := 0.0
var _remaining := ""
var _tokens := RegEx.create_from_string(r"\[[^\]\n]+\]|\s+|[^\s\[]+|\[")

var is_active: bool = false
signal finished

var _lines: Array[String] = []
var _index: int = 0

var _typing: bool = false
var _char_accum: float = 0.0
var _parsed_line: String = ""
var _silent_prefix_length: int = 0

@onready var dialogue_box: Control = _get_node_or_find(dialogue_box_path, "DialogueBox") as Control
@onready var portrait: TextureRect = _get_node_or_find(portrait_path, "Portrait") as TextureRect
@onready var dialogue_text: RichTextLabel = _get_text_node()
@onready var _voice: DialogueVoice = get_node_or_null(^"DialogueVoice") as DialogueVoice

var _text_frame: Control
var _portrait_layout: Vector2

func _ready() -> void:
	if portrait != null and dialogue_text != null:
		var frame := dialogue_text.get_parent() as Panel
		if frame != null and frame.get_parent() == portrait.get_parent():
			_text_frame = frame
			_portrait_layout = Vector2(frame.anchor_left, frame.offset_left)
	visible = false
	if dialogue_box != null:
		dialogue_box.visible = false

	set_process(false)
	set_process_input(false)

	if dialogue_text != null:
		dialogue_text.bbcode_enabled = true
		dialogue_text.scroll_active = false
		dialogue_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
		_indicator = Polygon2D.new()
		_indicator.polygon = PackedVector2Array([Vector2(-6, -4), Vector2(6, -4), Vector2(0, 3)])
		_indicator.color = dialogue_text.get_theme_color("default_color")
		_indicator.hide()
		dialogue_text.add_child(_indicator)
		dialogue_text.visible_characters = -1


func start_dialogue(
	lines: Array[String],
	portrait_tex: Texture2D = null,
	speaker: Resource = null,
	silent_prefix_length: int = 0,
	voice_profile: CharacterAudioProfile = null
) -> void:
	if lines.is_empty():
		return

	_silent_prefix_length = silent_prefix_length
	if _voice != null:
		var cue: SoundCue
		if speaker is HeroData or speaker is EnemyData or speaker is NPCDialogue:
			cue = speaker.audio_dialogue_voice
		var use_default_profile := portrait_tex != null and (speaker == null or speaker is NPCDialogue)
		_voice.set_speaker(cue, use_default_profile, voice_profile)

	_remaining = ""
	_lines = lines
	_index = 0
	is_active = true

	visible = true
	if dialogue_box != null:
		dialogue_box.visible = true

	if portrait != null:
		portrait.texture = portrait_tex
		portrait.visible = portrait_tex != null
		if _text_frame != null:
			# Match the portrait's left margin at any viewport width.
			_text_frame.anchor_left = _portrait_layout.x if portrait.visible else portrait.anchor_left
			_text_frame.offset_left = _portrait_layout.y if portrait.visible else portrait.offset_left

	set_process_input(true)
	set_process(true)

	_show_current_line()


func _process(delta: float) -> void:
	if not is_active:
		return
	if dialogue_text == null:
		return
	if not _typing:
		if show_continue_indicator and (_remaining != "" or _index + 1 < _lines.size()):
			_indicator.position = dialogue_text.size - Vector2(16, 9)
			_indicator.visible = _blink < indicator_blink_speed
			_blink = fmod(_blink + delta, 2.0 * indicator_blink_speed)
		else:
			_indicator.hide()
		return

	var total := dialogue_text.get_total_character_count()
	if total <= 0:
		_typing = false
		return

	_char_accum += chars_per_second * delta
	var step := int(_char_accum)
	if step <= 0:
		return
	_char_accum -= step

	var cur := dialogue_text.visible_characters
	if cur < 0:
		cur = 0

	var next := mini(cur + step, total)
	if _voice != null:
		var prefix := _silent_prefix_length if _index == 0 else 0
		for i in range(maxi(cur, prefix), mini(next, _parsed_line.length())):
			_voice.play_character(_parsed_line[i])

	if next >= total:
		dialogue_text.visible_characters = -1  # show all
		_typing = false
	else:
		dialogue_text.visible_characters = next


func _input(event: InputEvent) -> void:
	if not is_active:
		return

	if event.is_action_pressed("ui_accept") or event.is_action_pressed("action"):
		_on_accept()
		get_viewport().set_input_as_handled()


func _on_accept() -> void:
	if dialogue_text == null:
		_advance()
		return

	# If typing, finish instantly
	if _typing:
		dialogue_text.visible_characters = -1
		_typing = false
		if _voice != null:
			_voice.stop_voice()
		return

	# Otherwise, go next
	_advance()


func _advance() -> void:
	if not _remaining.is_empty() and dialogue_text != null:
		_silent_prefix_length = maxi(0, _silent_prefix_length - _parsed_line.length() - 1)
		_show_current_line()
		return
	_index += 1
	if _index >= _lines.size():
		_close()
		return
	_show_current_line()


func _show_current_line() -> void:
	if dialogue_text == null:
		return

	dialogue_text.bbcode_enabled = true
	_indicator.hide()
	_blink = 0.0
	var source := _remaining if not _remaining.is_empty() else _lines[_index]
	_remaining = ""
	dialogue_text.visible_characters = -1
	dialogue_text.text = source
	if auto_pagination and not _fits_page():
		_split_page(source)

	_char_accum = 0.0
	_parsed_line = dialogue_text.get_parsed_text()
	if _voice != null:
		_voice.stop_voice()

	if start_fully_revealed:
		dialogue_text.visible_characters = -1
		_typing = false
	else:
		dialogue_text.visible_characters = 0
		_typing = true


func _fits_page() -> bool:
	return (dialogue_text.get_line_count() <= max_lines_per_page
		and dialogue_text.get_content_height() <= dialogue_text.size.y
		and dialogue_text.get_content_width() <= ceilf(dialogue_text.size.x))


# Measure with the actual font, BBCode and final portrait layout.
func _split_page(source: String) -> void:
	var boundary := 0
	var sentence := 0
	var tags: Array[String] = []
	for token in _tokens.search_all(source):
		var part := token.get_string()
		if part.begins_with("[") and part.ends_with("]"):
			continue
		if part.strip_edges().is_empty():
			continue
		dialogue_text.text = source.left(token.get_end())
		if not _fits_page():
			if boundary == 0:
				# A single word wider than an entire page must still make progress.
				boundary = token.get_start() + 1
				for i in range(boundary + 1, token.get_end() + 1):
					dialogue_text.text = source.left(i)
					if not _fits_page():
						break
					boundary = i
			elif sentence > 0:
				boundary = sentence
			break
		boundary = token.get_end()
		if part[-1] in [".", "!", "?", "…"]:
			sentence = boundary

	if boundary == 0:
		dialogue_text.text = source
		return
	var page := source.left(boundary)
	var tail := source.substr(boundary)
	# Keep closing tags with the last word, then reopen spanning styles.
	while tail.begins_with("[/") and tail.contains("]"):
		var end := tail.find("]") + 1
		page += tail.left(end)
		tail = tail.substr(end)
	tail = tail.strip_edges(true, false)
	if not tail.is_empty():
		for token in _tokens.search_all(page):
			var tag := token.get_string()
			if tag.begins_with("[/"):
				if not tags.is_empty():
					tags.pop_back()
			elif tag.begins_with("[") and tag.ends_with("]") and tag not in ["[lb]", "[rb]", "[br]"]:
				tags.append(tag)
		_remaining = "".join(tags) + tail
		tags.reverse()
		for tag in tags:
			page += "[/" + tag.substr(1, tag.length() - 2).get_slice("=", 0).get_slice(" ", 0) + "]"
	dialogue_text.text = page


func _close() -> void:
	_remaining = ""
	if _indicator != null:
		_indicator.hide()
	if _voice != null:
		_voice.stop_voice()
	is_active = false
	_typing = false
	set_process(false)
	set_process_input(false)

	if dialogue_box != null:
		dialogue_box.visible = false
	visible = false

	emit_signal("finished")


# -------- helpers --------

func _get_node_or_find(path: NodePath, fallback_name: String) -> Node:
	if path != NodePath(""):
		var n := get_node_or_null(path)
		if n != null:
			return n
	return find_child(fallback_name, true, false)


func _get_text_node() -> RichTextLabel:
	if dialogue_text_path != NodePath(""):
		var n := get_node_or_null(dialogue_text_path)
		if n is RichTextLabel:
			return n

	var n1 := find_child("DialogueText", true, false)
	if n1 is RichTextLabel:
		return n1

	var n2 := find_child("Dialogue", true, false)
	if n2 is RichTextLabel:
		return n2

	return _find_first_richtext(self)


func _find_first_richtext(root: Node) -> RichTextLabel:
	for ch in root.get_children():
		if ch is RichTextLabel:
			return ch
		var sub := _find_first_richtext(ch)
		if sub != null:
			return sub
	return null
