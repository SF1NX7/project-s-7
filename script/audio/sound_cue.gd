extends Resource
class_name SoundCue
## Reusable sound event stored directly in HeroData / EnemyData / ItemData / SpellData.

@export_group("Clips")
@export var clips: Array[AudioStream] = []
@export_group("Playback")
@export_range(-60.0, 6.0, 0.5) var volume_db: float = -6.0
@export_range(0.0, 0.4, 0.01) var random_pitch: float = 0.04
@export_range(0.0, 3.0, 0.01) var cooldown_seconds: float = 0.05
@export var bus: StringName = &"Master"


## Play through a node that survives the close-up and keeps processing during pause.
func play_one_shot(host: Node) -> void:
	var available: Array[AudioStream] = []
	for clip in clips:
		if clip != null:
			available.append(clip)
	if available.is_empty():
		return

	var player := AudioStreamPlayer.new()
	player.name = "S7BattleSFX"
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.stream = available.pick_random()
	player.bus = bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
	player.volume_db = volume_db
	player.pitch_scale = clampf(1.0 + randf_range(-random_pitch, random_pitch), 0.1, 4.0)
	player.finished.connect(player.queue_free)
	host.add_child(player)
	player.play()
