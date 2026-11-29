extends Resource
class_name HeroTalentRule

## Personal talent card. Assigned to HeroData; independent from profession and magic.

enum Effect {
    ATTACK_BONUS,         ## Add to physical ATK during calculation (not permanent stats).
    DEFENSE_BONUS,        ## Add to physical DEF during calculation.
    SPELL_MP_DISCOUNT,    ## Reduce spell cost by a fixed amount.
    GOLD_BONUS_PERCENT,   ## Increase gold obtained when this hero kills an enemy.
    DROP_CHANCE_POINTS,   ## Add percentage points to the enemy's existing item drop rolls.
    BONUS_GOLD_CHANCE,    ## Chance to receive additional gold on this hero's kill.
    ALLY_DEFENSE_AURA,    ## Grants DEF to nearby allies, never to the owner.
    SPELL_MP_DISCOUNT_PERCENT ## First successful offensive spell uses a percentage MP discount.
}

enum Condition {
    ALWAYS,
    ALLY_WITHIN_RADIUS,
    NO_ALLY_WITHIN_RADIUS,
    ENEMY_WITHIN_RADIUS,
    NO_ENEMY_WITHIN_RADIUS,
    HP_BELOW_PERCENT
}

@export_group("01 - Talent")
@export var title: String = "Новый талант"
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var enabled: bool = true

@export_group("02 - Effect")
## Only one active effect per card in Stage 1. Extra effects can be added later.
@export var effect: Effect = Effect.DEFENSE_BONUS
## ATK/DEF: flat points; MP: saved MP or % (depending on effect); Gold: %; Drop: percentage points.
@export_range(0, 100, 1) var power: int = 1
## Relevant only to BONUS_GOLD_CHANCE; roll once per killed enemy.
@export_range(0, 100, 1, "suffix:%") var proc_chance_percent: int = 20

@export_group("03 - Activation Condition")
@export var condition: Condition = Condition.ALWAYS
## Radius measured in map cells. Does not count the owner.
@export_range(1, 12, 1) var radius_cells: int = 1
## Off: Manhattan distance; On: square/Chebyshev distance.
@export var count_diagonals: bool = false
## Used only by HP_BELOW_PERCENT.
@export_range(1, 100, 1, "suffix:%") var hp_threshold_percent: int = 30
## World grid tile size, for positions where map has nonstandard tiles.
@export_range(8, 128, 1) var cell_size: int = 32

@export_group("04 - Limits")
## Relevant to the MP discount; once-per-combat means it is not spent twice.
@export var once_per_battle: bool = false

