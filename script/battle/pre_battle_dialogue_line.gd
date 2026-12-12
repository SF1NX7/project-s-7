extends Resource
class_name PreBattleDialogueLine

## One spoken line. A resource can be a HeroData, EnemyData or another
## Resource with a name/portrait; otherwise use manual fields.
@export_group("01 - Говорящий")
@export var speaker_data: Resource
## Selects a card when Speaker Data is an EnemyCatalog.
@export var speaker_enemy_id: StringName
@export var speaker_name: String = ""
@export var speaker_portrait: Texture2D
## False = narration layout: remove portrait frame and expand dialogue text.
@export var show_portrait: bool = true
@export var show_speaker_name: bool = true

@export_group("02 - Реплика")
@export_multiline var text: String = ""
