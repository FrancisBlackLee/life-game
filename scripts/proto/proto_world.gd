extends RefCounted
## Proto-Life simulation core.
##
## A continuous 2D petri dish of units that have a shape (kind), a state, an
## energy store and a velocity. Each kind has its own physical, energetic and
## environmental traits. Pairs interact through a symmetric Lennard-Jones
## potential whose equilibrium distance is the sum of the two radii, and all
## units live in a water-like continuous medium field (mass, velocity, pressure,
## free volume). Units exchange energy on contact at a pair-specific rate and
## cycle through four states as their energy rises and falls under light,
## metabolism and leakage. The core has no rendering dependency; all
## randomness comes from seeded RNGs (colony seeding, division mutation,
## Brownian motion), so a seeded run is fully deterministic.

const ProtoConfig := preload("res://scripts/proto/proto_config.gd")


class Unit:
	var id: int = 0
	var kind: int = ProtoConfig.Kind.MOTE
	var state: int = ProtoConfig.State.REST
	var energy: float = 0.0
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var heading: float = 0.0
	## Angular velocity in rad/s (v0.7.1 rotational DOF).
	var ang_vel: float = 0.0
	var state_timer: float = 0.0
	# Cached kind attributes so hot loops do not touch the config arrays.
	var radius: float = 0.0
	var mass: float = 1.0
	## 1 / sqrt(mass), cached for the Brownian velocity kick (v0.9).
	var thermal_scale: float = 1.0
	## Moment of inertia of a uniform disc: 0.5 * mass * radius^2.
	var inertia: float = 0.0
	var capacity: float = 1.0
	var speed_scale: float = 1.0
	var kind_metabolism: float = 1.0
	var absorb_scale: float = 1.0
	var nutrient_use_kind_scale: float = 1.0
	var nutrient_exponent: float = 1.0
	var death_return_scale: float = 1.0
	var lifespan_scale: float = 1.0
	var division_scale: float = 1.0
	# Genetics and lifecycle.
	var genes: PackedFloat32Array = PackedFloat32Array()
	var age: float = 0.0
	var generation: int = 0
	var lineage_id: int = 0
	var parent_id: int = 0
	var division_cooldown: float = 0.0
	var conjugation_cooldown: float = 0.0
	# v0.6 nutrient molecules: undigested complex molecules in the gut and
	# monomer waste waiting to be excreted (one channel per Kind).
	var gut: PackedFloat32Array = PackedFloat32Array()
	var waste: PackedFloat32Array = PackedFloat32Array()
	var aggregate_size: int = 1
	var aggregate_key: int = -1
	# v0.13 persistent multicellular colony identity and continuous age.
	var colony_id: int = 0
	var colony_age: float = 0.0
	# v0.14 mobile vesicle membership (0 = free).
	var vesicle_id: int = 0
	# v0.20 membrane capture/retention timers for non-lipid units.
	var membrane_entry_grace: float = 0.0
	var membrane_exit_grace: float = 0.0


## v0.14 mobile membrane sac. Its cell mask is rasterized into membrane_inside
## together with the static painted membrane mask.
## v0.18: a cell is a closed, flexible polygon of ordered lipid particles.
## center/radius are derived bounds for rendering, stats and snapshots; the
## true shape is always the polygon through shell_ids positions.
class Vesicle extends RefCounted:
	var id: int = 0
	var center: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var colony_id: int = 0
	var age: float = 0.0
	var members: PackedInt32Array = PackedInt32Array()
	var shell_ids: PackedInt32Array = PackedInt32Array()
	# v0.22: shared energy pool, capacity and cached interior cargo count.
	var energy_pool: float = 0.0
	var energy_capacity: float = 0.0
	var cargo_count: int = 0
	# v0.24 cell division lineage.
	var lineage_id: int = 0
	var parent_cell_id: int = 0
	var generation: int = 0
	var division_cooldown: float = 0.0
	# v0.25 surface recognition marker (0 .. CELL_MARKER_COUNT - 1).
	var marker: int = 0
	# v0.26 clonal colony membership and environment-driven phenotype role.
	var cell_colony_id: int = 0
	var cell_colony_age: float = 0.0
	var role: int = ProtoConfig.CELL_ROLE_ABSORBER
	var role_timer: float = 0.0
	var health: float = 1.0


var width: float = ProtoConfig.WORLD_WIDTH
var height: float = ProtoConfig.WORLD_HEIGHT
var wrap: bool = false
var rng := RandomNumberGenerator.new()
## Separate RNG for thermal (Brownian) velocity kicks so the colony/division
## RNG stream is untouched; seeded deterministically in _init/seed_random/clear.
var brownian_rng := RandomNumberGenerator.new()
## False disables thermal velocity noise (deterministic physics tests).
var brownian_enabled: bool = true
## v0.19: multiplier for the extra shared Brownian drift/tumbling kick given to
## aggregates of two or more touching units. Set to 0 to disable while keeping
## the same RNG stream (used by deterministic comparisons).
var brownian_collective_boost: float = ProtoConfig.BROWNIAN_AGGREGATE_BOOST
## v0.10: chemical signal field. False disables emission, transport and all
## signal steering/quorum responses (deterministic legacy tests).
var signal_enabled: bool = true
var units: Array = []

# Tunable rules (driven by the UI sliders; defaults come from the config).
var light: float = ProtoConfig.DEFAULT_LIGHT
var force_strength: float = ProtoConfig.DEFAULT_FORCE_STRENGTH
var effect_range: float = ProtoConfig.DEFAULT_EFFECT_RANGE
var exchange_rate: float = ProtoConfig.DEFAULT_EXCHANGE_RATE
var metabolism_scale: float = ProtoConfig.DEFAULT_METABOLISM_SCALE
var nutrient_regrow_rate: float = ProtoConfig.NUTRIENT_REGROW_DEFAULT
var nutrient_use_scale: float = ProtoConfig.NUTRIENT_USE_DEFAULT
var medium_drag: float = ProtoConfig.MEDIUM_DRAG_DEFAULT
var medium_stiffness: float = ProtoConfig.MEDIUM_STIFFNESS_DEFAULT
var nutrient_diffusion: float = ProtoConfig.NUTRIENT_DIFFUSION_DEFAULT
var membrane_permeability: float = ProtoConfig.MEMBRANE_PERMEABILITY_DEFAULT
var taxis_strength: float = ProtoConfig.TAXIS_STRENGTH_DEFAULT
var signal_diffusion: float = ProtoConfig.SIGNAL_DIFFUSION_DEFAULT
var signal_decay: float = ProtoConfig.SIGNAL_DECAY_DEFAULT
var signal_sensitivity: float = ProtoConfig.SIGNAL_SENSITIVITY_DEFAULT
## v0.13: light-driven complex molecule renewal (off for legacy deterministic tests).
var complex_regrowth_enabled: bool = true
var complex_regrow_rate: float = ProtoConfig.COMPLEX_REGROW_DEFAULT

# Statistics.
var time: float = 0.0
var step_count: int = 0
var state_counts: Array = [0, 0, 0, 0]
var active_count: int = 0
var births: int = 0
var deaths: int = 0
var conjugations: int = 0
var max_generation: int = 0
var living_lineages: int = 0
var mean_genes: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var dominant_lineage_id: int = 0
var dominant_lineage_count: int = 0
var dominant_lineage_mean_generation: float = 0.0
var dominant_lineage_mean_genes: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var evolved_count: int = 0
var uptake_total: float = 0.0
var digest_total: float = 0.0
var excrete_total: float = 0.0
var aggregate_count: int = 0
var aggregated_units: int = 0
var compartment_count: int = 0
var enclosed_units: int = 0
var membrane_cell_count: int = 0
var quorum_units: int = 0
var mature_colonies: int = 0
var mature_units: int = 0
var max_colony_age: float = 0.0
# v0.22 cell statistics.
var cell_energy_total: float = 0.0
var cell_cargo_units: int = 0
var cell_qualified_count: int = 0
var largest_cell_shells: int = 0
var largest_cell_cargo: int = 0
## v0.24 cumulative cell-division stats and current highest cell generation.
var cell_divisions: int = 0
var cell_max_generation: int = 0
## v0.25 cumulative cell fusion and engulfment events.
var cell_fusions: int = 0
var cell_engulfments: int = 0
## v0.26 clonal colony statistics and cumulative shared pool energy.
var cell_colony_count: int = 0
var largest_cell_colony: int = 0
var cell_colony_qualified_count: int = 0
var cell_colony_energy_shared: float = 0.0
## v0.27 cumulative natural cell deaths, energy recycled into nutrients, and
## oldest living cell age.
var cell_deaths: int = 0
var cell_recycled_energy: float = 0.0
var cell_max_age: float = 0.0

# Environment: nutrient field on a coarse grid (values in [0, 1]).
## nutrient = dissolved free monomers (total). complex_nutrient = larger
## molecules built from the same five monomer channels.
var nutrient := PackedFloat32Array()
var complex_nutrient := PackedFloat32Array()
var free_parts := PackedFloat32Array()
var complex_parts := PackedFloat32Array()
var _consumption := PackedFloat32Array()

# Medium field on the same 32x20 grid as nutrient.
var medium_mass := PackedFloat32Array()
var medium_velocity := PackedVector2Array()
var solid_fraction := PackedFloat32Array()
var free_volume := PackedFloat32Array()
var medium_density := PackedFloat32Array()
var medium_pressure := PackedFloat32Array()
var _pressure_accel := PackedVector2Array()
var _solid_dirty := true

# v0.7 cell membranes: each coarse grid cell is inside (1) or outside (0)
# a membrane-enclosed compartment. Boundaries between the two sides are
# impermeable walls; adjacent inside cells form one compartment.
var membrane_inside := PackedByteArray()
## v0.14 static membranes painted by the player. membrane_inside is the union
## of this mask and the rasterized polygons of all mobile cell membranes.
var painted_membrane_inside := PackedByteArray()
var vesicles_enabled: bool = ProtoConfig.VESICLES_ENABLED_DEFAULT
## v0.25 cell-cell recognition, selective fusion/engulfment and chemotaxis.
## Disabled by legacy deterministic physics tests so they keep their original
## behavior; ordinary runs use it enabled.
var cell_interactions_enabled: bool = true
## v0.27 cell lifecycle: cells age, lose health and rupture when health hits 0.
## Disabling freezes health (no natural cell death); legacy tests turn it off.
var cell_lifecycle_enabled: bool = ProtoConfig.CELL_LIFECYCLE_DEFAULT
var vesicles: Array = []
var vesicle_count: int = 0
var vesicled_units: int = 0
var _next_vesicle_id: int = 1
## v0.26 persistent clonal cell-colony ids and ages.
var _next_cell_colony_id: int = 1
var _cell_colony_ages: Dictionary = {}
## v0.15: open lipid chains and ring-closing timers.
var open_chain_count: int = 0
var membrane_links: Array = []
var _ring_timers: Dictionary = {}

# v0.10 chemical signal field on the same 32x20 grid as nutrient/medium.
var signal_field := PackedFloat32Array()

# Goals: Petri dish challenge or Oasis challenge.
var goal_mode: int = ProtoConfig.GoalMode.PETRI_DISH
var goal_state: int = ProtoConfig.Goal.IN_PROGRESS
var goal_timer: float = 0.0
var dormant_timer: float = 0.0
## Active (ACTIVE + CHARGED) unit counts per quadrant: TL, TR, BL, BR.
var quadrant_active: Array = [0, 0, 0, 0]

var _next_id: int = 1
## v0.13 persistent colony ids and ages. Colony ids are monotonic within a run.
var _next_colony_id: int = 1
var _colony_ages: Dictionary = {}
## v0.12 multithreading: WorkerThreadPool acceleration. 0 workers means auto.
var threads_enabled: bool = ProtoConfig.THREADING_ENABLED_DEFAULT
var worker_count: int = ProtoConfig.THREADING_DEFAULT_WORKERS
var _pair_well_flat: PackedFloat32Array = PackedFloat32Array()
var _kind_radius_flat: PackedFloat32Array = PackedFloat32Array()
## v0.16: optional C++ GDExtension acceleration. When the extension is present
## and native_enabled is true, hot numeric kernels run natively; otherwise the
## GDScript reference path runs unchanged. Both paths follow the same rules.
var native_available: bool = false
var native_enabled: bool = true
var _native: RefCounted = null
## v0.17: when true, unit count is conserved during simulation (no division
## and no natural death). Manual painting/clear/random are unaffected.
var particle_conservation: bool = ProtoConfig.PARTICLE_CONSERVATION_DEFAULT


func _init(enabled_brownian: bool = true, enabled_signal: bool = true, enabled_complex_regrowth: bool = true, enabled_vesicles: bool = true, enabled_conservation: bool = true) -> void:
	brownian_enabled = enabled_brownian
	signal_enabled = enabled_signal
	complex_regrowth_enabled = enabled_complex_regrowth
	vesicles_enabled = enabled_vesicles
	particle_conservation = enabled_conservation
	brownian_rng.seed = ProtoConfig.BROWNIAN_DEFAULT_SEED
	reset_nutrient()
	reset_medium()
	reset_vesicles()
	reset_membranes()
	reset_signal()
	native_available = ClassDB.class_exists("ProtoNative")
	if native_available:
		_native = ClassDB.instantiate("ProtoNative")


func set_threading(enabled: bool, count: int = 0) -> void:
	threads_enabled = enabled
	worker_count = maxi(0, count)


func effective_worker_count() -> int:
	if not threads_enabled:
		return 1
	var count := worker_count
	if count <= 0:
		count = mini(OS.get_processor_count() - 1, ProtoConfig.AUTO_WORKERS)
	return clampi(count, 1, ProtoConfig.MAX_WORKERS)


func _warm_parallel_cache() -> void:
	if not _pair_well_flat.is_empty():
		return
	for a in ProtoConfig.KIND_COUNT:
		for b in ProtoConfig.KIND_COUNT:
			_pair_well_flat.append(float(ProtoConfig.PAIR_WELL_MATRIX[a][b]))
	_kind_radius_flat = PackedFloat32Array(ProtoConfig.KIND_RADIUS)


# --- Units and seeding -----------------------------------------------------

func unit_count() -> int:
	return units.size()


func is_full() -> bool:
	return units.size() >= ProtoConfig.MAX_UNITS


## Places a unit at a world position. Returns null when the unit cap is
## reached. Position is clamped so the body stays inside the dish.
func spawn_unit(kind: int, pos: Vector2, energy_ratio: float = ProtoConfig.PLANT_ENERGY, state: int = ProtoConfig.State.REST, heading: float = 0.0, genes: PackedFloat32Array = PackedFloat32Array(), ang_vel: float = 0.0) -> Unit:
	if is_full():
		return null
	kind = clampi(kind, 0, ProtoConfig.KIND_COUNT - 1)
	state = clampi(state, 0, ProtoConfig.STATE_COUNT - 1)
	var unit := Unit.new()
	unit.id = _next_id
	_next_id += 1
	unit.lineage_id = unit.id
	unit.kind = kind
	unit.state = state
	unit.radius = ProtoConfig.KIND_RADIUS[kind]
	unit.mass = ProtoConfig.KIND_MASS[kind]
	unit.thermal_scale = 1.0 / sqrt(unit.mass)
	unit.inertia = 0.5 * unit.mass * unit.radius * unit.radius
	unit.capacity = ProtoConfig.KIND_CAPACITY[kind]
	unit.speed_scale = ProtoConfig.KIND_SPEED_SCALE[kind]
	unit.kind_metabolism = ProtoConfig.KIND_METABOLISM_SCALE[kind]
	unit.absorb_scale = ProtoConfig.KIND_ABSORB_SCALE[kind]
	unit.nutrient_use_kind_scale = ProtoConfig.KIND_NUTRIENT_USE_SCALE[kind]
	unit.nutrient_exponent = ProtoConfig.KIND_NUTRIENT_EXPONENT[kind]
	unit.death_return_scale = ProtoConfig.KIND_DEATH_RETURN_SCALE[kind]
	unit.lifespan_scale = ProtoConfig.KIND_LIFESPAN_SCALE[kind]
	unit.division_scale = ProtoConfig.KIND_DIVISION_COOLDOWN_SCALE[kind]
	if genes.size() == ProtoConfig.GENE_COUNT:
		unit.genes = PackedFloat32Array(genes)
	else:
		unit.genes = PackedFloat32Array([ProtoConfig.GENE_DEFAULT, ProtoConfig.GENE_DEFAULT, ProtoConfig.GENE_DEFAULT, ProtoConfig.GENE_DEFAULT])
	for g in ProtoConfig.GENE_COUNT:
		unit.genes[g] = clampf(unit.genes[g], ProtoConfig.GENE_MIN, ProtoConfig.GENE_MAX)
	unit.energy = clampf(energy_ratio, 0.0, 1.0) * unit.capacity
	unit.gut.resize(ProtoConfig.MOLECULE_COUNT)
	unit.gut.fill(0.0)
	unit.waste.resize(ProtoConfig.MOLECULE_COUNT)
	unit.waste.fill(0.0)
	if wrap:
		unit.pos = Vector2(fposmod(pos.x, width), fposmod(pos.y, height))
	else:
		unit.pos = Vector2(
			clampf(pos.x, unit.radius, width - unit.radius),
			clampf(pos.y, unit.radius, height - unit.radius)
		)
	unit.heading = wrapf(heading, -PI, PI)
	unit.ang_vel = ang_vel
	units.append(unit)
	_solid_dirty = true
	_recount()
	return unit


## Replaces the dish with [param count] randomly placed units mixed across
## all kinds. Only uses the world's seeded RNG, so the same seed and count
## always produce the same starting colony.
func seed_random(seed_value: int, count: int = ProtoConfig.SEED_UNIT_COUNT) -> void:
	units.clear()
	_next_id = 1
	rng.seed = seed_value
	brownian_rng.seed = (seed_value * 1103515245 + 12345) & 0x7fffffff
	reset_goal()
	reset_nutrient()
	_fill_complex_uniform(ProtoConfig.COMPLEX_INITIAL_RANDOM)
	reset_medium()
	reset_vesicles()
	reset_membranes()
	reset_signal()
	reset_evolution_stats()
	count = clampi(count, 0, ProtoConfig.MAX_UNITS)
	for _i in count:
		var kind := rng.randi_range(0, ProtoConfig.KIND_COUNT - 1)
		var ratio := rng.randf_range(ProtoConfig.SEED_MIN_ENERGY, ProtoConfig.SEED_MAX_ENERGY)
		var r: float = ProtoConfig.KIND_RADIUS[kind]
		var pos := Vector2(
			rng.randf_range(r, width - r),
			rng.randf_range(r, height - r)
		)
		var heading := 0.0
		var ang_vel := 0.0
		if kind == ProtoConfig.Kind.ROD:
			heading = rng.randf_range(-PI, PI)
		else:
			# Deterministic hash (no extra rng draws) so the seeded RNG stream,
			# and therefore all translational/energy results, stay unchanged.
			var uid := _next_id
			heading = lerpf(-PI, PI, _seed_hash(seed_value, uid, 1))
			ang_vel = lerpf(-ProtoConfig.SPIN_SEED_MAX, ProtoConfig.SPIN_SEED_MAX, _seed_hash(seed_value, uid, 2)) * ProtoConfig.KIND_SPIN_SCALE[kind]
		var genes := _random_seed_genes()
		spawn_unit(kind, pos, ratio, ProtoConfig.State.REST, heading, genes, ang_vel)
	_recount()


## Deterministic [0, 1] hash of a seed, a unit id and a salt (no RNG draws).
func _seed_hash(seed_value: int, unit_id: int, salt: int) -> float:
	var h: int = (seed_value * 374761393 + unit_id * 668265263 + salt * 2147483647) & 0x7fffffff
	h = (h ^ (h >> 13)) * 1274126177
	h = h & 0x7fffffff
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0


## Removes every unit whose centre lies within [param radius] of [param center].
func remove_units_within(center: Vector2, radius: float) -> int:
	var removed := 0
	for i in range(units.size() - 1, -1, -1):
		var unit: Unit = units[i]
		if _delta(center, unit.pos).length() <= radius:
			units.remove_at(i)
			removed += 1
	if removed > 0:
		_solid_dirty = true
		_recount()
	return removed


func clear() -> void:
	units.clear()
	_next_id = 1
	brownian_rng.seed = ProtoConfig.BROWNIAN_DEFAULT_SEED
	reset_goal()
	reset_nutrient()
	reset_medium()
	reset_vesicles()
	reset_membranes()
	reset_signal()
	reset_evolution_stats()
	_recount()


func reset_goal() -> void:
	goal_state = ProtoConfig.Goal.IN_PROGRESS
	goal_timer = 0.0
	dormant_timer = 0.0
	time = 0.0
	step_count = 0


func reset_evolution_stats() -> void:
	births = 0
	deaths = 0
	conjugations = 0
	max_generation = 0
	living_lineages = 0
	mean_genes = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	dominant_lineage_id = 0
	dominant_lineage_count = 0
	dominant_lineage_mean_generation = 0.0
	dominant_lineage_mean_genes = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	evolved_count = 0
	uptake_total = 0.0
	digest_total = 0.0
	excrete_total = 0.0
	aggregate_count = 0
	aggregated_units = 0
	quorum_units = 0
	mature_colonies = 0
	mature_units = 0
	max_colony_age = 0.0
	_next_colony_id = 1
	_colony_ages = {}
	cell_divisions = 0
	cell_max_generation = 0
	cell_fusions = 0
	cell_engulfments = 0
	cell_colony_count = 0
	largest_cell_colony = 0
	cell_colony_qualified_count = 0
	cell_colony_energy_shared = 0.0
	_next_cell_colony_id = 1
	_cell_colony_ages = {}
	cell_deaths = 0
	cell_recycled_energy = 0.0
	cell_max_age = 0.0


## Switches the active goal mode. Resets goal state and timers but keeps
## units, time, step count and the nutrient field untouched.
func set_goal_mode(mode: int) -> void:
	goal_mode = clampi(mode, ProtoConfig.GoalMode.PETRI_DISH, ProtoConfig.GoalMode.ECOLOGY)
	goal_state = ProtoConfig.Goal.IN_PROGRESS
	goal_timer = 0.0
	dormant_timer = 0.0


func set_wrap(enabled: bool) -> void:
	wrap = enabled
	if not membrane_inside.is_empty():
		_refresh_membranes()



# --- Cell membranes (v0.7) --------------------------------------------------

## Clears all membrane cells and compartment statistics.
func reset_membranes() -> void:
	var total := ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	membrane_inside.resize(total)
	membrane_inside.fill(0)
	painted_membrane_inside.resize(total)
	painted_membrane_inside.fill(0)
	membrane_cell_count = 0
	compartment_count = 0
	enclosed_units = 0


## Clears all mobile vesicles and releases their members.
func reset_vesicles() -> void:
	vesicles.clear()
	_next_vesicle_id = 1
	vesicle_count = 0
	vesicled_units = 0
	cell_energy_total = 0.0
	cell_cargo_units = 0
	cell_qualified_count = 0
	largest_cell_shells = 0
	largest_cell_cargo = 0
	cell_divisions = 0
	cell_max_generation = 0
	cell_fusions = 0
	cell_engulfments = 0
	cell_colony_count = 0
	largest_cell_colony = 0
	cell_colony_qualified_count = 0
	cell_colony_energy_shared = 0.0
	_next_cell_colony_id = 1
	_cell_colony_ages = {}
	cell_deaths = 0
	cell_recycled_energy = 0.0
	cell_max_age = 0.0
	open_chain_count = 0
	membrane_links.clear()
	_ring_timers.clear()
	for unit in units:
		unit.vesicle_id = 0
		unit.membrane_entry_grace = 0.0
		unit.membrane_exit_grace = 0.0


## Returns true when [param pos] lies inside a membrane-enclosed region.
func inside_membrane_at(pos: Vector2) -> bool:
	if membrane_inside.is_empty():
		return false
	return membrane_inside[cell_index_at(pos)] != 0


func membrane_at(pos: Vector2) -> bool:
	return inside_membrane_at(pos)


## Marks/unmarks every membrane cell whose centre is within [param radius] of
## [param center]. Returns how many cells changed. Adjacent inside cells form
## one closed compartment; the boundary between inside and outside is the
## membrane wall.
func paint_membrane(center: Vector2, radius: float, add: bool) -> int:
	var total := ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	if painted_membrane_inside.size() != total:
		painted_membrane_inside.resize(total)
		painted_membrane_inside.fill(0)
	if membrane_inside.size() != total:
		membrane_inside.resize(total)
		membrane_inside.fill(0)
	_compose_membrane_mask()
	var old_mask := membrane_inside.duplicate()
	var cell_w := width / float(ProtoConfig.ENV_COLS)
	var cell_h := height / float(ProtoConfig.ENV_ROWS)
	var value := 1 if add else 0
	for row in ProtoConfig.ENV_ROWS:
		for col in ProtoConfig.ENV_COLS:
			var cell_center := Vector2((col + 0.5) * cell_w, (row + 0.5) * cell_h)
			if _delta(center, cell_center).length() <= radius:
				painted_membrane_inside[row * ProtoConfig.ENV_COLS + col] = value
	if not add and vesicles_enabled and not vesicles.is_empty():
		var kept: Array = []
		for v in vesicles:
			if _delta(center, v.center).length() <= radius + v.radius:
				for unit in units:
					if unit.vesicle_id == v.id:
						unit.vesicle_id = 0
			else:
				kept.append(v)
		vesicles = kept
	_refresh_membranes()
	var changed := 0
	for i in total:
		if old_mask[i] != membrane_inside[i]:
			changed += 1
	_recount()
	return changed


func _refresh_membranes() -> void:
	var cols := ProtoConfig.ENV_COLS
	var rows := ProtoConfig.ENV_ROWS
	var total := cols * rows
	if membrane_inside.size() != total:
		membrane_inside.resize(total)
		membrane_inside.fill(0)
	_compose_membrane_mask()
	var count := 0
	for i in total:
		if membrane_inside[i] != 0:
			count += 1
	membrane_cell_count = count
	compartment_count = 0
	if count == 0:
		return
	var visited := PackedByteArray()
	visited.resize(total)
	visited.fill(0)
	var stack: Array = []
	for i in total:
		if membrane_inside[i] == 0 or visited[i] != 0:
			continue
		compartment_count += 1
		visited[i] = 1
		stack.append(i)
		while not stack.is_empty():
			var cur: int = stack.pop_back()
			var c := cur % cols
			var r := int(cur / cols)
			for d in 4:
				var nc := c
				var nr := r
				match d:
					0:
						nc -= 1
					1:
						nc += 1
					2:
						nr -= 1
					3:
						nr += 1
				if wrap:
					nc = posmod(nc, cols)
					nr = posmod(nr, rows)
				elif nc < 0 or nc >= cols or nr < 0 or nr >= rows:
					continue
				var ni := nr * cols + nc
				if membrane_inside[ni] != 0 and visited[ni] == 0:
					visited[ni] = 1
					stack.append(ni)


## Rebuilds the combined mask = painted static cells + mobile cell membranes.
## v0.18: a cell membrane is the flexible polygon through its ordered lipid
## shell particles. Its mask is filled with a point-in-polygon test instead of
## a fixed circle, and shell particles are marked as membrane too.
func _compose_membrane_mask() -> void:
	var cols := ProtoConfig.ENV_COLS
	var rows := ProtoConfig.ENV_ROWS
	var total := cols * rows
	if painted_membrane_inside.size() != total:
		painted_membrane_inside.resize(total)
		painted_membrane_inside.fill(0)
	if membrane_inside.size() != total:
		membrane_inside.resize(total)
		membrane_inside.fill(0)
	for i in total:
		membrane_inside[i] = painted_membrane_inside[i]
	if vesicles_enabled and not vesicles.is_empty():
		var by_id := _unit_map()
		var cell_w := width / float(cols)
		var cell_h := height / float(rows)
		for v in vesicles:
			var poly := _cell_polygon_local(v, by_id)
			if poly.size() < 3 or not by_id.has(v.shell_ids[0]):
				continue
			var origin: Vector2 = by_id[v.shell_ids[0]].pos
			var r0 := 0
			var r1 := rows - 1
			var c0 := 0
			var c1 := cols - 1
			if not wrap:
				var min_x := INF
				var max_x := -INF
				var min_y := INF
				var max_y := -INF
				for k in poly.size():
					var world_p: Vector2 = origin + poly[k]
					min_x = minf(min_x, world_p.x)
					max_x = maxf(max_x, world_p.x)
					min_y = minf(min_y, world_p.y)
					max_y = maxf(max_y, world_p.y)
				c0 = clampi(int(floor(min_x / cell_w)), 0, cols - 1)
				c1 = clampi(int(floor(max_x / cell_w)), 0, cols - 1)
				r0 = clampi(int(floor(min_y / cell_h)), 0, rows - 1)
				r1 = clampi(int(floor(max_y / cell_h)), 0, rows - 1)
			for row in range(r0, r1 + 1):
				for col in range(c0, c1 + 1):
					var c := Vector2((col + 0.5) * cell_w, (row + 0.5) * cell_h)
					var local_c: Vector2 = _delta(origin, c) if wrap else (c - origin)
					if _point_in_polygon(local_c, poly):
						membrane_inside[row * cols + col] = 1
			# Mark the cell centre and every shell particle as membrane cells so
			# even small polygons rasterized on the coarse 32x20 field remain
			# closed compartments and enclosed-unit statistics stay meaningful.
			membrane_inside[cell_index_at(v.center)] = 1
			for id in v.shell_ids:
				if by_id.has(id):
					membrane_inside[cell_index_at(by_id[id].pos)] = 1
		for unit in units:
			if unit.vesicle_id != 0:
				membrane_inside[cell_index_at(unit.pos)] = 1


func _unit_map() -> Dictionary:
	var by_id := {}
	for unit in units:
		by_id[unit.id] = unit
	return by_id


func _vesicle_by_id(id: int) -> Vesicle:
	for v in vesicles:
		if v.id == id:
			return v
	return null


func _union_vesicle_members(agg_parent: Array) -> void:
	if vesicles.is_empty():
		return
	var first := {}
	for i in units.size():
		var uid: int = units[i].vesicle_id
		if uid == 0:
			continue
		if first.has(uid):
			_agg_union(agg_parent, int(first[uid]), i)
		else:
			first[uid] = i


func _release_vesicle_units(vid: int) -> void:
	for unit in units:
		if unit.vesicle_id == vid:
			unit.vesicle_id = 0


func _cell_origin(v: Vesicle, by_id: Dictionary) -> Vector2:
	if v.shell_ids.is_empty():
		return Vector2.ZERO
	for id in v.shell_ids:
		if by_id.has(id):
			return by_id[id].pos
	return Vector2.ZERO


func _cell_polygon_local(v: Vesicle, by_id: Dictionary) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if v.shell_ids.is_empty():
		return pts
	var first = by_id.get(v.shell_ids[0])
	if first == null:
		return pts
	for id in v.shell_ids:
		var u = by_id.get(id)
		if u == null or u.kind != ProtoConfig.Kind.LIPID:
			return PackedVector2Array()
		pts.append(_delta(first.pos, u.pos))
	return pts


