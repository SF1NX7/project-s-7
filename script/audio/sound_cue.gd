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
