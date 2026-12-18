extends RefCounted
## Proto-Life simulation core.
##
## A continuous 2D petri dish of units that have a shape (kind), a state, an
## energy store and a velocity. Each kind has its own physical, energetic and
## environmental traits, and kinds attract/repel each other through a kind
## matrix. Units repel on contact, exchange energy on contact at a pair-specific
## rate and cycle through four states as their energy rises and falls under
## light, metabolism and leakage. The core has no rendering dependency and
## never uses randomness while stepping, so a seeded run is fully
## deterministic.

const ProtoConfig := preload("res://scripts/proto/proto_config.gd")


class Unit:
	var id: int = 0
	var kind: int = ProtoConfig.Kind.MOTE
	var state: int = ProtoConfig.State.REST
	var energy: float = 0.0
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var heading: float = 0.0
	var state_timer: float = 0.0
	# Cached kind attributes so hot loops do not touch the config arrays.
	var radius: float = 0.0
	var mass: float = 1.0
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
	var fusion_cooldown: float = 0.0


var width: float = ProtoConfig.WORLD_WIDTH
var height: float = ProtoConfig.WORLD_HEIGHT
var wrap: bool = false
var rng := RandomNumberGenerator.new()
var units: Array = []

# Tunable rules (driven by the UI sliders; defaults come from the config).
var light: float = ProtoConfig.DEFAULT_LIGHT
var force_strength: float = ProtoConfig.DEFAULT_FORCE_STRENGTH
var effect_range: float = ProtoConfig.DEFAULT_EFFECT_RANGE
var exchange_rate: float = ProtoConfig.DEFAULT_EXCHANGE_RATE
var metabolism_scale: float = ProtoConfig.DEFAULT_METABOLISM_SCALE
var nutrient_regrow_rate: float = ProtoConfig.NUTRIENT_REGROW_DEFAULT
var nutrient_use_scale: float = ProtoConfig.NUTRIENT_USE_DEFAULT

# Statistics.
var time: float = 0.0
var step_count: int = 0
var state_counts: Array = [0, 0, 0, 0]
var active_count: int = 0
var births: int = 0
var deaths: int = 0
var fusions: int = 0
var max_generation: int = 0
var living_lineages: int = 0
var mean_genes: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var dominant_lineage_id: int = 0
var dominant_lineage_count: int = 0
var dominant_lineage_mean_generation: float = 0.0
var dominant_lineage_mean_genes: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var evolved_count: int = 0

# Environment: nutrient field on a coarse grid (values in [0, 1]).
var nutrient := PackedFloat32Array()
var _consumption := PackedFloat32Array()

# Goals: Petri dish challenge or Oasis challenge.
var goal_mode: int = ProtoConfig.GoalMode.PETRI_DISH
var goal_state: int = ProtoConfig.Goal.IN_PROGRESS
var goal_timer: float = 0.0
var dormant_timer: float = 0.0
## Active (ACTIVE + CHARGED) unit counts per quadrant: TL, TR, BL, BR.
var quadrant_active: Array = [0, 0, 0, 0]

var _next_id: int = 1


func _init() -> void:
	reset_nutrient()


# --- Units and seeding -----------------------------------------------------

func unit_count() -> int:
	return units.size()


func is_full() -> bool:
	return units.size() >= ProtoConfig.MAX_UNITS


## Places a unit at a world position. Returns null when the unit cap is
## reached. Position is clamped so the body stays inside the dish.
func spawn_unit(kind: int, pos: Vector2, energy_ratio: float = ProtoConfig.PLANT_ENERGY, state: int = ProtoConfig.State.REST, heading: float = 0.0, genes: PackedFloat32Array = PackedFloat32Array()) -> Unit:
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
	if wrap:
		unit.pos = Vector2(fposmod(pos.x, width), fposmod(pos.y, height))
	else:
		unit.pos = Vector2(
			clampf(pos.x, unit.radius, width - unit.radius),
			clampf(pos.y, unit.radius, height - unit.radius)
		)
	unit.heading = heading
	units.append(unit)
	_recount()
	return unit