func _point_in_polygon(p: Vector2, poly: PackedVector2Array) -> bool:
	var n := poly.size()
	if n < 3:
		return false
	var inside := false
	var j := n - 1
	for i in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[j]
		if ((a.y > p.y) != (b.y > p.y)) and (p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x):
			inside = not inside
		j = i
	return inside


func _polygon_area(poly: PackedVector2Array) -> float:
	var n := poly.size()
	if n < 3:
		return 0.0
	var area := 0.0
	for i in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		area += a.x * b.y - b.x * a.y
	return absf(area) * 0.5


func _segments_intersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var ab_c := (b - a).cross(c - a)
	var ab_d := (b - a).cross(d - a)
	var cd_a := (d - c).cross(a - c)
	var cd_b := (d - c).cross(b - c)
	return (ab_c * ab_d < 0.0) and (cd_a * cd_b < 0.0)


func _polygon_is_simple(order: Array, pos: Dictionary) -> bool:
	var n := order.size()
	if n < 3:
		return false
	for i in n:
		var a: Vector2 = pos[order[i]]
		var b: Vector2 = pos[order[(i + 1) % n]]
		for j in range(i + 1, n):
			var jn := (j + 1) % n
			if j == i or j == (i + 1) % n or jn == i:
				continue
			var c: Vector2 = pos[order[j]]
			var d: Vector2 = pos[order[jn]]
			if _segments_intersect(a, b, c, d):
				return false
	return true


func _prune_vesicles() -> void:
	if vesicles.is_empty():
		for unit in units:
			if unit.vesicle_id != 0 and unit.kind != ProtoConfig.Kind.LIPID:
				unit.vesicle_id = 0
		return
	var by_id := _unit_map()
	var kept: Array = []
	for v in vesicles:
		var valid: bool = v.shell_ids.size() >= ProtoConfig.MEMBRANE_RING_MIN_NODES
		if valid:
			for id in v.shell_ids:
				var u = by_id.get(id)
				if u == null or u.kind != ProtoConfig.Kind.LIPID:
					valid = false
					break
		if valid:
			for id in v.shell_ids:
				by_id[id].vesicle_id = v.id
			kept.append(v)
		else:
			_release_vesicle_units(v.id)
	vesicles = kept
	var valid_ids := {}
	for v in vesicles:
		valid_ids[v.id] = true
	for unit in units:
		if unit.vesicle_id != 0 and not valid_ids.has(unit.vesicle_id):
			unit.vesicle_id = 0


func _link_candidate_less(a: Array, b: Array) -> bool:
	if a[0] != b[0]:
		return a[0] < b[0]
	if a[1] != b[1]:
		return a[1] < b[1]
	return a[2] < b[2]


## Adds free lipid particles to nearby existing cell membranes. A lipid may
## join a ring edge when it is within bonding reach of both adjacent shell
## particles; the cell polygon then grows organically with one more vertex.
func _grow_cells_with_free_lipids(by_id: Dictionary) -> void:
	if vesicles.is_empty():
		return
	for v in vesicles:
		if v.shell_ids.size() < ProtoConfig.MEMBRANE_RING_MIN_NODES:
			continue
		for u in units:
			if u.kind != ProtoConfig.Kind.LIPID or u.vesicle_id != 0:
				continue
			var best_edge := -1
			var best_score := INF
			var n: int = v.shell_ids.size()
			for i in n:
				var a = by_id.get(v.shell_ids[i])
				var b = by_id.get(v.shell_ids[(i + 1) % n])
				if a == null or b == null:
					continue
				var da: float = _delta(u.pos, a.pos).length()
				var db: float = _delta(u.pos, b.pos).length()
				var lim_a: float = (u.radius + a.radius + ProtoConfig.MEMBRANE_LINK_GAP) * 1.35
				var lim_b: float = (u.radius + b.radius + ProtoConfig.MEMBRANE_LINK_GAP) * 1.35
				if da <= lim_a and db <= lim_b and da + db < best_score:
					best_score = da + db
					best_edge = i
			if best_edge >= 0:
				var arr: Array = Array(v.shell_ids)
				arr.insert(best_edge + 1, u.id)
				v.shell_ids = PackedInt32Array(arr)
				u.vesicle_id = v.id


## Merges two touching cells into one larger closed membrane. The two ring
## orders are cut at edges near the contact and cross-joined; all cut choices
## are scored by the length of the two new bonds, keeping the shortest simple
## polygon. This preserves an irregular flexible shape instead of drawing a
## circle around both cells.
func _merge_cell_orders(va: Vesicle, vb: Vesicle, by_id: Dictionary) -> Array:
	var order_a: Array = Array(va.shell_ids)
	var order_b: Array = Array(vb.shell_ids)
	if order_a.size() < 3 or order_b.size() < 3:
		return []
	var origin: Vector2 = by_id[order_a[0]].pos
	var pos := {}
	for id in order_a:
		if not by_id.has(id):
			return []
		pos[id] = _delta(origin, by_id[id].pos)
	for id in order_b:
		if not by_id.has(id):
			return []
		pos[id] = _delta(origin, by_id[id].pos)
	var best: Array = []
	var best_score := INF
	var na := order_a.size()
	var nb := order_b.size()
	for ia in na:
		var path_a: Array = []
		for k in na:
			path_a.append(order_a[(ia + 1 + k) % na])
		for ib in nb:
			var b_fwd: Array = []
			for k in nb:
				b_fwd.append(order_b[(ib + 1 + k) % nb])
			for rev in [false, true]:
				var path_b: Array = b_fwd.duplicate()
				if rev:
					path_b.reverse()
				var cand: Array = path_a + path_b
				if not _polygon_is_simple(cand, pos):
					continue
				var score: float = pos[path_a[path_a.size() - 1]].distance_to(pos[path_b[0]])
				score += pos[path_b[path_b.size() - 1]].distance_to(pos[path_a[0]])
				if score < best_score - 0.0001:
					best_score = score
					best = cand
	if not best.is_empty():
		return best
	# Fallback: a deterministic angular order around the combined centroid.
	var all_ids: Array = order_a + order_b
	var centroid := Vector2.ZERO
	for id in all_ids:
		centroid += pos[id]
	centroid /= float(all_ids.size())
	all_ids.sort_custom(func(x, y):
		var ax: float = (pos[x] - centroid).angle()
		var ay: float = (pos[y] - centroid).angle()
		if is_equal_approx(ax, ay):
			return int(x) < int(y)
		return ax < ay)
	return all_ids


func _cells_touching(va: Vesicle, vb: Vesicle, by_id: Dictionary) -> bool:
	for ida in va.shell_ids:
		var ua = by_id.get(ida)
		if ua == null:
			continue
		for idb in vb.shell_ids:
			var ub = by_id.get(idb)
			if ub == null:
				continue
			if _delta(ua.pos, ub.pos).length() <= ua.radius + ub.radius + ProtoConfig.MEMBRANE_LINK_GAP:
				return true
	return false


func _absorb_merged_cell(target: Vesicle, absorbed: Vesicle, order: Array, by_id: Dictionary, engulfed: bool = false) -> void:
	var old_shells: int = target.shell_ids.size()
	var absorbed_shells: int = absorbed.shell_ids.size()
	var merged_health: float = (target.health * float(old_shells) + absorbed.health * float(absorbed_shells)) / float(maxi(1, old_shells + absorbed_shells))
	target.shell_ids = PackedInt32Array(order)
	target.energy_pool = target.energy_pool + absorbed.energy_pool
	target.energy_capacity = maxf(target.energy_capacity, absorbed.energy_capacity)
	target.cargo_count = target.cargo_count + absorbed.cargo_count
	target.age = maxf(target.age, absorbed.age)
	target.health = clampf(merged_health, 0.0, 1.0)
	target.colony_id = target.colony_id if target.colony_id == absorbed.colony_id else 0
	if target.cell_colony_id != absorbed.cell_colony_id:
		target.cell_colony_id = 0
		target.cell_colony_age = 0.0
	if engulfed:
		cell_engulfments += 1
		target.parent_cell_id = 0
		target.generation = maxi(target.generation, absorbed.generation)
		target.division_cooldown = maxf(maxf(target.division_cooldown, absorbed.division_cooldown), ProtoConfig.CELL_ENGULF_COOLDOWN)
	else:
		cell_fusions += 1
		if target.lineage_id != absorbed.lineage_id:
			target.lineage_id = 0
		target.parent_cell_id = 0
		target.generation = maxi(target.generation, absorbed.generation)
		target.division_cooldown = maxf(target.division_cooldown, absorbed.division_cooldown)
	for id in order:
		if by_id.has(id):
			by_id[id].vesicle_id = target.id
	_release_vesicle_units(absorbed.id)
	vesicles.erase(absorbed)


func _fuse_touching_cells(by_id: Dictionary) -> void:
	if vesicles.size() < 2:
		return
	var merged := true
	while merged and vesicles.size() >= 2:
		merged = false
		for i in vesicles.size():
			if merged:
				break
			for j in range(i + 1, vesicles.size()):
				var va: Vesicle = vesicles[i]
				var vb: Vesicle = vesicles[j]
				if va.division_cooldown > 0.0 or vb.division_cooldown > 0.0:
					continue
				if not _cells_touching(va, vb, by_id):
					continue
				if cell_interactions_enabled and va.marker == vb.marker and va.lineage_id > 0 and va.lineage_id == vb.lineage_id:
					# v0.26: clonal relatives stick together as a colony rather than
					# re-fusing into one cell.
					continue
				var target: Vesicle = va
				var absorbed: Vesicle = vb
				var engulfed := false
				if cell_interactions_enabled and va.marker != vb.marker:
					var n_a: int = va.shell_ids.size()
					var n_b: int = vb.shell_ids.size()
					var ratio: float = ProtoConfig.CELL_ENGULF_SIZE_RATIO
					# A protector cargo/cell resists being engulfed.
					var a_need: float = float(n_b) * ratio * (ProtoConfig.CELL_ROLE_PROTECTOR_ENGULF_RESIST if vb.role == ProtoConfig.CELL_ROLE_PROTECTOR else 1.0)
					var b_need: float = float(n_a) * ratio * (ProtoConfig.CELL_ROLE_PROTECTOR_ENGULF_RESIST if va.role == ProtoConfig.CELL_ROLE_PROTECTOR else 1.0)
					var a_can: bool = n_a >= ProtoConfig.CELL_ENGULF_MIN_SHELLS and float(n_a) >= a_need
					var b_can: bool = n_b >= ProtoConfig.CELL_ENGULF_MIN_SHELLS and float(n_b) >= b_need
					if a_can and not b_can:
						target = va
						absorbed = vb
						engulfed = true
					elif b_can and not a_can:
						target = vb
						absorbed = va
						engulfed = true
					else:
						continue
				var order := _merge_cell_orders(va, vb, by_id)
				if order.is_empty():
					continue
				_absorb_merged_cell(target, absorbed, order, by_id, engulfed)
				merged = true
				break


## v0.26: clonal relatives (same lineage and marker) close together adhere as
## a multi-cell colony. This is deliberately separated from fusion: unrelated
## cells of the same marker still fuse, while relatives keep their own membranes.
func _update_cell_colonies(dt: float) -> void:
	if not vesicles_enabled or not cell_interactions_enabled:
		for v in vesicles:
			v.cell_colony_id = 0
			v.cell_colony_age = 0.0
		_cell_colony_ages.clear()
		return
	var n: int = vesicles.size()
	var parent: Array = []
	parent.resize(n)
	for i in n:
		parent[i] = i
	var max_range: float = ProtoConfig.CELL_COLONY_RANGE
	if max_range > 0.0 and n >= 2:
		for i in n:
			var va: Vesicle = vesicles[i]
			if va.lineage_id <= 0:
				continue
			for j in range(i + 1, n):
				var vb: Vesicle = vesicles[j]
				if vb.lineage_id != va.lineage_id or vb.marker != va.marker:
					continue
				var offset := _delta(va.center, vb.center) if wrap else (vb.center - va.center)
				if offset.length() > max_range:
					continue
				var ri: int = int(parent[i])
				while int(parent[ri]) != ri:
					ri = int(parent[ri])
				var rj: int = int(parent[j])
				while int(parent[rj]) != rj:
					rj = int(parent[rj])
				if ri != rj:
					if ri < rj:
						parent[rj] = ri
					else:
						parent[ri] = rj
	var groups: Dictionary = {}
	var roots: Array = []
	for i in n:
		var root: int = i
		while int(parent[root]) != root:
			root = int(parent[root])
		if not groups.has(root):
			groups[root] = []
			roots.append(root)
		groups[root].append(i)
	roots.sort()
	var active_ids: Dictionary = {}
	for root in roots:
		var members: Array = groups[root]
		if members.size() < 2:
			for idx in members:
				vesicles[idx].cell_colony_id = 0
				vesicles[idx].cell_colony_age = 0.0
			continue
		var chosen: int = 0
		var best_age: float = 0.0
		for idx in members:
			var v: Vesicle = vesicles[idx]
			if v.cell_colony_id > 0:
				if chosen == 0 or v.cell_colony_id < chosen:
					chosen = v.cell_colony_id
					best_age = maxf(v.cell_colony_age, float(_cell_colony_ages.get(chosen, 0.0)))
		if chosen == 0:
			chosen = _next_cell_colony_id
			_next_cell_colony_id += 1
		else:
			best_age += dt
		for idx in members:
			var v: Vesicle = vesicles[idx]
			v.cell_colony_id = chosen
			v.cell_colony_age = best_age
		active_ids[chosen] = true
		_cell_colony_ages[chosen] = best_age
	for cid in _cell_colony_ages.keys():
		if not active_ids.has(cid):
			_cell_colony_ages.erase(cid)


## Environment-driven phenotype role for one cell (deterministic).
func _cell_role_for_environment(v: Vesicle) -> int:
	var idx := cell_index_at(v.center)
	var resource: float = 0.0
	if idx >= 0 and idx < nutrient.size():
		resource = nutrient[idx]
		if complex_nutrient.size() == nutrient.size():
			resource += complex_nutrient[idx]
	var grad_len: float = resource_gradient_at(v.center).length()
	var signal_value: float = 0.0
	if signal_enabled and idx >= 0 and idx < signal_field.size():
		signal_value = signal_field[idx]
	var crowd: int = 0
	for other in vesicles:
		if other.id == v.id:
			continue
		var offset: Vector2 = _delta(v.center, other.center) if wrap else (other.center - v.center)
		if offset.length() <= ProtoConfig.CELL_ROLE_CROWD_RADIUS:
			crowd += 1
	if signal_value >= ProtoConfig.CELL_ROLE_SIGNAL_THRESHOLD or crowd >= ProtoConfig.CELL_ROLE_CROWD_COUNT:
		return ProtoConfig.CELL_ROLE_PROTECTOR
	if resource <= ProtoConfig.CELL_ROLE_LOW_RESOURCE and grad_len >= ProtoConfig.CELL_ROLE_GRADIENT_THRESHOLD:
		return ProtoConfig.CELL_ROLE_MOVER
	return ProtoConfig.CELL_ROLE_ABSORBER


func _update_cell_roles(dt: float) -> void:
	if not vesicles_enabled or vesicles.is_empty():
		return
	if not cell_interactions_enabled:
		for v in vesicles:
			v.role = ProtoConfig.CELL_ROLE_ABSORBER
			v.role_timer = 0.0
		return
	for v in vesicles:
		v.role_timer += dt
		if v.role_timer >= ProtoConfig.CELL_ROLE_UPDATE_INTERVAL:
			v.role_timer = fmod(v.role_timer, maxf(0.001, ProtoConfig.CELL_ROLE_UPDATE_INTERVAL))
			v.role = _cell_role_for_environment(v)


func _update_membrane_chains(dt: float) -> void:
	var by_id := _unit_map()
	# Cells keep their ordered ring; free lipids may attach to grow a membrane.
	for v in vesicles:
		for id in v.shell_ids:
			if by_id.has(id):
				by_id[id].vesicle_id = v.id
	_grow_cells_with_free_lipids(by_id)
	var old_free := {}
	for u in units:
		if u.kind == ProtoConfig.Kind.LIPID and u.vesicle_id == 0:
			old_free[u.id] = true
	var old_adj := {}
	for link in membrane_links:
		if old_free.has(link.x) and old_free.has(link.y):
			if not old_adj.has(link.x):
				old_adj[link.x] = []
			if not old_adj.has(link.y):
				old_adj[link.y] = []
			old_adj[link.x].append(link.y)
			old_adj[link.y].append(link.x)
	var old_seen := {}
	var old_cycles: Array = []
	for start_id in old_adj.keys():
		if old_seen.has(start_id):
			continue
		var comp: Array = []
		var stack: Array = [start_id]
		old_seen[start_id] = true
		while not stack.is_empty():
			var cur: int = stack.pop_back()
			comp.append(cur)
			for nb in old_adj[cur]:
				if not old_seen.has(nb):
					old_seen[nb] = true
					stack.append(nb)
		if comp.size() < ProtoConfig.MEMBRANE_RING_MIN_NODES:
			continue
		var all_two := true
		for id in comp:
			if old_adj[id].size() != 2:
				all_two = false
				break
		if not all_two:
			continue
		for id in comp:
			for nb in old_adj[id]:
				if id < nb:
					old_cycles.append(Vector2i(id, nb))
	old_cycles.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y < b.y))
	var free_links: Array = []
	var free: Array = []
	for i in units.size():
		var u: Unit = units[i]
		if u.kind == ProtoConfig.Kind.LIPID and u.vesicle_id == 0:
			free.append(i)
	var candidates: Array = []
	for ai in free.size():
		var a: Unit = units[free[ai]]
		for bi in range(ai + 1, free.size()):
			var b: Unit = units[free[bi]]
			var d: float = _delta(a.pos, b.pos).length()
			if d <= a.radius + b.radius + ProtoConfig.MEMBRANE_LINK_GAP:
				var ida := mini(a.id, b.id)
				var idb := maxi(a.id, b.id)
				candidates.append([d, ida, idb, free[ai], free[bi]])
	candidates.sort_custom(_link_candidate_less)
	var degree := {}
	var adj := {}
	var chain_parent := {}
	var chain_size := {}
	for i in free.size():
		var id: int = units[free[i]].id
		degree[id] = 0
		adj[id] = []
		chain_parent[id] = id
		chain_size[id] = 1
	for link in old_cycles:
		if not adj.has(link.x) or not adj.has(link.y):
			continue
		degree[link.x] = int(degree[link.x]) + 1
		degree[link.y] = int(degree[link.y]) + 1
		adj[link.x].append(link.y)
		adj[link.y].append(link.x)
		free_links.append(link)
		_chain_union(chain_parent, chain_size, link.x, link.y)
	for cand in candidates:
		var ida: int = int(cand[1])
		var idb: int = int(cand[2])
		if int(degree[ida]) >= 2 or int(degree[idb]) >= 2:
			continue
		if adj[ida].has(idb):
			continue
		var root_a: int = _chain_find(chain_parent, ida)
		var root_b: int = _chain_find(chain_parent, idb)
		if root_a == root_b and int(chain_size[root_a]) < ProtoConfig.MEMBRANE_RING_MIN_NODES:
			continue
		degree[ida] = int(degree[ida]) + 1
		degree[idb] = int(degree[idb]) + 1
		adj[ida].append(idb)
		adj[idb].append(ida)
		free_links.append(Vector2i(ida, idb))
		_chain_union(chain_parent, chain_size, ida, idb)
	var visited := {}
	var cycle_keys: Array = []
	var cycle_nodes := {}
	open_chain_count = 0
	for i in free.size():
		var start_id: int = units[free[i]].id
		if visited.has(start_id):
			continue
		var comp: Array = []
		var stack: Array = [start_id]
		visited[start_id] = true
		while not stack.is_empty():
			var cur: int = stack.pop_back()
			comp.append(cur)
			for nb in adj[cur]:
				if not visited.has(nb):
					visited[nb] = true
					stack.append(nb)
		if comp.size() < 2:
			continue
		var all_deg2 := true
		for id in comp:
			if int(degree[id]) != 2:
				all_deg2 = false
				break
		if all_deg2 and comp.size() >= 3:
			comp.sort()
			var parts: PackedStringArray = []
			for id in comp:
				parts.append(str(id))
			var key := ",".join(parts)
			cycle_keys.append(key)
			cycle_nodes[key] = comp
			_ring_timers[key] = float(_ring_timers.get(key, 0.0)) + dt
		else:
			open_chain_count += 1
	var known := {}
	for key in cycle_keys:
		known[key] = true
	for old_key in _ring_timers.keys():
		if not known.has(old_key):
			_ring_timers.erase(old_key)
	var cell_w := width / float(ProtoConfig.ENV_COLS)
	var cell_h := height / float(ProtoConfig.ENV_ROWS)
	var half_diag := Vector2(cell_w, cell_h).length() * 0.5
	for key in cycle_keys:
		if vesicles.size() >= ProtoConfig.VESICLE_MAX_COUNT:
			break
		var comp: Array = cycle_nodes[key]
		if comp.size() < ProtoConfig.MEMBRANE_RING_MIN_NODES:
			continue
		if float(_ring_timers.get(key, 0.0)) < ProtoConfig.MEMBRANE_CLOSE_DELAY:
			continue
		var ring_order: Array = _membrane_order(comp, adj, degree)
		if ring_order.size() != comp.size():
			continue
		if _close_lipid_ring(ring_order, half_diag):
			_ring_timers.erase(key)
	_fuse_touching_cells(by_id)
	# Rebuild all links: cell ring edges plus surviving free-lipid links.
	membrane_links.clear()
	for v in vesicles:
		var n: int = v.shell_ids.size()
		for i in n:
			var ia: int = v.shell_ids[i]
			var ib: int = v.shell_ids[(i + 1) % n]
			if ia != ib:
				membrane_links.append(Vector2i(ia, ib))
	for link in free_links:
		var a = by_id.get(link.x)
		var b = by_id.get(link.y)
		if a == null or b == null:
			continue
		if a.vesicle_id != 0 or b.vesicle_id != 0:
			continue
		membrane_links.append(link)


func _chain_find(parent: Dictionary, x: int) -> int:
	var cur: int = x
	while int(parent[cur]) != cur:
		cur = int(parent[cur])
	var root: int = cur
	cur = x
	while int(parent[cur]) != cur:
		var nxt: int = int(parent[cur])
		parent[cur] = root
		cur = nxt
	return root


func _chain_union(parent: Dictionary, sizes: Dictionary, a: int, b: int) -> void:
	var ra: int = _chain_find(parent, a)
	var rb: int = _chain_find(parent, b)
	if ra == rb:
		return
	if int(sizes[ra]) < int(sizes[rb]):
		var tmp: int = ra
		ra = rb
		rb = tmp
	parent[rb] = ra
	sizes[ra] = int(sizes[ra]) + int(sizes[rb])


func _membrane_order(comp: Array, adj: Dictionary, degree: Dictionary) -> Array:
	var ends: Array = []
	for id in comp:
		var deg: int = int(degree[id])
		if deg == 1:
			ends.append(id)
		elif deg != 2:
			return []
	if ends.size() > 2 or (ends.size() == 1):
		return []
	var start: int = int(ends[0]) if ends.size() == 2 else int(comp[0])
	var order: Array = [start]
	var prev := -1
	var cur: int = start
	while order.size() < comp.size():
		var nxt := -1
		for nb in adj[cur]:
			if int(nb) != prev:
				nxt = int(nb)
				break
		if nxt < 0 or nxt == start:
			break
		order.append(nxt)
		prev = cur
		cur = nxt
	if order.size() != comp.size():
		return []
	return order


func _close_lipid_ring(ordered_ids: Array, half_diag: float) -> bool:
	var shells: Array = []
	for id in ordered_ids:
		var found: Unit = null
		for unit in units:
			if unit.id == id and unit.kind == ProtoConfig.Kind.LIPID:
				found = unit
				break
		if found == null:
			return false
		shells.append(found)
	if shells.size() < ProtoConfig.MEMBRANE_RING_MIN_NODES:
		return false
	var first: Unit = shells[0]
	var e_sum := 0.0
	var c_sum := 0.0
	var poly := PackedVector2Array()
	for u in shells:
		poly.append(_delta(first.pos, u.pos))
		e_sum += u.energy
		c_sum += u.capacity
	if c_sum <= 0.0 or e_sum / c_sum < ProtoConfig.MEMBRANE_CLOSE_ENERGY_RATIO:
		return false
	if _polygon_area(poly) < ProtoConfig.MEMBRANE_MIN_ENCLOSED_AREA:
		return false
	var center_local := Vector2.ZERO
	for p in poly:
		center_local += p
	center_local /= float(poly.size())
	var center: Vector2 = first.pos + center_local
	if wrap:
		center.x = fposmod(center.x, width)
		center.y = fposmod(center.y, height)
	var max_d := 0.0
	for k in shells.size():
		var u: Unit = shells[k]
		max_d = maxf(max_d, (poly[k] - center_local).length() + u.radius + half_diag + ProtoConfig.VESICLE_PADDING)
	var v := Vesicle.new()
	v.id = _next_vesicle_id
	_next_vesicle_id += 1
	v.center = center
	v.radius = maxf(ProtoConfig.VESICLE_MIN_RADIUS, max_d)
	v.colony_id = first.colony_id
	v.age = 0.0
	v.shell_ids = PackedInt32Array(ordered_ids)
	v.energy_capacity = float(v.shell_ids.size()) * ProtoConfig.CELL_ENERGY_CAPACITY_PER_SHELL
	v.energy_pool = 0.0
	v.cargo_count = 0
	v.lineage_id = v.id
	v.parent_cell_id = 0
	v.generation = 0
	v.division_cooldown = 0.0
	v.marker = posmod(v.id - 1, ProtoConfig.CELL_MARKER_COUNT)
	v.health = 1.0
	for u in shells:
		u.vesicle_id = v.id
		u.energy = maxf(0.0, u.energy - ProtoConfig.MEMBRANE_CLOSE_COST_RATIO * u.capacity)
		v.members.append(u.id)
	vesicles.append(v)
	return true


## v0.25: cells sense each other's surface markers. Same-marker cells attract,
## different-marker cells repel, unless a cell is busy with division cooldown.
func _apply_cell_recognition(accel: Array) -> void:
	if not vesicles_enabled or not cell_interactions_enabled or vesicles.size() < 2:
		return
	var max_range: float = ProtoConfig.CELL_RECOGNITION_RANGE
	if max_range <= 0.0:
		return
	var index_by_id := {}
	for i in units.size():
		index_by_id[units[i].id] = i
	for i in vesicles.size():
		var va: Vesicle = vesicles[i]
		if va.division_cooldown > 0.0:
			continue
		for j in range(i + 1, vesicles.size()):
			var vb: Vesicle = vesicles[j]
			if vb.division_cooldown > 0.0:
				continue
			var offset := _delta(va.center, vb.center)
			var dist := offset.length()
			if dist <= 0.001 or dist >= max_range:
				continue
			var t := 1.0 - dist / max_range
			var dir := offset / dist
			var strength := 0.0
			if va.marker == vb.marker:
				strength = ProtoConfig.CELL_RECOGNITION_ACCEL * t
			else:
				strength = -ProtoConfig.CELL_REJECTION_ACCEL * t
			if strength == 0.0:
				continue
			var push := dir * strength
			for id in va.members:
				var ia = index_by_id.get(id)
				if ia != null:
					accel[ia] += push
			for id in vb.members:
				var ib = index_by_id.get(id)
				if ib != null:
					accel[ib] -= push


## v0.25: cell members share a gentle drift along the nutrient gradient.
func _apply_cell_chemotaxis(accel: Array) -> void:
	if not vesicles_enabled or not cell_interactions_enabled or vesicles.is_empty():
		return
	var strength: float = ProtoConfig.CELL_CHEMOTAXIS_ACCEL * minf(1.0, maxf(0.0, taxis_strength))
	if strength <= 0.0:
		return
	var index_by_id := {}
	for i in units.size():
		index_by_id[units[i].id] = i
	for v in vesicles:
		var grad := resource_gradient_at(v.center)
		if grad.length_squared() < 0.000001:
			continue
		var role_scale: float = ProtoConfig.CELL_ROLE_MOVER_TAXIS_SCALE if v.role == ProtoConfig.CELL_ROLE_MOVER else 1.0
		var push := grad.normalized() * strength * role_scale
		for id in v.members:
			var idx = index_by_id.get(id)
			if idx != null:
				accel[idx] += push


