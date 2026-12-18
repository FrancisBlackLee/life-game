extends RefCounted
## Proto-Life simulation core.
##
## A continuous 2D petri dish of units that have a shape (kind), a state, an
## energy store and a velocity. Units attract/repel each other through a
## kind matrix, repel on contact, exchange energy on contact and cycle
## through four states as their energy rises and falls under light,
## metabolism and leakage. The core has no rendering dependency and never
## uses randomness while stepping, so a seeded run is fully deterministic.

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
func spawn_unit(kind: int, pos: Vector2, energy_ratio: float = ProtoConfig.PLANT_ENERGY, state: int = ProtoConfig.State.REST, heading: float = 0.0) -> Unit:
	if is_full():
		return null
	kind = clampi(kind, 0, ProtoConfig.KIND_COUNT - 1)
	state = clampi(state, 0, ProtoConfig.STATE_COUNT - 1)
	var unit := Unit.new()
	unit.id = _next_id
	_next_id += 1
	unit.kind = kind
	unit.state = state
	unit.radius = ProtoConfig.KIND_RADIUS[kind]
	unit.mass = ProtoConfig.KIND_MASS[kind]
	unit.capacity = ProtoConfig.KIND_CAPACITY[kind]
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
		spawn_unit(kind, pos, ratio, ProtoConfig.State.REST, heading)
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
	_recount()


func reset_goal() -> void:
	goal_state = ProtoConfig.Goal.IN_PROGRESS
	goal_timer = 0.0
	dormant_timer = 0.0
	time = 0.0
	step_count = 0


## Switches the active goal mode. Resets goal state and timers but keeps
## units, time, step count and the nutrient field untouched.
func set_goal_mode(mode: int) -> void:
	goal_mode = clampi(mode, ProtoConfig.GoalMode.PETRI_DISH, ProtoConfig.GoalMode.OASIS)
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
					_process_pair(i, j, accel, sep, ignite, dt)

	# 3. Integrate motion (semi-implicit Euler), damping, speed cap and bounds.
	var damping := exp(-ProtoConfig.DAMPING * dt)
	var heading_blend := 1.0 - exp(-ProtoConfig.HEADING_TURN_RATE * dt)
	for i in n:
		var unit: Unit = units[i]
		unit.pos += sep[i]
		unit.vel += accel[i] * dt
		unit.vel *= damping
		var speed := unit.vel.length()
		if speed > ProtoConfig.MAX_SPEED:
			unit.vel = unit.vel / speed * ProtoConfig.MAX_SPEED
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
		var cell := cell_index_at(unit.pos)
		var q := nutrient[cell]
		var light_gain := 0.0
		match unit.state:
			ProtoConfig.State.REST:
				var absorb_rest := ProtoConfig.ABSORB_REST * light * q
				light_gain = absorb_rest * met * cap * dt
				unit.energy += (absorb_rest - ProtoConfig.LEAK_REST) * met * cap * dt
			ProtoConfig.State.ACTIVE:
				var absorb := ProtoConfig.ABSORB_ACTIVE_LOW
				if ratio >= ProtoConfig.REST_TO_ACTIVE:
					absorb = ProtoConfig.ABSORB_ACTIVE_HIGH
				var absorb_active := absorb * light * q
				light_gain = absorb_active * met * cap * dt
				unit.energy += (absorb_active - ProtoConfig.METABOLIC_ACTIVE) * met * cap * dt
			ProtoConfig.State.CHARGED:
				unit.energy -= ProtoConfig.LEAK_CHARGED * met * cap * dt
			ProtoConfig.State.SPENT:
				pass
		if light_gain > 0.0:
			_consumption[cell] += light_gain / ProtoConfig.NUTRIENT_ENERGY_PER_CELL * nutrient_use_scale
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

	# 6. Statistics and goal tracking.
	time += dt
	step_count += 1
	_recount()
	_update_goal(dt)


func _process_pair(i: int, j: int, accel: Array, sep: Array, ignite: Array, dt: float) -> void:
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
				var flow := exchange_rate * diff * dt * 0.5 * (a.capacity + b.capacity)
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


func _recount() -> void:
	state_counts = [0, 0, 0, 0]
	quadrant_active = [0, 0, 0, 0]
	active_count = 0
	var half_w := width * 0.5
	var half_h := height * 0.5
	for unit in units:
		state_counts[unit.state] += 1
		if unit.state == ProtoConfig.State.ACTIVE or unit.state == ProtoConfig.State.CHARGED:
			active_count += 1
			var qx := 0 if unit.pos.x < half_w else 1
			var qy := 0 if unit.pos.y < half_h else 1
			quadrant_active[qy * 2 + qx] += 1


func _goal_condition_met() -> bool:
	if goal_mode == ProtoConfig.GoalMode.OASIS:
		for count in quadrant_active:
			if count < ProtoConfig.GOAL_OASIS_PER_QUADRANT:
				return false
		return true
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
		])
	# Final entry: environment and goal state.
	out.append([
		goal_mode, quadrant_active.duplicate(),
		nutrient.duplicate(), nutrient_regrow_rate, nutrient_use_scale,
	])
	return out
