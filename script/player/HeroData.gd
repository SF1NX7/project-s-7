extends Resource
class_name HeroData

@export_group("Identity")
@export var hero_name: String = "Hero"
@export var profession_name: String = "Class"
@export var portrait: Texture2D

@export_group("Боевые эмоции")
## Idle = обычный portrait выше, его менять не нужно.
@export var portrait_attack: Texture2D
@export var portrait_hit: Texture2D
@export var portrait_victory: Texture2D
@export var portrait_defeat: Texture2D

@export_group("Equipment Permissions")
@export_flags("AXE","SWORD","MACE","BOW","STAFF","DAGGER","ROBE","LIGHT_ARMOR","HEAVY_ARMOR")
var allowed_profs_mask: int = 0

@export_group("Battle Animations")
## Individual FightScene SpriteFrames: idle, attack, evasion.
## Keep empty only if the hero has no battle animation resource.
@export var battle_sprite_frames: SpriteFrames

@export_group("Base Stats")
@export var base_stats: StatsBonus = StatsBonus.new()

@export_group("Tactical Movement")
@export_range(0, 24, 1) var base_movement: int = 5
@export_range(-24, 24, 1) var movement_modifier: int = 0

@export_group("Progress")
@export var level: int = 1
@export var xp: int = 0
@export var xp_to_next: int = 100
@export var hp_current: int = 0
@export var mp_current: int = 0

@export_group("Talent")
@export var talent_icon: Texture2D
@export var talent_name: String = ""
@export_multiline var talent_desc: String = ""
## Runtime talent card; independent of the text/icon placeholders.
@export var talent_rule: HeroTalentRule

@export_group("Magic")
@export var magic_tree: HeroMagicTree


@export_group("Audio - Voice")
@export var audio_attack_voice: SoundCue
@export var audio_cast_voice: SoundCue
@export var audio_hit_voice: SoundCue
@export var audio_death_voice: SoundCue

@export_group("Audio - Movement")
@export var audio_footstep: SoundCue

@export_group("Audio - Unarmed Fallback")
## Only used if the equipped weapon has no swing/impact cue.
@export var audio_default_swing: SoundCue
@export var audio_default_impact: SoundCue

@export_group("Audio - Weapon Card Fallback")
## For direct BattleMap testing when EquipScreen was never created.
@export var audio_weapon_card: ItemData
