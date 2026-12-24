extends RefCounted
## Read-only configuration for the Proto-Life simulation: kinds, states,
## energy rates, thresholds, default parameters, pair potential, medium field
## parameters and palette.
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
const MAX_SPEED := 140.0
## Lennard-Jones short-range softening (fraction of equilibrium distance).
const LJ_SOFTENING := 0.35
## Hard per-unit acceleration cap for LJ + medium pressure forces.
const LJ_MAX_ACCEL := 3000.0
## Fraction of effect_range at which the LJ force starts switching off.
const LJ_SWITCH_FRACTION := 0.85
const HEADING_TURN_RATE := 8.0
const HEADING_MIN_SPEED := 5.0
## Rotational degrees of freedom (v0.7.1): initial spin range (rad/s), a
## per-kind spin scale, angular drag per unit of medium drag, and the cap on
## angular speed. The rod keeps its existing velocity-facing steering rule;
## the other four kinds integrate free rotation from ang_vel.
const SPIN_SEED_MAX := 1.6
const KIND_SPIN_SCALE := [1.0, 0.6, 0.45, 1.4, 0.3, 0.4]
const ANGULAR_DRAG_SCALE := 0.08
const MAX_ANGULAR_SPEED := 4.0
## Fraction of tangential contact slip removed per contact pair per step.
const CONTACT_SPIN_COUPLING := 0.2

# --- Kinds -----------------------------------------------------------------
enum Kind { MOTE, ROD, PLATE, SPORE, CRYSTAL, LIPID }
const KIND_COUNT := 6
const KIND_NAMES := ["球粒", "杆体", "片体", "孢子", "晶粒", "膜粒"]
## Physical collision radius (also used for seeding bounds).
const KIND_RADIUS := [7.0, 11.0, 10.0, 6.0, 13.0, 8.0]
const KIND_MASS := [1.0, 1.8, 3.0, 0.6, 4.0, 1.2]
const KIND_CAPACITY := [60.0, 90.0, 120.0, 45.0, 150.0, 70.0]
## Visual sizes for the renderer.
const MOTE_DRAW_RADIUS := 7.0
const ROD_LENGTH := 24.0
const ROD_THICKNESS := 8.0
const PLATE_SIZE := 18.0
const SPORE_DRAW_RADIUS := 6.0
const CRYSTAL_DRAW_RADIUS := 13.0
const LIPID_DRAW_RADIUS := 8.0

# --- Kind traits -----------------------------------------------------------
## Per-kind multipliers, indexed by Kind. They make each base kind behave
## differently and interact with the light/nutrient environment differently.
## MOTE is the neutral baseline (all 1.0); the values for the others are
## deliberate specialisations:
##   ROD     light harvester: strong absorption, spends little nutrient
##   PLATE   nutrient-tolerant tank: slow, efficient, recycles a lot on death
##   SPORE   fast opportunist: high speed/absorption, short-lived, breeds fast
##   CRYSTAL slow recycler: low metabolism/uptake, long-lived, enriches soil
const KIND_SPEED_SCALE := [1.0, 1.0, 0.65, 1.35, 0.45, 0.72]
const KIND_METABOLISM_SCALE := [1.0, 1.05, 0.8, 1.25, 0.7, 0.8]
const KIND_ABSORB_SCALE := [1.0, 1.15, 0.9, 1.2, 0.75, 0.95]
const KIND_NUTRIENT_USE_SCALE := [1.0, 0.9, 1.25, 1.1, 0.75, 0.85]
## Absorption scales with nutrient^exponent: >1 needs richer cells,
## <1 tolerates poor cells better.
const KIND_NUTRIENT_EXPONENT := [1.0, 1.15, 0.8, 1.2, 0.8, 0.9]
const KIND_DEATH_RETURN_SCALE := [1.0, 0.85, 1.3, 0.8, 1.5, 1.1]
const KIND_LIFESPAN_SCALE := [1.0, 0.95, 1.25, 0.7, 1.5, 1.25]
const KIND_DIVISION_COOLDOWN_SCALE := [1.0, 1.0, 1.3, 0.65, 1.5, 1.3]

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

