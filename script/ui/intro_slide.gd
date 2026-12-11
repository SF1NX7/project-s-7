extends Resource
class_name IntroSlide

## One editable splash / story card. Create cards in the Inspector.
@export_group("Visual")
@export var picture: Texture2D
@export_multiline var caption: String = ""
@export var caption_color: Color = Color.WHITE
@export_group("Timing (seconds)")
@export_range(0.2, 60.0, 0.1) var duration: float = 4.0
@export_range(0.0, 10.0, 0.1) var fade_in: float = 0.6
@export_range(0.0, 10.0, 0.1) var fade_out: float = 0.6
@export_group("Audio")
@export var sound: AudioStream
@export_range(-60.0, 12.0, 0.5) var sound_volume_db: float = 0.0