func _apply_lipid_cohesion(accel: Array) -> void:
	# v0.18: free lipid particles attract other free lipid components and are
	# also drawn gently toward existing cell membrane shells so they can attach
	# and grow a membrane. Endpoints of the same open chain attract each other
	# within MEMBRANE_CHAIN_CLOSE_RANGE, letting a flexible chain close without
	# imposing a circular template on it.
	if not vesicles_enabled or units.size() < 2:
		return
	var free_ids: Array = []
	var parent := {}
	var degree := {}
	var adj_free := {}
	for i in units.size():
		var u: Unit = units[i]
		if u.kind != ProtoConfig.Kind.LIPID or u.vesicle_id != 0:
			continue
		free_ids.append(i)
		parent[u.id] = u.id
		degree[u.id] = 0
		adj_free[u.id] = []
	if free_ids.is_empty():
		return
	for link in membrane_links:
		if not parent.has(link.x) or not parent.has(link.y):
			continue
		degree[link.x] = int(degree[link.x]) + 1
		degree[link.y] = int(degree[link.y]) + 1
		adj_free[link.x].append(link.y)
		adj_free[link.y].append(link.x)
		var rx: int = _chain_find(parent, link.x)
		var ry: int = _chain_find(parent, link.y)
		if rx != ry:
			parent[ry] = rx
	var free_index_by_id := {}
	for k in free_ids.size():
		free_index_by_id[units[free_ids[k]].id] = free_ids[k]
	var comp_size := {}
	var comp_all_two := {}
	for id in parent.keys():
		var root: int = _chain_find(parent, id)
		comp_size[root] = int(comp_size.get(root, 0)) + 1
		if not comp_all_two.has(root):
			comp_all_two[root] = true
		if int(degree.get(id, 0)) != 2:
			comp_all_two[root] = false
	var rigid := {}
	for root in comp_size.keys():
		if comp_all_two[root] and int(comp_size[root]) >= ProtoConfig.MEMBRANE_RING_MIN_NODES:
			rigid[root] = true
	# Pull the two endpoints of each open chain toward each other.
	var endpoints := {}
	for id in parent.keys():
		if int(degree.get(id, 0)) == 1:
			var root: int = _chain_find(parent, id)
			if not endpoints.has(root):
				endpoints[root] = []
			endpoints[root].append(id)
	var close_range: float = ProtoConfig.MEMBRANE_CHAIN_CLOSE_RANGE
	for root in endpoints.keys():
		var eps: Array = endpoints[root]
		if eps.size() != 2:
			continue
		var ia: int = int(free_index_by_id[eps[0]])
		var ib: int = int(free_index_by_id[eps[1]])
		var ua: Unit = units[ia]
		var ub: Unit = units[ib]
		var delta: Vector2 = _delta(ua.pos, ub.pos)
		var d: float = delta.length()
		if d < 0.0001 or d > close_range:
			continue
		var pull: float = ProtoConfig.MEMBRANE_COHESION_ACCEL * 1.5 * (1.0 - d / close_range)
		var dir: Vector2 = delta / d
		accel[ia] += dir * pull
		accel[ib] -= dir * pull
	# Free-free cohesion between different components.
	var coh_range: float = ProtoConfig.MEMBRANE_COHESION_RANGE
	var coh_range_sq: float = coh_range * coh_range
	var cell_size: float = maxf(1.0, coh_range)
	var cols: int = maxi(1, int(ceil(width / cell_size)))
	var rows: int = maxi(1, int(ceil(height / cell_size)))
	var buckets := {}
	for idx in free_ids.size():
		var i: int = free_ids[idx]
		var u: Unit = units[i]
		var root_i: int = _chain_find(parent, u.id)
		if rigid.has(root_i):
			continue
		var cx: int = clampi(int(floor(u.pos.x / cell_size)), 0, cols - 1)
		var cy: int = clampi(int(floor(u.pos.y / cell_size)), 0, rows - 1)
		var cell_key: int = cy * cols + cx
		if not buckets.has(cell_key):
			buckets[cell_key] = []
		buckets[cell_key].append(i)
	for i in free_ids.size():
		var ui: Unit = units[free_ids[i]]
		var root_u: int = _chain_find(parent, ui.id)
		if rigid.has(root_u):
			continue
		var cx: int = clampi(int(floor(ui.pos.x / cell_size)), 0, cols - 1)
		var cy: int = clampi(int(floor(ui.pos.y / cell_size)), 0, rows - 1)
		for oy in range(-1, 2):
			var ny: int = cy + oy
			if wrap:
				ny = posmod(ny, rows)
			elif ny < 0 or ny >= rows:
				continue
			for ox in range(-1, 2):
				var nx: int = cx + ox
				if wrap:
					nx = posmod(nx, cols)
				elif nx < 0 or nx >= cols:
					continue
				var bucket = buckets.get(ny * cols + nx)
				if bucket == null:
					continue
				for j in bucket:
					if j <= i:
						continue
					var uj: Unit = units[j]
					var root_v: int = _chain_find(parent, uj.id)
					if root_u == root_v or rigid.has(root_v):
						continue
					var delta: Vector2 = _delta(ui.pos, uj.pos)
					var d_sq: float = delta.length_squared()
					if d_sq >= coh_range_sq or d_sq < 0.0001:
						continue
					var d: float = sqrt(d_sq)
					var dir: Vector2 = delta / d
					var pull: float = ProtoConfig.MEMBRANE_COHESION_ACCEL * (1.0 - d / coh_range)
					if int(degree.get(ui.id, 0)) < 2 and int(degree.get(uj.id, 0)) < 2:
						pull *= ProtoConfig.MEMBRANE_COHESION_ENDPOINT_FACTOR
					accel[free_ids[i]] += dir * pull
					accel[j] -= dir * pull
	# Free lipids are pulled toward nearby shell lipids of existing cells.
	var shell_idxs: Array = []
	for i in units.size():
		var u: Unit = units[i]
		if u.kind == ProtoConfig.Kind.LIPID and u.vesicle_id != 0:
			shell_idxs.append(i)
	if shell_idxs.is_empty():
		return
	for i in free_ids.size():
		var ui: Unit = units[free_ids[i]]
		for j in shell_idxs:
			var uj: Unit = units[j]
			var delta: Vector2 = _delta(ui.pos, uj.pos)
			var d_sq: float = delta.length_squared()
			if d_sq >= coh_range_sq or d_sq < 0.0001:
				continue
			var d: float = sqrt(d_sq)
			var dir: Vector2 = delta / d
			var pull: float = ProtoConfig.MEMBRANE_COHESION_ACCEL * 0.6 * (1.0 - d / coh_range)
			accel[free_ids[i]] += dir * pull


func _apply_membrane_chain_bonds() -> void:
	if membrane_links.is_empty():
		return
	var by_id := _unit_map()
	_enforce_membrane_links(by_id)
	_enforce_membrane_lumen(by_id)
	_enforce_membrane_links(by_id)


func _enforce_membrane_links(by_id: Dictionary) -> void:
	for link in membrane_links:
		var a = by_id.get(link.x)
		var b = by_id.get(link.y)
		if a == null or b == null:
			continue
		var delta: Vector2 = _delta(a.pos, b.pos)
		var dist := delta.length()
		if dist < 0.0001:
			continue
		var dir := delta / dist
		var min_d: float = a.radius + b.radius + ProtoConfig.MEMBRANE_LINK_REST_GAP
		if dist < min_d:
			# v0.19: keep adjacent membrane lipids from collapsing together.
			var push_in := (min_d - dist) * 0.5
			a.pos -= dir * push_in
			b.pos += dir * push_in
			_place_unit_in_bounds(a, -dir * push_in)
			_place_unit_in_bounds(b, dir * push_in)
			var rel_in: float = (b.vel - a.vel).dot(dir)
			if rel_in < 0.0:
				var corr_in := dir * rel_in * 0.25
				a.vel += corr_in
				b.vel -= corr_in
			continue
		var max_d: float = a.radius + b.radius + ProtoConfig.MEMBRANE_LINK_GAP
		if dist <= max_d:
			continue
		var push := (dist - max_d) * 0.5
		a.pos += dir * push
		b.pos -= dir * push
		_place_unit_in_bounds(a, dir * push)
		_place_unit_in_bounds(b, -dir * push)
		var rel: float = (b.vel - a.vel).dot(dir)
		if rel > 0.0:
			var corr := dir * rel * 0.5 * 0.5
			a.vel += corr
			b.vel -= corr


## v0.19: a closed membrane ring cannot collapse into a clump. When its area
## drops below a fraction of the regular-polygon area for its current
## perimeter, scale it gently outward about its centroid. Shape stays a
## flexible, non-regular polygon; this is a lumen / turgor constraint, not a
## circular template or slot regularization.
func _enforce_membrane_lumen(by_id: Dictionary) -> void:
	if membrane_links.is_empty():
		return
	var adj: Dictionary = {}
	var degree: Dictionary = {}
	for link in membrane_links:
		if not by_id.has(link.x) or not by_id.has(link.y):
			continue
		degree[link.x] = int(degree.get(link.x, 0)) + 1
		degree[link.y] = int(degree.get(link.y, 0)) + 1
		if not adj.has(link.x):
			adj[link.x] = []
		if not adj.has(link.y):
			adj[link.y] = []
		adj[link.x].append(link.y)
		adj[link.y].append(link.x)
	var seen := {}
	for start in degree.keys():
		if seen.has(start):
			continue
		var comp: Array = []
		var stack: Array = [start]
		var closed := true
		while not stack.is_empty():
			var cur: int = int(stack.pop_back())
			if seen.has(cur):
				continue
			seen[cur] = true
			comp.append(cur)
			if int(degree[cur]) != 2:
				closed = false
			for nb in adj[cur]:
				if not seen.has(nb):
					stack.append(nb)
		if not closed or comp.size() < ProtoConfig.MEMBRANE_RING_MIN_NODES:
			continue
		var order: Array = _membrane_order(comp, adj, degree)
		if order.size() != comp.size():
			continue
		var first: Unit = by_id[order[0]]
		var poly := PackedVector2Array()
		for id in order:
			poly.append(_delta(first.pos, by_id[id].pos))
		var area := absf(_polygon_area(poly))
		var perimeter := 0.0
		var n := order.size()
		for i in n:
			var ua: Unit = by_id[order[i]]
			var ub: Unit = by_id[order[(i + 1) % n]]
			perimeter += _delta(ua.pos, ub.pos).length()
		var max_area := perimeter * perimeter / (4.0 * float(n) * tan(PI / float(n)))
		var target := max_area * ProtoConfig.MEMBRANE_LUMEN_TARGET_RATIO
		if area <= 0.001 or area >= target * 0.98:
			continue
		var scale := minf(1.08, sqrt(target / area))
		var centroid := Vector2.ZERO
		for p in poly:
			centroid += p
		centroid /= float(n)
		for id in order:
			var u: Unit = by_id[id]
			var local: Vector2 = _delta(first.pos, u.pos)
			local = centroid + (local - centroid) * scale
			u.pos = first.pos + local
			_place_unit_in_bounds(u, Vector2.ZERO)


func _place_unit_in_bounds(unit: Unit, correction: Vector2) -> void:
	if wrap:
		unit.pos.x = fposmod(unit.pos.x, width)
		unit.pos.y = fposmod(unit.pos.y, height)
	else:
		unit.pos.x = clampf(unit.pos.x, unit.radius, width - unit.radius)
		unit.pos.y = clampf(unit.pos.y, unit.radius, height - unit.radius)


func _sync_vesicle_geometry() -> void:
	if vesicles.is_empty():
		for unit in units:
			if unit.kind != ProtoConfig.Kind.LIPID and unit.vesicle_id != 0:
				unit.vesicle_id = 0
		return
	var by_id := _unit_map()
	# Cargo membership is dynamic: a non-lipid unit inside any cell polygon is
	# part of that cell. v0.20 remembers previous members so cargo is retained
	# when membrane motion briefly leaves it outside, and gives newly enclosed
	# units a short grace period before they may actively exit.
	var prev_vesicle := {}
	for unit in units:
		if unit.kind != ProtoConfig.Kind.LIPID:
			if unit.vesicle_id != 0:
				prev_vesicle[unit.id] = unit.vesicle_id
			unit.vesicle_id = 0
	var alive: Array = []
	for v in vesicles:
		if v.shell_ids.size() < ProtoConfig.MEMBRANE_RING_MIN_NODES:
			_release_vesicle_units(v.id)
			continue
		var poly := _cell_polygon_local(v, by_id)
		if poly.size() < 3:
			_release_vesicle_units(v.id)
			continue
		var origin: Vector2 = by_id[v.shell_ids[0]].pos
		var center_local := Vector2.ZERO
		for p in poly:
			center_local += p
		center_local /= float(poly.size())
		var center: Vector2 = origin + center_local
		if wrap:
			center.x = fposmod(center.x, width)
			center.y = fposmod(center.y, height)
		var max_d := 0.0
		for id in v.shell_ids:
			var u: Unit = by_id[id]
			u.vesicle_id = v.id
			var rel: Vector2 = _delta(center, u.pos)
			max_d = maxf(max_d, rel.length() + u.radius)
		v.center = center
		v.radius = maxf(ProtoConfig.VESICLE_MIN_RADIUS, max_d + ProtoConfig.MEMBRANE_CAPTURE_PAD)
		var shell_set := {}
		var members := PackedInt32Array()
		for id in v.shell_ids:
			shell_set[id] = true
			members.append(id)
		for unit in units:
			if shell_set.has(unit.id):
				continue
			var local_p: Vector2 = _delta(origin, unit.pos) if wrap else (unit.pos - origin)
			if _point_in_polygon(local_p, poly):
				unit.vesicle_id = v.id
				if not prev_vesicle.has(unit.id) and unit.membrane_exit_grace <= 0.0:
					unit.membrane_entry_grace = maxf(unit.membrane_entry_grace, ProtoConfig.MEMBRANE_ENTRY_COOLDOWN * 0.5)
				members.append(unit.id)
		v.members = members
		v.cargo_count = maxi(0, v.members.size() - v.shell_ids.size())
		v.energy_capacity = float(v.shell_ids.size()) * ProtoConfig.CELL_ENERGY_CAPACITY_PER_SHELL
		v.energy_pool = clampf(v.energy_pool, 0.0, v.energy_capacity)
		v.colony_id = by_id[v.shell_ids[0]].colony_id
		alive.append(v)
	vesicles = alive
	# v0.20: a previous member that membrane motion left just outside is pulled
	# back inside its cell (intentional exits cleared vesicle_id before sync).
	var alive_by_id := {}
	for v in vesicles:
		alive_by_id[v.id] = v
	for unit in units:
		if unit.kind == ProtoConfig.Kind.LIPID or unit.vesicle_id != 0:
			continue
		if not prev_vesicle.has(unit.id):
			continue
		var pv = alive_by_id.get(int(prev_vesicle[unit.id]))
		if pv == null:
			continue
		var ppoly := _cell_polygon_local(pv, by_id)
		if ppoly.size() < 3:
			continue
		var pfirst = by_id.get(pv.shell_ids[0])
		if pfirst == null:
			continue
		var porigin: Vector2 = pfirst.pos
		var plocal: Vector2 = _delta(porigin, unit.pos) if wrap else (unit.pos - porigin)
		var pcenter := Vector2.ZERO
		for p in ppoly:
			pcenter += p
		pcenter /= float(ppoly.size())
		var near_edge := INF
		for i in ppoly.size():
			var ea: Vector2 = ppoly[i]
			var eb: Vector2 = ppoly[(i + 1) % ppoly.size()]
			var eab := eb - ea
			var elen := eab.length_squared()
			if elen < 0.0001:
				continue
			var et := clampf((plocal - ea).dot(eab) / elen, 0.0, 1.0)
			near_edge = minf(near_edge, plocal.distance_to(ea + eab * et))
		if near_edge > unit.radius + ProtoConfig.MEMBRANE_PERMEATION_MARGIN + ProtoConfig.MEMBRANE_EXIT_CLEARANCE:
			continue
		var fixed_local := pcenter
		for frac in [0.5, 0.25, 0.0]:
			var cand := plocal.lerp(pcenter, frac)
			if _point_in_polygon(cand, ppoly):
				fixed_local = cand
				break
		var out_dir := plocal - pcenter
		if out_dir.length_squared() > 0.0001:
			out_dir = out_dir.normalized()
			var ovn: float = unit.vel.dot(out_dir)
			if ovn > 0.0:
				unit.vel -= out_dir * ovn
		unit.pos = porigin + fixed_local
		_place_unit_in_bounds(unit, Vector2.ZERO)
		unit.vesicle_id = pv.id
		pv.members.append(unit.id)
		pv.cargo_count = maxi(0, pv.members.size() - pv.shell_ids.size())
		unit.membrane_entry_grace = maxf(unit.membrane_entry_grace, ProtoConfig.MEMBRANE_ENTRY_COOLDOWN * 0.5)


func _update_vesicles(dt: float) -> void:
	if not vesicles_enabled:
		if not vesicles.is_empty() or vesicled_units > 0 or not membrane_links.is_empty():
			reset_vesicles()
			_refresh_membranes()
		return
	_prune_vesicles()
	for v in vesicles:
		v.age += dt
		v.division_cooldown = maxf(0.0, v.division_cooldown - dt)
	_update_membrane_chains(dt)
	_sync_vesicle_geometry()
	_refresh_membranes()
	_update_cell_roles(dt)


## v0.18: non-lipid units can pass through a cell membrane. When a unit is
## pressed against a membrane edge and moving toward it, it crosses to the
## other side instead of being reflected; membership follows the polygon in
## _sync_vesicle_geometry(). Lipid shells themselves remain bonded particles.
func _apply_membrane_permeability(unit: Unit, by_id: Dictionary = {}) -> void:
	if vesicles.is_empty() or unit.kind == ProtoConfig.Kind.LIPID:
		return
	if by_id.is_empty():
		by_id = _unit_map()
	# v0.22 selective permeability: each kind gets its own reach and exit
	# speed scale, and active transport can charge the cell's energy pool.
	var perm_scale: float = maxf(0.15, float(ProtoConfig.KIND_MEMBRANE_PERMEABILITY[unit.kind]))
	var margin: float = ProtoConfig.MEMBRANE_PERMEATION_MARGIN * perm_scale
	var exit_speed_need: float = ProtoConfig.MEMBRANE_EXIT_SPEED / perm_scale
	for v in vesicles:
		var poly := _cell_polygon_local(v, by_id)
		if poly.size() < 3:
			continue
		var first = by_id.get(v.shell_ids[0])
		if first == null:
			continue
		var origin: Vector2 = first.pos
		var p_local: Vector2 = _delta(origin, unit.pos) if wrap else (unit.pos - origin)
		var inside := _point_in_polygon(p_local, poly)
		var was_member: bool = unit.vesicle_id == v.id
		var centroid := Vector2.ZERO
		for p in poly:
			centroid += p
		centroid /= float(poly.size())
		var best_d := INF
		var best_cp := Vector2.ZERO
		var best_out := Vector2.ZERO
		var n := poly.size()
		for i in n:
			var a: Vector2 = poly[i]
			var b: Vector2 = poly[(i + 1) % n]
			var ab := b - a
			var len_sq := ab.length_squared()
			if len_sq < 0.0001:
				continue
			var t := clampf((p_local - a).dot(ab) / len_sq, 0.0, 1.0)
			var cp := a + ab * t
			var d := (p_local - cp).length()
			if d < best_d:
				best_d = d
				best_cp = cp
				var normal := Vector2(ab.y, -ab.x) / sqrt(len_sq)
				if normal.dot(cp - centroid) < 0.0:
					normal = -normal
				best_out = normal
		if best_d == INF:
			continue
		var exit_reach: float = unit.radius + ProtoConfig.MEMBRANE_EXIT_CLEARANCE
		if not inside and was_member:
			# Far-away manual teleports release the cargo; small displacements
			# caused by membrane motion are pulled back inside.
			if best_d > unit.radius + margin + ProtoConfig.MEMBRANE_EXIT_CLEARANCE:
				unit.vesicle_id = 0
				continue
			var inside_target := best_cp - best_out * (unit.radius + ProtoConfig.MEMBRANE_ENTRY_INSET)
			if not _point_in_polygon(inside_target, poly):
				inside_target = centroid
			unit.pos = origin + inside_target
			_place_unit_in_bounds(unit, Vector2.ZERO)
			var back_vn: float = unit.vel.dot(best_out)
			if back_vn > 0.0:
				unit.vel -= best_out * back_vn
			unit.vesicle_id = v.id
			continue
		if inside:
			if best_d > exit_reach:
				continue
			var outward_v: float = unit.vel.dot(best_out)
			if outward_v <= 0.0:
				if best_d < unit.radius + 4.0:
					unit.pos -= best_out * (unit.radius + 4.0 - best_d)
					_place_unit_in_bounds(unit, Vector2.ZERO)
				continue
			var speed := unit.vel.length()
			var can_exit: bool = unit.membrane_entry_grace <= 0.0 and speed >= exit_speed_need and _cell_try_pay_transport(v, unit.kind)
			if can_exit:
				var outside_target := best_cp + best_out * (unit.radius + margin + ProtoConfig.MEMBRANE_EXIT_CLEARANCE)
				unit.pos = origin + outside_target
				_place_unit_in_bounds(unit, Vector2.ZERO)
				unit.vesicle_id = 0
				unit.membrane_entry_grace = 0.0
				unit.membrane_exit_grace = ProtoConfig.MEMBRANE_EXIT_COOLDOWN
				break
			# Not fast enough (or still in the entry grace period): soft containment.
			# Cancel outward velocity and keep the unit inside the polygon rather
			# than letting Brownian drift slowly leak through the membrane.
			unit.vel -= best_out * outward_v
			var push_in := (unit.radius + 4.0) - best_d
			if push_in > 0.0:
				unit.pos -= best_out * push_in
				_place_unit_in_bounds(unit, Vector2.ZERO)
			unit.vesicle_id = v.id
			continue
		# Outside a cell: absorb any non-lipid that reaches the membrane, unless
		# it has just exited this cell.
		if unit.membrane_exit_grace > 0.0:
			continue
		var entry_reach: float = unit.radius + margin
		if best_d > entry_reach:
			continue
		if not _cell_try_pay_transport(v, unit.kind):
			continue
		var target_local := best_cp - best_out * (unit.radius + ProtoConfig.MEMBRANE_ENTRY_INSET)
		if not _point_in_polygon(target_local, poly):
			target_local = centroid
		unit.pos = origin + target_local
		_place_unit_in_bounds(unit, Vector2.ZERO)
		var inward := centroid - target_local
		if inward.length_squared() > 0.0001:
			inward = inward.normalized()
			var vn: float = unit.vel.dot(best_out)
			if vn > 0.0:
				unit.vel -= best_out * vn
			unit.vel = unit.vel * 0.6 + inward * maxf(ProtoConfig.MEMBRANE_ENTRY_SPEED, unit.vel.length() * 0.4)
		unit.vesicle_id = v.id
		unit.membrane_entry_grace = ProtoConfig.MEMBRANE_ENTRY_COOLDOWN
		break


# --- Chemical signal field (v0.10) -----------------------------------------

## Clears the signal field and quorum statistics.
func reset_signal() -> void:
	var total := ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	signal_field.resize(total)
	signal_field.fill(0.0)
	quorum_units = 0


## Signal concentration in the grid cell containing [param pos].
func signal_at(pos: Vector2) -> float:
	if signal_field.is_empty():
		return 0.0
	return signal_field[cell_index_at(pos)]


func total_signal() -> float:
	var total := 0.0
	for value in signal_field:
		total += value
	return total


func average_signal() -> float:
	if signal_field.is_empty():
		return 0.0
	return total_signal() / float(signal_field.size())


## Local signal gradient at [param pos] (+x right, +y down). Uniform fields
## return zero; membrane walls block sensing; wrap mode uses wrapped
## neighbours. Mirrors resource_gradient_at() with the same weighted 3x3
## stencil.
func signal_gradient_at(pos: Vector2) -> Vector2:
	var center := cell_index_at(pos)
	var cols: int = ProtoConfig.ENV_COLS
	var rows: int = ProtoConfig.ENV_ROWS
	var cx := center % cols
	var cy := center / cols
	var has_membrane := membrane_cell_count > 0 and membrane_inside.size() == cols * rows
	if not wrap and not has_membrane and cx > 0 and cx < cols - 1 and cy > 0 and cy < rows - 1:
		var c_l := center - 1
		var c_r := center + 1
		var c_u := center - cols
		var c_d := center + cols
		var c_ul := c_u - 1
		var c_ur := c_u + 1
		var c_dl := c_d - 1
		var c_dr := c_d + 1
		var s_l: float = signal_field[c_l]
		var s_r: float = signal_field[c_r]
		var s_u: float = signal_field[c_u]
		var s_d: float = signal_field[c_d]
		var s_ul: float = signal_field[c_ul]
		var s_ur: float = signal_field[c_ur]
		var s_dl: float = signal_field[c_dl]
		var s_dr: float = signal_field[c_dr]
		return Vector2((s_r - s_l) + 0.5 * (s_ur - s_ul + s_dr - s_dl), (s_d - s_u) + 0.5 * (s_dr - s_ur + s_dl - s_ul))
	var center_signal := signal_field[center]
	var grad := Vector2.ZERO
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			if ox == 0 and oy == 0:
				continue
			var nx := cx + ox
			var ny := cy + oy
			if wrap:
				nx = posmod(nx, cols)
				ny = posmod(ny, rows)
			elif nx < 0 or ny < 0 or nx >= cols or ny >= rows:
				continue
			var ncell := ny * cols + nx
			if has_membrane and membrane_inside[ncell] != membrane_inside[center]:
				continue
			var diff: float = signal_field[ncell] - center_signal
			var weight: float = 1.0 if ox == 0 or oy == 0 else 0.5
			grad += Vector2(float(ox), float(oy)) * diff * weight
	return grad


# --- Nutrient field --------------------------------------------------------
func reset_nutrient() -> void:
	var total := ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	nutrient.resize(total)
	nutrient.fill(ProtoConfig.NUTRIENT_INITIAL)
	complex_nutrient.resize(total)
	complex_nutrient.fill(0.0)
	free_parts.resize(total * ProtoConfig.MOLECULE_COUNT)
	complex_parts.resize(total * ProtoConfig.MOLECULE_COUNT)
	var uniform := ProtoConfig.NUTRIENT_INITIAL / float(ProtoConfig.MOLECULE_COUNT)
	for i in free_parts.size():
		free_parts[i] = uniform
	complex_parts.fill(0.0)
	_consumption.resize(total)
	_consumption.fill(0.0)


func _set_free_total(cell: int, new_total: float) -> void:
	new_total = clampf(new_total, 0.0, 1.0)
	var base := cell * ProtoConfig.MOLECULE_COUNT
	var sum := 0.0
	for k in ProtoConfig.MOLECULE_COUNT:
		sum += free_parts[base + k]
	if sum > 0.0000001:
		var scale := new_total / sum
		for k in ProtoConfig.MOLECULE_COUNT:
			free_parts[base + k] = clampf(free_parts[base + k] * scale, 0.0, 1.0)
	else:
		var uniform := new_total / float(ProtoConfig.MOLECULE_COUNT)
		for k in ProtoConfig.MOLECULE_COUNT:
			free_parts[base + k] = uniform
	nutrient[cell] = new_total


func _fill_complex_uniform(amount: float) -> void:
	var total := ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	var value := clampf(amount, 0.0, ProtoConfig.COMPLEX_NUTRIENT_MAX)
	var share := value / float(ProtoConfig.MOLECULE_COUNT)
	for i in total:
		complex_nutrient[i] = value
		var base := i * ProtoConfig.MOLECULE_COUNT
		for k in ProtoConfig.MOLECULE_COUNT:
			complex_parts[base + k] = share


## Returns the nutrient cell index containing [param pos].
func cell_index_at(pos: Vector2) -> int:
	var cell_w := width / float(ProtoConfig.ENV_COLS)
	var cell_h := height / float(ProtoConfig.ENV_ROWS)
	var col := clampi(int(floor(pos.x / cell_w)), 0, ProtoConfig.ENV_COLS - 1)
	var row := clampi(int(floor(pos.y / cell_h)), 0, ProtoConfig.ENV_ROWS - 1)
	return row * ProtoConfig.ENV_COLS + col


func nutrient_at(pos: Vector2) -> float:
	return nutrient[cell_index_at(pos)]


func complex_at(pos: Vector2) -> float:
	return complex_nutrient[cell_index_at(pos)]


## Local resource gradient (free + complex nutrient) at [param pos], in world
## coordinates (+x right, +y down). Uniform fields return zero. A membrane
## wall blocks sensing across it, and wrap mode uses wrapped neighbours.
func resource_gradient_at(pos: Vector2) -> Vector2:
	var center := cell_index_at(pos)
	var cols: int = ProtoConfig.ENV_COLS
	var rows: int = ProtoConfig.ENV_ROWS
	var cx := center % cols
	var cy := center / cols
	var has_membrane := membrane_cell_count > 0 and membrane_inside.size() == cols * rows
	# Fast path: the common interior, non-wrapping, membrane-free case. The
	# weighted neighbour sum cancels the centre term, so only neighbour
	# resources are needed.
	if not wrap and not has_membrane and cx > 0 and cx < cols - 1 and cy > 0 and cy < rows - 1:
		var c_l := center - 1
		var c_r := center + 1
		var c_u := center - cols
		var c_d := center + cols
		var c_ul := c_u - 1
		var c_ur := c_u + 1
		var c_dl := c_d - 1
		var c_dr := c_d + 1
		var r_l: float = nutrient[c_l] + complex_nutrient[c_l]
		var r_r: float = nutrient[c_r] + complex_nutrient[c_r]
		var r_u: float = nutrient[c_u] + complex_nutrient[c_u]
		var r_d: float = nutrient[c_d] + complex_nutrient[c_d]
		var r_ul: float = nutrient[c_ul] + complex_nutrient[c_ul]
		var r_ur: float = nutrient[c_ur] + complex_nutrient[c_ur]
		var r_dl: float = nutrient[c_dl] + complex_nutrient[c_dl]
		var r_dr: float = nutrient[c_dr] + complex_nutrient[c_dr]
		return Vector2((r_r - r_l) + 0.5 * (r_ur - r_ul + r_dr - r_dl), (r_d - r_u) + 0.5 * (r_dr - r_ur + r_dl - r_ul))
	var center_resource := nutrient[center] + complex_nutrient[center]
	var grad := Vector2.ZERO
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			if ox == 0 and oy == 0:
				continue
			var nx := cx + ox
			var ny := cy + oy
			if wrap:
				nx = posmod(nx, cols)
				ny = posmod(ny, rows)
			elif nx < 0 or ny < 0 or nx >= cols or ny >= rows:
				continue
			var ncell := ny * cols + nx
			if has_membrane and membrane_inside[ncell] != membrane_inside[center]:
				continue
			var diff: float = nutrient[ncell] + complex_nutrient[ncell] - center_resource
			var weight: float = 1.0 if ox == 0 or oy == 0 else 0.5
			grad += Vector2(float(ox), float(oy)) * diff * weight
	return grad


func set_nutrient_at(pos: Vector2, value: float) -> void:
	var cell := cell_index_at(pos)
	var clamped := clampf(value, 0.0, 1.0)
	_set_free_total(cell, clamped)


func set_complex_at(pos: Vector2, value: float, kind: int = -1) -> void:
	var cell := cell_index_at(pos)
	var clamped := clampf(value, 0.0, ProtoConfig.COMPLEX_NUTRIENT_MAX)
	complex_nutrient[cell] = clamped
	var base := cell * ProtoConfig.MOLECULE_COUNT
	for k in ProtoConfig.MOLECULE_COUNT:
		var ratio := 1.0 / float(ProtoConfig.MOLECULE_COUNT)
		if kind >= 0 and kind < ProtoConfig.KIND_COUNT:
			ratio = ProtoConfig.KIND_MONOMER_PROFILE[kind][k]
		complex_parts[base + k] = clamped * ratio


## Adds [param delta] free nutrient (uniform across monomers) to every cell
## within [param radius]. Returns how many cells changed.
func paint_nutrient(center: Vector2, radius: float, delta: float) -> int:
	var changed := 0
	var cell_w := width / float(ProtoConfig.ENV_COLS)
	var cell_h := height / float(ProtoConfig.ENV_ROWS)
	for row in ProtoConfig.ENV_ROWS:
		for col in ProtoConfig.ENV_COLS:
			var cell_center := Vector2((col + 0.5) * cell_w, (row + 0.5) * cell_h)
			if _delta(center, cell_center).length() <= radius:
				var index := row * ProtoConfig.ENV_COLS + col
				var old_value := nutrient[index]
				var new_value := clampf(old_value + delta, 0.0, 1.0)
				if new_value != old_value:
					_set_free_total(index, new_value)
					changed += 1
	return changed


