extends Resource
class_name ItemData

@export_group("Identity")
# Use this as a stable key for quests/dialogues (e.g. "helm_1", "item_key_01").
# It is NOT the filename. You set it manually in the .tres Inspector.
@export var id: String = ""

@export_group("Visual")
@export var icon: Texture2D
@export var preview: Texture2D
@export var pickup_color: Color = Color(0.615, 0.299, 0.373, 1.0)

@export_group("Battle Animations")
## Weapon overlay frames. Use idle and attack matching the hero frame order.
## Keep transparent padding aligned with the hero frames.
@export var battle_sprite_frames: SpriteFrames

@export_group("Text")
@export var title: String = ""
@export_multiline var description: String = ""

@export_group("Inventory / Equip")
# Inventory tabs (filter)
enum ItemClass { WPN, ARM, POT, OTH }
@export var item_class: ItemClass = ItemClass.OTH

# Equipment: which slot this item is equipped to
enum EquipSlot { NONE, HEAD, ARMOR, BOOTS, WEAPON, RING }
@export var equip_slot: EquipSlot = EquipSlot.NONE

@export_group("Permissions")
# Professions/permissions required to equip/use (0 = anyone)
## Existing flag bits are preserved for saved hero and item resources.
## STAFF = two-handed staff; DAGGER = dual daggers.
## FIST = equipped fist weapons; THROWING = throwing knives and axes.
@export_flags(
	"AXE:1",
	"SWORD:2",
	"MACE:4",
	"BOW:8",
	"STAFF:16",
	"DAGGER:32",
	"ROBE:64",
	"LIGHT_ARMOR:128",
	"HEAVY_ARMOR:256",
	"SPEAR:512",
	"CROSSBOW:1024",
	"FIST:2048",
	"HALBERD:4096",
	"WAND:8192",
	"MAGIC_ORB:16384",
	"MAGIC_GLOVES:32768",
	"WHIP:65536",
	"FLAIL:131072",
	"THROWING:262144"
)
var required_profs_mask: int = 0

@export_group("Use in Battle")
@export var usable_in_battle: bool = false

@export_group("Use in Inventory")
@export var usable_in_inventory: bool = false
@export var use_effect: ItemUseEffect

@export_group("Bonuses (optional)")
@export var bonuses: StatsBonus = StatsBonus.new()


@export_group("Audio - Weapon")
## Used when this ItemData is equipped in the WEAPON slot.
@export var audio_weapon_swing: SoundCue
@export var audio_weapon_impact: SoundCue
@export var audio_weapon_critical: SoundCue

@export_group("Projectile Preview")
## Изображение направлено вправо. Без текстуры в визуализаторе появится тестовая стрела.
@export var projectile_texture: Texture2D
## Номер кадра attack с нуля. Слишком большое значение ограничивается последним кадром.
@export_range(0, 63) var release_frame: int = 3
## Длительность полёта в секундах.
@export_range(0.05, 3.0, 0.01) var flight_duration: float = 0.32
## Высота дуги в пикселях. Ноль даёт прямой полёт.
@export_range(0, 250, 1) var arc_height: float = 20.0
## Смещение от центра спрайта стрелка. По горизонтали положительное значение направлено к цели.
@export var spawn_offset := Vector2(26, -8)
## Смещение точки попадания относительно цели при выстреле слева.
@export var target_offset := Vector2(0, -6)
## Масштаб стрелы.
@export_range(0.1, 5, 0.1) var projectile_scale: float = 1.0
