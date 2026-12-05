extends Sprite2D
## No animation clock: the texture always follows the character's current frame.

var _body: AnimatedSprite2D
var _frames: SpriteFrames
var _warned: Dictionary = {}

func setup(body: AnimatedSprite2D, frames: SpriteFrames) -> void:
	if is_instance_valid(_body) and _body != body:
		_disconnect_body()
	_body = body
	_frames = frames
	_warned.clear()
	z_index = 1
	process_mode = Node.PROCESS_MODE_ALWAYS
	if is_instance_valid(_body):
		for event: StringName in [&"frame_changed", &"animation_changed", &"sprite_frames_changed"]:
			if not _body.is_connected(event, _sync):
				_body.connect(event, _sync)
	_sync()

func _process(_delta: float) -> void:
	# Flip/offset changes have no dedicated AnimatedSprite2D signal.
	_sync()

func _sync() -> void:
	visible = false
	if not is_instance_valid(_body) or _frames == null:
		return
	var animation_name: StringName = _body.animation
	if animation_name != &"idle" and animation_name != &"attack":
		return
	if not _frames.has_animation(animation_name) or _body.frame >= _frames.get_frame_count(animation_name):
		if not _warned.has(animation_name):
			_warned[animation_name] = true
			push_warning("Weapon overlay: missing %s frame %d in %s. Match the hero's frames." % [animation_name, _body.frame, _frames.resource_path])
		return
	texture = _frames.get_frame_texture(animation_name, _body.frame)
	centered = _body.centered
	offset = _body.offset
	flip_h = _body.flip_h
	flip_v = _body.flip_v
	self_modulate = _body.self_modulate
	visible = texture != null

func _disconnect_body() -> void:
	for event: StringName in [&"frame_changed", &"animation_changed", &"sprite_frames_changed"]:
		if _body.is_connected(event, _sync):
			_body.disconnect(event, _sync)

func _exit_tree() -> void:
	if is_instance_valid(_body):
		_disconnect_body()