# --- Lennard-Jones pair potential -----------------------------------------
## Symmetric kind-pair affinity matrix (rows/cols follow Kind): 1.0 = full
## LJ well depth, (0, 1) = weaker attraction, 0.0 = short-range repulsion only.
## Equilibrium distance of a pair is r_i + r_j; below it the pair repels, above
## it the pair attracts until the effect_range cutoff.
const PAIR_WELL_MATRIX := [
	[1.0, 0.7, 0.4, 0.7, 0.0, 0.45], # MOTE
	[0.7, 1.0, 0.5, 0.8, 0.0, 0.35], # ROD
	[0.4, 0.5, 1.0, 0.2, 0.7, 0.35], # PLATE
	[0.7, 0.8, 0.2, 1.0, 0.0, 0.35], # SPORE
	[0.0, 0.0, 0.7, 0.0, 1.0, 0.25], # CRYSTAL
	[0.45, 0.35, 0.35, 0.35, 0.25, 1.0], # LIPID
]

# --- Contact exchange matrix ----------------------------------------------
## Multiplier on the contact energy flow between two touching kinds.
## Symmetric: 1.0 is the default sharing rate, >1 shares faster, <1 slower.
const EXCHANGE_MATRIX := [
	[1.0, 1.0, 1.0, 0.8, 0.5, 0.8],
	[1.0, 1.0, 1.0, 1.3, 0.6, 0.8],
	[1.0, 1.0, 1.0, 0.35, 1.25, 0.8],
	[0.8, 1.3, 0.35, 1.0, 0.4, 0.8],
	[0.5, 0.6, 1.25, 0.4, 1.0, 0.8],
	[0.8, 0.8, 0.8, 0.8, 0.8, 1.0],
]

# --- Seeding / brush -------------------------------------------------------
const SEED_UNIT_COUNT := 80
## v0.24.1 Division Challenge preset: 300 units with seed 7 reliably
## reaches the division milestone during the balance probe, while 80 units
## almost never do. The preset keeps the challenge immediately playable.
const DIVISION_PRESET_SEED := 7
const DIVISION_PRESET_UNITS := 300
const SEED_MIN_ENERGY := 0.2
const SEED_MAX_ENERGY := 0.45
const PLANT_ENERGY := 0.35
const BRUSH_RADIUS := 18.0
const MIN_PLANT_SPACING := 18.0

# --- Environment: nutrient field -------------------------------------------
enum Tool { SEED, FERTILIZE, DEPLETE, FEED }
const TOOL_NAMES := ["播种", "施肥", "除养", "投喂"]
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