## Replaces the dish with [param count] randomly placed units mixed across
## all kinds. Only uses the world's seeded RNG, so the same seed and count
## always produce the same starting colony.
func seed_random(seed_value: int, count: int = ProtoConfig.SEED_UNIT_COUNT) -> void:
	units.clear()
	_next_id = 1
	rng.seed = seed_value
	reset_goal()
	reset_nutrient()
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
		if kind == ProtoConfig.Kind.ROD:
			heading = rng.randf_range(-PI, PI)
		var genes := _random_seed_genes()
		spawn_unit(kind, pos, ratio, ProtoConfig.State.REST, heading, genes)
	_recount()


## Removes every unit whose centre lies within [param radius] of [param center].
func remove_units_within(center: Vector2, radius: float) -> int:
	var removed := 0
	for i in range(units.size() - 1, -1, -1):
		var unit: Unit = units[i]
		if _delta(center, unit.pos).length() <= radius:
			units.remove_at(i)
			removed += 1
	if removed > 0:
		_recount()
	return removed


func clear() -> void:
	units.clear()
	_next_id = 1
	reset_goal()
	reset_nutrient()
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
	fusions = 0
	max_generation = 0
	living_lineages = 0
	mean_genes = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	dominant_lineage_id = 0
	dominant_lineage_count = 0
	dominant_lineage_mean_generation = 0.0
	dominant_lineage_mean_genes = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	evolved_count = 0


## Switches the active goal mode. Resets goal state and timers but keeps
## units, time, step count and the nutrient field untouched.
func set_goal_mode(mode: int) -> void:
	goal_mode = clampi(mode, ProtoConfig.GoalMode.PETRI_DISH, ProtoConfig.GoalMode.EVOLUTION)
	goal_state = ProtoConfig.Goal.IN_PROGRESS
	goal_timer = 0.0
	dormant_timer = 0.0


func set_wrap(enabled: bool) -> void:
	wrap = enabled


# --- Nutrient field --------------------------------------------------------

func reset_nutrient() -> void:
	var total := ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	nutrient.resize(total)
	nutrient.fill(ProtoConfig.NUTRIENT_INITIAL)
	_consumption.resize(total)
	_consumption.fill(0.0)


## Returns the nutrient cell index containing [param pos].
func cell_index_at(pos: Vector2) -> int:
	var cell_w := width / float(ProtoConfig.ENV_COLS)
	var cell_h := height / float(ProtoConfig.ENV_ROWS)
	var col := clampi(int(floor(pos.x / cell_w)), 0, ProtoConfig.ENV_COLS - 1)
	var row := clampi(int(floor(pos.y / cell_h)), 0, ProtoConfig.ENV_ROWS - 1)
	return row * ProtoConfig.ENV_COLS + col


func nutrient_at(pos: Vector2) -> float:
	return nutrient[cell_index_at(pos)]


func set_nutrient_at(pos: Vector2, value: float) -> void:
	nutrient[cell_index_at(pos)] = clampf(value, 0.0, 1.0)


## Adds [param delta] nutrient to every cell whose centre is within
## [param radius] of [param center], clamped to [0, 1]. Returns how many cells
## actually changed. Distance uses the world's wrap-aware delta.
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
					nutrient[index] = new_value
					changed += 1
	return changed


func average_nutrient() -> float:
	if nutrient.is_empty():
		return 0.0
	var total := 0.0
	for value in nutrient:
		total += value
	return total / float(nutrient.size())


func _regenerate_nutrient(dt: float) -> void:
	if light <= 0.0 or nutrient.is_empty():
		return
	var gain := nutrient_regrow_rate * light * dt
	if gain <= 0.0:
		return
	for i in nutrient.size():
		var value := nutrient[i]
		if value < 1.0:
			nutrient[i] = clampf(value + gain * (1.0 - value), 0.0, 1.0)