## Adds [param delta] complex nutrient with the monomer composition of
## [param kind] (uniform when kind < 0) within [param radius].
func paint_complex(center: Vector2, radius: float, delta: float, kind: int = -1) -> int:
	var changed := 0
	var cell_w := width / float(ProtoConfig.ENV_COLS)
	var cell_h := height / float(ProtoConfig.ENV_ROWS)
	var profile: Array = []
	for k in ProtoConfig.MOLECULE_COUNT:
		if kind >= 0 and kind < ProtoConfig.KIND_COUNT:
			profile.append(ProtoConfig.KIND_MONOMER_PROFILE[kind][k])
		else:
			profile.append(1.0 / float(ProtoConfig.MOLECULE_COUNT))
	for row in ProtoConfig.ENV_ROWS:
		for col in ProtoConfig.ENV_COLS:
			var cell_center := Vector2((col + 0.5) * cell_w, (row + 0.5) * cell_h)
			if _delta(center, cell_center).length() > radius:
				continue
			var index := row * ProtoConfig.ENV_COLS + col
			var old_total := complex_nutrient[index]
			var new_total := clampf(old_total + delta, 0.0, ProtoConfig.COMPLEX_NUTRIENT_MAX)
			if new_total == old_total:
				continue
			var base := index * ProtoConfig.MOLECULE_COUNT
			var candidate := PackedFloat32Array()
			candidate.resize(ProtoConfig.MOLECULE_COUNT)
			var candidate_sum := 0.0
			for k in ProtoConfig.MOLECULE_COUNT:
				var value := maxf(0.0, complex_parts[base + k] + delta * float(profile[k]))
				candidate[k] = value
				candidate_sum += value
			if candidate_sum > 0.0000001:
				var scale := new_total / candidate_sum
				for k in ProtoConfig.MOLECULE_COUNT:
					complex_parts[base + k] = candidate[k] * scale
			else:
				complex_nutrient[index] = 0.0
				for k in ProtoConfig.MOLECULE_COUNT:
					complex_parts[base + k] = 0.0
				continue
			complex_nutrient[index] = new_total
			changed += 1
	return changed


func average_nutrient() -> float:
	if nutrient.is_empty():
		return 0.0
	var total := 0.0
	for value in nutrient:
		total += value
	return total / float(nutrient.size())


func average_complex() -> float:
	if complex_nutrient.is_empty():
		return 0.0
	var total := 0.0
	for value in complex_nutrient:
		total += value
	return total / float(complex_nutrient.size())


func total_complex_mass() -> float:
	var total := 0.0
	for value in complex_nutrient:
		total += value
	return total


func _regenerate_nutrient(dt: float) -> void:
	if light <= 0.0 or nutrient.is_empty():
		return
	var gain := nutrient_regrow_rate * light * dt
	if gain <= 0.0:
		return
	for i in nutrient.size():
		var value := nutrient[i]
		if value < 1.0:
			var new_value := clampf(value + gain * (1.0 - value), 0.0, 1.0)
			_set_free_total(i, new_value)


## v0.13: light-driven complex molecule renewal. Converts a small fraction of
## free monomers into complex molecules while conserving the total nutrient
## mass (free + complex) within each cell.
func _regenerate_complex(dt: float) -> void:
	if not complex_regrowth_enabled or light <= 0.0 or complex_regrow_rate <= 0.0 or nutrient.is_empty():
		return
	var gain := complex_regrow_rate * light * dt
	if gain <= 0.0:
		return
	var max_complex := ProtoConfig.COMPLEX_NUTRIENT_MAX
	var kind_count := ProtoConfig.MOLECULE_COUNT
	for i in nutrient.size():
		var q := nutrient[i]
		if q <= 0.0000001:
			continue
		var c := complex_nutrient[i]
		if c >= max_complex:
			continue
		var convert := gain * (1.0 - c) * q
		convert = minf(convert, minf(q, max_complex - c))
		if convert <= 0.0000001:
			continue
		var base := i * kind_count
		var frac := convert / q
		for k in kind_count:
			var idx := base + k
			var taken := clampf(free_parts[idx] * frac, 0.0, free_parts[idx])
			free_parts[idx] -= taken
			complex_parts[idx] += taken
		nutrient[i] = clampf(q - convert, 0.0, 1.0)
		complex_nutrient[i] = clampf(c + convert, 0.0, max_complex)



# --- Medium field ----------------------------------------------------------

func _cell_area() -> float:
	return (width / float(ProtoConfig.ENV_COLS)) * (height / float(ProtoConfig.ENV_ROWS))


## Resets the medium to uniform rest density and zero velocity.
func reset_medium() -> void:
	var total := ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	medium_mass.resize(total)
	medium_mass.fill(ProtoConfig.MEDIUM_REST_DENSITY * _cell_area())
	medium_velocity.resize(total)
	medium_velocity.fill(Vector2.ZERO)
	solid_fraction.resize(total)
	solid_fraction.fill(0.0)
	free_volume.resize(total)
	free_volume.fill(_cell_area())
	medium_density.resize(total)
	medium_density.fill(ProtoConfig.MEDIUM_REST_DENSITY)
	medium_pressure.resize(total)
	medium_pressure.fill(0.0)
	_pressure_accel.resize(total)
	_pressure_accel.fill(Vector2.ZERO)
	_solid_dirty = true
	_update_medium_fields()


## Recomputes per-cell solid fraction, free volume, density, pressure and
## pressure gradient from the current units and medium mass.
func _update_medium_fields() -> void:
	if native_enabled and native_available and _native != null:
		_update_medium_fields_native()
		return
	_compute_solid_fraction()
	_solid_dirty = false
	var total := ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	var cell_area := _cell_area()
	var rest := ProtoConfig.MEDIUM_REST_DENSITY
	for i in total:
		var fv := cell_area * (1.0 - solid_fraction[i])
		free_volume[i] = fv
		var rho := medium_mass[i] / maxf(fv, cell_area * 0.0001)
		medium_density[i] = rho
		medium_pressure[i] = medium_stiffness * (rho / rest - 1.0)
	_compute_pressure_accel()


## v0.16: C++ GDExtension medium-field kernel (solid fraction, free volume,
## density, pressure and pressure gradient).
func _update_medium_fields_native() -> void:
	var n := units.size()
	var pos := PackedVector2Array()
	var radii := PackedFloat32Array()
	pos.resize(n)
	radii.resize(n)
	for i in n:
		var unit: Unit = units[i]
		pos[i] = unit.pos
		radii[i] = unit.radius
	var result: Array = _native.call("compute_medium_fields", n, pos, radii, medium_mass,
		membrane_inside, membrane_cell_count, ProtoConfig.ENV_COLS, ProtoConfig.ENV_ROWS,
		width, height, wrap, medium_stiffness, ProtoConfig.MEDIUM_REST_DENSITY,
		ProtoConfig.MEDIUM_MAX_SOLID_FRACTION)
	solid_fraction = result[0]
	free_volume = result[1]
	medium_density = result[2]
	medium_pressure = result[3]
	_pressure_accel = result[4]
	_solid_dirty = false


func _compute_solid_fraction() -> void:
	var total := ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	if solid_fraction.size() != total:
		solid_fraction.resize(total)
	solid_fraction.fill(0.0)
	var cell_area := _cell_area()
	for unit in units:
		var idx := cell_index_at(unit.pos)
		solid_fraction[idx] += PI * unit.radius * unit.radius / cell_area
	for i in total:
		solid_fraction[i] = clampf(solid_fraction[i], 0.0, ProtoConfig.MEDIUM_MAX_SOLID_FRACTION)


func _medium_index(col: int, row: int) -> int:
	if wrap:
		col = posmod(col, ProtoConfig.ENV_COLS)
		row = posmod(row, ProtoConfig.ENV_ROWS)
	else:
		col = clampi(col, 0, ProtoConfig.ENV_COLS - 1)
		row = clampi(row, 0, ProtoConfig.ENV_ROWS - 1)
	return row * ProtoConfig.ENV_COLS + col



func _compute_pressure_accel() -> void:
	var cols := ProtoConfig.ENV_COLS
	var rows := ProtoConfig.ENV_ROWS
	var total := cols * rows
	if _pressure_accel.size() != total:
		_pressure_accel.resize(total)
	if medium_stiffness <= 0.0:
		_pressure_accel.fill(Vector2.ZERO)
		return
	var cell_w := width / float(cols)
	var cell_h := height / float(rows)
	if membrane_cell_count <= 0:
		if not wrap:
			# Fast path for the common non-wrapping medium: same one-sided edge
			# and centred interior gradients as the general loop, without
			# per-neighbour index helper calls.
			var two_cell_w: float = 2.0 * cell_w
			var two_cell_h: float = 2.0 * cell_h
			for row in rows:
				var row_base: int = row * cols
				for col in cols:
					var idx: int = row_base + col
					var gx: float = 0.0
					if col == 0:
						gx = (medium_pressure[idx + 1] - medium_pressure[idx]) / cell_w
					elif col == cols - 1:
						gx = (medium_pressure[idx] - medium_pressure[idx - 1]) / cell_w
					else:
						gx = (medium_pressure[idx + 1] - medium_pressure[idx - 1]) / two_cell_w
					var gy: float = 0.0
					if row == 0:
						gy = (medium_pressure[idx + cols] - medium_pressure[idx]) / cell_h
					elif row == rows - 1:
						gy = (medium_pressure[idx] - medium_pressure[idx - cols]) / cell_h
					else:
						gy = (medium_pressure[idx + cols] - medium_pressure[idx - cols]) / two_cell_h
					_pressure_accel[idx] = -Vector2(gx, gy) / maxf(medium_density[idx], 0.1)
			return
		for row in rows:
			for col in cols:
				var idx := row * cols + col
				var gx := (medium_pressure[_medium_index(col + 1, row)] - medium_pressure[_medium_index(col - 1, row)]) / (2.0 * cell_w)
				var gy := (medium_pressure[_medium_index(col, row + 1)] - medium_pressure[_medium_index(col, row - 1)]) / (2.0 * cell_h)
				var rho := maxf(medium_density[idx], 0.1)
				_pressure_accel[idx] = -Vector2(gx, gy) / rho
		return
	for row in rows:
		for col in cols:
			var idx := row * cols + col
			var side := membrane_inside[idx]
			var left_ok := wrap or col > 0
			var right_ok := wrap or col < cols - 1
			var up_ok := wrap or row > 0
			var down_ok := wrap or row < rows - 1
			var li := row * cols + posmod(col - 1, cols)
			var ri := row * cols + posmod(col + 1, cols)
			var ti := posmod(row - 1, rows) * cols + col
			var bi := posmod(row + 1, rows) * cols + col
			if left_ok and membrane_inside[li] != side:
				left_ok = false
			if right_ok and membrane_inside[ri] != side:
				right_ok = false
			if up_ok and membrane_inside[ti] != side:
				up_ok = false
			if down_ok and membrane_inside[bi] != side:
				down_ok = false
			var gx := 0.0
			if left_ok and right_ok:
				gx = (medium_pressure[ri] - medium_pressure[li]) / (2.0 * cell_w)
			elif right_ok:
				gx = (medium_pressure[ri] - medium_pressure[idx]) / cell_w
			elif left_ok:
				gx = (medium_pressure[idx] - medium_pressure[li]) / cell_w
			var gy := 0.0
			if up_ok and down_ok:
				gy = (medium_pressure[bi] - medium_pressure[ti]) / (2.0 * cell_h)
			elif down_ok:
				gy = (medium_pressure[bi] - medium_pressure[idx]) / cell_h
			elif up_ok:
				gy = (medium_pressure[idx] - medium_pressure[ti]) / cell_h
			var rho := maxf(medium_density[idx], 0.1)
			_pressure_accel[idx] = -Vector2(gx, gy) / rho

## Fraction of the cell's volume not occupied by units, in [0.05, 1].
func medium_availability_at(pos: Vector2) -> float:
	if _solid_dirty:
		_compute_solid_fraction()
		_solid_dirty = false
	return 1.0 - solid_fraction[cell_index_at(pos)]


func medium_free_fraction_at(pos: Vector2) -> float:
	return medium_availability_at(pos)


func cell_solid_fraction_at(pos: Vector2) -> float:
	if _solid_dirty:
		_compute_solid_fraction()
		_solid_dirty = false
	return solid_fraction[cell_index_at(pos)]


func medium_density_at(pos: Vector2) -> float:
	if _solid_dirty:
		_update_medium_fields()
	return medium_density[cell_index_at(pos)]


func medium_pressure_at(pos: Vector2) -> float:
	if _solid_dirty:
		_update_medium_fields()
	return medium_pressure[cell_index_at(pos)]


func total_medium_mass() -> float:
	var total := 0.0
	for value in medium_mass:
		total += value
	return total


func _sample_scalar(field: PackedFloat32Array, x: float, y: float) -> float:
	var cell_w := width / float(ProtoConfig.ENV_COLS)
	var cell_h := height / float(ProtoConfig.ENV_ROWS)
	var gx := x / cell_w - 0.5
	var gy := y / cell_h - 0.5
	var x0 := int(floor(gx))
	var y0 := int(floor(gy))
	var tx: float = gx - floor(gx)
	var ty: float = gy - floor(gy)
	var v00 := field[_medium_index(x0, y0)]
	var v10 := field[_medium_index(x0 + 1, y0)]
	var v01 := field[_medium_index(x0, y0 + 1)]
	var v11 := field[_medium_index(x0 + 1, y0 + 1)]
	return lerpf(lerpf(v00, v10, tx), lerpf(v01, v11, tx), ty)


func _sample_vector(field: PackedVector2Array, x: float, y: float) -> Vector2:
	var cell_w := width / float(ProtoConfig.ENV_COLS)
	var cell_h := height / float(ProtoConfig.ENV_ROWS)
	var gx := x / cell_w - 0.5
	var gy := y / cell_h - 0.5
	var x0 := int(floor(gx))
	var y0 := int(floor(gy))
	var tx: float = gx - floor(gx)
	var ty: float = gy - floor(gy)
	var v00 := field[_medium_index(x0, y0)]
	var v10 := field[_medium_index(x0 + 1, y0)]
	var v01 := field[_medium_index(x0, y0 + 1)]
	var v11 := field[_medium_index(x0 + 1, y0 + 1)]
	return v00.lerp(v10, tx).lerp(v01.lerp(v11, tx), ty)


func _has_medium_flow() -> bool:
	for v in medium_velocity:
		if v.length_squared() > 0.000000000001:
			return true
	return false


## Advances the medium: pressure acceleration, viscosity, flow damping, then
## semi-Lagrangian advection of mass and velocity with total-mass renormalization.
## Parallel row-chunked medium evolution (v0.12). Each worker computes the
## new velocity rows it needs (including halo rows) and the mass update for
## its own target rows. Main thread merges in fixed chunk order.
func _evolve_medium_parallel(dt: float, worker_total: int) -> void:
	var cols := ProtoConfig.ENV_COLS
	var rows := ProtoConfig.ENV_ROWS
	var total := cols * rows
	var cell_w := width / float(cols)
	var cell_h := height / float(rows)
	var vis_factor := minf(1.0, ProtoConfig.MEDIUM_VISCOSITY * dt)
	var damping := exp(-ProtoConfig.MEDIUM_FLOW_DAMPING * dt)
	var max_speed: float = ProtoConfig.MEDIUM_MAX_SPEED
	var workers := clampi(mini(worker_total, maxi(2, rows / 2)), 1, rows)
	var total_before := total_medium_mass()
	var tasks: Array = []
	var chunk_workers: Array = []
	for w in workers:
		var rs := int(float(rows) * float(w) / float(workers))
		var re := int(float(rows) * float(w + 1) / float(workers))
		if rs >= re:
			continue
		var worker := MediumRowWorker.new()
		worker.cols = cols
		worker.rows = rows
		worker.row_start = rs
		worker.row_end = re
		worker.dt = dt
		worker.cell_w = cell_w
		worker.cell_h = cell_h
		worker.viscosity_factor = vis_factor
		worker.damping = damping
		worker.max_speed = max_speed
		worker.wrap = wrap
		worker.has_mem = membrane_cell_count > 0
		worker.old_vel = medium_velocity
		worker.old_mass = medium_mass.duplicate()
		worker.pressure_accel = _pressure_accel
		worker.membrane_inside = membrane_inside
		worker.local_vel = PackedVector2Array()
		worker.local_vel.resize(total)
		worker.new_vel_rows = PackedVector2Array()
		worker.new_vel_rows.resize((re - rs) * cols)
		worker.new_mass_rows = PackedFloat32Array()
		worker.new_mass_rows.resize((re - rs) * cols)
		var task_id := WorkerThreadPool.add_task(Callable(worker, "run"))
		tasks.append(task_id)
		chunk_workers.append(worker)
	for task_id in tasks:
		WorkerThreadPool.wait_for_task_completion(task_id)
	var new_vel := PackedVector2Array()
	var new_mass := PackedFloat32Array()
	new_vel.resize(total)
	new_mass.resize(total)
	for worker in chunk_workers:
		var rs: int = worker.row_start
		var re: int = worker.row_end
		var vel_rows: PackedVector2Array = worker.new_vel_rows
		var mass_rows: PackedFloat32Array = worker.new_mass_rows
		for r in range(rs, re):
			var row_base := r * cols
			var local_base := (r - rs) * cols
			for c in cols:
				new_vel[row_base + c] = vel_rows[local_base + c]
				new_mass[row_base + c] = mass_rows[local_base + c]
	var total_after := 0.0
	var heaviest := 0
	for i in total:
		total_after += new_mass[i]
		if new_mass[i] > new_mass[heaviest]:
			heaviest = i
	if total_after > 0.000001 and total_before > 0.0:
		new_mass[heaviest] = maxf(0.0, new_mass[heaviest] + total_before - total_after)
	medium_mass = new_mass
	medium_velocity = new_vel


func _evolve_medium(dt: float) -> void:
	if medium_stiffness <= 0.0 and not _has_medium_flow():
		return
	if native_enabled and native_available and _native != null:
		var result: Array = _native.call("evolve_medium", dt, medium_velocity, medium_mass,
			_pressure_accel, membrane_inside, membrane_cell_count, ProtoConfig.ENV_COLS,
			ProtoConfig.ENV_ROWS, width, height, wrap, ProtoConfig.MEDIUM_VISCOSITY,
			ProtoConfig.MEDIUM_FLOW_DAMPING, ProtoConfig.MEDIUM_MAX_SPEED)
		medium_velocity = result[0]
		medium_mass = result[1]
		return
	var worker_total := effective_worker_count()
	if worker_total > 1:
		_evolve_medium_parallel(dt, worker_total)
		return
	var cols := ProtoConfig.ENV_COLS
	var rows := ProtoConfig.ENV_ROWS
	var total := cols * rows
	var cell_w := width / float(cols)
	var cell_h := height / float(rows)
	var viscosity := ProtoConfig.MEDIUM_VISCOSITY
	var damp := exp(-ProtoConfig.MEDIUM_FLOW_DAMPING * dt)
	var new_vel := PackedVector2Array()
	new_vel.resize(total)
	for row in rows:
		for col in cols:
			var idx := row * cols + col
			var v := medium_velocity[idx] + _pressure_accel[idx] * dt
			if membrane_cell_count <= 0:
				var avg := (medium_velocity[_medium_index(col - 1, row)] + medium_velocity[_medium_index(col + 1, row)] + medium_velocity[_medium_index(col, row - 1)] + medium_velocity[_medium_index(col, row + 1)]) * 0.25
				v += (avg - v) * minf(1.0, viscosity * dt)
			else:
				var side := membrane_inside[idx]
				var sum := Vector2.ZERO
				var cnt := 0
				if wrap or col > 0:
					var li := row * cols + posmod(col - 1, cols)
					if membrane_inside[li] == side:
						sum += medium_velocity[li]
						cnt += 1
				if wrap or col < cols - 1:
					var ri := row * cols + posmod(col + 1, cols)
					if membrane_inside[ri] == side:
						sum += medium_velocity[ri]
						cnt += 1
				if wrap or row > 0:
					var ti := posmod(row - 1, rows) * cols + col
					if membrane_inside[ti] == side:
						sum += medium_velocity[ti]
						cnt += 1
				if wrap or row < rows - 1:
					var bi := posmod(row + 1, rows) * cols + col
					if membrane_inside[bi] == side:
						sum += medium_velocity[bi]
						cnt += 1
				if cnt > 0:
					var avg := sum / float(cnt)
					v += (avg - v) * minf(1.0, viscosity * dt)
			v *= damp
			if v.length() > ProtoConfig.MEDIUM_MAX_SPEED:
				v = v.normalized() * ProtoConfig.MEDIUM_MAX_SPEED
			new_vel[idx] = v
	# Finite-volume upwind advection of mass from cell-centred velocities: a
	# face velocity is the average of its two cells, so pressure around an
	# occupied cell pushes mass out across its faces instead of stalling.
	var old_mass := medium_mass.duplicate()
	var total_before := total_medium_mass()
	var new_mass := PackedFloat32Array()
	new_mass.resize(total)
	var mem := membrane_cell_count > 0
	for row in rows:
		for col in cols:
			var idx := row * cols + col
			var m := old_mass[idx]
			var vx := new_vel[idx].x
			var vy := new_vel[idx].y
			var delta := 0.0
			var side := membrane_inside[idx] if mem else 0
			if wrap or col > 0:
				var li := row * cols + posmod(col - 1, cols)
				if not mem or membrane_inside[li] == side:
					var ul := 0.5 * (vx + new_vel[li].x)
					if ul > 0.0:
						delta += ul * old_mass[li] * dt / cell_w
					else:
						delta += ul * m * dt / cell_w
			if wrap or col < cols - 1:
				var ri := row * cols + posmod(col + 1, cols)
				if not mem or membrane_inside[ri] == side:
					var ur := 0.5 * (vx + new_vel[ri].x)
					if ur > 0.0:
						delta -= ur * m * dt / cell_w
					else:
						delta -= ur * old_mass[ri] * dt / cell_w
			if wrap or row > 0:
				var ti := posmod(row - 1, rows) * cols + col
				if not mem or membrane_inside[ti] == side:
					var ut := 0.5 * (vy + new_vel[ti].y)
					if ut > 0.0:
						delta += ut * old_mass[ti] * dt / cell_h
					else:
						delta += ut * m * dt / cell_h
			if wrap or row < rows - 1:
				var bi := posmod(row + 1, rows) * cols + col
				if not mem or membrane_inside[bi] == side:
					var ub := 0.5 * (vy + new_vel[bi].y)
					if ub > 0.0:
						delta -= ub * m * dt / cell_h
					else:
						delta -= ub * old_mass[bi] * dt / cell_h
			new_mass[idx] = maxf(0.0, m + delta)
	var total_after := 0.0
	var heaviest := 0
	for i in total:
		total_after += new_mass[i]
		if new_mass[i] > new_mass[heaviest]:
			heaviest = i
	if total_after > 0.000001 and total_before > 0.0:
		# Put the tiny float32 rounding residual on one cell instead of
		# rescaling every cell, which would round all 640 masses each step.
		new_mass[heaviest] = maxf(0.0, new_mass[heaviest] + total_before - total_after)
	medium_mass = new_mass
	medium_velocity = new_vel


## Upwind advection of nutrient by the medium, followed by explicit diffusion,
## clamped to [0, 1].
func _evolve_nutrients(dt: float) -> void:
	var has_flow := _has_medium_flow()
	if nutrient_diffusion <= 0.0 and not has_flow:
		return
	if native_enabled and native_available and _native != null:
		var has_complex := not complex_nutrient.is_empty() and total_complex_mass() > 0.0
		var result: Array = _native.call("evolve_nutrients", dt, free_parts, complex_parts,
			medium_velocity, membrane_inside, membrane_cell_count, has_flow, has_complex,
			nutrient_diffusion, membrane_permeability, ProtoConfig.ENV_COLS, ProtoConfig.ENV_ROWS,
			width, height, wrap, ProtoConfig.MOLECULE_COUNT, ProtoConfig.COMPLEX_NUTRIENT_MAX)
		var out_free: PackedFloat32Array = result[0]
		nutrient = _totals_from_parts(out_free, 1.0)
		free_parts = out_free
		if has_complex:
			var out_complex: PackedFloat32Array = result[1]
			complex_nutrient = _totals_from_parts(out_complex, ProtoConfig.COMPLEX_NUTRIENT_MAX)
			complex_parts = out_complex
		return
	var worker_total := effective_worker_count()
	if worker_total > 1:
		_evolve_nutrients_parallel(dt, has_flow, worker_total)
		return
	var has_complex := not complex_nutrient.is_empty() and total_complex_mass() > 0.0
	var cols := ProtoConfig.ENV_COLS
	var rows := ProtoConfig.ENV_ROWS
	var total_cells := cols * rows
	var fw := dt * float(cols) / width
	var fh := dt * float(rows) / height
	var out_free := PackedFloat32Array()
	out_free.resize(total_cells * ProtoConfig.MOLECULE_COUNT)
	var out_complex := PackedFloat32Array()
	if has_complex:
		out_complex.resize(total_cells * ProtoConfig.MOLECULE_COUNT)
	if has_flow:
		for row in rows:
			for col in cols:
				var idx := row * cols + col
				var base := idx * ProtoConfig.MOLECULE_COUNT
				var vx := medium_velocity[idx].x
				var vy := medium_velocity[idx].y
				var li := row * cols + posmod(col - 1, cols)
				var ri := row * cols + posmod(col + 1, cols)
				var ti := posmod(row - 1, rows) * cols + col
				var bi := posmod(row + 1, rows) * cols + col
				var lb := li * ProtoConfig.MOLECULE_COUNT
				var rb := ri * ProtoConfig.MOLECULE_COUNT
				var tb := ti * ProtoConfig.MOLECULE_COUNT
				var bb := bi * ProtoConfig.MOLECULE_COUNT
				var ul := 0.5 * (vx + medium_velocity[li].x)
				var ur := 0.5 * (vx + medium_velocity[ri].x)
				var ut := 0.5 * (vy + medium_velocity[ti].y)
				var ub := 0.5 * (vy + medium_velocity[bi].y)
				var mem := membrane_cell_count > 0
				var side := membrane_inside[idx] if mem else 0
				var cl := ul * fw if (wrap or col > 0) and (not mem or membrane_inside[li] == side) else 0.0
				var cr := -ur * fw if (wrap or col < cols - 1) and (not mem or membrane_inside[ri] == side) else 0.0
				var ct := ut * fh if (wrap or row > 0) and (not mem or membrane_inside[ti] == side) else 0.0
				var cb := -ub * fh if (wrap or row < rows - 1) and (not mem or membrane_inside[bi] == side) else 0.0
				var l_src := lb if ul > 0.0 else base
				var r_src := base if ur > 0.0 else rb
				var t_src := tb if ut > 0.0 else base
				var b_src := base if ub > 0.0 else bb
				for k in ProtoConfig.MOLECULE_COUNT:
					out_free[base + k] = clampf(free_parts[base + k] + cl * free_parts[l_src + k] + cr * free_parts[r_src + k] + ct * free_parts[t_src + k] + cb * free_parts[b_src + k], 0.0, 1.0)
				if has_complex:
					for k in ProtoConfig.MOLECULE_COUNT:
						out_complex[base + k] = clampf(complex_parts[base + k] + cl * complex_parts[l_src + k] + cr * complex_parts[r_src + k] + ct * complex_parts[t_src + k] + cb * complex_parts[b_src + k], 0.0, ProtoConfig.COMPLEX_NUTRIENT_MAX)
	else:
		out_free = free_parts.duplicate()
		if has_complex:
			out_complex = complex_parts.duplicate()

	if nutrient_diffusion > 0.0:
		var coeff := minf(1.0, nutrient_diffusion * dt)
		var spread := coeff * 0.25
		var adv_free := out_free.duplicate()
		var adv_complex := out_complex.duplicate() if has_complex else PackedFloat32Array()
		if membrane_cell_count <= 0:
			var keep := 1.0 - coeff
			for row in rows:
				for col in cols:
					var idx := row * cols + col
					var base := idx * ProtoConfig.MOLECULE_COUNT
					var lb := _medium_index(col - 1, row) * ProtoConfig.MOLECULE_COUNT
					var rb := _medium_index(col + 1, row) * ProtoConfig.MOLECULE_COUNT
					var tb := _medium_index(col, row - 1) * ProtoConfig.MOLECULE_COUNT
					var bb := _medium_index(col, row + 1) * ProtoConfig.MOLECULE_COUNT
					for k in ProtoConfig.MOLECULE_COUNT:
						out_free[base + k] = clampf(keep * adv_free[base + k] + spread * (adv_free[lb + k] + adv_free[rb + k] + adv_free[tb + k] + adv_free[bb + k]), 0.0, 1.0)
					if has_complex:
						for k in ProtoConfig.MOLECULE_COUNT:
							out_complex[base + k] = clampf(keep * adv_complex[base + k] + spread * (adv_complex[lb + k] + adv_complex[rb + k] + adv_complex[tb + k] + adv_complex[bb + k]), 0.0, ProtoConfig.COMPLEX_NUTRIENT_MAX)
		else:
			var perm := membrane_permeability
			for row in rows:
				for col in cols:
					var idx := row * cols + col
					var base := idx * ProtoConfig.MOLECULE_COUNT
					var li := _medium_index(col - 1, row)
					var ri := _medium_index(col + 1, row)
					var ti := _medium_index(col, row - 1)
					var bi := _medium_index(col, row + 1)
					var side := membrane_inside[idx]
					var pl := 1.0 if membrane_inside[li] == side else perm
					var pr := 1.0 if membrane_inside[ri] == side else perm
					var pt := 1.0 if membrane_inside[ti] == side else perm
					var pb := 1.0 if membrane_inside[bi] == side else perm
					var lb := li * ProtoConfig.MOLECULE_COUNT
					var rb := ri * ProtoConfig.MOLECULE_COUNT
					var tb := ti * ProtoConfig.MOLECULE_COUNT
					var bb := bi * ProtoConfig.MOLECULE_COUNT
					for k in ProtoConfig.MOLECULE_COUNT:
						var f := adv_free[base + k]
						out_free[base + k] = clampf(f + spread * (pl * (adv_free[lb + k] - f) + pr * (adv_free[rb + k] - f) + pt * (adv_free[tb + k] - f) + pb * (adv_free[bb + k] - f)), 0.0, 1.0)
					if has_complex:
						for k in ProtoConfig.MOLECULE_COUNT:
							var fc := adv_complex[base + k]
							out_complex[base + k] = clampf(fc + spread * (pl * (adv_complex[lb + k] - fc) + pr * (adv_complex[rb + k] - fc) + pt * (adv_complex[tb + k] - fc) + pb * (adv_complex[bb + k] - fc)), 0.0, ProtoConfig.COMPLEX_NUTRIENT_MAX)
	nutrient = _totals_from_parts(out_free, 1.0)
	free_parts = out_free
	if has_complex:
		complex_nutrient = _totals_from_parts(out_complex, ProtoConfig.COMPLEX_NUTRIENT_MAX)
		complex_parts = out_complex