# --- Nutrient molecules and aggregates (v0.6) ------------------------------
## Free nutrients (nutrient) are dissolved single monomers; complex_nutrient
## is made of the same five basic monomers bound into larger molecules. One
## monomer channel per Kind: MOTE / ROD / PLATE / SPORE / CRYSTAL.
const MOLECULE_COUNT := 5
const MONOMER_NAMES := ["球粒基元", "杆体基元", "片体基元", "孢子基元", "晶粒基元"]
const MONOMER_COLORS := [
	Color("9ff5d6"), # 球粒
	Color("7fd6ff"), # 杆体
	Color("c7a8ff"), # 片体
	Color("ffb86c"), # 孢子
	Color("ff7f8f"), # 晶粒
]
## Composition of one complex molecule type: mostly the kind's own monomer,
## with a small share of each other monomer.
const KIND_MONOMER_PROFILE := [
	[0.6, 0.1, 0.1, 0.1, 0.1],
	[0.1, 0.6, 0.1, 0.1, 0.1],
	[0.1, 0.1, 0.6, 0.1, 0.1],
	[0.1, 0.1, 0.1, 0.6, 0.1],
	[0.1, 0.1, 0.1, 0.1, 0.6],
	[0.2, 0.2, 0.2, 0.2, 0.2],
]
const COMPLEX_NUTRIENT_MAX := 1.0
## Seed_random adds this much complex nutrient (uniform composition) per cell.
const COMPLEX_INITIAL_RANDOM := 0.25
const COMPLEX_BRUSH_RADIUS := 40.0
const COMPLEX_BRUSH_AMOUNT := 0.25
const COMPLEX_PAINT_SPACING := 18.0
## v0.13: slow light-driven conversion of free monomers into complex molecules
## (per cell per second at light = 1). Default 0.002/s replaces long-term
## decomposition and keeps a stable reserve without turning the dish into a
## nutrient-rich soup.
const COMPLEX_REGROW_DEFAULT := 0.002
const COMPLEX_REGROW_MIN := 0.0
const COMPLEX_REGROW_MAX := 0.01
## Internal gut capacity per unit mass (complex units per cell scale).
const GUT_CAPACITY_PER_MASS := 0.25
## Two units belong to the same aggregate when their distance is within this
## multiple of the sum of their radii.
const AGGREGATE_LINK_FACTOR := 1.25
const AGGREGATE_MIN_SIZE := 2
## v0.13 persistent multicellular colonies: an aggregate becomes a mature
## colony after this many continuous seconds of group membership. Mature
## colonies share energy between their cells and can divide at a lower energy
## threshold (coordinated reproduction).
const COLONY_MATURE_AGE := 4.0
const COLONY_MIN_SIZE := 2
const COLONY_SHARING_RATE := 0.6
const COLONY_DIVISION_ENERGY_RATIO := 0.72
## Per-second rates: uptake from the cell, fraction digested, fraction excreted.
const AGGREGATE_UPTAKE_RATE := 0.12
const AGGREGATE_DIGEST_RATE := 0.35
const AGGREGATE_EXCRETE_RATE := 0.6
## Energy gained per fully assimilated monomer, as a fraction of
## NUTRIENT_ENERGY_PER_CELL.
const DIGEST_ENERGY_YIELD := 0.5
## Solitary units run these processes at a fraction of aggregate rates.
const SOLITARY_ACTIVITY_FACTOR := 0.25
## Per-kind multipliers for uptake, digestion and excretion.
const KIND_UPTAKE_SCALE := [1.0, 0.9, 1.2, 1.4, 0.8, 0.95]
const KIND_DIGEST_SCALE := [1.0, 1.1, 0.8, 1.2, 0.7, 0.9]
const KIND_EXCRETE_SCALE := [1.0, 0.9, 0.9, 1.2, 1.3, 1.0]


# --- Medium field (water-like continuous medium) ---------------------------
## Shares the nutrient grid (32x20). Each cell stores medium mass and velocity;
## solid fraction / free volume / density / pressure are derived every step.
const MEDIUM_REST_DENSITY := 1.0
const MEDIUM_MAX_SOLID_FRACTION := 0.95
const MEDIUM_DRAG_MIN := 0.0
const MEDIUM_DRAG_MAX := 6.0
const MEDIUM_DRAG_DEFAULT := 1.0
const MEDIUM_STIFFNESS_MIN := 0.0
const MEDIUM_STIFFNESS_MAX := 400.0
const MEDIUM_STIFFNESS_DEFAULT := 120.0
## Unit pressure force = -grad(p) * unit_area / unit_mass * this scale.
const MEDIUM_PRESSURE_FORCE_SCALE := 0.1
const MEDIUM_PRESSURE_ACCEL_MAX := 800.0
## Medium velocity diffusion (viscosity) and flow damping, per second.
const MEDIUM_VISCOSITY := 1.0
const MEDIUM_FLOW_DAMPING := 0.5
const MEDIUM_MAX_SPEED := 80.0
const NUTRIENT_DIFFUSION_MIN := 0.0
const NUTRIENT_DIFFUSION_MAX := 1.0
const NUTRIENT_DIFFUSION_DEFAULT := 0.05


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
## v0.11 conjugation (non-lethal horizontal gene transfer): both cells keep
## their body and energy; each gets a crossover + mutation of the two genomes.
const CONJUGATION_MIN_AGE := 6.0
const CONJUGATION_COOLDOWN := 12.0
const DEATH_NUTRIENT_RETURN := 0.5
## Motility cost factor: 0.75 + 0.25 * motility^2.
const MOTILITY_COST_BASE := 0.75
const MOTILITY_COST_QUADRATIC := 0.25

