extends RefCounted
## Read-only configuration for the Proto-Life simulation: kinds, states,
## energy rates, thresholds, default parameters, force matrix and palette.
## Both the simulation core (proto_world.gd) and the UI read from here.

# --- World -----------------------------------------------------------------
const WORLD_WIDTH := 1280.0
const WORLD_HEIGHT := 800.0
const FIXED_DT := 1.0 / 60.0
const MAX_UNITS := 600

# --- Simulation defaults ---------------------------------------------------
const DEFAULT_LIGHT := 1.0
const DEFAULT_FORCE_STRENGTH := 45.0
const DEFAULT_EFFECT_RANGE := 90.0
const DEFAULT_EXCHANGE_RATE := 6.0
const DEFAULT_METABOLISM_SCALE := 1.0

const LIGHT_MIN := 0.0
const LIGHT_MAX := 3.0
const FORCE_STRENGTH_MIN := 0.0
const FORCE_STRENGTH_MAX := 120.0
const EFFECT_RANGE_MIN := 40.0
const EFFECT_RANGE_MAX := 160.0
const EXCHANGE_RATE_MIN := 0.0
const EXCHANGE_RATE_MAX := 12.0
const METABOLISM_SCALE_MIN := 0.25
const METABOLISM_SCALE_MAX := 2.0

const SPEED_MIN := 1
const SPEED_MAX := 60
const DEFAULT_SPEED := 60
const MAX_STEPS_PER_FRAME := 4

# --- Motion ----------------------------------------------------------------
const DAMPING := 1.0
const MAX_SPEED := 140.0
const CONTACT_ACCEL := 900.0
const HEADING_TURN_RATE := 8.0
const HEADING_MIN_SPEED := 5.0

# --- Kinds -----------------------------------------------------------------
enum Kind { MOTE, ROD, PLATE, SPORE, CRYSTAL }
const KIND_COUNT := 5
const KIND_NAMES := ["球粒", "杆体", "片体", "孢子", "晶粒"]
## Physical collision radius (also used for seeding bounds).
const KIND_RADIUS := [7.0, 11.0, 10.0, 6.0, 13.0]
const KIND_MASS := [1.0, 1.8, 3.0, 0.6, 4.0]
const KIND_CAPACITY := [60.0, 90.0, 120.0, 45.0, 150.0]
## Visual sizes for the renderer.
const MOTE_DRAW_RADIUS := 7.0
const ROD_LENGTH := 24.0
const ROD_THICKNESS := 8.0
const PLATE_SIZE := 18.0
const SPORE_DRAW_RADIUS := 6.0
const CRYSTAL_DRAW_RADIUS := 13.0

# --- Kind traits -----------------------------------------------------------
## Per-kind multipliers, indexed by Kind. They make each base kind behave
## differently and interact with the light/nutrient environment differently.
## MOTE is the neutral baseline (all 1.0); the values for the others are
## deliberate specialisations:
##   ROD     light harvester: strong absorption, spends little nutrient
##   PLATE   nutrient-tolerant tank: slow, efficient, recycles a lot on death
##   SPORE   fast opportunist: high speed/absorption, short-lived, breeds fast
##   CRYSTAL slow recycler: low metabolism/uptake, long-lived, enriches soil
const KIND_SPEED_SCALE := [1.0, 1.0, 0.65, 1.35, 0.45]
const KIND_METABOLISM_SCALE := [1.0, 1.05, 0.8, 1.25, 0.7]
const KIND_ABSORB_SCALE := [1.0, 1.15, 0.9, 1.2, 0.75]
const KIND_NUTRIENT_USE_SCALE := [1.0, 0.9, 1.25, 1.1, 0.75]
## Absorption scales with nutrient^exponent: >1 needs richer cells,
## <1 tolerates poor cells better.
const KIND_NUTRIENT_EXPONENT := [1.0, 1.15, 0.8, 1.2, 0.8]
const KIND_DEATH_RETURN_SCALE := [1.0, 0.85, 1.3, 0.8, 1.5]
const KIND_LIFESPAN_SCALE := [1.0, 0.95, 1.25, 0.7, 1.5]
const KIND_DIVISION_COOLDOWN_SCALE := [1.0, 1.0, 1.3, 0.65, 1.5]

# --- States ----------------------------------------------------------------
enum State { REST, ACTIVE, CHARGED, SPENT }
const STATE_COUNT := 4
const STATE_NAMES := ["静息", "活化", "储能", "衰退"]
const STATE_COLORS := [
	Color("7d93a6"), # REST  灰蓝
	Color("5fe0b0"), # ACTIVE 青绿
	Color("ffd166"), # CHARGED 金黄
	Color("c0605a"), # SPENT 暗红
]

## State thresholds, as a fraction of the unit's capacity.
const REST_TO_ACTIVE := 0.60
const ACTIVE_TO_CHARGED := 0.80
const CHARGED_TO_ACTIVE := 0.50
const ACTIVE_TO_SPENT := 0.15
const SPENT_TO_REST_TIME := 2.5

# --- Energy rates (fraction of capacity per second) ------------------------
const ABSORB_REST := 0.08
const ABSORB_ACTIVE_LOW := 0.04
const ABSORB_ACTIVE_HIGH := 0.24
const METABOLIC_ACTIVE := 0.04
const LEAK_CHARGED := 0.03
const LEAK_REST := 0.01

