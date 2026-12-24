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
@export var spawn_offset: Vector2 = Vector2(26, -8)
## Смещение точки попадания относительно цели при выстреле слева.
@export var target_offset: Vector2 = Vector2(0, -6)
## Масштаб стрелы.
@export_range(0.1, 5, 0.1) var projectile_scale: float = 1.0

@export_group("Attack Range")
## Ближняя граница включительно. Для лука без выстрела в упор задайте 2.
@export_range(1,32) var min_attack_range: int = 1
## Предельная дальность включительно. Если меньше минимума, используется минимум.
@export_range(1,32) var max_attack_range: int = 1
## Diamond — сумма шагов по осям. Cross — прямые. Diagonal — диагонали. Square — квадрат. Custom — заданные клетки.
@export_enum("Diamond","Cross","Diagonal","Square","Custom") var range_shape: int = 0
## Только Custom. Смещения от атакующего в клетках карты. Вправо +X, вниз +Y. Минимум и максимум не применяются.
@export var custom_cells: Array[Vector2i] = []

static func attack_offsets(low: int, high: int, shape: int, custom: Array) -> Dictionary:
	var offsets: Dictionary = {}
	if shape == 4:
		for cell: Vector2i in custom:
			if cell != Vector2i.ZERO: offsets[cell] = true
		return offsets
	low = clampi(low, 1, 32)
	high = clampi(high, low, 32)
	for x in range(-high, high + 1):
		for y in range(-high, high + 1):
			var dx := absi(x)
			var dy := absi(y)
			if shape == 1 and dx != 0 and dy != 0: continue
			if shape == 2 and dx != dy: continue
			var distance := dx + dy if shape == 0 else maxi(dx, dy)
			if distance >= low and distance <= high: offsets[Vector2i(x,y)] = true
	return offsets