# --- Goals -----------------------------------------------------------------
enum GoalMode { PETRI_DISH, OASIS, EVOLUTION, CELL, DIVISION, COLONY, ECOLOGY }
const GOAL_MODE_NAMES := ["培养皿挑战", "绿洲挑战", "演化挑战", "细胞挑战", "分裂挑战", "细胞群挑战", "生态挑战"]
enum Goal { IN_PROGRESS, SUCCEEDED, EXTINCT, DORMANT }
const GOAL_ACTIVE_NEEDED := 20
const GOAL_HOLD_TIME := 5.0
const GOAL_DORMANT_TIME := 10.0
const GOAL_OASIS_PER_QUADRANT := 5
const GOAL_EVOLUTION_GENERATION := 3
const GOAL_EVOLUTION_NEEDED := 5
## v0.17 particle-conserving worlds replace the division goal with gene exchange.
const GOAL_EVOLUTION_CONJUGATIONS := 5
## v0.22 cell challenge: qualified cells need this many lipid shells and
## this many non-lipid cargo units inside.
const GOAL_CELL_NEEDED := 1
const GOAL_CELL_MIN_SHELLS := 8
const GOAL_CELL_MIN_CARGO := 3
## v0.24 division challenge: cumulative cell divisions required.
const GOAL_DIVISION_NEEDED := 1
## v0.26 colony challenge: at least one colony with >=2 cells and >=2 roles.
const GOAL_COLONY_NEEDED := 1
const GOAL_COLONY_MIN_CELLS := 2
const GOAL_COLONY_MIN_ROLES := 2
## v0.27 Ecology Challenge: a qualified multi-role cell colony must coexist with
## at least one cell division and one natural cell death (material recycling).
const GOAL_ECOLOGY_NEEDED := 1
const GOAL_ECOLOGY_MIN_DIVISIONS := 1
const GOAL_ECOLOGY_MIN_DEATHS := 1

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
const COLOR_MEDIUM_LOW := Color("0c1f2c")
const COLOR_MEDIUM_HIGH := Color("24607e")
const COLOR_MEDIUM_FLOW := Color("9fdcff")
const COLOR_BRUSH_FERTILIZE := Color("9ff5d6")
const COLOR_BRUSH_DEPLETE := Color("e8a35c")
const COLOR_COMPLEX := Color("e8b86c")

# --- v0.7 Membranes & compartments ---
## Size of the grid used by the medium, nutrients and membranes (same as ENV_COLS x ENV_ROWS).
const MEMBRANE_CELLS_X: int = ENV_COLS
const MEMBRANE_CELLS_Y: int = ENV_ROWS
## Default permeability of a cell membrane (0 = impermeable, 1 = fully permeable).
const MEMBRANE_PERMEABILITY_DEFAULT: float = 0.25
const MEMBRANE_PERMEABILITY_MIN: float = 0.0
const MEMBRANE_PERMEABILITY_MAX: float = 1.0
## Velocity retention factor when a unit bounces off a membrane wall.
const MEMBRANE_BOUNCE: float = 0.25
const COLOR_MEMBRANE: Color = Color("6fe3ff")
const COLOR_MEMBRANE_FILL: Color = Color(0.35, 0.88, 1.0, 0.07)
const MEMBRANE_PERMEABILITY_TOOL_TIP: String = "养分穿过细胞膜扩散的倍率（0 完全封闭，1 与膜内外同样通透）；介质整体流动始终被膜阻挡"

# --- v0.8 Sensing & active steering (taxis) --------------------------------
## Units sense the local gradient of free + complex nutrient and steer their
## heading toward it. Strength is a global 0..2 multiplier (0 disables active
## steering). Steering only changes heading / angular velocity; it never
## changes linear velocity or energy.
const TAXIS_STRENGTH_DEFAULT := 1.0
const TAXIS_STRENGTH_MIN := 0.0
const TAXIS_STRENGTH_MAX := 2.0
## Desired angular velocity per radian of heading error (1/s).
const TAXIS_TURN_GAIN := 4.0
## Maximum change of angular velocity per second (rad/s²).
const TAXIS_ANGULAR_ACCEL := 24.0
## Minimum gradient magnitude that triggers steering.
const TAXIS_GRADIENT_EPSILON := 0.001
## Per-kind steering responsiveness (MOTE, ROD, PLATE, SPORE, CRYSTAL).
const KIND_TAXIS_SCALE := [1.0, 0.8, 0.5, 1.25, 0.35, 0.55]
const TAXIS_STRENGTH_TOOL_TIP: String = "单元感知局部养分梯度并主动转向的强度（0 关闭，2 最强）；影响朝向，不改变平移速度"