## Adds this step's chemical emission from every living unit into its cell.
## Parallel row-chunked nutrient advection + diffusion (v0.12).
func _evolve_nutrients_parallel(dt: float, has_flow: bool, worker_total: int) -> void:
	var has_complex := not complex_nutrient.is_empty() and total_complex_mass() > 0.0
	var cols := ProtoConfig.ENV_COLS
	var rows := ProtoConfig.ENV_ROWS
	var total_cells := cols * rows
	var mc := ProtoConfig.MOLECULE_COUNT
	var fw := dt * float(cols) / width
	var fh := dt * float(rows) / height
	var out_free := PackedFloat32Array()
	out_free.resize(total_cells * mc)
	var out_complex := PackedFloat32Array()
	if has_complex:
		out_complex.resize(total_cells * mc)
	var do_diff := nutrient_diffusion > 0.0
	var coeff := minf(1.0, nutrient_diffusion * dt)
	var spread := coeff * 0.25
	var keep := 1.0 - coeff
	var workers := clampi(mini(worker_total, maxi(2, rows / 2)), 1, rows)
	var tasks: Array = []
	var chunk_workers: Array = []
	for w in workers:
		var rs := int(float(rows) * float(w) / float(workers))
		var re := int(float(rows) * float(w + 1) / float(workers))
		if rs >= re:
			continue
		var worker := NutrientRowWorker.new()
		worker.cols = cols
		worker.rows = rows
		worker.row_start = rs
		worker.row_end = re
		worker.mc = mc
		worker.fw = fw
		worker.fh = fh
		worker.wrap = wrap
		worker.has_mem = membrane_cell_count > 0
		worker.perm = membrane_permeability
		worker.has_flow = has_flow
		worker.has_complex = has_complex
		worker.has_diff = do_diff
		worker.coeff = coeff
		worker.spread = spread
		worker.keep = keep
		worker.max_complex = ProtoConfig.COMPLEX_NUTRIENT_MAX
		worker.medium_velocity = medium_velocity
		worker.membrane_inside = membrane_inside
		worker.free_parts = free_parts
		worker.complex_parts = complex_parts
		worker.out_free_rows = PackedFloat32Array()
		worker.out_free_rows.resize((re - rs) * cols * mc)
		worker.out_complex_rows = PackedFloat32Array()
		if has_complex:
			worker.out_complex_rows.resize((re - rs) * cols * mc)
		var task_id := WorkerThreadPool.add_task(Callable(worker, "run"))
		tasks.append(task_id)
		chunk_workers.append(worker)
	for task_id in tasks:
		WorkerThreadPool.wait_for_task_completion(task_id)
	for worker in chunk_workers:
		var rs: int = worker.row_start
		var re: int = worker.row_end
		var chunk_len := (re - rs) * cols * mc
		var base_out := rs * cols * mc
		var free_rows: PackedFloat32Array = worker.out_free_rows
		for j in chunk_len:
			out_free[base_out + j] = free_rows[j]
		if has_complex:
			var complex_rows: PackedFloat32Array = worker.out_complex_rows
			for j in chunk_len:
				out_complex[base_out + j] = complex_rows[j]
	nutrient = _totals_from_parts(out_free, 1.0)
	free_parts = out_free
	if has_complex:
		complex_nutrient = _totals_from_parts(out_complex, ProtoConfig.COMPLEX_NUTRIENT_MAX)
		complex_parts = out_complex


func _emit_signal(dt: float) -> void:
	if not signal_enabled:
		return
	var total := ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	if signal_field.size() != total:
		reset_signal()
	var scale := ProtoConfig.SIGNAL_EMISSION_RATE * dt
	for unit in units:
		var idx := cell_index_at(unit.pos)
		var amount: float = scale * float(ProtoConfig.SIGNAL_STATE_EMISSION[unit.state]) * float(ProtoConfig.KIND_SIGNAL_EMISSION[unit.kind])
		signal_field[idx] = minf(ProtoConfig.SIGNAL_MAX, signal_field[idx] + amount)
	if cell_interactions_enabled and ProtoConfig.CELL_COLONY_SIGNAL_EMISSION > 0.0:
		var bonus: float = ProtoConfig.CELL_COLONY_SIGNAL_EMISSION * dt
		for v in vesicles:
			if v.cell_colony_id <= 0:
				continue
			var idx := cell_index_at(v.center)
			signal_field[idx] = minf(ProtoConfig.SIGNAL_MAX, signal_field[idx] + bonus)


## Advances the signal field: upwind advection by medium flow (blocked by
## membrane walls), diffusion scaled by membrane permeability, and exponential
## decay. Deterministic and independent of the colony RNG.
func _evolve_signal(dt: float) -> void:
	if not signal_enabled or signal_field.is_empty():
		return
	var cols := ProtoConfig.ENV_COLS
	var rows := ProtoConfig.ENV_ROWS
	var total := cols * rows
	if signal_field.size() != total:
		reset_signal()
	if native_enabled and native_available and _native != null:
		signal_field = _native.call("evolve_signal", dt, signal_field, medium_velocity,
			membrane_inside, membrane_cell_count, _has_medium_flow(), wrap,
			ProtoConfig.ENV_COLS, ProtoConfig.ENV_ROWS, width, height, signal_diffusion,
			signal_decay, membrane_permeability, ProtoConfig.SIGNAL_MAX)
		return
	var out := PackedFloat32Array()
	out.resize(total)
	var has_flow := _has_medium_flow()
	var max_signal: float = ProtoConfig.SIGNAL_MAX
	var coupled_done := false
	if has_flow:
		var fw := dt * float(cols) / width
		var fh := dt * float(rows) / height
		var mem := membrane_cell_count > 0 and membrane_inside.size() == total
		var coupled := signal_diffusion > 0.0
		var coeff := minf(1.0, signal_diffusion * dt) if coupled else 0.0
		var spread := coeff * 0.25
		var coupled_decay := exp(-signal_decay * dt) if signal_decay > 0.0 else 1.0
		var perm := membrane_permeability
		if coupled and not mem and not wrap:
			for row in rows:
				var base := row * cols
				for col in cols:
					var idx := base + col
					var vx := medium_velocity[idx].x
					var vy := medium_velocity[idx].y
					var f := signal_field[idx]
					var value := f
					if vx > 0.0:
						if col > 0:
							value += vx * fw * (signal_field[idx - 1] - f)
					elif vx < 0.0:
						if col < cols - 1:
							value += (-vx) * fw * (signal_field[idx + 1] - f)
					if vy > 0.0:
						if row > 0:
							value += vy * fh * (signal_field[idx - cols] - f)
					elif vy < 0.0:
						if row < rows - 1:
							value += (-vy) * fh * (signal_field[idx + cols] - f)
					var lb := idx - 1 if col > 0 else idx
					var rb := idx + 1 if col < cols - 1 else idx
					var tb := idx - cols if row > 0 else idx
					var bb := idx + cols if row < rows - 1 else idx
					value += spread * (signal_field[lb] + signal_field[rb] + signal_field[tb] + signal_field[bb] - 4.0 * f)
					value *= coupled_decay
					out[idx] = clampf(value, 0.0, max_signal)
			coupled_done = true
		else:
			for row in rows:
				for col in cols:
					var idx := row * cols + col
					var vx := medium_velocity[idx].x
					var vy := medium_velocity[idx].y
					var f := signal_field[idx]
					var side := membrane_inside[idx] if mem else 0
					var value := f
					if vx > 0.0:
						if wrap or col > 0:
							var li := row * cols + (posmod(col - 1, cols) if wrap else col - 1)
							if not mem or membrane_inside[li] == side:
								value += vx * fw * (signal_field[li] - f)
					elif vx < 0.0:
						if wrap or col < cols - 1:
							var ri := row * cols + (posmod(col + 1, cols) if wrap else col + 1)
							if not mem or membrane_inside[ri] == side:
								value += (-vx) * fw * (signal_field[ri] - f)
					if vy > 0.0:
						if wrap or row > 0:
							var ti := (posmod(row - 1, rows) if wrap else row - 1) * cols + col
							if not mem or membrane_inside[ti] == side:
								value += vy * fh * (signal_field[ti] - f)
					elif vy < 0.0:
						if wrap or row < rows - 1:
							var bi := (posmod(row + 1, rows) if wrap else row + 1) * cols + col
							if not mem or membrane_inside[bi] == side:
								value += (-vy) * fh * (signal_field[bi] - f)
					if coupled:
						var lb := _medium_index(col - 1, row)
						var rb := _medium_index(col + 1, row)
						var tb := _medium_index(col, row - 1)
						var bb := _medium_index(col, row + 1)
						var pl := 1.0 if (not mem or membrane_inside[lb] == side) else perm
						var pr := 1.0 if (not mem or membrane_inside[rb] == side) else perm
						var pt := 1.0 if (not mem or membrane_inside[tb] == side) else perm
						var pb := 1.0 if (not mem or membrane_inside[bb] == side) else perm
						value += spread * (pl * (signal_field[lb] - f) + pr * (signal_field[rb] - f) + pt * (signal_field[tb] - f) + pb * (signal_field[bb] - f))
						value *= coupled_decay
					out[idx] = clampf(value, 0.0, max_signal)
			if coupled:
				coupled_done = true
	else:
		out = signal_field.duplicate()

	var decay_factor := 1.0
	var decay_on := signal_decay > 0.0
	if decay_on:
		decay_factor = exp(-signal_decay * dt)

	if coupled_done:
		signal_field = out
		return
	if signal_diffusion > 0.0:
		var coeff := minf(1.0, signal_diffusion * dt)
		var spread := coeff * 0.25
		var next := PackedFloat32Array()
		next.resize(total)
		if membrane_cell_count <= 0:
			var keep := 1.0 - coeff
			if not wrap:
				for row in rows:
					var base := row * cols
					for col in cols:
						var idx := base + col
						var lb := idx - 1 if col > 0 else idx
						var rb := idx + 1 if col < cols - 1 else idx
						var tb := idx - cols if row > 0 else idx
						var bb := idx + cols if row < rows - 1 else idx
						var value := keep * out[idx] + spread * (out[lb] + out[rb] + out[tb] + out[bb])
						if decay_on:
							value *= decay_factor
						next[idx] = clampf(value, 0.0, max_signal)
			else:
				for row in rows:
					for col in cols:
						var idx := row * cols + col
						var lb := row * cols + posmod(col - 1, cols)
						var rb := row * cols + posmod(col + 1, cols)
						var tb := posmod(row - 1, rows) * cols + col
						var bb := posmod(row + 1, rows) * cols + col
						var value := keep * out[idx] + spread * (out[lb] + out[rb] + out[tb] + out[bb])
						if decay_on:
							value *= decay_factor
						next[idx] = clampf(value, 0.0, max_signal)
		else:
			var perm := membrane_permeability
			for row in rows:
				for col in cols:
					var idx := row * cols + col
					var li := _medium_index(col - 1, row)
					var ri := _medium_index(col + 1, row)
					var ti := _medium_index(col, row - 1)
					var bi := _medium_index(col, row + 1)
					var side := membrane_inside[idx]
					var pl := 1.0 if membrane_inside[li] == side else perm
					var pr := 1.0 if membrane_inside[ri] == side else perm
					var pt := 1.0 if membrane_inside[ti] == side else perm
					var pb := 1.0 if membrane_inside[bi] == side else perm
					var f := out[idx]
					var value := f + spread * (pl * (out[li] - f) + pr * (out[ri] - f) + pt * (out[ti] - f) + pb * (out[bi] - f))
					if decay_on:
						value *= decay_factor
					next[idx] = clampf(value, 0.0, max_signal)
		out = next
	elif decay_on:
		for i in total:
			out[i] = clampf(out[i] * decay_factor, 0.0, max_signal)
	signal_field = out

func _totals_from_parts(parts: PackedFloat32Array, max_value: float) -> PackedFloat32Array:
	var total_cells := ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	var totals := PackedFloat32Array()
	totals.resize(total_cells)
	for cell in total_cells:
		var base := cell * ProtoConfig.MOLECULE_COUNT
		var total := parts[base] + parts[base + 1] + parts[base + 2] + parts[base + 3] + parts[base + 4]
		if total > max_value:
			var scale := max_value / total
			for k in ProtoConfig.MOLECULE_COUNT:
				parts[base + k] *= scale
			total = max_value
		totals[cell] = maxf(0.0, total)
	return totals


# --- Simulation step -------------------------------------------------------


## Advances the world by one fixed step of [constant ProtoConfig.FIXED_DT].
func step() -> void:
	var dt: float = ProtoConfig.FIXED_DT
	_update_medium_fields()
	var n := units.size()
	if n == 0:
		_update_vesicles(dt)
		_emit_signal(dt)
		_evolve_medium(dt)
		_evolve_nutrients(dt)
		_evolve_signal(dt)
		_regenerate_complex(dt)
		_regenerate_nutrient(dt)
		_update_medium_fields()
		time += dt
		step_count += 1
		_recount()
		_update_goal(dt)
		return

	var accel: Array = []
	var ignite: Array = []
	var conjugation_candidates: Array = []
	var agg_parent: Array = []
	accel.resize(n)
	ignite.resize(n)
	agg_parent.resize(n)
	for i in n:
		accel[i] = Vector2.ZERO
		ignite[i] = false
		agg_parent[i] = i

	# 1. Rebuild the uniform-grid spatial hash (cell size = effect range).
	var range_sq := maxf(1.0, effect_range)
	var cols := int(ceil(width / range_sq))
	var rows := int(ceil(height / range_sq))
	var buckets := {}
	for i in n:
		var unit: Unit = units[i]
		var key := _cell_key(_cell_of(unit.pos, range_sq), cols)
		if buckets.has(key):
			buckets[key].append(i)
		else:
			buckets[key] = [i]

	# 2. Pairwise interactions: only the 3x3 neighbourhood of cells can be
	#    within the effect range. Each pair (i < j) is handled once.
	#    v0.16: the C++ GDExtension builds the spatial hash, pair list and LJ
	#    force pass, then GDScript resolves the stateful contacts in the same
	#    pair order; without the extension the original GDScript paths run.
	if native_enabled and native_available and _native != null:
		_apply_pairs_native(n, accel, ignite, dt, conjugation_candidates, agg_parent)
	else:
		var parallel_pairs := effective_worker_count() > 1
		if parallel_pairs:
			var pair_list := _build_pair_list(n, cols, rows, buckets, range_sq)
			var pair_total := pair_list.size() / 2
			if pair_total >= 64:
				_apply_pairs_parallel(n, pair_list, pair_total, accel, ignite, dt, conjugation_candidates, agg_parent)
			else:
				parallel_pairs = false
		if not parallel_pairs:
			for i in n:
				var unit: Unit = units[i]
				var cell := _cell_of(unit.pos, range_sq)
				for oy in range(-1, 2):
					for ox in range(-1, 2):
						var cx := cell.x + ox
						var cy := cell.y + oy
						if wrap:
							cx = posmod(cx, cols)
							cy = posmod(cy, rows)
						elif cx < 0 or cy < 0 or cx >= cols or cy >= rows:
							continue
						var key := cy * cols + cx
						if not buckets.has(key):
							continue
						for j in buckets[key]:
							if j <= i:
								continue
							_process_pair(i, j, accel, ignite, dt, conjugation_candidates, agg_parent)

	# Contact links define aggregate membership for this step; vesicle
	# members stay one colony even when contacts separate.
	_union_vesicle_members(agg_parent)
	_compute_aggregate_sizes(n, agg_parent, dt)
	_update_vesicles(dt)
	_apply_lipid_cohesion(accel)
	_apply_cell_recognition(accel)
	_apply_cell_chemotaxis(accel)

	# 3. Integrate motion: LJ + pressure acceleration, medium drag, speed cap.
	var heading_blend := 1.0 - exp(-ProtoConfig.HEADING_TURN_RATE * dt)
	var sense_cols: int = ProtoConfig.ENV_COLS
	var sense_rows: int = ProtoConfig.ENV_ROWS
	var sense_inv_w: float = float(sense_cols) / width
	var sense_inv_h: float = float(sense_rows) / height
	var sense_fast: bool = not wrap and membrane_cell_count == 0
	var taxis_active: bool = taxis_strength > 0.0
	var taxis_base: float = taxis_strength
	var kind_taxis = ProtoConfig.KIND_TAXIS_SCALE
	var signal_active: bool = signal_enabled and not signal_field.is_empty() and signal_sensitivity > 0.0
	var kind_signal = ProtoConfig.KIND_SIGNAL_SENSE
	var gene_min: float = ProtoConfig.GENE_MIN
	var gene_max: float = ProtoConfig.GENE_MAX
	var sense_eps_sq: float = ProtoConfig.TAXIS_GRADIENT_EPSILON * ProtoConfig.TAXIS_GRADIENT_EPSILON
	var brownian_on: bool = brownian_enabled and medium_drag > 0.0
	var brownian_scale: float = 0.0
	if brownian_on:
		brownian_scale = ProtoConfig.BROWNIAN_THERMAL_SPEED * sqrt(2.0 * medium_drag * dt)
	# v0.19: aggregate-scale collective Brownian drift and tumbling.
	var agg_brownian: Array = _compute_aggregate_brownian_kicks(agg_parent, brownian_on, brownian_scale)
	var agg_roots: PackedInt32Array = agg_brownian[0]
	var agg_kicks: Dictionary = agg_brownian[1]
	var membrane_by_id: Dictionary = _unit_map() if (vesicles_enabled and not vesicles.is_empty()) else {}
	for i in n:
		var unit: Unit = units[i]
		var a_vec: Vector2 = accel[i]
		if a_vec.length() > ProtoConfig.LJ_MAX_ACCEL:
			a_vec = a_vec.normalized() * ProtoConfig.LJ_MAX_ACCEL
		var cell := cell_index_at(unit.pos)
		var unit_area := PI * unit.radius * unit.radius
		var p_accel: Vector2 = _pressure_accel[cell] * (unit_area / unit.mass) * ProtoConfig.MEDIUM_PRESSURE_FORCE_SCALE
		if p_accel.length() > ProtoConfig.MEDIUM_PRESSURE_ACCEL_MAX:
			p_accel = p_accel.normalized() * ProtoConfig.MEDIUM_PRESSURE_ACCEL_MAX
		unit.vel += (a_vec + p_accel) * dt
		var med_v := medium_velocity[cell]
		var rho_ratio := medium_density[cell] / ProtoConfig.MEDIUM_REST_DENSITY
		var drag_factor := exp(-medium_drag * rho_ratio * dt)
		unit.vel = med_v + (unit.vel - med_v) * drag_factor
		if brownian_on and rho_ratio > 0.0:
			# Langevin thermal kick (v0.9): fluctuation-dissipation scaled by
			# local medium density and mass; vanishes when medium_drag is 0.
			var kick_sigma: float = brownian_scale * unit.thermal_scale * sqrt(rho_ratio)
			unit.vel.x += brownian_rng.randfn(0.0, kick_sigma)
			unit.vel.y += brownian_rng.randfn(0.0, kick_sigma)
			# v0.19: shared aggregate drift + tumbling gives a cluster a
			# visible center-of-mass random walk and rotation.
			var agg_root: int = agg_roots[i]
			if agg_root >= 0:
				var grant: Array = agg_kicks[agg_root]
				var rel_center: Vector2 = _delta(grant[2], unit.pos)
				var shared: Vector2 = grant[0] + Vector2(-rel_center.y, rel_center.x) * float(grant[1])
				unit.vel += shared * sqrt(rho_ratio)
		var speed := unit.vel.length()
		var speed_limit := ProtoConfig.MAX_SPEED * clampf(unit.genes[ProtoConfig.Gene.MOTILITY], ProtoConfig.GENE_MIN, ProtoConfig.GENE_MAX) * unit.speed_scale
		if speed > speed_limit:
			unit.vel = unit.vel / speed * speed_limit
		var old_pos := unit.pos
		unit.pos += unit.vel * dt
		if unit.membrane_entry_grace > 0.0:
			unit.membrane_entry_grace = maxf(0.0, unit.membrane_entry_grace - dt)
		if unit.membrane_exit_grace > 0.0:
			unit.membrane_exit_grace = maxf(0.0, unit.membrane_exit_grace - dt)
		_apply_boundary(unit)
		if membrane_cell_count > 0:
			_apply_membrane_collision(unit, old_pos, dt)
		if vesicles_enabled and not vesicles.is_empty():
			_apply_membrane_permeability(unit, membrane_by_id)
		# Active steering (v0.8): sense the local resource gradient and steer
		# the heading toward it. Steering never alters linear velocity/energy.
		var steering := false
		var steering_angle := 0.0
		var steering_scale: float = 0.0
		var taxis_weight: float = 0.0
		var signal_weight: float = 0.0
		if taxis_active:
			taxis_weight = taxis_base * kind_taxis[unit.kind]
		if signal_active:
			signal_weight = signal_sensitivity * kind_signal[unit.kind]
		var gxs: float = 0.0
		var gys: float = 0.0
		if taxis_weight > 0.0 or signal_weight > 0.0:
			if taxis_weight > 0.0:
				var raw_x: float = 0.0
				var raw_y: float = 0.0
				var have_grad := false
				if sense_fast:
					var gcx := clampi(int(floor(unit.pos.x * sense_inv_w)), 0, sense_cols - 1)
					var gcy := clampi(int(floor(unit.pos.y * sense_inv_h)), 0, sense_rows - 1)
					if gcx > 0 and gcx < sense_cols - 1 and gcy > 0 and gcy < sense_rows - 1:
						# Same weighted 3x3 stencil as resource_gradient_at(), inlined
						# for the common interior, non-wrapping, membrane-free case.
						var sc: int = gcy * sense_cols + gcx
						var c_l := sc - 1
						var c_r := sc + 1
						var c_u := sc - sense_cols
						var c_d := sc + sense_cols
						var c_ul := c_u - 1
						var c_ur := c_u + 1
						var c_dl := c_d - 1
						var c_dr := c_d + 1
						var r_l: float = nutrient[c_l] + complex_nutrient[c_l]
						var r_r: float = nutrient[c_r] + complex_nutrient[c_r]
						var r_u: float = nutrient[c_u] + complex_nutrient[c_u]
						var r_d: float = nutrient[c_d] + complex_nutrient[c_d]
						var r_ul: float = nutrient[c_ul] + complex_nutrient[c_ul]
						var r_ur: float = nutrient[c_ur] + complex_nutrient[c_ur]
						var r_dl: float = nutrient[c_dl] + complex_nutrient[c_dl]
						var r_dr: float = nutrient[c_dr] + complex_nutrient[c_dr]
						raw_x = (r_r - r_l) + 0.5 * (r_ur - r_ul + r_dr - r_dl)
						raw_y = (r_d - r_u) + 0.5 * (r_dr - r_ur + r_dl - r_ul)
						have_grad = true
				if not have_grad:
					var grad := resource_gradient_at(unit.pos)
					raw_x = grad.x
					raw_y = grad.y
				gxs += raw_x * taxis_weight
				gys += raw_y * taxis_weight
			if signal_weight > 0.0:
				var sgx: float = 0.0
				var sgy: float = 0.0
				var s_inline := false
				if sense_fast and signal_field.size() == sense_cols * sense_rows:
					var scx := clampi(int(floor(unit.pos.x * sense_inv_w)), 0, sense_cols - 1)
					var scy := clampi(int(floor(unit.pos.y * sense_inv_h)), 0, sense_rows - 1)
					if scx > 0 and scx < sense_cols - 1 and scy > 0 and scy < sense_rows - 1:
						var scell: int = scy * sense_cols + scx
						var sl: int = scell - 1
						var sr: int = scell + 1
						var su: int = scell - sense_cols
						var sd: int = scell + sense_cols
						var sul: int = su - 1
						var sur: int = su + 1
						var sdl: int = sd - 1
						var sdr: int = sd + 1
						var v_l: float = signal_field[sl]
						var v_r: float = signal_field[sr]
						var v_u: float = signal_field[su]
						var v_d: float = signal_field[sd]
						var v_ul: float = signal_field[sul]
						var v_ur: float = signal_field[sur]
						var v_dl: float = signal_field[sdl]
						var v_dr: float = signal_field[sdr]
						sgx = (v_r - v_l) + 0.5 * (v_ur - v_ul + v_dr - v_dl)
						sgy = (v_d - v_u) + 0.5 * (v_dr - v_ur + v_dl - v_ul)
						s_inline = true
				if not s_inline:
					var sgrad := signal_gradient_at(unit.pos)
					sgx = sgrad.x
					sgy = sgrad.y
				gxs += sgx * signal_weight
				gys += sgy * signal_weight
			if gxs * gxs + gys * gys >= sense_eps_sq:
				steering = true
				steering_angle = atan2(gys, gxs)
				steering_scale = maxf(taxis_weight, signal_weight) * clampf(unit.genes[ProtoConfig.Gene.MOTILITY], gene_min, gene_max)
		var rod_follows_velocity: bool = unit.kind == ProtoConfig.Kind.ROD and unit.vel.length_squared() > ProtoConfig.HEADING_MIN_SPEED * ProtoConfig.HEADING_MIN_SPEED and not steering
		if rod_follows_velocity:
			# The rod keeps its original velocity-facing steering rule when it
			# is not actively steering toward a sensed gradient.
			unit.heading = lerp_angle(unit.heading, unit.vel.angle(), heading_blend)
			unit.ang_vel = 0.0
		else:
			var spin_drag := exp(-ProtoConfig.ANGULAR_DRAG_SCALE * medium_drag * rho_ratio * dt)
			unit.ang_vel *= spin_drag
			var spin_limit: float = ProtoConfig.MAX_ANGULAR_SPEED * ProtoConfig.KIND_SPIN_SCALE[unit.kind]
			unit.ang_vel = clampf(unit.ang_vel, -spin_limit, spin_limit)
			if steering:
				var angle_err := wrapf(steering_angle - unit.heading, -PI, PI)
				var desired_spin := clampf(angle_err * ProtoConfig.TAXIS_TURN_GAIN * steering_scale, -spin_limit, spin_limit)
				unit.ang_vel = move_toward(unit.ang_vel, desired_spin, ProtoConfig.TAXIS_ANGULAR_ACCEL * steering_scale * dt)
			unit.heading = wrapf(unit.heading + unit.ang_vel * dt, -PI, PI)

	# v0.15: open lipid chains slide together; closed vesicles follow their shells.
	if not membrane_links.is_empty():
		_apply_membrane_chain_bonds()
	if not vesicles.is_empty():
		_sync_vesicle_geometry()
		_refresh_membranes()
	# Recompute fields at the new positions: free volume limits nutrient uptake.
	_update_medium_fields()

	# 4. Energy uptake, metabolism, leakage and nutrient consumption.
	_consumption.fill(0.0)
	var energy_cell_by_id := {}
	if vesicles_enabled and not vesicles.is_empty():
		for v in vesicles:
			energy_cell_by_id[v.id] = v
	for i in n:
		var unit: Unit = units[i]
		var cap := unit.capacity
		var ratio := unit.energy / cap
		var met := metabolism_scale
		var eff := clampf(unit.genes[ProtoConfig.Gene.EFFICIENCY], ProtoConfig.GENE_MIN, ProtoConfig.GENE_MAX)
		var motility := clampf(unit.genes[ProtoConfig.Gene.MOTILITY], ProtoConfig.GENE_MIN, ProtoConfig.GENE_MAX)
		var mot_cost := (ProtoConfig.MOTILITY_COST_BASE + ProtoConfig.MOTILITY_COST_QUADRATIC * motility * motility) * unit.kind_metabolism
		var cell := cell_index_at(unit.pos)
		var q := nutrient[cell]
		var availability := 1.0 - solid_fraction[cell]
		var q_base := q if unit.nutrient_exponent == 1.0 else pow(q, unit.nutrient_exponent)
		var q_eff := q_base * availability
		var absorb_kind := unit.absorb_scale * eff
		var cargo_cell = energy_cell_by_id.get(unit.vesicle_id) if unit.vesicle_id != 0 else null
		if cargo_cell != null and unit.kind != ProtoConfig.Kind.LIPID:
			absorb_kind *= ProtoConfig.CELL_INTERIOR_ABSORB_BONUS
		if cell_interactions_enabled and cargo_cell != null and cargo_cell.role == ProtoConfig.CELL_ROLE_ABSORBER:
			absorb_kind *= ProtoConfig.CELL_ROLE_ABSORBER_UPTAKE_SCALE
		var light_gain := 0.0
		match unit.state:
			ProtoConfig.State.REST:
				var absorb_rest := ProtoConfig.ABSORB_REST * light * q_eff * absorb_kind
				light_gain = absorb_rest * met * cap * dt
				unit.energy += (absorb_rest - ProtoConfig.LEAK_REST * mot_cost) * met * cap * dt
			ProtoConfig.State.ACTIVE:
				var absorb := ProtoConfig.ABSORB_ACTIVE_LOW
				if ratio >= ProtoConfig.REST_TO_ACTIVE:
					absorb = ProtoConfig.ABSORB_ACTIVE_HIGH
				var absorb_active := absorb * light * q_eff * absorb_kind
				light_gain = absorb_active * met * cap * dt
				unit.energy += (absorb_active - ProtoConfig.METABOLIC_ACTIVE * mot_cost) * met * cap * dt
			ProtoConfig.State.CHARGED:
				unit.energy -= ProtoConfig.LEAK_CHARGED * met * mot_cost * cap * dt
			ProtoConfig.State.SPENT:
				pass
		if light_gain > 0.0 and unit.kind == ProtoConfig.Kind.LIPID:
			var shell_cell = energy_cell_by_id.get(unit.vesicle_id) if unit.vesicle_id != 0 else null
			if shell_cell != null:
				var pool_share := minf(light_gain * ProtoConfig.CELL_ENERGY_REDIRECT_SHARE, maxf(0.0, shell_cell.energy_capacity - shell_cell.energy_pool))
				pool_share = minf(pool_share, maxf(0.0, unit.energy))
				if pool_share > 0.0:
					unit.energy -= pool_share
					shell_cell.energy_pool = minf(shell_cell.energy_capacity, shell_cell.energy_pool + pool_share)
		if light_gain > 0.0:
			_consumption[cell] += light_gain / ProtoConfig.NUTRIENT_ENERGY_PER_CELL * nutrient_use_scale * unit.nutrient_use_kind_scale
		unit.energy = clampf(unit.energy, 0.0, cap)

	# Apply this step's nutrient consumption, medium/nutrient transport, regrowth.
	for i in nutrient.size():
		nutrient[i] = clampf(nutrient[i] - _consumption[i], 0.0, 1.0)
	_apply_complex_metabolism(dt)
	_emit_signal(dt)
	_evolve_medium(dt)
	_evolve_nutrients(dt)
	_evolve_signal(dt)
	_regenerate_complex(dt)
	_regenerate_nutrient(dt)
	_apply_colony_sharing(dt)
	_apply_cell_energy(dt)

	# 5. State machine and state timers.
	for i in n:
		var unit: Unit = units[i]
		unit.state_timer += dt
		var ratio := unit.energy / unit.capacity
		match unit.state:
			ProtoConfig.State.REST:
				if ratio >= ProtoConfig.REST_TO_ACTIVE or (ignite[i] and ratio > 0.0):
					unit.state = ProtoConfig.State.ACTIVE
					unit.state_timer = 0.0
			ProtoConfig.State.ACTIVE:
				if ratio >= ProtoConfig.ACTIVE_TO_CHARGED:
					unit.state = ProtoConfig.State.CHARGED
					unit.state_timer = 0.0
				elif ratio <= ProtoConfig.ACTIVE_TO_SPENT:
					unit.state = ProtoConfig.State.SPENT
					unit.state_timer = 0.0
			ProtoConfig.State.CHARGED:
				if ratio <= ProtoConfig.CHARGED_TO_ACTIVE:
					unit.state = ProtoConfig.State.ACTIVE
					unit.state_timer = 0.0
			ProtoConfig.State.SPENT:
				if unit.state_timer >= ProtoConfig.SPENT_TO_REST_TIME - 0.000001:
					unit.state = ProtoConfig.State.REST
					unit.state_timer = 0.0

	# 6. Age, cooldowns and senescence. In particle-conserving mode age and
	# cooldowns advance, but no unit dies of old age.
	var dead: Array = []
	dead.resize(n)
	for i in n:
		dead[i] = false
	if particle_conservation:
		_apply_aging(dt)
	else:
		_apply_senescence(dt, dead)

	# 7. Resolve conjugation candidates greedily (lexicographic pair order).
	# v0.11: conjugation is non-lethal horizontal gene transfer; both cells
	# remain in the world and keep their body/energy.
	conjugation_candidates.sort_custom(_pair_less)
	var conjugated: Array = []
	conjugated.resize(n)
	for i in n:
		conjugated[i] = false
	_apply_conjugations(conjugation_candidates, dead, conjugated)

	# Rebuild the unit array in original order, dropping only dead units.
	var rebuilt_units: Array = []
	for i in n:
		if dead[i]:
			continue
		rebuilt_units.append(units[i])
	units = rebuilt_units

	# 8. Divisions in original order; children are appended at the end.
	# Particle-conserving mode leaves the unit list untouched here.
	_prune_vesicles()
	_sync_vesicle_geometry()
	_refresh_membranes()
	# v0.24: cell division keeps every particle; it is independent of the
	# single-unit division rule that particle-conserving worlds skip.
	_apply_cell_divisions()
	if not particle_conservation:
		_apply_divisions()
	_sync_vesicle_geometry()
	_refresh_membranes()
	_update_cell_colonies(dt)
	_update_cell_lifecycles(dt)
	_sync_vesicle_geometry()
	_refresh_membranes()
	_update_medium_fields()

	# 9. Statistics and goal tracking.
	time += dt
	step_count += 1
	_recount()
	_update_goal(dt)


