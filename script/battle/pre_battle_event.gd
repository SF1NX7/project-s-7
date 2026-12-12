extends Resource
class_name PreBattleEvent

## Storyboard event. Add elements in PreBattleDialogueSequence > Events.
enum Kind {
    DIALOGUE,
    IMAGE,
    IMAGE_AND_DIALOGUE,
    FADE,
    WAIT,
    BATTLE,
}

@export_group("01 - Тип события")
@export var kind: Kind = Kind.DIALOGUE

@export_group("02 - Говорящий (Dialogue / Image + Dialogue)")
## Accepts HeroData, EnemyData and other resources with name/portrait fields.
@export var speaker_data: Resource
## Selects a card when Speaker Data is an EnemyCatalog.
@export var speaker_enemy_id: StringName
@export var speaker_name: String = ""
@export var speaker_portrait: Texture2D
## Off: no portrait and NO reserved space for its square frame.
@export var show_portrait: bool = true
## Off: display text without a name header.
@export var show_speaker_name: bool = true
@export_multiline var text: String = ""

@export_group("03 - Иллюстрация (Image / Image + Dialogue)")
## Replaces the stage image; the chosen picture persists until changed.
@export var image: Texture2D
## When enabled, remove the current image instead of assigning a new one.
@export var clear_image: bool = false
## Image only: 0 = advance by E; positive = auto-advance after this many seconds.
@export_range(0.0, 30.0, 0.1, "suffix:s") var hold_seconds: float = 0.0

@export_group("04 - Затемнение (Fade)")
## True = fade to black, False = reveal from black.
@export var fade_to_black: bool = true
@export_range(0.05, 5.0, 0.05, "suffix:s") var fade_seconds: float = 0.5

@export_group("05 - Пауза (Wait)")
@export_range(0.0, 30.0, 0.1, "suffix:s") var wait_seconds: float = 1.0