# --- v0.9 Brownian motion and gentler division ejection --------------------
## Target RMS thermal speed (px/s) of a mass-1 unit at rest with default drag.
## Fluctuation-dissipation relation: per-step velocity kick RMS is
## BROWNIAN_THERMAL_SPEED / sqrt(mass) * sqrt(2 * gamma * dt), where
## gamma = medium_drag * rho_ratio. Zero when medium_drag is 0.
## v0.19 raises the baseline from 12 to 20 so random motion is clearly visible
## in the default petri dish.
const BROWNIAN_THERMAL_SPEED := 20.0
## v0.19: an aggregate (two or more touching units) receives an additional
## shared Brownian drift and tumbling kick, so clusters visibly wander and
## rotate in the medium instead of only jiggling internally. The drift is
## scaled by 1/sqrt(size * mean mass); set world.brownian_collective_boost=0
## to disable it (deterministic tests use this).
const BROWNIAN_AGGREGATE_BOOST := 2.5
const BROWNIAN_AGGREGATE_SPIN := 0.25
const BROWNIAN_DEFAULT_SEED := 0x42524F57
## Division (v0.9): children spawn just beyond contact (2 * radius + gap) so
## they do not start deep inside the repulsive LJ core. The two bodies then
## separate at this relative speed (px/s), split symmetrically.
const DIVISION_SPAWN_GAP := 2.0
const DIVISION_EJECT_SPEED := 16.0


# --- v0.10 Chemical signal field and quorum sensing -------------------------
## Units emit a diffusible chemical signal (pheromone) that is transported by
## the medium, decays over time and is blocked by cell membranes. Units sense
## the local signal gradient (signal taxis) and respond to high local
## concentrations with stronger contact energy sharing (quorum sensing).
const SIGNAL_MAX := 1.0
const SIGNAL_DIFFUSION_DEFAULT := 0.08
const SIGNAL_DIFFUSION_MIN := 0.0
const SIGNAL_DIFFUSION_MAX := 0.5
const SIGNAL_DECAY_DEFAULT := 0.25
const SIGNAL_DECAY_MIN := 0.0
const SIGNAL_DECAY_MAX := 2.0
const SIGNAL_SENSITIVITY_DEFAULT := 1.0
const SIGNAL_SENSITIVITY_MIN := 0.0
const SIGNAL_SENSITIVITY_MAX := 2.0
## Emission rate per unit (signal units per second) scaled by state and kind.
const SIGNAL_EMISSION_RATE := 0.25
const SIGNAL_STATE_EMISSION := [0.8, 1.0, 1.6, 0.25] # REST ACTIVE CHARGED SPENT
const KIND_SIGNAL_EMISSION := [1.0, 0.85, 0.9, 1.2, 0.65, 0.8]
## Per-kind sensitivity to the signal gradient (MOTE ROD PLATE SPORE CRYSTAL).
const KIND_SIGNAL_SENSE := [1.0, 0.8, 0.6, 1.25, 0.45, 0.5]
## Local concentration above which a unit counts as quorum-sensing.
const SIGNAL_QUORUM_THRESHOLD := 0.45
## Contact energy exchange bonus at the strongest quorum response.
const SIGNAL_QUORUM_EXCHANGE_BONUS := 0.4
const SIGNAL_GRADIENT_EPSILON := 0.001
const COLOR_SIGNAL_LOW := Color("22113a")
const COLOR_SIGNAL_HIGH := Color("b35cff")
const SIGNAL_DIFFUSION_TOOL_TIP: String = "信息素在介质中向邻近格扩散的速率（受细胞膜通透性影响）"
const SIGNAL_DECAY_TOOL_TIP: String = "信息素随时间的自然衰减速率（1/s，0 表示不衰减）"
const SIGNAL_SENSITIVITY_TOOL_TIP: String = "单元感知信息素梯度并主动趋近的强度（0 关闭，2 最强）；高浓度区还会增强群体感应的能量共享"
const SIGNAL_OVERLAY_TOOL_TIP: String = "显示或隐藏棋盘上的信息素叠层（紫色越亮浓度越高）"

