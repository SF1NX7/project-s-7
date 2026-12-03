extends Resource
class_name PreBattleDialogueSequence

## This is a reusable sequence. Assign it to BattleTrigger > Перед боем.
@export_group("01 - Сценарий (новый)")
## Preferred storyboard; event order controls playback.
## If empty, the old Lines list is played exactly as before.
@export var events: Array[PreBattleEvent] = []

@export_group("02 - Старые реплики (совместимость)")
@export var lines: Array[PreBattleDialogueLine] = []

@export_group("03 - Фон сцены")
@export var background_texture: Texture2D
@export var background_color: Color = Color(0.06, 0.09, 0.12, 1.0)
## Dark overlay on top of the backdrop, e.g. to make the dialogue readable.
@export_range(0.0, 0.9, 0.05) var background_dim: float = 0.18

@export_group("04 - Переход в бой")
@export_range(0.1, 3.0, 0.05, "suffix:s") var fade_to_battle_seconds: float = 0.65
@export_range(0.1, 3.0, 0.05, "suffix:s") var reveal_battle_seconds: float = 0.65