# --- Simulation step -------------------------------------------------------

## Advances the world by one fixed step of [constant ProtoConfig.FIXED_DT].
func step() -> void:
	var dt: float = ProtoConfig.FIXED_DT
	var n := units.size()
	if n == 0:
		_regenerate_nutrient(dt)
		time += dt
		step_count += 1
		_recount()
		_update_goal(dt)
		return

	var accel: Array = []
	var sep: Array = []
	var ignite: Array = []
	var fusion_candidates: Array = []
	accel.resize(n)
	sep.resize(n)
	ignite.resize(n)
	for i in n:
		accel[i] = Vector2.ZERO
		sep[i] = Vector2.ZERO
		ignite[i] = false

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
					_process_pair(i, j, accel, sep, ignite, dt, fusion_candidates)

	# 3. Integrate motion (semi-implicit Euler), damping, speed cap and bounds.
	var damping := exp(-ProtoConfig.DAMPING * dt)
	var heading_blend := 1.0 - exp(-ProtoConfig.HEADING_TURN_RATE * dt)
	for i in n:
		var unit: Unit = units[i]
		unit.pos += sep[i]
		unit.vel += accel[i] * dt
		unit.vel *= damping
		var speed := unit.vel.length()
		var speed_limit := ProtoConfig.MAX_SPEED * clampf(unit.genes[ProtoConfig.Gene.MOTILITY], ProtoConfig.GENE_MIN, ProtoConfig.GENE_MAX) * unit.speed_scale
		if speed > speed_limit:
			unit.vel = unit.vel / speed * speed_limit
		unit.pos += unit.vel * dt
		_apply_boundary(unit)
		if unit.kind == ProtoConfig.Kind.ROD and unit.vel.length_squared() > ProtoConfig.HEADING_MIN_SPEED * ProtoConfig.HEADING_MIN_SPEED:
			unit.heading = lerp_angle(unit.heading, unit.vel.angle(), heading_blend)

	# 4. Energy uptake, metabolism, leakage and nutrient consumption.
	_consumption.fill(0.0)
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
		var q_eff := q if unit.nutrient_exponent == 1.0 else pow(q, unit.nutrient_exponent)
		var absorb_kind := unit.absorb_scale * eff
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
		if light_gain > 0.0:
			_consumption[cell] += light_gain / ProtoConfig.NUTRIENT_ENERGY_PER_CELL * nutrient_use_scale * unit.nutrient_use_kind_scale
		unit.energy = clampf(unit.energy, 0.0, cap)

	# Apply this step's nutrient consumption, then light-driven regrowth.
	for i in nutrient.size():
		nutrient[i] = clampf(nutrient[i] - _consumption[i], 0.0, 1.0)
	_regenerate_nutrient(dt)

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

	# 6. Age, cooldowns and senescence.
	var dead: Array = []
	dead.resize(n)
	for i in n:
		dead[i] = false
	_apply_senescence(dt, dead)

	# 7. Resolve fusion candidates greedily (lexicographic pair order).
	fusion_candidates.sort_custom(_pair_less)
	var fused: Array = []
	fused.resize(n)
	for i in n:
		fused[i] = false
	_apply_fusions(fusion_candidates, dead, fused)

	# Rebuild the unit array in original order, dropping dead and fused-away units.
	var rebuilt_units: Array = []
	var rebuilt_fused: Array = []
	for i in n:
		if dead[i]:
			continue
		rebuilt_units.append(units[i])
		rebuilt_fused.append(fused[i])
	units = rebuilt_units

	# 8. Divisions in original order; children are appended at the end.
	_apply_divisions(rebuilt_fused)

	# 9. Statistics and goal tracking.
	time += dt
	step_count += 1
	_recount()
	_update_goal(dt)