# --- v0.17 Particle conservation --------------------------------------------
## Default game rule: particles neither divide nor die of old age. Manual
## seeding, erasing, clearing and random seeding are the only ways to change
## the particle count. Legacy cell lifecycle rules remain available for tests.
const PARTICLE_CONSERVATION_DEFAULT := true

# --- v0.12 Multithreaded simulation ------------------------------------------
## WorkerThreadPool acceleration is enabled by default. The number of workers
## is resolved at runtime: 0 means auto (CPU cores - 1, clamped to MAX_WORKERS).
const THREADING_ENABLED_DEFAULT := true
const MAX_WORKERS := 8
const AUTO_WORKERS := 4
const THREADING_DEFAULT_WORKERS := 0


# --- v0.14 Mobile vesicles (spontaneously forming membranes) -----------------
## Mature multicellular colonies can secrete a closed, mobile membrane sac
## around their members. Painted membranes stay static; vesicles follow their
## enclosed members and move with them.
const VESICLES_ENABLED_DEFAULT := true
const VESICLE_MIN_MEMBERS := 3
const VESICLE_FORM_AGE := 6.0
const VESICLE_FORM_ENERGY_RATIO := 0.4
const VESICLE_FORM_COST_RATIO := 0.04
const VESICLE_MIN_RADIUS := 40.0
const VESICLE_MAX_RADIUS := 150.0
const VESICLE_PADDING := 8.0
const VESICLE_MAX_COUNT := 24
const VESICLE_DISSOLVE_MIN_MEMBERS := 2
const COLOR_VESICLE := Color("8df2ff")
const COLOR_VESICLE_FILL := Color(0.35, 0.88, 1.0, 0.14)
const COLOR_CELL_SELECTED := Color("ffe28a")

# --- v0.15 Lipid-assembled membranes ----------------------------------------
## Free LIPID units link into degree<=2 chains when their surfaces are within
## this gap. A closed cycle of >= RING_MIN_NODES lipids that persists for
## CLOSE_DELAY seconds and encloses enough area becomes a flexible cell.
## Cell membranes are polygons of linked lipid particles, not circles.
const MEMBRANE_LINK_GAP := 12.0
## v0.19: linked lipids keep a soft rest spacing (radii sum + this gap), so a
## membrane cannot collapse into a tight clump; links may still stretch freely
## up to MEMBRANE_LINK_GAP.
const MEMBRANE_LINK_REST_GAP := 4.0
## A closed flexible ring keeps at least this fraction of the area of a regular
## polygon with the same perimeter (a soft lumen/turgor constraint). The shape
## itself stays an arbitrary flexible polygon.
const MEMBRANE_LUMEN_TARGET_RATIO := 0.60
## Open chains of at least MEMBRANE_RING_MIN_NODES gently bend toward a
## closed ring at this fractional rate per second, so closure emerges gradually.
const MEMBRANE_CLOSING_RATE := 4.0
const MEMBRANE_RING_MIN_NODES := 5
const MEMBRANE_CLOSE_DELAY := 1.2
const MEMBRANE_MIN_ENCLOSED_AREA := 500.0
const MEMBRANE_CLOSE_ENERGY_RATIO := 0.15
const MEMBRANE_CLOSE_COST_RATIO := 0.03
const MEMBRANE_SHELL_BAND := 14.0
const MEMBRANE_CAPTURE_PAD := 4.0
## Free lipid particles feel a mild, long-range cohesion toward other free
## lipid components and toward existing cell membranes. This lets chains and
## single lipids find each other, attach to a membrane and close a ring.
const MEMBRANE_COHESION_RANGE := 180.0
const MEMBRANE_COHESION_ACCEL := 34.0
## Free chain ends / lone lipids are pulled extra strongly toward other
## free endpoints, helping short chains concatenate instead of merely
## bumping side-by-side forever.
const MEMBRANE_COHESION_ENDPOINT_FACTOR := 2.0
## v0.18: open lipid chains are flexible. Their two free endpoints attract
## each other while within this range, so the chain curves closed under the
## same cohesion that joins lipid components. Closed cells are not forced onto
## a common circle: their membrane stays a flexible polygon of lipid particles.
const MEMBRANE_CHAIN_CLOSE_RANGE := 150.0
## Distance from a non-lipid unit's centre to a cell membrane edge at which
## it may pass through the membrane (the membrane is permeable to other kinds).
## v0.19: lipid <-> non-lipid pairs interact weakly so motes and other
## particles can slip through lipid clusters and cell membranes instead of
## being repelled away by a wall of lipid shells.
const LIPID_NONLIPID_FORCE_SCALE := 0.0
const MEMBRANE_PERMEATION_MARGIN := 40.0
## v0.20: a non-lipid unit that enters or becomes enclosed by a cell gets a
## short grace period before it may actively exit again. Inside a cell the
## membrane softly contains it: slow outward Brownian drift cannot leak out
## through the polygon; exiting requires sustained outward speed and reaching
## the edge after the grace period. Outside, a cooldown prevents instant
## recapture after an exit.
const MEMBRANE_ENTRY_COOLDOWN := 1.2
const MEMBRANE_EXIT_COOLDOWN := 0.6
const MEMBRANE_ENTRY_INSET := 12.0
const MEMBRANE_ENTRY_SPEED := 18.0
const MEMBRANE_EXIT_CLEARANCE := 8.0
## A unit already inside a cell needs at least this speed toward the edge to
## be pushed out through the membrane, so gentle Brownian motion does not eject
## newly entered units on the next step.
const MEMBRANE_EXIT_SPEED := 110.0
const COLOR_MEMBRANE_CHAIN := Color("b8f4ff")