func lj_force_scalar(kind_a: int, kind_b: int, dist: float) -> float:
	var rc := maxf(1.0, effect_range)
	if force_strength == 0.0 or dist >= rc:
		return 0.0
	var r_eq: float = ProtoConfig.KIND_RADIUS[kind_a] + ProtoConfig.KIND_RADIUS[kind_b]
	var soft: float = ProtoConfig.LJ_SOFTENING * r_eq
	var sigma := sqrt(r_eq * r_eq + soft * soft) / pow(2.0, 1.0 / 6.0)
	var r_eff := sqrt(dist * dist + soft * soft)
	if r_eff < 0.0001:
		r_eff = 0.0001
	var sr := sigma / r_eff
	var s6 := pow(sr, 6.0)
	var s12 := s6 * s6
	var well: float = ProtoConfig.PAIR_WELL_MATRIX[kind_a][kind_b]
	var force := 0.0
	if well <= 0.0:
		force = (24.0 * force_strength * sigma / r_eff) * (2.0 * s12)
	else:
		var eps := force_strength * well * sigma
		force = (24.0 * eps / r_eff) * (2.0 * s12 - s6)
	var r_switch := rc * ProtoConfig.LJ_SWITCH_FRACTION
	if dist > r_switch:
		var t := clampf((dist - r_switch) / maxf(0.0001, rc - r_switch), 0.0, 1.0)
		force *= 1.0 - t * t * (3.0 - 2.0 * t)
	if (kind_a == ProtoConfig.Kind.LIPID) != (kind_b == ProtoConfig.Kind.LIPID):
		force *= ProtoConfig.LIPID_NONLIPID_FORCE_SCALE
	return force


func _agg_find(parent: Array, x: int) -> int:
	var root := x
	while int(parent[root]) != root:
		root = int(parent[root])
	while int(parent[x]) != root:
		var nxt: int = int(parent[x])
		parent[x] = root
		x = nxt
	return root


func _kinds_form_aggregate(kind_a: int, kind_b: int) -> bool:
	# v0.19: lipids and non-lipids pass through each other instead of linking
	# into a single aggregate, so particles can cross lipid clusters and cell walls.
	return (kind_a == ProtoConfig.Kind.LIPID) == (kind_b == ProtoConfig.Kind.LIPID)


func _agg_union(parent: Array, a: int, b: int) -> void:
	var ra := _agg_find(parent, a)
	var rb := _agg_find(parent, b)
	if ra == rb:
		return
	if ra < rb:
		parent[rb] = ra
	else:
		parent[ra] = rb


func _compute_aggregate_sizes(n: int, parent: Array, dt: float = 0.0) -> void:
	# v0.13: keep a persistent colony id/age for each connected aggregate.
	# A component keeps the smallest previous colony id it contains (if that
	# id is not already claimed by an earlier split-off component), otherwise
	# it receives a new id. Merged/new components start from age 0 (merges keep
	# the surviving id's age if it was already used in an earlier component,
	# otherwise continue its previous age).
	var old_ages := _colony_ages
	var sizes := {}
	var min_old := {}
	var roots: Array = []
	for i in n:
		var root := _agg_find(parent, i)
		if not sizes.has(root):
			sizes[root] = 0
			roots.append(root)
		sizes[root] = int(sizes[root]) + 1
		var old_id: int = units[i].colony_id
		if old_id > 0:
			if not min_old.has(root) or old_id < int(min_old[root]):
				min_old[root] = old_id
	var assigned := {}
	var new_ages := {}
	var used_ids := {}
	for root in roots:
		var size: int = int(sizes[root])
		if size >= ProtoConfig.AGGREGATE_MIN_SIZE:
			var base_id: int = int(min_old.get(root, 0))
			var cid := base_id
			if cid <= 0 or used_ids.has(cid):
				cid = _next_colony_id
				_next_colony_id += 1
				var age := 0.0
				assigned[root] = [cid, age]
			else:
				var age := float(old_ages.get(cid, 0.0)) + (dt if dt > 0.0 else 0.0)
				assigned[root] = [cid, age]
			used_ids[cid] = true
			new_ages[cid] = float(assigned[root][1])
		else:
			assigned[root] = [0, 0.0]
	for i in n:
		var root := _agg_find(parent, i)
		var unit: Unit = units[i]
		unit.aggregate_key = root
		unit.aggregate_size = int(sizes[root])
		var info: Array = assigned[root]
		unit.colony_id = int(info[0])
		unit.colony_age = float(info[1])
	_colony_ages = new_ages


func _unit_parts_ready(unit: Unit) -> void:
	if unit.gut.size() != ProtoConfig.MOLECULE_COUNT:
		unit.gut.resize(ProtoConfig.MOLECULE_COUNT)
		unit.gut.fill(0.0)
	if unit.waste.size() != ProtoConfig.MOLECULE_COUNT:
		unit.waste.resize(ProtoConfig.MOLECULE_COUNT)
		unit.waste.fill(0.0)


## Adds [param amount] of free monomers uniformly into [param cell], respecting
## the free-nutrient capacity of 1.
func _add_free_uniform(cell: int, amount: float) -> void:
	if amount <= 0.0:
		return
	var old_q := nutrient[cell]
	var new_q := clampf(old_q + amount, 0.0, 1.0)
	var added := new_q - old_q
	if added <= 0.0:
		return
	var base := cell * ProtoConfig.MOLECULE_COUNT
	var share := added / float(ProtoConfig.MOLECULE_COUNT)
	for k in ProtoConfig.MOLECULE_COUNT:
		free_parts[base + k] = clampf(free_parts[base + k] + share, 0.0, 1.0)
	nutrient[cell] = new_q


## Adds up to [param amount] of complex molecules with the composition of
## [param source] into [param cell], respecting COMPLEX_NUTRIENT_MAX.
func _add_complex_from_parts(cell: int, source: PackedFloat32Array, amount: float) -> void:
	if amount <= 0.0 or source.size() != ProtoConfig.MOLECULE_COUNT:
		return
	var src_sum := 0.0
	for k in ProtoConfig.MOLECULE_COUNT:
		src_sum += maxf(0.0, source[k])
	if src_sum <= 0.0:
		return
	var old_total := complex_nutrient[cell]
	var room := maxf(0.0, ProtoConfig.COMPLEX_NUTRIENT_MAX - old_total)
	var add := minf(amount, room)
	if add <= 0.0:
		return
	var frac := add / src_sum
	var base := cell * ProtoConfig.MOLECULE_COUNT
	for k in ProtoConfig.MOLECULE_COUNT:
		complex_parts[base + k] = maxf(0.0, complex_parts[base + k] + maxf(0.0, source[k]) * frac)
	complex_nutrient[cell] = clampf(old_total + add, 0.0, ProtoConfig.COMPLEX_NUTRIENT_MAX)


## Adds up to [param amount] of monomer waste with the composition of
## [param source] into the free nutrient field of [param cell].
func _add_free_from_parts(cell: int, source: PackedFloat32Array, amount: float) -> void:
	if amount <= 0.0 or source.size() != ProtoConfig.MOLECULE_COUNT:
		return
	var src_sum := 0.0
	for k in ProtoConfig.MOLECULE_COUNT:
		src_sum += maxf(0.0, source[k])
	if src_sum <= 0.0:
		return
	var old_q := nutrient[cell]
	var room := maxf(0.0, 1.0 - old_q)
	var add := minf(amount, room)
	if add <= 0.0:
		return
	var frac := add / src_sum
	var base := cell * ProtoConfig.MOLECULE_COUNT
	for k in ProtoConfig.MOLECULE_COUNT:
		free_parts[base + k] = clampf(free_parts[base + k] + maxf(0.0, source[k]) * frac, 0.0, 1.0)
	nutrient[cell] = clampf(old_q + add, 0.0, 1.0)


## Integrated nutrient uptake, digestion and waste excretion. Units in
## aggregates (size >= AGGREGATE_MIN_SIZE) perform these processes at full
## rate; solitary units are scaled by SOLITARY_ACTIVITY_FACTOR (also used for
## their gut capacity, see aggregate_activity_factor).
func aggregate_activity_factor(unit: Unit) -> float:
	if unit.aggregate_size >= ProtoConfig.AGGREGATE_MIN_SIZE:
		return 1.0
	return ProtoConfig.SOLITARY_ACTIVITY_FACTOR


func gut_capacity_of(unit: Unit) -> float:
	return ProtoConfig.GUT_CAPACITY_PER_MASS * maxf(0.2, unit.mass) * aggregate_activity_factor(unit)


func _apply_complex_metabolism(dt: float) -> void:
	if native_enabled and native_available and _native != null:
		_apply_complex_metabolism_native(dt)
		return
	for unit in units:
		_unit_parts_ready(unit)
		var cell := cell_index_at(unit.pos)
		var base := cell * ProtoConfig.MOLECULE_COUNT
		var agg_factor := aggregate_activity_factor(unit)
		var gut_cap := gut_capacity_of(unit)
		var gut_sum := 0.0
		for k in ProtoConfig.MOLECULE_COUNT:
			gut_sum += unit.gut[k]
		# --- Uptake from dissolved complex molecules ---------------------
		var q_complex := complex_nutrient[cell]
		if q_complex > 0.000001:
			var room := maxf(0.0, gut_cap - gut_sum)
			if room > 0.000001:
				var solid := solid_fraction[cell] if cell < solid_fraction.size() else 0.0
				var want: float = ProtoConfig.AGGREGATE_UPTAKE_RATE * agg_factor * ProtoConfig.KIND_UPTAKE_SCALE[unit.kind] * maxf(0.2, unit.mass) * dt * (1.0 - solid)
				var take := minf(minf(room, q_complex), want)
				if take > 0.0000001:
					var frac := take / q_complex
					var remaining := 0.0
					for k in ProtoConfig.MOLECULE_COUNT:
						var part_take := complex_parts[base + k] * frac
						complex_parts[base + k] = maxf(0.0, complex_parts[base + k] - part_take)
						unit.gut[k] += part_take
						remaining += complex_parts[base + k]
					complex_nutrient[cell] = clampf(remaining, 0.0, ProtoConfig.COMPLEX_NUTRIENT_MAX)
					gut_sum += take
					uptake_total += take
		# --- Excretion of existing monomer waste into free nutrient ------
		var excrete_rate: float = ProtoConfig.AGGREGATE_EXCRETE_RATE * agg_factor * ProtoConfig.KIND_EXCRETE_SCALE[unit.kind] * dt
		excrete_rate = minf(1.0, excrete_rate)
		if excrete_rate > 0.0:
			var q_free := nutrient[cell]
			for k in ProtoConfig.MOLECULE_COUNT:
				var amount: float = unit.waste[k] * excrete_rate
				if amount <= 0.0:
					continue
				var room_free := maxf(0.0, 1.0 - q_free)
				var take_free := minf(amount, room_free)
				if take_free <= 0.0:
					continue
				unit.waste[k] = maxf(0.0, unit.waste[k] - take_free)
				free_parts[base + k] = clampf(free_parts[base + k] + take_free, 0.0, 1.0)
				q_free = clampf(q_free + take_free, 0.0, 1.0)
				excrete_total += take_free
			nutrient[cell] = q_free
		# --- Digestion: own monomer kind yields energy, others become waste
		var digest_rate: float = ProtoConfig.AGGREGATE_DIGEST_RATE * agg_factor * ProtoConfig.KIND_DIGEST_SCALE[unit.kind] * dt
		digest_rate = minf(1.0, digest_rate)
		var gain := 0.0
		if digest_rate > 0.0:
			for k in ProtoConfig.MOLECULE_COUNT:
				var amount: float = unit.gut[k] * digest_rate
				if amount <= 0.0:
					continue
				unit.gut[k] = maxf(0.0, unit.gut[k] - amount)
				digest_total += amount
				if k == unit.kind:
					gain += amount * ProtoConfig.NUTRIENT_ENERGY_PER_CELL * ProtoConfig.DIGEST_ENERGY_YIELD
				else:
					unit.waste[k] += amount
		if gain > 0.0:
			unit.energy = clampf(unit.energy + gain, 0.0, unit.capacity)
		# --- Cap an over-full gut, moving overflow into waste -------------
		var gut_after := 0.0
		for k in ProtoConfig.MOLECULE_COUNT:
			gut_after += unit.gut[k]
		if gut_after > gut_cap + 0.000001 and gut_after > 0.0:
			var keep_scale := gut_cap / gut_after
			for k in ProtoConfig.MOLECULE_COUNT:
				var kept: float = unit.gut[k] * keep_scale
				unit.waste[k] += unit.gut[k] - kept
				unit.gut[k] = kept


## v0.16: C++ GDExtension complex-metabolism kernel. Packs the per-unit gut,
## waste and energy buffers (5 floats each), runs uptake/excretion/digestion in
## C++ with the same sequential per-unit, per-cell semantics, and writes back
## the field arrays and cumulative totals.
func _apply_complex_metabolism_native(dt: float) -> void:
	var n := units.size()
	if n <= 0:
		return
	var mc: int = ProtoConfig.MOLECULE_COUNT
	var pos := PackedVector2Array()
	var kinds := PackedInt32Array()
	var masses := PackedFloat32Array()
	var agg_sizes := PackedInt32Array()
	var energies := PackedFloat64Array()
	var capacities := PackedFloat32Array()
	var gut := PackedFloat32Array()
	var waste := PackedFloat32Array()
	pos.resize(n)
	kinds.resize(n)
	masses.resize(n)
	agg_sizes.resize(n)
	energies.resize(n)
	capacities.resize(n)
	gut.resize(n * mc)
	waste.resize(n * mc)
	for i in n:
		var unit: Unit = units[i]
		_unit_parts_ready(unit)
		pos[i] = unit.pos
		kinds[i] = unit.kind
		masses[i] = unit.mass
		agg_sizes[i] = unit.aggregate_size
		energies[i] = unit.energy
		capacities[i] = unit.capacity
		for k in mc:
			gut[i * mc + k] = unit.gut[k]
			waste[i * mc + k] = unit.waste[k]
	var scales := PackedFloat32Array()
	for k in ProtoConfig.KIND_COUNT:
		scales.append(float(ProtoConfig.KIND_UPTAKE_SCALE[k]))
	for k in ProtoConfig.KIND_COUNT:
		scales.append(float(ProtoConfig.KIND_EXCRETE_SCALE[k]))
	for k in ProtoConfig.KIND_COUNT:
		scales.append(float(ProtoConfig.KIND_DIGEST_SCALE[k]))
	var result: Array = _native.call("apply_complex_metabolism", n, pos, kinds, masses, agg_sizes,
		energies, capacities, gut, waste, complex_parts, complex_nutrient, free_parts, nutrient,
		solid_fraction, dt, mc, ProtoConfig.ENV_COLS, ProtoConfig.ENV_ROWS, width, height,
		ProtoConfig.COMPLEX_NUTRIENT_MAX, ProtoConfig.GUT_CAPACITY_PER_MASS,
		ProtoConfig.SOLITARY_ACTIVITY_FACTOR, ProtoConfig.AGGREGATE_MIN_SIZE,
		ProtoConfig.AGGREGATE_UPTAKE_RATE, scales, ProtoConfig.AGGREGATE_EXCRETE_RATE,
		ProtoConfig.AGGREGATE_DIGEST_RATE, ProtoConfig.NUTRIENT_ENERGY_PER_CELL,
		ProtoConfig.DIGEST_ENERGY_YIELD)
	complex_parts = result[0]
	complex_nutrient = result[1]
	free_parts = result[2]
	nutrient = result[3]
	var gut_out: PackedFloat32Array = result[4]
	var waste_out: PackedFloat32Array = result[5]
	var energies_out: PackedFloat64Array = result[6]
	for i in n:
		var unit: Unit = units[i]
		unit.energy = energies_out[i]
		for k in mc:
			unit.gut[k] = gut_out[i * mc + k]
			unit.waste[k] = waste_out[i * mc + k]
	uptake_total += float(result[7])
	excrete_total += float(result[8])
	digest_total += float(result[9])


func _process_pair(i: int, j: int, accel: Array, ignite: Array, dt: float, conjugation_candidates: Array, agg_parent: Array) -> void:
	var a: Unit = units[i]
	var b: Unit = units[j]
	var offset := _delta(a.pos, b.pos)
	var dist := offset.length()
	if dist < 0.0001:
		offset = Vector2(1.0, 0.0).rotated(float((a.id * 7 + b.id * 13) % 628) * 0.01)
		dist = 0.0001
	var dir := offset / dist
	var reach := a.radius + b.radius
	if dist <= reach * ProtoConfig.AGGREGATE_LINK_FACTOR and _kinds_form_aggregate(a.kind, b.kind):
		_agg_union(agg_parent, i, j)
	if dist < reach:
		_apply_contact_spin(a, b, dir)
		if a.state == ProtoConfig.State.CHARGED and b.state == ProtoConfig.State.CHARGED and a.conjugation_cooldown <= 0.0 and b.conjugation_cooldown <= 0.0 and a.age >= ProtoConfig.CONJUGATION_MIN_AGE and b.age >= ProtoConfig.CONJUGATION_MIN_AGE:
			conjugation_candidates.append([i, j])
		# Contact energy exchange (SPENT units are inert to energy exchange).
		if a.state != ProtoConfig.State.SPENT and b.state != ProtoConfig.State.SPENT:
			var diff := a.energy / a.capacity - b.energy / b.capacity
			if absf(diff) > 0.000001:
				var pair_exchange: float = ProtoConfig.EXCHANGE_MATRIX[a.kind][b.kind]
				var quorum_bonus := 1.0
				if signal_enabled and not signal_field.is_empty():
					var local_a := signal_field[cell_index_at(a.pos)]
					var local_b := signal_field[cell_index_at(b.pos)]
					var local_max := maxf(local_a, local_b)
					if local_max > ProtoConfig.SIGNAL_QUORUM_THRESHOLD:
						var span := ProtoConfig.SIGNAL_MAX - ProtoConfig.SIGNAL_QUORUM_THRESHOLD
						quorum_bonus += ProtoConfig.SIGNAL_QUORUM_EXCHANGE_BONUS * clampf((local_max - ProtoConfig.SIGNAL_QUORUM_THRESHOLD) / maxf(span, 0.0001), 0.0, 1.0)
				var flow := exchange_rate * diff * dt * 0.5 * (a.capacity + b.capacity) * pair_exchange * quorum_bonus
				var max_flow := diff * (a.capacity * b.capacity) / (a.capacity + b.capacity)
				flow = clampf(flow, -absf(max_flow), absf(max_flow))
				if flow > 0.0:
					flow = minf(flow, a.energy)
				else:
					flow = maxf(flow, -b.energy)
				a.energy -= flow
				b.energy += flow
				if a.state == ProtoConfig.State.REST and b.state == ProtoConfig.State.CHARGED and diff < 0.0:
					ignite[i] = true
				elif b.state == ProtoConfig.State.REST and a.state == ProtoConfig.State.CHARGED and diff > 0.0:
					ignite[j] = true
	var pair_force := lj_force_scalar(a.kind, b.kind, dist)
	if pair_force != 0.0:
		accel[i] -= dir * (pair_force / a.mass)
		accel[j] += dir * (pair_force / b.mass)


func _build_pair_list(n: int, cols: int, rows: int, buckets: Dictionary, range_sq: float) -> PackedInt32Array:
	var pairs := PackedInt32Array()
	for i in n:
		var cell := _cell_of(units[i].pos, range_sq)
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				var cx := cell.x + ox
				var cy := cell.y + oy
				if wrap:
					cx = posmod(cx, cols)
					cy = posmod(cy, rows)
				elif cx < 0 or cy < 0 or cx >= cols or cy >= rows:
					continue
				var key := cy * cols + cx
				if not buckets.has(key):
					continue
				for j in buckets[key]:
					if j <= i:
						continue
					pairs.append(i)
					pairs.append(j)
	return pairs


## v0.16: C++ GDExtension pair kernel. Mirrors the GDScript spatial hash and
## LJ force pass, returning the acceleration array and contact pairs in the
## same order as the reference path. Stateful contacts still run in GDScript.
func _apply_pairs_native(n: int, accel: Array, ignite: Array, dt: float, conjugation_candidates: Array, agg_parent: Array) -> void:
	_warm_parallel_cache()
	var pos := PackedVector2Array()
	var radii := PackedFloat32Array()
	var masses := PackedFloat32Array()
	var kinds := PackedInt32Array()
	var ids := PackedInt32Array()
	pos.resize(n)
	radii.resize(n)
	masses.resize(n)
	kinds.resize(n)
	ids.resize(n)
	for i in n:
		var unit: Unit = units[i]
		pos[i] = unit.pos
		radii[i] = unit.radius
		masses[i] = unit.mass
		kinds[i] = unit.kind
		ids[i] = unit.id
	var range_sq := maxf(1.0, effect_range)
	var native_cols := int(ceil(width / range_sq))
	var native_rows := int(ceil(height / range_sq))
	var result: Array = _native.call("compute_pair_forces", n, pos, radii, masses, kinds, ids,
		range_sq, native_cols, native_rows, width, height, wrap, force_strength, effect_range,
		ProtoConfig.LJ_SOFTENING, ProtoConfig.LJ_SWITCH_FRACTION, _pair_well_flat, _kind_radius_flat,
		ProtoConfig.KIND_COUNT, ProtoConfig.AGGREGATE_LINK_FACTOR, ProtoConfig.Kind.LIPID,
		ProtoConfig.LIPID_NONLIPID_FORCE_SCALE)
	var native_accel: PackedVector2Array = result[0]
	for i in n:
		accel[i] = native_accel[i]
	var contacts: PackedInt32Array = result[1]
	var contact_count := contacts.size() / 2
	for c in contact_count:
		_process_pair_contact(contacts[c * 2], contacts[c * 2 + 1], ignite, dt, conjugation_candidates, agg_parent)


## Parallel LJ force pass (v0.12). Workers only write their own accumulator and
## contact list; merging happens on the main thread in fixed chunk order so the
## result stays deterministic. Contacts are resolved sequentially afterwards in
## the exact original pair order.
func _apply_pairs_parallel(n: int, pairs: PackedInt32Array, pair_total: int, accel: Array, ignite: Array, dt: float, conjugation_candidates: Array, agg_parent: Array) -> void:
	_warm_parallel_cache()
	var workers := int(minf(float(effective_worker_count()), float(maxi(2, pair_total / 32))))
	if workers > pair_total:
		workers = maxi(1, pair_total)
	var pos := PackedVector2Array()
	var radii := PackedFloat32Array()
	var masses := PackedFloat32Array()
	var kinds := PackedInt32Array()
	var ids := PackedInt32Array()
	pos.resize(n)
	radii.resize(n)
	masses.resize(n)
	kinds.resize(n)
	ids.resize(n)
	for i in n:
		var unit: Unit = units[i]
		pos[i] = unit.pos
		radii[i] = unit.radius
		masses[i] = unit.mass
		kinds[i] = unit.kind
		ids[i] = unit.id
	var tasks: Array = []
	var chunk_workers: Array = []
	for w in workers:
		var pair_start := int(float(pair_total) * float(w) / float(workers))
		var pair_end := int(float(pair_total) * float(w + 1) / float(workers))
		if pair_start >= pair_end:
			continue
		var worker := PairForceWorker.new()
		worker.pos = pos
		worker.radii = radii
		worker.masses = masses
		worker.kinds = kinds
		worker.ids = ids
		worker.pairs = pairs
		worker.start_pair = pair_start
		worker.end_pair = pair_end
		worker.width = width
		worker.height = height
		worker.wrap = wrap
		worker.force_strength = force_strength
		worker.effect_range = maxf(1.0, effect_range)
		worker.lj_softening = ProtoConfig.LJ_SOFTENING
		worker.lj_switch_fraction = ProtoConfig.LJ_SWITCH_FRACTION
		worker.well_flat = _pair_well_flat
		worker.kind_radius = _kind_radius_flat
		worker.kind_count = ProtoConfig.KIND_COUNT
		worker.agg_link_factor = ProtoConfig.AGGREGATE_LINK_FACTOR
		worker.lipid_kind = ProtoConfig.Kind.LIPID
		worker.lipid_other_scale = ProtoConfig.LIPID_NONLIPID_FORCE_SCALE
		worker.accel = PackedVector2Array()
		worker.accel.resize(n)
		worker.contacts = PackedInt32Array()
		var task_id := WorkerThreadPool.add_task(Callable(worker, "run"))
		tasks.append(task_id)
		chunk_workers.append(worker)
	for task_id in tasks:
		WorkerThreadPool.wait_for_task_completion(task_id)
	for worker in chunk_workers:
		var local_accel: PackedVector2Array = worker.accel
		for i in n:
			accel[i] += local_accel[i]
	var contacts := PackedInt32Array()
	for worker in chunk_workers:
		contacts.append_array(worker.contacts)
	var contact_count := contacts.size() / 2
	for c in contact_count:
		_process_pair_contact(contacts[c * 2], contacts[c * 2 + 1], ignite, dt, conjugation_candidates, agg_parent)


## Stateful contact half of `_process_pair`, run sequentially on the main
## thread for the contact list gathered by the parallel force pass.
func _process_pair_contact(i: int, j: int, ignite: Array, dt: float, conjugation_candidates: Array, agg_parent: Array) -> void:
	var a: Unit = units[i]
	var b: Unit = units[j]
	var offset := _delta(a.pos, b.pos)
	var dist := offset.length()
	if dist < 0.0001:
		offset = Vector2(1.0, 0.0).rotated(float((a.id * 7 + b.id * 13) % 628) * 0.01)
		dist = 0.0001
	var dir := offset / dist
	var reach := a.radius + b.radius
	if dist <= reach * ProtoConfig.AGGREGATE_LINK_FACTOR and _kinds_form_aggregate(a.kind, b.kind):
		_agg_union(agg_parent, i, j)
	if dist < reach:
		_apply_contact_spin(a, b, dir)
		if a.state == ProtoConfig.State.CHARGED and b.state == ProtoConfig.State.CHARGED and a.conjugation_cooldown <= 0.0 and b.conjugation_cooldown <= 0.0 and a.age >= ProtoConfig.CONJUGATION_MIN_AGE and b.age >= ProtoConfig.CONJUGATION_MIN_AGE:
			conjugation_candidates.append([i, j])
		if a.state != ProtoConfig.State.SPENT and b.state != ProtoConfig.State.SPENT:
			var diff := a.energy / a.capacity - b.energy / b.capacity
			if absf(diff) > 0.000001:
				var pair_exchange: float = ProtoConfig.EXCHANGE_MATRIX[a.kind][b.kind]
				var quorum_bonus := 1.0
				if signal_enabled and not signal_field.is_empty():
					var local_a := signal_field[cell_index_at(a.pos)]
					var local_b := signal_field[cell_index_at(b.pos)]
					var local_max := maxf(local_a, local_b)
					if local_max > ProtoConfig.SIGNAL_QUORUM_THRESHOLD:
						var span := ProtoConfig.SIGNAL_MAX - ProtoConfig.SIGNAL_QUORUM_THRESHOLD
						quorum_bonus += ProtoConfig.SIGNAL_QUORUM_EXCHANGE_BONUS * clampf((local_max - ProtoConfig.SIGNAL_QUORUM_THRESHOLD) / maxf(span, 0.0001), 0.0, 1.0)
				var flow := exchange_rate * diff * dt * 0.5 * (a.capacity + b.capacity) * pair_exchange * quorum_bonus
				var max_flow := diff * (a.capacity * b.capacity) / (a.capacity + b.capacity)
				flow = clampf(flow, -absf(max_flow), absf(max_flow))
				if flow > 0.0:
					flow = minf(flow, a.energy)
				else:
					flow = maxf(flow, -b.energy)
				a.energy -= flow
				b.energy += flow
				if a.state == ProtoConfig.State.REST and b.state == ProtoConfig.State.CHARGED and diff < 0.0:
					ignite[i] = true
				elif b.state == ProtoConfig.State.REST and a.state == ProtoConfig.State.CHARGED and diff > 0.0:
					ignite[j] = true