func _process_pair(i: int, j: int, accel: Array, sep: Array, ignite: Array, dt: float, fusion_candidates: Array) -> void:
	var a: Unit = units[i]
	var b: Unit = units[j]
	var offset := _delta(a.pos, b.pos)
	var dist := offset.length()
	if dist < 0.0001:
		# Deterministic direction for perfectly coincident units.
		offset = Vector2(1.0, 0.0).rotated(float((a.id * 7 + b.id * 13) % 628) * 0.01)
		dist = 0.0001
	var dir := offset / dist
	var reach := a.radius + b.radius
	if dist < reach:
		if a.state == ProtoConfig.State.CHARGED and b.state == ProtoConfig.State.CHARGED and a.fusion_cooldown <= 0.0 and b.fusion_cooldown <= 0.0:
			fusion_candidates.append([i, j])
		# Contact: soft positional separation and strong repulsion.
		var overlap := reach - dist
		var sum_mass := a.mass + b.mass
		sep[i] -= dir * overlap * 0.5 * (b.mass / sum_mass)
		sep[j] += dir * overlap * 0.5 * (a.mass / sum_mass)
		accel[i] -= dir * (ProtoConfig.CONTACT_ACCEL * overlap / a.mass)
		accel[j] += dir * (ProtoConfig.CONTACT_ACCEL * overlap / b.mass)

		# Contact energy exchange (SPENT units are inert to energy exchange).
		if a.state != ProtoConfig.State.SPENT and b.state != ProtoConfig.State.SPENT:
			var diff := a.energy / a.capacity - b.energy / b.capacity
			if absf(diff) > 0.000001:
				var pair_exchange: float = ProtoConfig.EXCHANGE_MATRIX[a.kind][b.kind]
				var flow := exchange_rate * diff * dt * 0.5 * (a.capacity + b.capacity) * pair_exchange
				# Never overshoot the equal-ratio equilibrium in one step.
				var max_flow := diff * (a.capacity * b.capacity) / (a.capacity + b.capacity)
				flow = clampf(flow, -absf(max_flow), absf(max_flow))
				if flow > 0.0:
					flow = minf(flow, a.energy)
				else:
					flow = maxf(flow, -b.energy)
				a.energy -= flow
				b.energy += flow
				# Ignition: REST receives net energy from an adjacent CHARGED.
				if a.state == ProtoConfig.State.REST and b.state == ProtoConfig.State.CHARGED and diff < 0.0:
					ignite[i] = true
				elif b.state == ProtoConfig.State.REST and a.state == ProtoConfig.State.CHARGED and diff > 0.0:
					ignite[j] = true
	elif dist < effect_range:
		# Medium-range kind force: triangular weight, max at mid-range.
		var weight := 1.0 - absf(2.0 * dist / effect_range - 1.0)
		var a_from_b: float = force_strength * ProtoConfig.FORCE_MATRIX[b.kind][a.kind] * weight
		var b_from_a: float = force_strength * ProtoConfig.FORCE_MATRIX[a.kind][b.kind] * weight
		accel[i] += dir * (a_from_b / a.mass)
		accel[j] -= dir * (b_from_a / b.mass)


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


func _apply_senescence(dt: float, dead: Array) -> void:
	for i in units.size():
		var unit: Unit = units[i]
		unit.age += dt
		unit.division_cooldown = maxf(0.0, unit.division_cooldown - dt)
		unit.fusion_cooldown = maxf(0.0, unit.fusion_cooldown - dt)
		if unit.age >= _lifespan_of(unit):
			dead[i] = true
			deaths += 1
			var cell := cell_index_at(unit.pos)
			var returned := unit.energy / ProtoConfig.NUTRIENT_ENERGY_PER_CELL * ProtoConfig.DEATH_NUTRIENT_RETURN * unit.death_return_scale
			nutrient[cell] = clampf(nutrient[cell] + returned, 0.0, 1.0)