# --- v0.22 Cell energy pool and selective permeability ----------------------
## A cell's shared energy pool scales with its number of lipid shells.
const CELL_ENERGY_CAPACITY_PER_SHELL := 24.0
## Fraction of a shell's absorbed light gain diverted into the cell pool.
const CELL_ENERGY_REDIRECT_SHARE := 0.15
## Exponential decay rate of the shared pool (per second).
const CELL_ENERGY_POOL_DECAY := 0.015
## Per-second share of a low-energy member's capacity supplied from the pool.
const CELL_ENERGY_POOL_SHARE_RATE := 0.35
## Members below this energy ratio can draw from the cell pool.
const CELL_POOL_LOW_RATIO := 0.25
## Extra absorption multiplier for non-lipid units inside a cell.
const CELL_INTERIOR_ABSORB_BONUS := 1.20
## Per-kind membrane permeability scale (indexed by Kind). MOTE is the
## neutral 1.0 baseline; LIPID is handled separately as the membrane itself.
const KIND_MEMBRANE_PERMEABILITY := [1.0, 0.85, 0.6, 1.15, 0.45, 0.0]
## Active-transport energy cost charged to the cell pool per crossing.
const KIND_MEMBRANE_TRANSPORT_COST := [0.0, 1.5, 4.0, 0.0, 7.0, 0.0]
## v0.24 particle-conserving cell division.
## A dividing cell needs at least this many lipid shells (two daughters keep
## at least MEMBRANE_RING_MIN_NODES = 5 each), this much non-lipid cargo, an
## age in seconds above this, and enough energy pool fraction to pay for it.
const CELL_DIVISION_MIN_SHELLS := 10
const CELL_DIVISION_MIN_CARGO := 2
const CELL_DIVISION_MIN_AGE := 6.0
const CELL_DIVISION_ENERGY_RATIO := 0.15
const CELL_DIVISION_COOLDOWN := 12.0
const CELL_DIVISION_COST_RATIO := 0.10
## Gap (px) between the two daughter rings immediately after splitting.
const CELL_DIVISION_SEPARATION := 36.0
## Rest centre spacing between adjacent lipids on a daughter ring.
const CELL_RING_SPACING := 24.0


# --- v0.25 Cell recognition, selective fusion, engulfment & chemotaxis ------
## Every cell inherits one of this many surface markers (A..D). Cells with the
## same marker fuse; cells with different markers only merge when a much larger
## cell engulfs a smaller one.
const CELL_MARKER_COUNT := 4
const CELL_MARKER_NAMES := ["A", "B", "C", "D"]
const COLOR_CELL_MARKERS := [Color("67e8c5"), Color("f4b860"), Color("b39df7"), Color("f07c8a")]
## Radius (px) inside which cell centres sense each other's surface markers.
const CELL_RECOGNITION_RANGE := 150.0
## Acceleration towards a same-marker neighbour / away from a different-marker
## neighbour (scaled linearly down to the edge of recognition range).
const CELL_RECOGNITION_ACCEL := 16.0
const CELL_REJECTION_ACCEL := 24.0
## An engulfing cell needs at least this many shells and this size ratio over
## the smaller cell; after engulfment it cannot fuse or divide briefly.
const CELL_ENGULF_SIZE_RATIO := 1.75
const CELL_ENGULF_MIN_SHELLS := 8
const CELL_ENGULF_COOLDOWN := 4.0
## Shared acceleration towards the local nutrient gradient, scaled by the UI
## taxis strength (0 disables cell chemotaxis).
const CELL_CHEMOTAXIS_ACCEL := 8.0


