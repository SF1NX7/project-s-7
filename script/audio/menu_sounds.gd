extends Resource
class_name MenuSounds

@export var move_sound: AudioStream
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var move_volume_db := -10.0
@export var confirm_sound: AudioStream
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var confirm_volume_db := -7.0
@export var bus: StringName = &"Master"

func move(host: Node) -> void:
	_play(host, move_sound, move_volume_db, "MenuMove")

func confirm(host: Node) -> void:
	_play(host, confirm_sound, confirm_volume_db, "MenuConfirm")

func _play(host: Node, clip: AudioStream, level: float, channel: String) -> void:
	if clip == null or not host.is_inside_tree():
		return
	var root := host.get_tree().root
	var player := root.get_node_or_null(NodePath(channel)) as AudioStreamPlayer
	if player == null:
		player = AudioStreamPlayer.new()
		player.name = channel
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(player)
	player.stream = clip
	player.volume_db = level
	player.bus = bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
	player.play()