func _apply_fusions(candidates: Array, dead: Array, fused: Array) -> void:
	for pair in candidates:
		var i: int = pair[0]
		var j: int = pair[1]
		if dead[i] or dead[j] or fused[i] or fused[j]:
			continue
		var a: Unit = units[i]
		var b: Unit = units[j]
		if a.state != ProtoConfig.State.CHARGED or b.state != ProtoConfig.State.CHARGED:
			continue
		if a.fusion_cooldown > 0.0 or b.fusion_cooldown > 0.0:
			continue
		if _delta(a.pos, b.pos).length() >= a.radius + b.radius:
			continue
		var keep_a := a.mass > b.mass or (a.mass == b.mass and a.id < b.id)
		var keeper: Unit = a if keep_a else b
		var keeper_idx: int = i if keep_a else j
		var victim_idx: int = j if keep_a else i
		var ea := a.energy
		var eb := b.energy
		var energy_sum := ea + eb
		var w := 0.5 if energy_sum <= 0.0 else ea / energy_sum
		var new_genes := PackedFloat32Array()
		new_genes.resize(ProtoConfig.GENE_COUNT)
		for g in ProtoConfig.GENE_COUNT:
			new_genes[g] = _mutate_gene(a.genes[g] * w + b.genes[g] * (1.0 - w))
		keeper.genes = new_genes
		keeper.energy = minf(keeper.capacity, energy_sum * ProtoConfig.FUSION_ENERGY_KEEP)
		var new_pos := a.pos + _delta(a.pos, b.pos) * (1.0 - w)
		keeper.pos = new_pos
		_apply_boundary(keeper)
		keeper.age = maxf(a.age, b.age)
		keeper.generation = maxi(a.generation, b.generation) + 1
		if keeper.generation > max_generation:
			max_generation = keeper.generation
		var ratio := keeper.energy / keeper.capacity
		if ratio >= ProtoConfig.ACTIVE_TO_CHARGED:
			keeper.state = ProtoConfig.State.CHARGED
		elif ratio >= ProtoConfig.REST_TO_ACTIVE:
			keeper.state = ProtoConfig.State.ACTIVE
		elif ratio > ProtoConfig.ACTIVE_TO_SPENT:
			keeper.state = ProtoConfig.State.REST
		else:
			keeper.state = ProtoConfig.State.SPENT
		keeper.state_timer = 0.0
		keeper.fusion_cooldown = ProtoConfig.FUSION_COOLDOWN
		keeper.division_cooldown = _division_cooldown_for(keeper)
		dead[victim_idx] = true
		fused[keeper_idx] = true
		fusions += 1


func _apply_divisions(fused_flags: Array) -> void:
	var count := units.size()
	for i in count:
		if fused_flags[i]:
			continue
		var unit: Unit = units[i]
		if unit.state != ProtoConfig.State.CHARGED:
			continue
		if unit.age < ProtoConfig.DIVISION_MIN_AGE:
			continue
		if unit.division_cooldown > 0.0:
			continue
		if unit.energy / unit.capacity < ProtoConfig.DIVISION_ENERGY_RATIO:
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
		var child_pos := unit.pos + Vector2(cos(angle), sin(angle)) * (unit.radius + 1.0)
		var child: Unit = spawn_unit(unit.kind, child_pos, share / unit.capacity, ProtoConfig.State.REST, unit.heading, child_genes)
		if child == null:
			break
		child.generation = unit.generation + 1
		child.lineage_id = unit.lineage_id
		child.parent_id = unit.id
		child.division_cooldown = _division_cooldown_for(child)
		child.fusion_cooldown = 0.0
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
		return evolved_count >= ProtoConfig.GOAL_EVOLUTION_NEEDED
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
			unit.division_cooldown, unit.fusion_cooldown,
		])
	# Final entry: environment, evolution stats and goal state.
	out.append([
		goal_mode, quadrant_active.duplicate(),
		nutrient.duplicate(), nutrient_regrow_rate, nutrient_use_scale,
		births, deaths, fusions, max_generation, living_lineages, evolved_count,
	])
	return out