# --- v0.26 multicellular colonies and division of labor ----------------------
## Clonal cells (same cell lineage_id and marker) within this centre distance
## adhere into a colony instead of fusing back together. Two unrelated cells
## with the same marker still fuse; a colony needs >= 2 cells.
const CELL_COLONY_RANGE := 180.0
## Per-second fraction of the smaller cell capacity that a richer colony cell
## may transfer to a poorer one (total colony pool energy stays conserved).
const CELL_COLONY_ENERGY_SHARE_RATE := 0.20
## Extra pheromone emission per second released at each member cell centre of
## a colony (cooperative signalling, gated by signal_enabled).
const CELL_COLONY_SIGNAL_EMISSION := 0.04
## Environment-driven phenotype roles, refreshed every interval and inherited
## by daughters: 0 absorber, 1 mover, 2 protector.
const CELL_ROLE_ABSORBER := 0
const CELL_ROLE_MOVER := 1
const CELL_ROLE_PROTECTOR := 2
const CELL_ROLE_COUNT := 3
const CELL_ROLE_UPDATE_INTERVAL := 2.0
const CELL_ROLE_SIGNAL_THRESHOLD := 0.15
const CELL_ROLE_GRADIENT_THRESHOLD := 0.03
const CELL_ROLE_LOW_RESOURCE := 0.35
const CELL_ROLE_CROWD_RADIUS := 90.0
const CELL_ROLE_CROWD_COUNT := 3
## Absorber members gain +25% light uptake; mover cells get 1.5x cell
## chemotaxis; protector cells halve pool decay and resist engulfment by 1.25x.
const CELL_ROLE_ABSORBER_UPTAKE_SCALE := 1.25
const CELL_ROLE_MOVER_TAXIS_SCALE := 1.5
const CELL_ROLE_PROTECTOR_DECAY_SCALE := 0.5
const CELL_ROLE_PROTECTOR_ENGULF_RESIST := 1.25
const COLOR_CELL_ROLES := [Color("7dd3fc"), Color("fbbf24"), Color("c084fc")]


# --- v0.27 cell lifecycle, membrane rupture and ecological recycling ---------
## A newly closed cell (and each daughter) starts with full health (1.0). Health
## declines at 1 / CELL_LIFESPAN per second; at 0 the membrane ruptures.
const CELL_LIFESPAN := 60.0
const CELL_LIFECYCLE_DEFAULT := true
## Protector role slows its own aging; any cell in a colony containing a
## protector ages slower too. A well-filled cell pool also slows aging.
const CELL_PROTECTOR_AGING_SCALE := 0.5
const CELL_COLONY_PROTECTOR_AGING_SCALE := 0.75
const CELL_ENERGY_RESERVE_RATIO := 0.5
const CELL_ENERGY_RESERVE_AGING_SCALE := 0.8
## Starving cells (pool ratio below CELL_POOL_LOW_RATIO) age faster.
const CELL_STARVATION_AGING_SCALE := 1.5
## Fraction of a dying cell's shared pool energy recycled into free nutrient
## at the cell centre (energy / NUTRIENT_ENERGY_PER_CELL nutrient units).
const CELL_DEATH_RECYCLE_FRACTION := 0.5
## Daughter cells inherit max(parent health, this floor).
const CELL_DAUGHTER_HEALTH_FLOOR := 0.5
## Permeation grace given to units released by a rupturing membrane.
const CELL_DEATH_RELEASE_GRACE := 0.8
const CTRL_INSPECT_TOOL_TIP := "开启后左键点击细胞查看膜粒、内腔单元、能量池与年龄；再点一次关闭"