## Tangential contact friction transfers linear slip into spin (v0.7.1).
## It changes angular velocities only, so translational trajectories and
## energy balances from v0.7 are preserved.
func _apply_contact_spin(a: Unit, b: Unit, dir: Vector2) -> void:
	var tangent := Vector2(-dir.y, dir.x)
	var slip := (a.vel - b.vel).dot(tangent) + a.ang_vel * a.radius + b.ang_vel * b.radius
	if absf(slip) < 0.000001:
		return
	var ia := maxf(a.inertia, 0.000001)
	var ib := maxf(b.inertia, 0.000001)
	var inv_a := a.radius * a.radius / ia
	var inv_b := b.radius * b.radius / ib
	var denom := inv_a + inv_b
	if denom <= 0.0:
		return
	var impulse := slip * ProtoConfig.CONTACT_SPIN_COUPLING / denom
	a.ang_vel -= impulse * a.radius / ia
	b.ang_vel -= impulse * b.radius / ib

## v0.19: one shared Brownian kick per connected aggregate (size >= 2), drawn
## deterministically from brownian_rng before the per-unit integration loop.
## Returns [roots_by_unit, kicks_by_root]; each kick is
## [linear_drift, angular_drift, center]. Setting brownian_collective_boost=0
## still consumes the same RNG draws but adds no collective motion.
func _compute_aggregate_brownian_kicks(agg_parent: Array, brownian_on: bool, brownian_scale: float) -> Array:
	var roots := PackedInt32Array()
	roots.resize(units.size())
	roots.fill(-1)
	var kicks := {}
	if not brownian_on or brownian_scale <= 0.0 or units.is_empty():
		return [roots, kicks]
	var comps := {}
	var root_order: Array = []
	for i in units.size():
		var root: int = _agg_find(agg_parent, i)
		if not comps.has(root):
			comps[root] = []
			root_order.append(root)
		comps[root].append(i)
	root_order.sort()
	var boost: float = maxf(0.0, brownian_collective_boost)
	for root in root_order:
		var members: Array = comps[root]
		if members.size() < 2:
			continue
		var first_pos: Vector2 = units[members[0]].pos
		var center_off := Vector2.ZERO
		var total_mass := 0.0
		for idx in members:
			center_off += _delta(first_pos, units[idx].pos)
			total_mass += units[idx].mass
		center_off /= float(members.size())
		var center: Vector2 = first_pos + center_off
		if wrap:
			center.x = fposmod(center.x, width)
			center.y = fposmod(center.y, height)
		var size_f := float(members.size())
		var inv_mass_root: float = 1.0 / sqrt(maxf(0.001, total_mass / size_f))
		var sigma_lin: float = brownian_scale * boost * inv_mass_root / sqrt(size_f)
		var sigma_spin: float = brownian_scale * ProtoConfig.BROWNIAN_AGGREGATE_SPIN * boost / sqrt(size_f)
		var gx: float = brownian_rng.randfn(0.0, 1.0)
		var gy: float = brownian_rng.randfn(0.0, 1.0)
		var gw: float = brownian_rng.randfn(0.0, 1.0)
		kicks[root] = [Vector2(gx, gy) * sigma_lin, gw * sigma_spin, center]
		for idx in members:
			roots[idx] = root
	return [roots, kicks]


func _apply_boundary(unit: Unit) -> void:
	if wrap:
		unit.pos.x = fposmod(unit.pos.x, width)
		unit.pos.y = fposmod(unit.pos.y, height)
		return
	var r := unit.radius
	if unit.pos.x < r:
		unit.pos.x = r
		if unit.vel.x < 0.0:
			unit.vel.x = -unit.vel.x * 0.5
	elif unit.pos.x > width - r:
		unit.pos.x = width - r
		if unit.vel.x > 0.0:
			unit.vel.x = -unit.vel.x * 0.5
	if unit.pos.y < r:
		unit.pos.y = r
		if unit.vel.y < 0.0:
			unit.vel.y = -unit.vel.y * 0.5
	elif unit.pos.y > height - r:
		unit.pos.y = height - r
		if unit.vel.y > 0.0:
			unit.vel.y = -unit.vel.y * 0.5


func _apply_membrane_collision(unit: Unit, old_pos: Vector2, dt: float) -> void:
	# v0.19: live cell membranes are permeable to non-lipid units. Once any
	# lipid cell exists they pass through its polygon instead of bouncing off
	# the rasterized mask (painted static membranes with no live cells keep
	# their legacy bounce behaviour for deterministic membrane tests).
	if unit.kind != ProtoConfig.Kind.LIPID and vesicles_enabled and not vesicles.is_empty():
		return
	var old_inside := membrane_inside[cell_index_at(old_pos)] != 0
	if (membrane_inside[cell_index_at(unit.pos)] != 0) == old_inside:
		return
	var r := unit.radius
	var x := old_pos.x + unit.vel.x * dt
	if wrap:
		x = fposmod(x, width)
	else:
		x = clampf(x, r, width - r)
	if (membrane_inside[cell_index_at(Vector2(x, old_pos.y))] != 0) != old_inside:
		x = old_pos.x
		unit.vel.x = -unit.vel.x * ProtoConfig.MEMBRANE_BOUNCE
	var y := old_pos.y + unit.vel.y * dt
	if wrap:
		y = fposmod(y, height)
	else:
		y = clampf(y, r, height - r)
	if (membrane_inside[cell_index_at(Vector2(x, y))] != 0) != old_inside:
		y = old_pos.y
		unit.vel.y = -unit.vel.y * ProtoConfig.MEMBRANE_BOUNCE
	unit.pos = Vector2(x, y)


func _delta(from: Vector2, to: Vector2) -> Vector2:
	var d := to - from
	if wrap:
		d.x = wrapf(d.x, -width * 0.5, width * 0.5)
		d.y = wrapf(d.y, -height * 0.5, height * 0.5)
	return d


func _cell_of(pos: Vector2, range_size: float) -> Vector2i:
	return Vector2i(int(floor(pos.x / range_size)), int(floor(pos.y / range_size)))


func _cell_key(cell: Vector2i, cols: int) -> int:
	return cell.y * cols + cell.x


func _random_seed_genes() -> PackedFloat32Array:
	var genes := PackedFloat32Array()
	genes.resize(ProtoConfig.GENE_COUNT)
	for g in ProtoConfig.GENE_COUNT:
		genes[g] = rng.randf_range(ProtoConfig.SEED_GENE_MIN, ProtoConfig.SEED_GENE_MAX)
	return genes


func _mutate_gene(value: float) -> float:
	if rng.randf() < ProtoConfig.MUTATION_RATE:
		value += rng.randf_range(-ProtoConfig.MUTATION_STEP, ProtoConfig.MUTATION_STEP)
	return clampf(value, ProtoConfig.GENE_MIN, ProtoConfig.GENE_MAX)


func _division_cooldown_for(unit: Unit) -> float:
	var fecundity := clampf(unit.genes[ProtoConfig.Gene.FECUNDITY], ProtoConfig.GENE_MIN, ProtoConfig.GENE_MAX)
	return ProtoConfig.DIVISION_COOLDOWN / (0.5 + 0.5 * fecundity) * unit.division_scale


func _lifespan_of(unit: Unit) -> float:
	var longevity := clampf(unit.genes[ProtoConfig.Gene.LONGEVITY], ProtoConfig.GENE_MIN, ProtoConfig.GENE_MAX)
	return ProtoConfig.BASE_LIFESPAN * longevity * unit.lifespan_scale


func _pair_less(a: Array, b: Array) -> bool:
	if a[0] != b[0]:
		return a[0] < b[0]
	return a[1] < b[1]


func _cell_try_pay_transport(cell: Vesicle, kind: int) -> bool:
	var cost: float = float(ProtoConfig.KIND_MEMBRANE_TRANSPORT_COST[kind])
	if cost <= 0.0:
		return true
	if cell.energy_pool + 0.000001 < cost:
		return false
	cell.energy_pool = maxf(0.0, cell.energy_pool - cost)
	return true


## v0.22: shared cell energy pool. Shells redirect part of their light gain into
## the pool at uptake, and the pool supplies starving members below the low
## ratio threshold. Total energy is conserved during transfers; the pool decays
## exponentially.
func _apply_cell_energy(dt: float) -> void:
	if vesicles.is_empty() or dt <= 0.0:
		return
	for v in vesicles:
		var cap := float(v.shell_ids.size()) * ProtoConfig.CELL_ENERGY_CAPACITY_PER_SHELL
		v.energy_capacity = cap
		v.energy_pool = clampf(v.energy_pool, 0.0, cap)
		if ProtoConfig.CELL_ENERGY_POOL_DECAY > 0.0:
			var decay_scale: float = ProtoConfig.CELL_ROLE_PROTECTOR_DECAY_SCALE if cell_interactions_enabled and v.role == ProtoConfig.CELL_ROLE_PROTECTOR else 1.0
			v.energy_pool *= exp(-ProtoConfig.CELL_ENERGY_POOL_DECAY * decay_scale * dt)
	if cell_interactions_enabled and ProtoConfig.CELL_COLONY_ENERGY_SHARE_RATE > 0.0:
		var colony_groups: Dictionary = {}
		var colony_order: Array = []
		for v in vesicles:
			if v.cell_colony_id <= 0:
				continue
			if not colony_groups.has(v.cell_colony_id):
				colony_groups[v.cell_colony_id] = []
				colony_order.append(v.cell_colony_id)
			colony_groups[v.cell_colony_id].append(v)
		for cid in colony_order:
			var cells: Array = colony_groups[cid]
			if cells.size() < 2:
				continue
			var rich: Vesicle = cells[0]
			var poor: Vesicle = cells[0]
			var rich_ratio: float = rich.energy_pool / maxf(1.0, rich.energy_capacity)
			var poor_ratio: float = poor.energy_pool / maxf(1.0, poor.energy_capacity)
			for cell in cells:
				var ratio: float = cell.energy_pool / maxf(1.0, cell.energy_capacity)
				if ratio > rich_ratio + 0.000001 or (absf(ratio - rich_ratio) <= 0.000001 and cell.id < rich.id):
					rich = cell
					rich_ratio = ratio
				if ratio < poor_ratio - 0.000001 or (absf(ratio - poor_ratio) <= 0.000001 and cell.id < poor.id):
					poor = cell
					poor_ratio = ratio
			if rich.id == poor.id or rich_ratio - poor_ratio <= 0.0001:
				continue
			var equalize: float = (rich.energy_pool - poor.energy_pool) * 0.5
			var headroom: float = maxf(0.0, poor.energy_capacity - poor.energy_pool)
			var rate_limit: float = ProtoConfig.CELL_COLONY_ENERGY_SHARE_RATE * dt * minf(rich.energy_capacity, poor.energy_capacity)
			var transfer: float = minf(minf(equalize, headroom), rate_limit)
			if transfer > 0.0:
				rich.energy_pool -= transfer
				poor.energy_pool += transfer
				cell_colony_energy_shared += transfer
	var by_id := _unit_map()
	for v in vesicles:
		if v.energy_pool <= 0.0001:
			continue
		for id in v.members:
			if v.energy_pool <= 0.0001:
				break
			var member = by_id.get(id)
			if member == null:
				continue
			var ratio: float = float(member.energy) / float(member.capacity)
			if ratio >= ProtoConfig.CELL_POOL_LOW_RATIO:
				continue
			var deficit: float = (ProtoConfig.CELL_POOL_LOW_RATIO - ratio) * float(member.capacity)
			var share: float = minf(float(v.energy_pool), minf(deficit, float(member.capacity) * ProtoConfig.CELL_ENERGY_POOL_SHARE_RATE * dt))
			if share > 0.0:
				v.energy_pool -= share
				member.energy = float(member.energy) + share


## Returns the id of the cell whose flexible polygon contains [param pos], or 0.
func cell_id_at(pos: Vector2) -> int:
	if vesicles.is_empty():
		return 0
	var by_id := _unit_map()
	for v in vesicles:
		var first = by_id.get(v.shell_ids[0])
		if first == null:
			continue
		var poly := _cell_polygon_local(v, by_id)
		if poly.size() < 3:
			continue
		var local_p: Vector2 = _delta(first.pos, pos) if wrap else (pos - first.pos)
		if _point_in_polygon(local_p, poly):
			return v.id
	return 0


## UI/test helper describing a cell by id (empty dictionary if it is gone).
func cell_info(cell_id: int) -> Dictionary:
	for v in vesicles:
		if v.id != cell_id:
			continue
		var by_id := _unit_map()
		var cargo_counts: Array = [0, 0, 0, 0, 0, 0]
		var cargo := 0
		for id in v.members:
			if v.shell_ids.has(id):
				continue
			var unit = by_id.get(id)
			if unit == null or unit.kind == ProtoConfig.Kind.LIPID:
				continue
			cargo += 1
			cargo_counts[unit.kind] = int(cargo_counts[unit.kind]) + 1
		var shells: int = v.shell_ids.size()
		return {
			"id": v.id,
			"center": v.center,
			"radius": v.radius,
			"shells": shells,
			"cargo": cargo,
			"cargo_counts": cargo_counts,
			"energy_pool": v.energy_pool,
			"energy_capacity": v.energy_capacity,
			"age": v.age,
			"colony_id": v.colony_id,
			"qualified": shells >= ProtoConfig.GOAL_CELL_MIN_SHELLS and cargo >= ProtoConfig.GOAL_CELL_MIN_CARGO,
			"lineage_id": v.lineage_id,
			"parent_cell_id": v.parent_cell_id,
			"generation": v.generation,
			"division_cooldown": v.division_cooldown,
			"marker": v.marker,
			"cell_colony_id": v.cell_colony_id,
			"cell_colony_age": v.cell_colony_age,
			"health": v.health,
			"lifespan": ProtoConfig.CELL_LIFESPAN,
			"role": v.role,
		}
	return {}


## v0.24: particle-conserving cell division. The parent ring is cut at two
## edges across its short axis into two contiguous arcs; each arc is gathered
## into a closed daughter ring of the same lipids (>= 5 shells), cargo and the
## shared energy pool are partitioned, and the parent is replaced by two new
## daughter cells with inherited lineage and incremented generation.
## v0.27: cell aging, health loss and particle-conserving membrane rupture.
## Dying cells release all shell/cargo units with a short permeation grace and
## recycle part of their shared energy pool into local free nutrient.
func _update_cell_lifecycles(dt: float) -> void:
	if not cell_lifecycle_enabled or not cell_interactions_enabled or vesicles.is_empty():
		return
	var protector_colonies := {}
	for v in vesicles:
		if v.role == ProtoConfig.CELL_ROLE_PROTECTOR and v.cell_colony_id > 0:
			protector_colonies[v.cell_colony_id] = true
	var dying: Array = []
	for v in vesicles:
		var scale := 1.0
		if v.role == ProtoConfig.CELL_ROLE_PROTECTOR:
			scale *= ProtoConfig.CELL_PROTECTOR_AGING_SCALE
		if v.cell_colony_id > 0 and protector_colonies.has(v.cell_colony_id):
			scale *= ProtoConfig.CELL_COLONY_PROTECTOR_AGING_SCALE
		if v.energy_capacity > 0.0001:
			var ratio: float = v.energy_pool / v.energy_capacity
			if ratio >= ProtoConfig.CELL_ENERGY_RESERVE_RATIO:
				scale *= ProtoConfig.CELL_ENERGY_RESERVE_AGING_SCALE
			elif ratio < ProtoConfig.CELL_POOL_LOW_RATIO:
				scale *= ProtoConfig.CELL_STARVATION_AGING_SCALE
		v.health = maxf(0.0, v.health - dt / ProtoConfig.CELL_LIFESPAN * scale)
		if v.health <= 0.0:
			dying.append(v)
	if dying.is_empty():
		return
	var by_id := _unit_map()
	for v in dying:
		var cell_idx: int = cell_index_at(v.center)
		var recycled: float = maxf(0.0, v.energy_pool) * ProtoConfig.CELL_DEATH_RECYCLE_FRACTION
		if recycled > 0.0:
			_add_free_uniform(cell_idx, recycled / ProtoConfig.NUTRIENT_ENERGY_PER_CELL)
			cell_recycled_energy += recycled
		for id in v.members:
			var unit = by_id.get(int(id))
			if unit == null:
				continue
			if unit.vesicle_id == v.id:
				unit.vesicle_id = 0
			unit.membrane_exit_grace = 0.0
			unit.membrane_entry_grace = maxf(unit.membrane_entry_grace, ProtoConfig.CELL_DEATH_RELEASE_GRACE)
		for id in v.shell_ids:
			var shell_unit = by_id.get(int(id))
			if shell_unit == null:
				continue
			if shell_unit.vesicle_id == v.id:
				shell_unit.vesicle_id = 0
			shell_unit.membrane_exit_grace = 0.0
			shell_unit.membrane_entry_grace = maxf(shell_unit.membrane_entry_grace, ProtoConfig.CELL_DEATH_RELEASE_GRACE)
		cell_deaths += 1
		vesicles.erase(v)

func _apply_cell_divisions() -> void:
	if not vesicles_enabled or vesicles.is_empty():
		return
	var by_id := _unit_map()
	var snapshot: Array = vesicles.duplicate()
	var changed := false
	for v in snapshot:
		if not vesicles.has(v):
			continue
		if vesicles.size() >= ProtoConfig.VESICLE_MAX_COUNT:
			break
		if v.age < ProtoConfig.CELL_DIVISION_MIN_AGE or v.division_cooldown > 0.0:
			continue
		if v.shell_ids.size() < ProtoConfig.CELL_DIVISION_MIN_SHELLS:
			continue
		if v.energy_capacity <= 0.0001 or v.energy_pool / v.energy_capacity < ProtoConfig.CELL_DIVISION_ENERGY_RATIO:
			continue
		var cargo_ids: Array = []
		for id in v.members:
			if v.shell_ids.has(id):
				continue
			var cu = by_id.get(id)
			if cu != null and cu.kind != ProtoConfig.Kind.LIPID:
				cargo_ids.append(cu.id)
		if cargo_ids.size() < ProtoConfig.CELL_DIVISION_MIN_CARGO:
			continue
		var shells: Array = []
		var valid := true
		for id in v.shell_ids:
			var su = by_id.get(id)
			if su == null or su.kind != ProtoConfig.Kind.LIPID:
				valid = false
				break
			shells.append(su)
		if not valid:
			continue
		if _split_cell(v, shells, cargo_ids, by_id):
			changed = true
	if changed:
		_sync_vesicle_geometry()
		_refresh_membranes()


## Splits one mature cell into two particle-conserving daughters.
func _split_cell(v: Vesicle, shells: Array, cargo_ids: Array, by_id: Dictionary) -> bool:
	var n: int = shells.size()
	if n < ProtoConfig.CELL_DIVISION_MIN_SHELLS:
		return false
	var local: Array = []
	var centroid := Vector2.ZERO
	for su in shells:
		var p: Vector2 = _delta(v.center, su.pos)
		local.append(p)
		centroid += p
	centroid /= float(n)
	# Principal axis of the shell ring: daughters split across its short axis.
	var sxx := 0.0
	var sxy := 0.0
	var syy := 0.0
	for p in local:
		var q: Vector2 = p - centroid
		sxx += q.x * q.x
		sxy += q.x * q.y
		syy += q.y * q.y
	var angle: float = 0.5 * atan2(2.0 * sxy, sxx - syy)
	var major := Vector2(cos(angle), sin(angle))
	if major.length_squared() < 0.0001:
		major = Vector2.RIGHT
	var minor := Vector2(-major.y, major.x)
	# Pick two cut edges near opposite ends of the minor axis, leaving both
	# arcs with at least MEMBRANE_RING_MIN_NODES shells.
	var best_score := INF
	var best_i := -1
	var best_j := -1
	for i in n:
		var mi: Vector2 = (local[i] + local[(i + 1) % n]) * 0.5 - centroid
		var pi: float = mi.dot(minor)
		for j in n:
			var count: int = (j - i + n) % n
			if count < ProtoConfig.MEMBRANE_RING_MIN_NODES or n - count < ProtoConfig.MEMBRANE_RING_MIN_NODES:
				continue
			var mj: Vector2 = (local[j] + local[(j + 1) % n]) * 0.5 - centroid
			var pj: float = mj.dot(minor)
			var score: float = pi * pj
			if score < best_score - 0.0001:
				best_score = score
				best_i = i
				best_j = j
	if best_i < 0 or best_j < 0:
		return false
	var arc_a_ids: Array = []
	var arc_b_ids: Array = []
	var count_a: int = (best_j - best_i + n) % n
	for k in count_a:
		arc_a_ids.append(shells[(best_i + 1 + k) % n].id)
	for k in n - count_a:
		arc_b_ids.append(shells[(best_j + 1 + k) % n].id)
	if arc_a_ids.size() < ProtoConfig.MEMBRANE_RING_MIN_NODES or arc_b_ids.size() < ProtoConfig.MEMBRANE_RING_MIN_NODES:
		return false
	# Orient arc 0 as the daughter on the +major side.
	var local_by_id := {}
	for k in n:
		local_by_id[shells[k].id] = local[k]
	var cen_a := Vector2.ZERO
	for id in arc_a_ids:
		cen_a += local_by_id[id]
	cen_a /= float(arc_a_ids.size())
	var cen_b := Vector2.ZERO
	for id in arc_b_ids:
		cen_b += local_by_id[id]
	cen_b /= float(arc_b_ids.size())
	if cen_a.dot(major) < cen_b.dot(major):
		var tmp_ids: Array = arc_a_ids
		arc_a_ids = arc_b_ids
		arc_b_ids = tmp_ids
		var tmp_c: Vector2 = cen_a
		cen_a = cen_b
		cen_b = tmp_c
	var spacing: float = ProtoConfig.CELL_RING_SPACING
	var r_a: float = spacing / (2.0 * sin(PI / float(arc_a_ids.size())))
	var r_b: float = spacing / (2.0 * sin(PI / float(arc_b_ids.size())))
	var shift: float = 0.5 * (r_a + r_b + ProtoConfig.CELL_DIVISION_SEPARATION)
	var center_a: Vector2 = v.center + major * shift
	var center_b: Vector2 = v.center - major * shift
	if wrap:
		center_a.x = fposmod(center_a.x, width)
		center_a.y = fposmod(center_a.y, height)
		center_b.x = fposmod(center_b.x, width)
		center_b.y = fposmod(center_b.y, height)
	else:
		center_a.x = clampf(center_a.x, r_a + 10.0, width - r_a - 10.0)
		center_a.y = clampf(center_a.y, r_a + 10.0, height - r_a - 10.0)
		center_b.x = clampf(center_b.x, r_b + 10.0, width - r_b - 10.0)
		center_b.y = clampf(center_b.y, r_b + 10.0, height - r_b - 10.0)
	var base_a: float = cen_a.angle()
	var base_b: float = cen_b.angle()
	var poly_a := PackedVector2Array()
	var poly_b := PackedVector2Array()
	for k in arc_a_ids.size():
		var u = by_id[arc_a_ids[k]]
		var p: Vector2 = Vector2(cos(base_a + TAU * float(k) / float(arc_a_ids.size())), sin(base_a + TAU * float(k) / float(arc_a_ids.size()))) * r_a
		u.pos = center_a + p
		_place_unit_in_bounds(u, Vector2.ZERO)
		poly_a.append(p)
	for k in arc_b_ids.size():
		var u = by_id[arc_b_ids[k]]
		var p: Vector2 = Vector2(cos(base_b + TAU * float(k) / float(arc_b_ids.size())), sin(base_b + TAU * float(k) / float(arc_b_ids.size()))) * r_b
		u.pos = center_b + p
		_place_unit_in_bounds(u, Vector2.ZERO)
		poly_b.append(p)
	# Partition cargo by the major-axis side; keep at least one cargo in each
	# daughter when possible.
	var cargo_a: Array = []
	var cargo_b: Array = []
	var cargo_rel := {}
	for id in cargo_ids:
		var cu = by_id.get(int(id))
		if cu == null:
			continue
		var rel: Vector2 = _delta(v.center, cu.pos)
		cargo_rel[cu.id] = rel
		if rel.dot(major) >= 0.0:
			cargo_a.append(cu.id)
		else:
			cargo_b.append(cu.id)
	if cargo_a.is_empty() and cargo_b.size() > 1:
		var pick: int = cargo_b[0]
		var pick_abs: float = absf(cargo_rel[pick].dot(major))
		for id in cargo_b:
			var a: float = absf(cargo_rel[id].dot(major))
			if a < pick_abs:
				pick_abs = a
				pick = id
		cargo_b.erase(pick)
		cargo_a.append(pick)
	elif cargo_b.is_empty() and cargo_a.size() > 1:
		var pick2: int = cargo_a[0]
		var pick_abs2: float = absf(cargo_rel[pick2].dot(major))
		for id in cargo_a:
			var a2: float = absf(cargo_rel[id].dot(major))
			if a2 < pick_abs2:
				pick_abs2 = a2
				pick2 = id
		cargo_a.erase(pick2)
		cargo_b.append(pick2)
	var old_id: int = v.id
	var daughter_health: float = maxf(v.health, ProtoConfig.CELL_DAUGHTER_HEALTH_FLOOR)
	var new_id_a: int = _next_vesicle_id
	_next_vesicle_id += 1
	var new_id_b: int = _next_vesicle_id
	_next_vesicle_id += 1
	var lineage: int = v.lineage_id if v.lineage_id > 0 else v.id
	var gen: int = v.generation + 1
	var pool_after: float = maxf(0.0, v.energy_pool * (1.0 - ProtoConfig.CELL_DIVISION_COST_RATIO))
	var va := Vesicle.new()
	va.id = new_id_a
	va.center = center_a
	va.radius = r_a + ProtoConfig.MEMBRANE_CAPTURE_PAD
	va.colony_id = by_id[arc_a_ids[0]].colony_id
	va.age = 0.0
	va.shell_ids = PackedInt32Array(arc_a_ids)
	va.energy_capacity = float(arc_a_ids.size()) * ProtoConfig.CELL_ENERGY_CAPACITY_PER_SHELL
	va.energy_pool = clampf(pool_after * float(arc_a_ids.size()) / float(n), 0.0, va.energy_capacity)
	va.lineage_id = lineage
	va.parent_cell_id = old_id
	va.generation = gen
	va.division_cooldown = ProtoConfig.CELL_DIVISION_COOLDOWN
	va.marker = v.marker
	va.health = daughter_health
	va.role = v.role
	va.role_timer = 0.0
	va.cell_colony_id = v.cell_colony_id
	va.cell_colony_age = v.cell_colony_age
	var vb := Vesicle.new()
	vb.id = new_id_b
	vb.center = center_b
	vb.radius = r_b + ProtoConfig.MEMBRANE_CAPTURE_PAD
	vb.colony_id = by_id[arc_b_ids[0]].colony_id
	vb.age = 0.0
	vb.shell_ids = PackedInt32Array(arc_b_ids)
	vb.energy_capacity = float(arc_b_ids.size()) * ProtoConfig.CELL_ENERGY_CAPACITY_PER_SHELL
	vb.energy_pool = clampf(pool_after * float(arc_b_ids.size()) / float(n), 0.0, vb.energy_capacity)
	vb.lineage_id = lineage
	vb.parent_cell_id = old_id
	vb.generation = gen
	vb.division_cooldown = ProtoConfig.CELL_DIVISION_COOLDOWN
	vb.marker = v.marker
	vb.health = daughter_health
	vb.role = v.role
	vb.role_timer = 0.0
	vb.cell_colony_id = v.cell_colony_id
	vb.cell_colony_age = v.cell_colony_age
	for id in arc_a_ids:
		by_id[id].vesicle_id = new_id_a
		va.members.append(id)
	for id in arc_b_ids:
		by_id[id].vesicle_id = new_id_b
		vb.members.append(id)
	for id in cargo_a:
		var cu = by_id[id]
		var rel: Vector2 = cargo_rel[id]
		var placed := false
		for frac in [1.0, 0.75, 0.5, 0.25, 0.0]:
			var cand: Vector2 = rel * float(frac)
			if _point_in_polygon(cand, poly_a):
				cu.pos = center_a + cand
				placed = true
				break
		if not placed:
			cu.pos = center_a
		_place_unit_in_bounds(cu, Vector2.ZERO)
		cu.vesicle_id = new_id_a
		cu.membrane_entry_grace = maxf(cu.membrane_entry_grace, ProtoConfig.MEMBRANE_ENTRY_COOLDOWN * 0.5)
		va.members.append(id)
	for id in cargo_b:
		var cu = by_id[id]
		var rel: Vector2 = cargo_rel[id]
		var placed2 := false
		for frac in [1.0, 0.75, 0.5, 0.25, 0.0]:
			var cand: Vector2 = rel * float(frac)
			if _point_in_polygon(cand, poly_b):
				cu.pos = center_b + cand
				placed2 = true
				break
		if not placed2:
			cu.pos = center_b
		_place_unit_in_bounds(cu, Vector2.ZERO)
		cu.vesicle_id = new_id_b
		cu.membrane_entry_grace = maxf(cu.membrane_entry_grace, ProtoConfig.MEMBRANE_ENTRY_COOLDOWN * 0.5)
		vb.members.append(id)
	va.cargo_count = cargo_a.size()
	vb.cargo_count = cargo_b.size()
	vesicles.erase(v)
	vesicles.append(va)
	vesicles.append(vb)
	cell_divisions += 1
	cell_max_generation = maxi(cell_max_generation, gen)
	return true


## v0.13: mature colonies share energy towards a common energy ratio. Total
## energy is conserved; only the distribution inside the colony changes.
func _apply_colony_sharing(dt: float) -> void:
	if dt <= 0.0 or ProtoConfig.COLONY_SHARING_RATE <= 0.0 or units.is_empty():
		return
	var groups := {}
	var order: Array = []
	for i in units.size():
		var unit: Unit = units[i]
		if unit.colony_id <= 0 or unit.aggregate_size < ProtoConfig.COLONY_MIN_SIZE or unit.colony_age < ProtoConfig.COLONY_MATURE_AGE:
			continue
		var cid := unit.colony_id
		if not groups.has(cid):
			groups[cid] = [0.0, 0.0, []]
			order.append(cid)
		var g: Array = groups[cid]
		g[0] = float(g[0]) + unit.energy
		g[1] = float(g[1]) + unit.capacity
		g[2].append(i)
	var blend := minf(1.0, ProtoConfig.COLONY_SHARING_RATE * dt)
	for cid in order:
		var g: Array = groups[cid]
		var total_cap := float(g[1])
		if total_cap <= 0.000001:
			continue
		var mean_ratio := float(g[0]) / total_cap
		for idx in g[2]:
			var unit: Unit = units[idx]
			unit.energy = lerpf(unit.energy, mean_ratio * unit.capacity, blend)


func _apply_aging(dt: float) -> void:
	for i in units.size():
		var unit: Unit = units[i]
		unit.age += dt
		unit.division_cooldown = maxf(0.0, unit.division_cooldown - dt)
		unit.conjugation_cooldown = maxf(0.0, unit.conjugation_cooldown - dt)