# --- Force matrix ----------------------------------------------------------
## Row = acting kind, column = receiving kind. Positive = attraction,
## negative = repulsion. Asymmetric on purpose (chasing / avoiding).
## Pair examples:
##   MOTE/ROD/SPORE mutually attract; SPORE chases PLATE while PLATE flees it;
##   PLATE and CRYSTAL attract each other; CRYSTAL repels MOTE and SPORE.
const FORCE_MATRIX := [
	[0.5, 0.8, 0.7, 0.35, -0.2], # MOTE
	[0.4, 0.5, 0.6, 0.85, 0.2], # ROD
	[-0.3, 0.3, -0.2, 0.5, 0.6], # PLATE
	[0.9, 0.65, -0.4, 0.25, -0.3], # SPORE
	[-0.15, -0.15, 0.55, -0.25, 0.15], # CRYSTAL
]

# --- Contact exchange matrix ----------------------------------------------
## Multiplier on the contact energy flow between two touching kinds.
## Symmetric: 1.0 is the default sharing rate, >1 shares faster, <1 slower.
const EXCHANGE_MATRIX := [
	[1.0, 1.0, 1.0, 0.8, 0.5],
	[1.0, 1.0, 1.0, 1.3, 0.6],
	[1.0, 1.0, 1.0, 0.35, 1.25],
	[0.8, 1.3, 0.35, 1.0, 0.4],
	[0.5, 0.6, 1.25, 0.4, 1.0],
]

# --- Seeding / brush -------------------------------------------------------
const SEED_UNIT_COUNT := 80
const SEED_MIN_ENERGY := 0.2
const SEED_MAX_ENERGY := 0.45
const PLANT_ENERGY := 0.35
const BRUSH_RADIUS := 18.0
const MIN_PLANT_SPACING := 18.0

# --- Environment: nutrient field -------------------------------------------
enum Tool { SEED, FERTILIZE, DEPLETE }
const TOOL_NAMES := ["播种", "施肥", "除养"]
const ENV_COLS := 32
const ENV_ROWS := 20
const NUTRIENT_INITIAL := 1.0
## Energy granted by one full nutrient cell (used to convert absorbed light
## energy into nutrient consumption).
const NUTRIENT_ENERGY_PER_CELL := 80.0
const NUTRIENT_REGROW_MIN := 0.0
const NUTRIENT_REGROW_MAX := 0.2
const NUTRIENT_REGROW_DEFAULT := 0.04
const NUTRIENT_USE_MIN := 0.25
const NUTRIENT_USE_MAX := 2.0
const NUTRIENT_USE_DEFAULT := 1.0
const NUTRIENT_BRUSH_RADIUS := 40.0
const NUTRIENT_BRUSH_AMOUNT := 0.25
const NUTRIENT_PAINT_SPACING := 18.0


# --- Genetics and evolution ------------------------------------------------
enum Gene { EFFICIENCY, MOTILITY, FECUNDITY, LONGEVITY }
const GENE_COUNT := 4
const GENE_NAMES := ["效率", "运动", "繁殖", "寿命"]
const GENE_MIN := 0.5
const GENE_MAX := 1.5
const GENE_DEFAULT := 1.0
const SEED_GENE_MIN := 0.75
const SEED_GENE_MAX := 1.25
const MUTATION_RATE := 0.2
const MUTATION_STEP := 0.1
const DIVISION_MIN_AGE := 6.0
const DIVISION_COOLDOWN := 12.0
const DIVISION_ENERGY_COST_RATIO := 0.05
const DIVISION_ENERGY_RATIO := 0.8
const BASE_LIFESPAN := 90.0
const FUSION_ENERGY_KEEP := 0.85
const FUSION_COOLDOWN := 3.0
const DEATH_NUTRIENT_RETURN := 0.5
## Motility cost factor: 0.75 + 0.25 * motility^2.
const MOTILITY_COST_BASE := 0.75
const MOTILITY_COST_QUADRATIC := 0.25

# --- Goals -----------------------------------------------------------------
enum GoalMode { PETRI_DISH, OASIS, EVOLUTION }
const GOAL_MODE_NAMES := ["培养皿挑战", "绿洲挑战", "演化挑战"]
enum Goal { IN_PROGRESS, SUCCEEDED, EXTINCT, DORMANT }
const GOAL_ACTIVE_NEEDED := 20
const GOAL_HOLD_TIME := 5.0
const GOAL_DORMANT_TIME := 10.0
const GOAL_OASIS_PER_QUADRANT := 5
const GOAL_EVOLUTION_GENERATION := 3
const GOAL_EVOLUTION_NEEDED := 5

# --- Palette for UI --------------------------------------------------------
const COLOR_BG := Color("0b141c")
const COLOR_PANEL := Color("12222e")
const COLOR_PANEL_BORDER := Color("22394a")
const COLOR_MUTED := Color("86a6b8")
const COLOR_DIM := Color("5f7f91")
const COLOR_ACCENT := Color("5fe0b0")
const COLOR_TEXT := Color("e6f1f5")
const COLOR_WARN := Color("e8a35c")
const COLOR_BAD := Color("e07068")
const COLOR_GOOD := Color("9ff5d6")
const COLOR_WORLD_BG := Color("0a161e")
const COLOR_WORLD_EDGE := Color("2b4c5f")
const COLOR_PLATE_GRID := Color(1.0, 1.0, 1.0, 0.025)
const COLOR_NUTRIENT_LOW := Color("141d24")
const COLOR_NUTRIENT_HIGH := Color("1b3b31")
const COLOR_BRUSH_FERTILIZE := Color("9ff5d6")
const COLOR_BRUSH_DEPLETE := Color("e8a35c")