func _apply_senescence(dt: float, dead: Array) -> void:
	for i in units.size():
		var unit: Unit = units[i]
		unit.age += dt
		unit.division_cooldown = maxf(0.0, unit.division_cooldown - dt)
		unit.conjugation_cooldown = maxf(0.0, unit.conjugation_cooldown - dt)
		if unit.age >= _lifespan_of(unit):
			dead[i] = true
			deaths += 1
			var cell := cell_index_at(unit.pos)
			var returned := unit.energy / ProtoConfig.NUTRIENT_ENERGY_PER_CELL * ProtoConfig.DEATH_NUTRIENT_RETURN * unit.death_return_scale
			_add_free_uniform(cell, returned)
			_unit_parts_ready(unit)
			var gut_sum := 0.0
			var waste_sum := 0.0
			for k in ProtoConfig.MOLECULE_COUNT:
				gut_sum += unit.gut[k]
				waste_sum += unit.waste[k]
			_add_complex_from_parts(cell, unit.gut, gut_sum)
			_add_free_from_parts(cell, unit.waste, waste_sum)


func _apply_conjugations(candidates: Array, dead: Array, conjugated: Array) -> void:
	for pair in candidates:
		var i: int = pair[0]
		var j: int = pair[1]
		if dead[i] or dead[j] or conjugated[i] or conjugated[j]:
			continue
		var a: Unit = units[i]
		var b: Unit = units[j]
		if a.state != ProtoConfig.State.CHARGED or b.state != ProtoConfig.State.CHARGED:
			continue
		if a.conjugation_cooldown > 0.0 or b.conjugation_cooldown > 0.0:
			continue
		if a.age < ProtoConfig.CONJUGATION_MIN_AGE or b.age < ProtoConfig.CONJUGATION_MIN_AGE:
			continue
		if _delta(a.pos, b.pos).length() >= a.radius + b.radius:
			continue
		var genes_a := a.genes.duplicate()
		var genes_b := b.genes.duplicate()
		var next_a := PackedFloat32Array()
		var next_b := PackedFloat32Array()
		next_a.resize(ProtoConfig.GENE_COUNT)
		next_b.resize(ProtoConfig.GENE_COUNT)
		for g in ProtoConfig.GENE_COUNT:
			var pick_a: float = genes_a[g] if rng.randf() < 0.5 else genes_b[g]
			var pick_b: float = genes_a[g] if rng.randf() < 0.5 else genes_b[g]
			next_a[g] = _mutate_gene(pick_a)
			next_b[g] = _mutate_gene(pick_b)
		a.genes = next_a
		b.genes = next_b
		a.conjugation_cooldown = ProtoConfig.CONJUGATION_COOLDOWN
		b.conjugation_cooldown = ProtoConfig.CONJUGATION_COOLDOWN
		conjugated[i] = true
		conjugated[j] = true
		conjugations += 1


func _apply_divisions() -> void:
	var count := units.size()
	for i in count:
		var unit: Unit = units[i]
		if unit.kind == ProtoConfig.Kind.LIPID and unit.vesicle_id != 0:
			continue
		if unit.state != ProtoConfig.State.CHARGED:
			continue
		if unit.age < ProtoConfig.DIVISION_MIN_AGE:
			continue
		if unit.division_cooldown > 0.0:
			continue
		var division_threshold: float = ProtoConfig.DIVISION_ENERGY_RATIO
		if unit.colony_id > 0 and unit.aggregate_size >= ProtoConfig.COLONY_MIN_SIZE and unit.colony_age >= ProtoConfig.COLONY_MATURE_AGE:
			division_threshold = ProtoConfig.COLONY_DIVISION_ENERGY_RATIO
		if unit.energy / unit.capacity < division_threshold:
			continue
		if is_full():
			break
		var cost := ProtoConfig.DIVISION_ENERGY_COST_RATIO * unit.capacity
		var remaining := maxf(0.0, unit.energy - cost)
		var share := remaining * 0.5
		var child_genes := PackedFloat32Array()
		child_genes.resize(ProtoConfig.GENE_COUNT)
		for g in ProtoConfig.GENE_COUNT:
			child_genes[g] = _mutate_gene(unit.genes[g])
		var angle := rng.randf_range(-PI, PI)
		var split_dir := Vector2(cos(angle), sin(angle))
		var child_pos := unit.pos + split_dir * (unit.radius * 2.0 + ProtoConfig.DIVISION_SPAWN_GAP)
		var child: Unit = spawn_unit(unit.kind, child_pos, share / unit.capacity, ProtoConfig.State.REST, unit.heading, child_genes, unit.ang_vel)
		if child == null:
			break
		child.generation = unit.generation + 1
		child.lineage_id = unit.lineage_id
		child.parent_id = unit.id
		child.colony_id = unit.colony_id
		child.colony_age = unit.colony_age
		child.vesicle_id = unit.vesicle_id
		if unit.vesicle_id != 0:
			var pv := _vesicle_by_id(unit.vesicle_id)
			if pv != null:
				var hcw := width / float(ProtoConfig.ENV_COLS)
				var hch := height / float(ProtoConfig.ENV_ROWS)
				var hdiag := Vector2(hcw, hch).length() * 0.5
				var clim := maxf(0.0, pv.radius - child.radius - ProtoConfig.VESICLE_PADDING - hdiag)
				var cdv := _delta(pv.center, child.pos)
				if cdv.length() > clim:
					var cdir: Vector2 = cdv.normalized() if cdv.length() > 0.00001 else Vector2.RIGHT
					child.pos = pv.center + cdir * clim
					if wrap:
						child.pos.x = fposmod(child.pos.x, width)
						child.pos.y = fposmod(child.pos.y, height)
		child.division_cooldown = _division_cooldown_for(child)
		child.conjugation_cooldown = 0.0
		_unit_parts_ready(unit)
		# v0.9: gentle, momentum-conserving separation instead of spawning
		# inside the repulsive LJ core and being flung apart at high speed.
		var common_vel := unit.vel * 0.5
		var eject_vec := split_dir * (ProtoConfig.DIVISION_EJECT_SPEED * 0.5)
		unit.vel = common_vel - eject_vec
		child.vel = common_vel + eject_vec
		for k in ProtoConfig.MOLECULE_COUNT:
			var half_gut := unit.gut[k] * 0.5
			child.gut[k] = half_gut
			unit.gut[k] = half_gut
			var half_waste := unit.waste[k] * 0.5
			child.waste[k] = half_waste
			unit.waste[k] = half_waste
		unit.energy = share
		unit.state = ProtoConfig.State.REST
		unit.state_timer = 0.0
		unit.division_cooldown = _division_cooldown_for(unit)
		births += 1
		if child.generation > max_generation:
			max_generation = child.generation


func _recount() -> void:
	state_counts = [0, 0, 0, 0]
	quadrant_active = [0, 0, 0, 0]
	active_count = 0
	evolved_count = 0
	aggregate_count = 0
	aggregated_units = 0
	mature_colonies = 0
	mature_units = 0
	max_colony_age = 0.0
	enclosed_units = 0
	quorum_units = 0
	vesicle_count = 0
	vesicled_units = 0
	if not vesicles_enabled:
		open_chain_count = 0
	var agg_keys := {}
	var mature_keys := {}
	var half_w := width * 0.5
	var half_h := height * 0.5
	var gene_sums: Array = [0.0, 0.0, 0.0, 0.0]
	var lineage_counts := {}
	var total := units.size()
	for unit in units:
		state_counts[unit.state] += 1
		if unit.state == ProtoConfig.State.ACTIVE or unit.state == ProtoConfig.State.CHARGED:
			active_count += 1
			var qx := 0 if unit.pos.x < half_w else 1
			var qy := 0 if unit.pos.y < half_h else 1
			quadrant_active[qy * 2 + qx] += 1
		for g in ProtoConfig.GENE_COUNT:
			gene_sums[g] += unit.genes[g]
		if lineage_counts.has(unit.lineage_id):
			lineage_counts[unit.lineage_id] += 1
		else:
			lineage_counts[unit.lineage_id] = 1
		if unit.generation >= ProtoConfig.GOAL_EVOLUTION_GENERATION:
			evolved_count += 1
		if unit.aggregate_size >= ProtoConfig.AGGREGATE_MIN_SIZE:
			aggregated_units += 1
			agg_keys[unit.aggregate_key] = true
			if unit.colony_age > max_colony_age:
				max_colony_age = unit.colony_age
			if unit.colony_id > 0 and unit.colony_age >= ProtoConfig.COLONY_MATURE_AGE:
				mature_units += 1
				if unit.colony_id > 0:
					mature_keys[unit.colony_id] = true
		if vesicles_enabled and unit.vesicle_id != 0:
			vesicled_units += 1
		if membrane_cell_count > 0 and membrane_inside[cell_index_at(unit.pos)] != 0:
			enclosed_units += 1
		if signal_enabled and not signal_field.is_empty() and signal_field[cell_index_at(unit.pos)] >= ProtoConfig.SIGNAL_QUORUM_THRESHOLD:
			quorum_units += 1
	aggregate_count = agg_keys.size()
	vesicle_count = vesicles.size() if vesicles_enabled else 0
	cell_energy_total = 0.0
	cell_cargo_units = 0
	cell_qualified_count = 0
	largest_cell_shells = 0
	largest_cell_cargo = 0
	cell_max_generation = 0
	cell_colony_count = 0
	largest_cell_colony = 0
	cell_colony_qualified_count = 0
	cell_max_age = 0.0
	if vesicles_enabled:
		var colony_stats: Dictionary = {}
		for v in vesicles:
			var shell_count: int = v.shell_ids.size()
			var cargo_count: int = maxi(0, v.members.size() - shell_count)
			cell_energy_total += v.energy_pool
			cell_cargo_units += cargo_count
			largest_cell_shells = maxi(largest_cell_shells, shell_count)
			largest_cell_cargo = maxi(largest_cell_cargo, cargo_count)
			cell_max_generation = maxi(cell_max_generation, v.generation)
			cell_max_age = maxf(cell_max_age, v.age)
			if shell_count >= ProtoConfig.GOAL_CELL_MIN_SHELLS and cargo_count >= ProtoConfig.GOAL_CELL_MIN_CARGO:
				cell_qualified_count += 1
			if v.cell_colony_id > 0:
				if not colony_stats.has(v.cell_colony_id):
					colony_stats[v.cell_colony_id] = [0, {}]
				var stats: Array = colony_stats[v.cell_colony_id]
				stats[0] = int(stats[0]) + 1
				stats[1][v.role] = true
		cell_colony_count = colony_stats.size()
		for cid in colony_stats.keys():
			var stats: Array = colony_stats[cid]
			var size: int = int(stats[0])
			largest_cell_colony = maxi(largest_cell_colony, size)
			if size >= ProtoConfig.GOAL_COLONY_MIN_CELLS and stats[1].size() >= ProtoConfig.GOAL_COLONY_MIN_ROLES:
				cell_colony_qualified_count += 1
	mature_colonies = mature_keys.size()
	living_lineages = lineage_counts.size()
	mean_genes = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	dominant_lineage_id = 0
	dominant_lineage_count = 0
	dominant_lineage_mean_generation = 0.0
	dominant_lineage_mean_genes = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	if total > 0:
		for g in ProtoConfig.GENE_COUNT:
			mean_genes[g] = gene_sums[g] / float(total)
		var best_id := 0
		var best_count := 0
		for lineage_key in lineage_counts:
			var lid: int = int(lineage_key)
			var count: int = lineage_counts[lid]
			if count > best_count or (count == best_count and lid < best_id):
				best_count = count
				best_id = lid
		dominant_lineage_id = best_id
		dominant_lineage_count = best_count
		var dom_gen_sum := 0.0
		var dom_count := 0
		var dom_gene_sums: Array = [0.0, 0.0, 0.0, 0.0]
		for unit in units:
			if unit.lineage_id == best_id:
				dom_gen_sum += unit.generation
				dom_count += 1
				for g in ProtoConfig.GENE_COUNT:
					dom_gene_sums[g] += unit.genes[g]
		if dom_count > 0:
			dominant_lineage_mean_generation = dom_gen_sum / float(dom_count)
			for g in ProtoConfig.GENE_COUNT:
				dominant_lineage_mean_genes[g] = dom_gene_sums[g] / float(dom_count)


func _goal_condition_met() -> bool:
	if goal_mode == ProtoConfig.GoalMode.OASIS:
		for count in quadrant_active:
			if count < ProtoConfig.GOAL_OASIS_PER_QUADRANT:
				return false
		return true
	elif goal_mode == ProtoConfig.GoalMode.EVOLUTION:
		if particle_conservation:
			return conjugations >= ProtoConfig.GOAL_EVOLUTION_CONJUGATIONS
		return evolved_count >= ProtoConfig.GOAL_EVOLUTION_NEEDED
	elif goal_mode == ProtoConfig.GoalMode.CELL:
		return cell_qualified_count >= ProtoConfig.GOAL_CELL_NEEDED
	elif goal_mode == ProtoConfig.GoalMode.DIVISION:
		return cell_divisions >= ProtoConfig.GOAL_DIVISION_NEEDED
	elif goal_mode == ProtoConfig.GoalMode.COLONY:
		return cell_colony_qualified_count >= ProtoConfig.GOAL_COLONY_NEEDED
	elif goal_mode == ProtoConfig.GoalMode.ECOLOGY:
		return cell_colony_qualified_count >= ProtoConfig.GOAL_ECOLOGY_NEEDED and cell_divisions >= ProtoConfig.GOAL_ECOLOGY_MIN_DIVISIONS and cell_deaths >= ProtoConfig.GOAL_ECOLOGY_MIN_DEATHS
	return active_count >= ProtoConfig.GOAL_ACTIVE_NEEDED


func _update_goal(dt: float) -> void:
	if goal_state != ProtoConfig.Goal.IN_PROGRESS:
		return
	if units.is_empty():
		goal_state = ProtoConfig.Goal.EXTINCT
		goal_timer = 0.0
		dormant_timer = 0.0
		return
	if _goal_condition_met():
		goal_timer += dt
		if goal_timer >= ProtoConfig.GOAL_HOLD_TIME - 0.000001:
			goal_timer = ProtoConfig.GOAL_HOLD_TIME
			goal_state = ProtoConfig.Goal.SUCCEEDED
			return
	else:
		goal_timer = 0.0
	if active_count == 0:
		dormant_timer += dt
		if dormant_timer >= ProtoConfig.GOAL_DORMANT_TIME - 0.000001:
			dormant_timer = ProtoConfig.GOAL_DORMANT_TIME
			goal_state = ProtoConfig.Goal.DORMANT
	else:
		dormant_timer = 0.0


## Deterministic snapshot of the complete simulation state, used by tests to
## compare runs (primitives only, so exact equality works).
func snapshot() -> Array:
	var out: Array = []
	for unit in units:
		out.append([
			unit.id, unit.kind, unit.state, unit.energy,
			unit.pos.x, unit.pos.y, unit.vel.x, unit.vel.y,
			unit.heading, unit.state_timer,
			unit.genes[0], unit.genes[1], unit.genes[2], unit.genes[3],
			unit.age, unit.generation, unit.lineage_id, unit.parent_id,
			unit.division_cooldown, unit.conjugation_cooldown,
			Array(unit.gut), Array(unit.waste), unit.aggregate_size, unit.ang_vel,
			unit.colony_id, unit.colony_age, unit.vesicle_id,
		])
	# Final entry: environment, evolution stats, medium state and goal state.
	out.append([
		goal_mode, quadrant_active.duplicate(),
		nutrient.duplicate(), nutrient_regrow_rate, nutrient_use_scale,
		births, deaths, conjugations, max_generation, living_lineages, evolved_count,
		medium_mass.duplicate(), Array(medium_velocity), medium_drag, medium_stiffness, nutrient_diffusion,
		complex_nutrient.duplicate(), free_parts.duplicate(), complex_parts.duplicate(),
		uptake_total, digest_total, excrete_total, aggregate_count, aggregated_units,
		membrane_inside.duplicate(), membrane_permeability, compartment_count, enclosed_units, membrane_cell_count,
		taxis_strength,
		signal_field.duplicate(), signal_diffusion, signal_decay, signal_sensitivity, signal_enabled,
		complex_regrowth_enabled, complex_regrow_rate, mature_colonies, mature_units, max_colony_age,
		vesicles_enabled, vesicle_count, vesicled_units, _vesicle_snapshot_state(),
		open_chain_count, _membrane_links_snapshot(),
		cell_energy_total, cell_cargo_units, cell_qualified_count, largest_cell_shells, largest_cell_cargo,
		cell_divisions, cell_max_generation,
		cell_fusions, cell_engulfments,
		cell_colony_count, largest_cell_colony, cell_colony_qualified_count, cell_colony_energy_shared,
		cell_deaths, cell_recycled_energy, cell_max_age,
	])
	return out


func _vesicle_snapshot_state() -> Array:
	var out: Array = []
	for v in vesicles:
		out.append([v.id, v.center.x, v.center.y, v.radius, v.colony_id, v.age, Array(v.members), Array(v.shell_ids), v.energy_pool, v.energy_capacity, v.cargo_count, v.lineage_id, v.parent_cell_id, v.generation, v.division_cooldown, v.marker, v.cell_colony_id, v.cell_colony_age, v.role, v.health])
	return out


func _membrane_links_snapshot() -> Array:
	var out: Array = []
	for link in membrane_links:
		out.append([link.x, link.y])
	return out



## Worker-thread body for the v0.12 parallel LJ force pass. It reads only
## immutable snapshots and writes only its own accumulator and contact list.
class PairForceWorker extends RefCounted:
	var pos: PackedVector2Array
	var radii: PackedFloat32Array
	var masses: PackedFloat32Array
	var kinds: PackedInt32Array
	var ids: PackedInt32Array
	var pairs: PackedInt32Array
	var start_pair: int = 0
	var end_pair: int = 0
	var width: float = 1280.0
	var height: float = 800.0
	var wrap: bool = false
	var force_strength: float = 45.0
	var effect_range: float = 90.0
	var lj_softening: float = 0.35
	var lj_switch_fraction: float = 0.85
	var well_flat: PackedFloat32Array
	var kind_radius: PackedFloat32Array
	var kind_count: int = 6
	var agg_link_factor: float = 1.25
	var lipid_kind: int = 5
	var lipid_other_scale: float = 0.05
	var accel: PackedVector2Array
	var contacts: PackedInt32Array

	func run() -> void:
		for p in range(start_pair, end_pair):
			var i := pairs[p * 2]
			var j := pairs[p * 2 + 1]
			var offset := pos[j] - pos[i]
			if wrap:
				offset.x = wrapf(offset.x, -width * 0.5, width * 0.5)
				offset.y = wrapf(offset.y, -height * 0.5, height * 0.5)
			var dist := offset.length()
			if dist < 0.0001:
				offset = Vector2(1.0, 0.0).rotated(float((ids[i] * 7 + ids[j] * 13) % 628) * 0.01)
				dist = 0.0001
			var dir := offset / dist
			var reach := radii[i] + radii[j]
			if dist <= reach * agg_link_factor:
				contacts.append(i)
				contacts.append(j)
			if force_strength == 0.0 or dist >= effect_range:
				continue
			var r_eq := kind_radius[kinds[i]] + kind_radius[kinds[j]]
			var soft: float = lj_softening * r_eq
			var sigma := sqrt(r_eq * r_eq + soft * soft) / pow(2.0, 1.0 / 6.0)
			var r_eff := sqrt(dist * dist + soft * soft)
			if r_eff < 0.0001:
				r_eff = 0.0001
			var sr := sigma / r_eff
			var s6 := pow(sr, 6.0)
			var s12 := s6 * s6
			var well := well_flat[kinds[i] * kind_count + kinds[j]]
			var force := 0.0
			if well <= 0.0:
				force = (24.0 * force_strength * sigma / r_eff) * (2.0 * s12)
			else:
				var eps := force_strength * well * sigma
				force = (24.0 * eps / r_eff) * (2.0 * s12 - s6)
			var r_switch := effect_range * lj_switch_fraction
			if dist > r_switch:
				var t := clampf((dist - r_switch) / maxf(0.0001, effect_range - r_switch), 0.0, 1.0)
				force *= 1.0 - t * t * (3.0 - 2.0 * t)
			if (kinds[i] == lipid_kind) != (kinds[j] == lipid_kind):
				force *= lipid_other_scale
			if force != 0.0:
				accel[i] -= dir * (force / masses[i])
				accel[j] += dir * (force / masses[j])



## Worker-thread body for one medium row chunk (v0.12).
class MediumRowWorker extends RefCounted:
	var cols: int = 32
	var rows: int = 20
	var row_start: int = 0
	var row_end: int = 0
	var dt: float = 1.0 / 60.0
	var cell_w: float = 40.0
	var cell_h: float = 40.0
	var viscosity_factor: float = 0.1
	var damping: float = 1.0
	var max_speed: float = 180.0
	var wrap: bool = false
	var has_mem: bool = false
	var old_vel: PackedVector2Array
	var old_mass: PackedFloat32Array
	var pressure_accel: PackedVector2Array
	var membrane_inside: PackedByteArray
	var local_vel: PackedVector2Array
	var new_vel_rows: PackedVector2Array
	var new_mass_rows: PackedFloat32Array

	func _mi(c: int, r: int) -> int:
		if wrap:
			c = posmod(c, cols)
			r = posmod(r, rows)
		else:
			c = clampi(c, 0, cols - 1)
			r = clampi(r, 0, rows - 1)
		return r * cols + c

	func _map_row(r: int) -> int:
		if wrap:
			return posmod(r, rows)
		return clampi(r, 0, rows - 1)

	func _compute_row_vel(r: int) -> void:
		for c in cols:
			var idx := r * cols + c
			var v := old_vel[idx] + pressure_accel[idx] * dt
			if not has_mem:
				var avg := (old_vel[_mi(c - 1, r)] + old_vel[_mi(c + 1, r)] + old_vel[_mi(c, r - 1)] + old_vel[_mi(c, r + 1)]) * 0.25
				v += (avg - v) * viscosity_factor
			else:
				var side := membrane_inside[idx]
				var sum := Vector2.ZERO
				var cnt := 0
				if wrap or c > 0:
					var li := r * cols + posmod(c - 1, cols)
					if membrane_inside[li] == side:
						sum += old_vel[li]
						cnt += 1
				if wrap or c < cols - 1:
					var ri := r * cols + posmod(c + 1, cols)
					if membrane_inside[ri] == side:
						sum += old_vel[ri]
						cnt += 1
				if wrap or r > 0:
					var ti := posmod(r - 1, rows) * cols + c
					if membrane_inside[ti] == side:
						sum += old_vel[ti]
						cnt += 1
				if wrap or r < rows - 1:
					var bi := posmod(r + 1, rows) * cols + c
					if membrane_inside[bi] == side:
						sum += old_vel[bi]
						cnt += 1
				if cnt > 0:
					var avg := sum / float(cnt)
					v += (avg - v) * viscosity_factor
			v *= damping
			if v.length() > max_speed:
				v = v.normalized() * max_speed
			local_vel[idx] = v

	func run() -> void:
		var computed: Dictionary = {}
		for s in range(row_start - 1, row_end + 1):
			var r := _map_row(s)
			if computed.has(r):
				continue
			computed[r] = true
			_compute_row_vel(r)
		for r in range(row_start, row_end):
			for c in cols:
				var idx := r * cols + c
				var m := old_mass[idx]
				var vx := local_vel[idx].x
				var vy := local_vel[idx].y
				var delta := 0.0
				var side := membrane_inside[idx] if has_mem else 0
				if wrap or c > 0:
					var li := r * cols + posmod(c - 1, cols)
					if not has_mem or membrane_inside[li] == side:
						var ul := 0.5 * (vx + local_vel[li].x)
						if ul > 0.0:
							delta += ul * old_mass[li] * dt / cell_w
						else:
							delta += ul * m * dt / cell_w
				if wrap or c < cols - 1:
					var ri := r * cols + posmod(c + 1, cols)
					if not has_mem or membrane_inside[ri] == side:
						var ur := 0.5 * (vx + local_vel[ri].x)
						if ur > 0.0:
							delta -= ur * m * dt / cell_w
						else:
							delta -= ur * old_mass[ri] * dt / cell_w
				if wrap or r > 0:
					var ti := posmod(r - 1, rows) * cols + c
					if not has_mem or membrane_inside[ti] == side:
						var ut := 0.5 * (vy + local_vel[ti].y)
						if ut > 0.0:
							delta += ut * old_mass[ti] * dt / cell_h
						else:
							delta += ut * m * dt / cell_h
				if wrap or r < rows - 1:
					var bi := posmod(r + 1, rows) * cols + c
					if not has_mem or membrane_inside[bi] == side:
						var ub := 0.5 * (vy + local_vel[bi].y)
						if ub > 0.0:
							delta -= ub * m * dt / cell_h
						else:
							delta -= ub * old_mass[bi] * dt / cell_h
				var local_idx := (r - row_start) * cols + c
				new_mass_rows[local_idx] = maxf(0.0, m + delta)
				new_vel_rows[local_idx] = local_vel[idx]


## Worker-thread body for one nutrient row chunk (v0.12). Handles advection
## into a full-size local scratch field (for needed rows only) and diffusion.
class NutrientRowWorker extends RefCounted:
	var cols: int = 32
	var rows: int = 20
	var row_start: int = 0
	var row_end: int = 0
	var mc: int = 5
	var fw: float = 0.0
	var fh: float = 0.0
	var wrap: bool = false
	var has_mem: bool = false
	var perm: float = 0.25
	var has_flow: bool = false
	var has_complex: bool = false
	var has_diff: bool = false
	var coeff: float = 0.0
	var spread: float = 0.0
	var keep: float = 1.0
	var max_complex: float = 1.5
	var medium_velocity: PackedVector2Array
	var membrane_inside: PackedByteArray
	var free_parts: PackedFloat32Array
	var complex_parts: PackedFloat32Array
	var out_free_rows: PackedFloat32Array
	var out_complex_rows: PackedFloat32Array
	var _adv_free: PackedFloat32Array
	var _adv_complex: PackedFloat32Array

	func _map_row(r: int) -> int:
		if wrap:
			return posmod(r, rows)
		return clampi(r, 0, rows - 1)

	func _map_col(c: int) -> int:
		if wrap:
			return posmod(c, cols)
		return clampi(c, 0, cols - 1)

	func _advect_row(r: int) -> void:
		for c in cols:
			var idx := r * cols + c
			var base := idx * mc
			var vx := medium_velocity[idx].x
			var vy := medium_velocity[idx].y
			var li := r * cols + posmod(c - 1, cols)
			var ri := r * cols + posmod(c + 1, cols)
			var ti := posmod(r - 1, rows) * cols + c
			var bi := posmod(r + 1, rows) * cols + c
			var lb := li * mc
			var rb := ri * mc
			var tb := ti * mc
			var bb := bi * mc
			var ul := 0.5 * (vx + medium_velocity[li].x)
			var ur := 0.5 * (vx + medium_velocity[ri].x)
			var ut := 0.5 * (vy + medium_velocity[ti].y)
			var ub := 0.5 * (vy + medium_velocity[bi].y)
			var side := membrane_inside[idx] if has_mem else 0
			var cl := ul * fw if (wrap or c > 0) and (not has_mem or membrane_inside[li] == side) else 0.0
			var cr := -ur * fw if (wrap or c < cols - 1) and (not has_mem or membrane_inside[ri] == side) else 0.0
			var ct := ut * fh if (wrap or r > 0) and (not has_mem or membrane_inside[ti] == side) else 0.0
			var cb := -ub * fh if (wrap or r < rows - 1) and (not has_mem or membrane_inside[bi] == side) else 0.0
			var l_src := lb if ul > 0.0 else base
			var r_src := base if ur > 0.0 else rb
			var t_src := tb if ut > 0.0 else base
			var b_src := base if ub > 0.0 else bb
			for k in mc:
				_adv_free[base + k] = clampf(free_parts[base + k] + cl * free_parts[l_src + k] + cr * free_parts[r_src + k] + ct * free_parts[t_src + k] + cb * free_parts[b_src + k], 0.0, 1.0)
				if has_complex:
					_adv_complex[base + k] = clampf(complex_parts[base + k] + cl * complex_parts[l_src + k] + cr * complex_parts[r_src + k] + ct * complex_parts[t_src + k] + cb * complex_parts[b_src + k], 0.0, max_complex)

	func run() -> void:
		var total := rows * cols * mc
		if has_flow:
			_adv_free = PackedFloat32Array()
			_adv_free.resize(total)
			if has_complex:
				_adv_complex = PackedFloat32Array()
				_adv_complex.resize(total)
			var computed: Dictionary = {}
			for s in range(row_start - 1, row_end + 1):
				var rr := _map_row(s)
				if computed.has(rr):
					continue
				computed[rr] = true
				_advect_row(rr)
		var src_free: PackedFloat32Array = _adv_free if has_flow else free_parts
		var src_complex: PackedFloat32Array = _adv_complex if (has_flow and has_complex) else complex_parts
		for r in range(row_start, row_end):
			for c in cols:
				var idx := r * cols + c
				var base := idx * mc
				var local_base := ((r - row_start) * cols + c) * mc
				if not has_diff:
					for k in mc:
						out_free_rows[local_base + k] = src_free[base + k]
						if has_complex:
							out_complex_rows[local_base + k] = src_complex[base + k]
					continue
				var li := _map_row(r) * cols + _map_col(c - 1)
				var ri := _map_row(r) * cols + _map_col(c + 1)
				var ti := _map_row(r - 1) * cols + _map_col(c)
				var bi := _map_row(r + 1) * cols + _map_col(c)
				var lb := li * mc
				var rb := ri * mc
				var tb := ti * mc
				var bb := bi * mc
				if not has_mem:
					for k in mc:
						out_free_rows[local_base + k] = clampf(keep * src_free[base + k] + spread * (src_free[lb + k] + src_free[rb + k] + src_free[tb + k] + src_free[bb + k]), 0.0, 1.0)
						if has_complex:
							out_complex_rows[local_base + k] = clampf(keep * src_complex[base + k] + spread * (src_complex[lb + k] + src_complex[rb + k] + src_complex[tb + k] + src_complex[bb + k]), 0.0, max_complex)
				else:
					var side := membrane_inside[idx]
					var pl := 1.0 if membrane_inside[li] == side else perm
					var pr := 1.0 if membrane_inside[ri] == side else perm
					var pt := 1.0 if membrane_inside[ti] == side else perm
					var pb := 1.0 if membrane_inside[bi] == side else perm
					for k in mc:
						var f := src_free[base + k]
						out_free_rows[local_base + k] = clampf(f + spread * (pl * (src_free[lb + k] - f) + pr * (src_free[rb + k] - f) + pt * (src_free[tb + k] - f) + pb * (src_free[bb + k] - f)), 0.0, 1.0)
						if has_complex:
							var fc := src_complex[base + k]
							out_complex_rows[local_base + k] = clampf(fc + spread * (pl * (src_complex[lb + k] - fc) + pr * (src_complex[rb + k] - fc) + pt * (src_complex[tb + k] - fc) + pb * (src_complex[bb + k] - fc)), 0.0, max_complex)
