extends SceneTree
## Headless logic tests for the Proto-Life simulation world.

const ProtoConfig = preload("res://scripts/proto/proto_config.gd")
const ProtoWorld = preload("res://scripts/proto/proto_world.gd")

var _checks := 0
var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		print("  [FAIL] ", message)


func _near(a: float, b: float, eps: float = 0.0001) -> bool:
	return absf(a - b) <= eps


func _run() -> void:
	_test_initialization()
	_test_spawn_erase_and_cap()
	_test_wrap_and_soft_wall()
	_test_speed_damping_and_heading()
	_test_lj_potential_and_reciprocity()
	_test_energy_exchange()
	_test_energy_rates_and_states()
	_test_state_cycle()
	_test_nutrient_field()
	_test_nutrient_modulates_absorption()
	_test_nutrient_consumption()
	_test_nutrient_regeneration()
	_test_goal_modes_and_oasis()
	_test_snapshot_environment()
	_test_goal_success_and_reset()
	_test_goal_dormancy_and_extinction()
	_test_dark_world_goes_dormant()
	_test_seed_random()
	_test_determinism()
	_test_stress_bounds()
	_test_genes_spawn_and_seed()
	_test_gene_effects()
	_test_division()
	_test_conjugation()
	_test_senescence_and_death()
	_test_evolution_goal_and_stats()
	_test_v03_determinism()
	_test_v04_kind_tables()
	_test_v04_spawn_traits()
	_test_v04_kind_speed_caps()
	_test_v04_nutrient_kind_scaling()
	_test_v04_kind_consumption()
	_test_v04_kind_charged_leak()
	_test_v04_lifespan_and_cooldown()
	_test_v05_lj_pair_matrix()
	_test_v05_medium_initialization()
	_test_v05_medium_solid_fraction_and_overlap()
	_test_v05_medium_pressure_and_flow()
	_test_v05_medium_drag_scaling()
	_test_v05_medium_velocity_coupling()
	_test_v05_medium_advection_and_diffusion()
	_test_v05_medium_availability_limits_absorption()
	_test_v05_medium_snapshot_and_reset()
	_test_v05_medium_extreme_parameters()
	_test_v04_exchange_matrix()
	_test_v04_death_return_scale()
	_test_v06_molecule_fields()
	_test_v06_complex_transport()
	_test_v06_aggregates_and_activity()
	_test_v06_complex_metabolism()
	_test_v06_lifecycle_parts()
	_test_v06_snapshot_and_reset()
	_test_v06_full_step_metabolism()
	_test_v07_membrane_mask_and_compartments()
	_test_v07_membrane_nutrient_transport()
	_test_v07_membrane_medium_flow_and_collision()
	_test_v07_membrane_stats_and_snapshot()
	_test_v071_rotation()
	_test_v08_sensing_and_steering()
	_test_v09_brownian_motion()
	_test_v09_gentle_division()
	_test_v013_complex_renewal()
	_test_v013_persistent_colonies()
	_test_v013_colony_sharing()
	_test_v013_mature_division()
	_test_v013_snapshot_and_reset()
	_test_v010_signal_field()
	_test_v010_signal_steering_and_quorum()
	_test_v012_threading()
	_test_v015_lipid_membranes()
	_test_v016_native_parity()
	_test_v017_conservation()
	_test_v017_lipid_interactions()
	_test_v018_flexible_cells()
	_test_v019_passage_and_aggregate_brownian()
	_test_v020_membrane_retention_and_openmp()
	_test_v021_tuning_cache_and_native_memory()
	_test_v022_cell_energy_and_inspector()
	_test_v024_cell_division()
	_test_v0241_division_preset()
	_test_v025_cell_interactions()
	_test_v026_colonies_and_roles()
	_test_v027_cell_lifecycle()
	if _failures > 0:
		printerr("Proto-World: %d of %d checks failed." % [_failures, _checks])
		quit(1)
	else:
		print("All %d Proto-World checks passed." % _checks)
		quit(0)


## A quiet world: no light, no metabolism, no force, no exchange.
func _quiet_world() -> ProtoWorld:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.light = 0.0
	w.metabolism_scale = 0.0
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	# Old tests isolate the energy/contact rules from medium pressure and
	# nutrient transport; solid-fraction uptake and density drag still apply.
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	return w


func _avail(w: ProtoWorld, pos: Vector2) -> float:
	return w.medium_availability_at(pos)


func _drag_damp(w: ProtoWorld, unit) -> float:
	var ratio: float = w.medium_density_at(unit.pos) / ProtoConfig.MEDIUM_REST_DENSITY
	return exp(-w.medium_drag * ratio * ProtoConfig.FIXED_DT)


func _test_initialization() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	_check(w.width == 1280.0 and w.height == 800.0, "world is 1280x800")
	_check(w.unit_count() == 0, "world starts empty")
	_check(w.light == 1.0 and w.force_strength == 45.0, "default light and force")
	_check(w.effect_range == 90.0 and w.exchange_rate == 6.0, "default range and exchange")
	_check(w.metabolism_scale == 1.0, "default metabolism")
	_check(w.wrap == false, "wrap off by default")
	_check(w.goal_state == ProtoConfig.Goal.IN_PROGRESS, "goal starts in progress")
	_check(w.goal_timer == 0.0 and w.dormant_timer == 0.0 and w.time == 0.0, "timers start at zero")

	var m = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(-50, -20))
	_check(m != null and m.id == 1, "first spawn has id 1")
	_check(m.kind == ProtoConfig.Kind.MOTE, "mote kind")
	_check(m.state == ProtoConfig.State.REST, "spawn defaults to REST")
	_check(m.pos.x == 7.0 and m.pos.y == 7.0, "soft-wall spawn clamps inside the world")
	_check(_near(m.energy, 0.35 * 60.0), "spawn default energy is 35 percent")
	_check(m.radius == 7.0 and m.mass == 1.0 and m.capacity == 60.0, "mote properties")

	var r = w.spawn_unit(ProtoConfig.Kind.ROD, Vector2(5000, 5000))
	_check(r.pos.x == 1269.0 and r.pos.y == 789.0, "rod spawn clamps by rod radius")
	_check(r.radius == 11.0 and r.mass == 1.8 and r.capacity == 90.0, "rod properties")

	var p = w.spawn_unit(ProtoConfig.Kind.PLATE, Vector2(100, 100), 0.5, ProtoConfig.State.CHARGED, 1.0)
	_check(_near(p.energy, 60.0), "plate energy ratio 0.5 -> 60")
	_check(p.state == ProtoConfig.State.CHARGED, "spawn can force a state")
	_check(p.heading == 1.0, "spawn can set heading")
	_check(p.radius == 10.0 and p.mass == 3.0 and p.capacity == 120.0, "plate properties")

	_check(w.unit_count() == 3, "unit_count tracks spawns")
	_check(w.state_counts[ProtoConfig.State.REST] == 2, "REST count")
	_check(w.state_counts[ProtoConfig.State.CHARGED] == 1, "CHARGED count")
	_check(w.active_count == 1, "active_count counts ACTIVE and CHARGED")
	_check(w.is_full() == false, "not full yet")

	# Wrap mode allows seeding near and across the seam.
	w.set_wrap(true)
	var edge = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(-5, 900))
	_check(edge.pos.x == 1275.0 and edge.pos.y == 100.0, "wrap spawn takes coordinates modulo world size")


func _test_spawn_erase_and_cap() -> void:
	# Non-wrap erase.
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100))
	w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(110, 100))
	w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(500, 500))
	var removed: int = w.remove_units_within(Vector2(100, 100), 18.0)
	_check(removed == 2, "non-wrap erase removes units inside the brush")
	_check(w.unit_count() == 1 and w.units[0].pos.x == 500.0, "unit outside the brush survives")
	_check(w.remove_units_within(Vector2(0, 0), 18.0) == 0, "empty erase removes nothing")

	# Wrap erase across the seam.
	w.set_wrap(true)
	var a = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(1275, 400))
	var b = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(5, 400))
	var c = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400))
	var removed_wrap: int = w.remove_units_within(Vector2(0, 400), 18.0)
	_check(removed_wrap == 2, "wrap erase reaches both sides of the seam")
	_check(w.unit_count() == 2, "only the far units survive wrap erase")
	_check(w.units[0].pos.x == 500.0 and w.units[1].id == c.id, "the surviving units are untouched")
	_check(a != null and b != null, "wrap spawn near seam works")

	# Capacity.
	var full_world: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	full_world.medium_stiffness = 0.0
	full_world.nutrient_diffusion = 0.0
	var last = null
	for i in ProtoConfig.MAX_UNITS:
		last = full_world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100 + (i % 20) * 30, 100 + int(i / 20) * 25))
	_check(last != null, "the last allowed unit spawns")
	_check(full_world.unit_count() == ProtoConfig.MAX_UNITS, "world fills up to MAX_UNITS")
	_check(full_world.is_full(), "is_full true at capacity")
	var extra = full_world.spawn_unit(ProtoConfig.Kind.ROD, Vector2(640, 400))
	_check(extra == null, "spawn over capacity returns null")
	_check(full_world.unit_count() == ProtoConfig.MAX_UNITS, "capacity is not exceeded")

	# Clear resets the world but preserves wrap.
	full_world.clear()
	_check(full_world.unit_count() == 0, "clear empties the world")
	_check(full_world.time == 0.0 and full_world.step_count == 0, "clear resets time")
	_check(full_world.goal_state == ProtoConfig.Goal.IN_PROGRESS, "clear resets the goal")
	_check(full_world.is_full() == false, "clear frees capacity")



func _test_wrap_and_soft_wall() -> void:
	# Wrap: crossing the right edge reappears on the left.
	var w: ProtoWorld = _quiet_world()
	w.set_wrap(true)
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(1279, 400), 0.5)
	u.vel = Vector2(100, 0)
	var damp: float = _drag_damp(w, u)
	w.step()
	var moved: float = 100.0 * damp / 60.0
	_check(_near(u.pos.x, fposmod(1279.0 + moved, 1280.0), 0.001), "wrap moves across the seam")
	_check(u.pos.x > 0.3 and u.pos.x < 2.0, "wrapped x is near the left edge")
	_check(_near(u.vel.x, 100.0 * damp, 0.001), "wrap does not reflect velocity")
	_check(_near(u.pos.y, 400.0), "wrap leaves y untouched")

	# Wrap in y as well.
	var v = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 799), 0.5)
	v.vel = Vector2(0, 200)
	w.step()
	_check(v.pos.y > 0.0 and v.pos.y < 5.0, "wrap works on the bottom edge")

	# Soft wall: clamp position and reflect half the normal speed.
	var s: ProtoWorld = _quiet_world()
	var wall = s.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(1273, 400), 0.5)
	var wall_damp: float = _drag_damp(s, wall)
	wall.vel = Vector2(100, 0)
	s.step()
	_check(_near(wall.pos.x, 1273.0), "soft wall clamps position to width - radius")
	_check(_near(wall.vel.x, -100.0 * wall_damp * 0.5, 0.001), "soft wall reflects with half speed")
	var corner = s.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(5, 5), 0.5)
	var corner_damp: float = _drag_damp(s, corner)
	corner.vel = Vector2(-80, -80)
	s.step()
	_check(_near(corner.pos.x, 7.0) and _near(corner.pos.y, 7.0), "soft wall clamps top-left corner")
	_check(_near(corner.vel.x, 80.0 * corner_damp * 0.5, 0.001) and _near(corner.vel.y, 80.0 * corner_damp * 0.5, 0.001), "both wall components reflect")
	# Moving away from a wall is not reflected.
	var away = s.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(1273, 600), 0.5)
	var away_damp: float = _drag_damp(s, away)
	away.vel = Vector2(-100, 0)
	s.step()
	_check(away.vel.x < 0.0 and _near(away.vel.x, -100.0 * away_damp, 0.001), "unit moving away from wall keeps velocity")


func _test_speed_damping_and_heading() -> void:
	var w: ProtoWorld = _quiet_world()
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(600, 400), 0.5)
	var damp: float = _drag_damp(w, u)
	u.vel = Vector2(100, 0)
	w.step()
	_check(_near(u.vel.length(), 100.0 * damp, 0.001), "drag scales speed by its density-dependent factor")
	_check(_near(u.pos.x, 600.0 + 100.0 * damp / 60.0, 0.001), "position integrates the damped velocity")

	u.vel = Vector2(500, 0)
	w.step()
	_check(_near(u.vel.length(), ProtoConfig.MAX_SPEED), "speed is capped at MAX_SPEED")
	_check(u.vel.x > 0.0 and _near(u.vel.y, 0.0), "cap keeps direction")

	# Rod heading turns toward velocity above the minimum speed.
	var rod = w.spawn_unit(ProtoConfig.Kind.ROD, Vector2(400, 400), 0.5, ProtoConfig.State.REST, 0.0)
	rod.vel = Vector2(0, 100)
	w.step()
	var expected: float = lerp_angle(0.0, PI / 2.0, 1.0 - exp(-ProtoConfig.HEADING_TURN_RATE / 60.0))
	_check(_near(rod.heading, expected, 0.001), "rod turns toward velocity")
	# Below the minimum speed the heading stays put.
	rod.vel = Vector2(2, 0)
	var before: float = rod.heading
	w.step()
	_check(rod.heading == before, "slow rod keeps its heading")
	# Non-rod kinds do not steer toward velocity; their rotation comes from
	# angular velocity (tested in _test_v071_rotation).
	var plate = w.spawn_unit(ProtoConfig.Kind.PLATE, Vector2(200, 200), 0.5, ProtoConfig.State.REST, 0.0)
	plate.vel = Vector2(0, -100)
	var mote = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(800, 600), 0.5, ProtoConfig.State.REST, 0.0)
	mote.vel = Vector2(0, -100)
	w.step()
	_check(plate.heading == 0.0, "plate without spin does not steer toward velocity")
	_check(mote.heading == 0.0, "mote without spin does not steer toward velocity")


func _test_lj_potential_and_reciprocity() -> void:
	# Pair potential matrix is symmetric with the planned affinities.
	var dims_ok := ProtoConfig.PAIR_WELL_MATRIX.size() == ProtoConfig.KIND_COUNT
	var finite_ok := true
	var symmetric := true
	for a in ProtoConfig.KIND_COUNT:
		if ProtoConfig.PAIR_WELL_MATRIX[a].size() != ProtoConfig.KIND_COUNT:
			dims_ok = false
			continue
		for b in ProtoConfig.KIND_COUNT:
			var value: float = ProtoConfig.PAIR_WELL_MATRIX[a][b]
			if not is_finite(value) or value < 0.0:
				finite_ok = false
			if not _near(value, ProtoConfig.PAIR_WELL_MATRIX[b][a]):
				symmetric = false
	_check(dims_ok, "pair well matrix is 5x5")
	_check(finite_ok, "pair well coefficients are finite and non-negative")
	_check(symmetric, "pair well matrix is symmetric")
	_check(_near(ProtoConfig.PAIR_WELL_MATRIX[ProtoConfig.Kind.SPORE][ProtoConfig.Kind.PLATE], 0.2), "spore-plate is a weak attraction")
	_check(ProtoConfig.PAIR_WELL_MATRIX[ProtoConfig.Kind.MOTE][ProtoConfig.Kind.CRYSTAL] == 0.0 and ProtoConfig.PAIR_WELL_MATRIX[ProtoConfig.Kind.SPORE][ProtoConfig.Kind.CRYSTAL] == 0.0, "mote/spore-crystal are repulsion-only pairs")
	_check(_near(ProtoConfig.PAIR_WELL_MATRIX[ProtoConfig.Kind.PLATE][ProtoConfig.Kind.CRYSTAL], 0.7), "plate-crystal is a strong attraction")

	# Scalar LJ force: zero at r_eq, repulsive below, attractive above, zero at cutoff.
	var w: ProtoWorld = _quiet_world()
	w.force_strength = 45.0
	w.effect_range = 90.0
	var r_eq: float = ProtoConfig.KIND_RADIUS[ProtoConfig.Kind.MOTE] * 2.0
	_check(_near(w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, r_eq), 0.0, 0.0001), "LJ force is zero at r_eq")
	_check(w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, 10.0) > 0.0, "LJ force repels below r_eq")
	_check(w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, 20.0) < 0.0, "LJ force attracts above r_eq")
	_check(w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, 90.0) == 0.0, "LJ force is zero at the cutoff")
	_check(w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, 120.0) == 0.0, "LJ force is zero beyond the cutoff")
	_check(is_finite(w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, 0.0)), "softened LJ force is finite at r=0")
	_check(w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, 0.0) > w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, 10.0), "short-range softening grows as units overlap")
	_check(w.lj_force_scalar(ProtoConfig.Kind.CRYSTAL, ProtoConfig.Kind.MOTE, 60.0) > 0.0, "A=0 pair is repulsion-only")
	_check(_near(w.lj_force_scalar(ProtoConfig.Kind.CRYSTAL, ProtoConfig.Kind.MOTE, 60.0), w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.CRYSTAL, 60.0)), "scalar force is symmetric in kind order")
	var r_switch: float = 90.0 * ProtoConfig.LJ_SWITCH_FRACTION
	var just_below: float = w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, r_switch - 0.01)
	var just_above: float = w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, r_switch + 0.01)
	_check(absf(just_below - just_above) < absf(just_below) * 0.01 + 0.01, "LJ force switches off smoothly")
	_check(w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, 70.0) < 0.0 and absf(w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, 70.0)) < absf(w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, 30.0)), "attraction weakens with distance")
	w.force_strength = 0.0
	_check(w.lj_force_scalar(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, 20.0) == 0.0, "zero force strength disables the LJ force")

	# Equal and opposite forces: momentum is conserved when medium drag is off.
	var rw: ProtoWorld = _quiet_world()
	rw.force_strength = 45.0
	rw.medium_drag = 0.0
	var ra = rw.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(500, 400), 0.5, ProtoConfig.State.ACTIVE)
	var rb = rw.spawn_unit(ProtoConfig.Kind.ROD, Vector2(524, 400), 0.5, ProtoConfig.State.ACTIVE)
	rw.step()
	_check(ra.vel.x > 0.0 and rb.vel.x < 0.0, "attractive pair accelerates toward each other")
	_check(_near(ra.vel.x * ra.mass + rb.vel.x * rb.mass, 0.0, 0.001), "pair forces are equal and opposite (momentum conserved)")

	# Overlapping pair separates through LJ repulsion without direct position snapping.
	var pw: ProtoWorld = _quiet_world()
	pw.force_strength = 45.0
	pw.medium_drag = 0.0
	var pa = pw.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(500, 400), 0.35)
	var pb = pw.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(510, 400), 0.35)
	pw.step()
	_check(pa.vel.x < 0.0 and pb.vel.x > 0.0, "LJ repulsion pushes overlapping units apart")
	_check(pa.pos.x < 500.0 and pb.pos.x > 510.0, "overlapping units move apart through velocity")
	_check(_near(pa.vel.y, 0.0) and _near(pb.vel.y, 0.0), "LJ pair force is along the center line")
	pw.force_strength = 45.0
	var pa2 = pw.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 100), 0.5)
	var pb2 = pw.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(410, 100), 0.5)
	pw.step()
	_check(_near(pa2.vel.length(), 0.0, 0.0001) and _near(pb2.vel.length(), 0.0, 0.0001), "no LJ force beyond effect range")

func _test_energy_exchange() -> void:
	# Touching units equalise their energy ratios while conserving total energy.
	var w: ProtoWorld = _quiet_world()
	w.exchange_rate = 6.0
	var a = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.8, ProtoConfig.State.ACTIVE)
	var b = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(312, 300), 0.2, ProtoConfig.State.REST)
	w.step()
	_check(_near(a.energy, 44.4, 0.001), "high-energy unit gives away 3.6 energy in one step")
	_check(_near(b.energy, 15.6, 0.001), "low-energy unit receives 3.6 energy in one step")
	_check(_near(a.energy + b.energy, 60.0, 0.001), "energy exchange conserves total energy")
	_check(absf(a.energy / a.capacity - b.energy / b.capacity) < 0.6, "ratio gap narrows")

	# Larger capacity difference uses the average capacity for flow.
	var big: ProtoWorld = _quiet_world()
	big.exchange_rate = 6.0
	var pa = big.spawn_unit(ProtoConfig.Kind.PLATE, Vector2(300, 300), 0.8, ProtoConfig.State.CHARGED)
	var mb = big.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(310, 300), 0.2, ProtoConfig.State.REST)
	# distance 10 < 17 -> touching; avg capacity = 90; diff = 0.6
	# flow = 6 * 0.6 * (1/60) * 90 = 5.4; a.energy = 96 - 5.4 = 90.6, b = 12 + 5.4 = 17.4
	big.step()
	_check(_near(pa.energy, 90.6, 0.001), "plate loses 5.4 energy to mote")
	_check(_near(mb.energy, 17.4, 0.001), "mote gains 5.4 energy from plate")
	_check(_near(pa.energy + mb.energy, 108.0, 0.001), "mixed-capacity exchange conserves energy")

	# Units beyond contact distance (but inside effect range) do not exchange energy.
	var far: ProtoWorld = _quiet_world()
	far.exchange_rate = 6.0
	var fa = far.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.8, ProtoConfig.State.ACTIVE)
	var fb = far.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(340, 300), 0.2, ProtoConfig.State.REST)
	far.step()
	_check(_near(fa.energy, 48.0) and _near(fb.energy, 12.0), "no energy exchange outside contact distance")

	# No exchange when either partner is SPENT.
	var spent: ProtoWorld = _quiet_world()
	spent.exchange_rate = 6.0
	var sa = spent.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.9, ProtoConfig.State.CHARGED)
	var sb = spent.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(312, 300), 0.2, ProtoConfig.State.SPENT)
	spent.step()
	_check(_near(sa.energy, 54.0) and _near(sb.energy, 12.0), "SPENT units do not exchange energy")
	_check(sa.state == ProtoConfig.State.CHARGED and sb.state == ProtoConfig.State.SPENT, "SPENT pair keeps states")

	# Contact ignition: REST touching CHARGED becomes ACTIVE immediately.
	var ig: ProtoWorld = _quiet_world()
	ig.exchange_rate = 6.0
	var ia = ig.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.2, ProtoConfig.State.REST)
	var ib = ig.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(312, 300), 0.9, ProtoConfig.State.CHARGED)
	ig.step()
	_check(_near(ia.energy, 16.2, 0.001) and _near(ib.energy, 49.8, 0.001), "ignition test energy transfer")
	_check(ia.state == ProtoConfig.State.ACTIVE, "REST ignited by touching CHARGED becomes ACTIVE")
	_check(ib.state == ProtoConfig.State.CHARGED, "CHARGED donor stays CHARGED")

	# REST + REST transfer does not ignite.
	var ctl: ProtoWorld = _quiet_world()
	ctl.exchange_rate = 6.0
	var ca = ctl.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.2, ProtoConfig.State.REST)
	var cb = ctl.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(312, 300), 0.4, ProtoConfig.State.REST)
	ctl.step()
	_check(_near(ca.energy, 13.2, 0.001) and _near(cb.energy, 22.8, 0.001), "REST + REST transfers energy")
	_check(ca.state == ProtoConfig.State.REST and cb.state == ProtoConfig.State.REST, "REST + REST does not ignite")

	# Wrap-aware exchange across the seam.
	var wr: ProtoWorld = _quiet_world()
	wr.set_wrap(true)
	wr.exchange_rate = 6.0
	var wa = wr.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(2, 400), 0.8, ProtoConfig.State.ACTIVE)
	var wb = wr.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(1278, 400), 0.2, ProtoConfig.State.REST)
	wr.step()
	_check(_near(wa.energy, 44.4, 0.001) and _near(wb.energy, 15.6, 0.001), "wrap exchange works across the seam")

	# Flow is bounded by the donor's remaining energy.
	var lim: ProtoWorld = _quiet_world()
	lim.exchange_rate = 12.0
	var ha = lim.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.9, ProtoConfig.State.CHARGED)
	var hb = lim.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(312, 300), 0.0, ProtoConfig.State.REST)
	# diff 0.9, flow = 12*0.9/60*60 = 10.8 < a.energy 54 -> ordinary
	lim.step()
	_check(_near(ha.energy, 43.2, 0.001) and _near(hb.energy, 10.8, 0.001), "large flow is bounded by the ratio formula")
	_check(_near(ha.energy + hb.energy, 54.0, 0.001), "bounded exchange still conserves energy")


func _test_energy_rates_and_states() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	w.metabolism_scale = 1.0
	w.light = 1.0
	w.nutrient_use_scale = 0.0

	# REST: (+0.08 - 0.01) * cap per second.
	var rest = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.1, ProtoConfig.State.REST)
	w.step()
	var rest_avail := _avail(w, rest.pos)
	var rest_expected: float = 6.0 + (ProtoConfig.ABSORB_REST * rest_avail - ProtoConfig.LEAK_REST) * 60.0 * ProtoConfig.FIXED_DT
	_check(_near(rest.energy, rest_expected, 0.0001), "REST absorbs 8%% * availability and leaks 1%% (got %.4f)" % rest.energy)
	_check(rest.state == ProtoConfig.State.REST, "REST stays REST below 0.6")

	# ACTIVE high ratio (>= 0.6): (0.24 - 0.04) * cap per second.
	var act_hi = w.spawn_unit(ProtoConfig.Kind.ROD, Vector2(200, 100), 0.65, ProtoConfig.State.ACTIVE)
	w.step()
	var hi_avail := _avail(w, act_hi.pos)
	var hi_expected: float = 0.65 * 90.0 + (ProtoConfig.ABSORB_ACTIVE_HIGH * ProtoConfig.KIND_ABSORB_SCALE[ProtoConfig.Kind.ROD] * hi_avail - ProtoConfig.METABOLIC_ACTIVE * ProtoConfig.KIND_METABOLISM_SCALE[ProtoConfig.Kind.ROD]) * 90.0 * ProtoConfig.FIXED_DT
	_check(_near(act_hi.energy, hi_expected, 0.0001), "ACTIVE high absorbs 24%% * 1.15 * availability and spends 4%% * 1.05 on a rod (got %.4f)" % act_hi.energy)
	_check(act_hi.state == ProtoConfig.State.ACTIVE, "ACTIVE high stays ACTIVE below 0.8")

	# ACTIVE low ratio (< 0.6): (0.04 - 0.04) * cap per second.
	var act_lo = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 100), 0.3, ProtoConfig.State.ACTIVE)
	w.step()
	var lo_avail := _avail(w, act_lo.pos)
	var lo_expected: float = 18.0 + (ProtoConfig.ABSORB_ACTIVE_LOW * lo_avail - ProtoConfig.METABOLIC_ACTIVE) * 60.0 * ProtoConfig.FIXED_DT
	_check(_near(act_lo.energy, lo_expected, 0.0001), "ACTIVE low absorbs 4%% * availability and spends 4%% (got %.4f)" % act_lo.energy)
	_check(act_lo.state == ProtoConfig.State.ACTIVE, "ACTIVE low stays ACTIVE above 0.15")

	# CHARGED: leaks 3% * metabolism per second.
	var charged = w.spawn_unit(ProtoConfig.Kind.PLATE, Vector2(400, 100), 0.75, ProtoConfig.State.CHARGED)
	w.step()
	_check(_near(charged.energy, 89.952, 0.0001), "CHARGED leaks 3% * 0.8 per second on a plate")
	_check(charged.state == ProtoConfig.State.CHARGED, "CHARGED stays CHARGED above 0.5")

	# SPENT does not absorb light.
	var spent = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(500, 100), 0.5, ProtoConfig.State.SPENT)
	w.step()
	_check(_near(spent.energy, 30.0), "SPENT neither absorbs nor leaks")
	_check(spent.state == ProtoConfig.State.SPENT, "SPENT holds for its dwell time")

	# Metabolism scale multiplies rates.
	var scaled: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	scaled.medium_stiffness = 0.0
	scaled.nutrient_diffusion = 0.0
	scaled.force_strength = 0.0
	scaled.exchange_rate = 0.0
	scaled.metabolism_scale = 2.0
	scaled.light = 1.0
	scaled.nutrient_use_scale = 0.0
	var fast = scaled.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.1, ProtoConfig.State.REST)
	scaled.step()
	var scale_avail := _avail(scaled, fast.pos)
	var scale_expected: float = 6.0 + (ProtoConfig.ABSORB_REST * scale_avail - ProtoConfig.LEAK_REST) * 2.0 * 60.0 * ProtoConfig.FIXED_DT
	_check(_near(fast.energy, scale_expected, 0.0001), "metabolism scale doubles net REST change (got %.4f)" % fast.energy)

	# Darkness removes absorption; REST only leaks.
	var dark: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	dark.medium_stiffness = 0.0
	dark.nutrient_diffusion = 0.0
	dark.force_strength = 0.0
	dark.exchange_rate = 0.0
	dark.metabolism_scale = 1.0
	dark.light = 0.0
	var dim = dark.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.1, ProtoConfig.State.REST)
	dark.step()
	_check(_near(dim.energy, 5.99, 0.0001), "REST leaks 1% in darkness")

	# Status transition boundaries.
	var b: ProtoWorld = _quiet_world()
	b.metabolism_scale = 1.0
	b.light = 1.0
	b.nutrient_use_scale = 0.0
	# REST at 0.599 with +0.07/s crosses 0.6 and becomes ACTIVE.
	var r = b.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.5995, ProtoConfig.State.REST)
	b.step()
	_check(r.energy / r.capacity >= 0.6 and r.state == ProtoConfig.State.ACTIVE, "REST crossing 0.6 becomes ACTIVE")
	# REST below 0.6 with darkness and zero rates must not transition.
	var edge: ProtoWorld = _quiet_world()
	var er = edge.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.599, ProtoConfig.State.REST)
	edge.step()
	_check(er.state == ProtoConfig.State.REST, "REST below 0.6 stays REST in darkness")
	# REST at 0.6 activates purely from its energy ratio, even without light.
	var edge_hi = edge.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200, 100), 0.6, ProtoConfig.State.REST)
	edge.step()
	_check(edge_hi.state == ProtoConfig.State.ACTIVE, "REST at 0.6 becomes ACTIVE without light")
	# ACTIVE crossing 0.8 becomes CHARGED; crossing 0.15 becomes SPENT.
	var c: ProtoWorld = _quiet_world()
	c.metabolism_scale = 1.0
	c.light = 1.0
	c.nutrient_use_scale = 0.0
	var hi = c.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.799, ProtoConfig.State.ACTIVE)
	c.step()
	_check(hi.state == ProtoConfig.State.CHARGED, "ACTIVE crossing 0.8 becomes CHARGED")
	var lo = c.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200, 100), 0.149, ProtoConfig.State.ACTIVE)
	c.step()
	_check(lo.state == ProtoConfig.State.SPENT, "ACTIVE crossing 0.15 becomes SPENT")
	# CHARGED crossing 0.5 becomes ACTIVE.
	var d: ProtoWorld = _quiet_world()
	d.metabolism_scale = 1.0
	d.light = 1.0
	d.nutrient_use_scale = 0.0
	var ch = d.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.5004, ProtoConfig.State.CHARGED)
	d.step()
	_check(ch.state == ProtoConfig.State.ACTIVE, "CHARGED crossing 0.5 becomes ACTIVE")
	# Energy never leaves [0, capacity].
	_check(rest.energy >= 0.0 and rest.energy <= rest.capacity, "energy stays within bounds")


func _test_state_cycle() -> void:
	# A lone unit in light runs a full cycle REST -> ACTIVE -> CHARGED -> ACTIVE -> SPENT -> REST.
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	w.light = 1.0
	w.metabolism_scale = 1.0
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	w.nutrient_use_scale = 0.0
	w.nutrient_regrow_rate = 0.0
	w.set_nutrient_at(Vector2(640, 400), 0.5)
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400), 0.55, ProtoConfig.State.REST)
	# Isolate the ancestral energy state cycle from v0.3 division (age >= 6s).
	u.division_cooldown = 1e9
	var transitions: Array = [u.state]
	var times: Array = [0.0]
	var in_bounds: bool = true
	for i in 3000:
		w.step()
		if u.energy < -1e-6 or u.energy > u.capacity + 1e-4:
			in_bounds = false
		if u.state != transitions[transitions.size() - 1]:
			transitions.append(u.state)
			times.append(w.time)
		if transitions.size() >= 6:
			break
	_check(transitions.size() >= 6, "unit visits six states in order")
	if transitions.size() >= 6:
		_check(transitions[0] == ProtoConfig.State.REST, "cycle starts at REST")
		_check(transitions[1] == ProtoConfig.State.ACTIVE, "REST -> ACTIVE")
		_check(transitions[2] == ProtoConfig.State.CHARGED, "ACTIVE -> CHARGED")
		_check(transitions[3] == ProtoConfig.State.ACTIVE, "CHARGED -> ACTIVE")
		_check(transitions[4] == ProtoConfig.State.SPENT, "ACTIVE -> SPENT")
		_check(transitions[5] == ProtoConfig.State.REST, "SPENT -> REST")
		var cycle_time: float = times[5] - times[0]
		_check(cycle_time > 30.0 and cycle_time < 38.0, "full cycle takes roughly 34 seconds (got %.2f)" % cycle_time)
		var stages: Array = []
		for k in range(1, 6):
			stages.append(times[k] - times[k - 1])
		# At q=0.5: REST charge ~1.7s, ACTIVE charge ~2.5s, CHARGED drain ~10s, ACTIVE drain ~17.5s, SPENT dwell 2.5s
		_check(stages[0] > 1.0 and stages[0] < 2.5, "REST stage duration (%.2f)" % stages[0])
		_check(stages[1] > 1.5 and stages[1] < 3.5, "ACTIVE charge duration (%.2f)" % stages[1])
		_check(stages[2] > 8.0 and stages[2] < 12.0, "CHARGED drain duration (%.2f)" % stages[2])
		_check(stages[3] > 15.0 and stages[3] < 20.0, "ACTIVE drain duration (%.2f)" % stages[3])
		_check(_near(stages[4], 2.5, 0.05), "SPENT dwell is 2.5 seconds (%.2f)" % stages[4])
	_check(in_bounds, "energy stays within bounds across the cycle")


func _test_goal_success_and_reset() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	w.light = 0.0
	w.metabolism_scale = 0.0
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	for i in 20:
		w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100 + (i % 4) * 300, 80 + int(i / 4) * 150), 0.9, ProtoConfig.State.CHARGED)
	_check(w.active_count == 20, "20 CHARGED units count as active")
	_check(w.state_counts[ProtoConfig.State.CHARGED] == 20, "state counts track CHARGED")
	_check(w.goal_state == ProtoConfig.Goal.IN_PROGRESS, "success goal starts in progress")
	w.step()
	_check(_near(w.goal_timer, 1.0 / 60.0, 0.0001), "goal timer advances each step with 20 active units")
	for i in 298:
		w.step()
	_check(w.goal_state == ProtoConfig.Goal.IN_PROGRESS, "299 steps are not enough to win")
	_check(_near(w.goal_timer, 299.0 / 60.0, 0.01), "goal timer after 299 steps")
	w.step()
	_check(w.goal_state == ProtoConfig.Goal.SUCCEEDED, "5 seconds with 20 active units succeeds")
	_check(_near(w.goal_timer, 5.0, 0.0001), "goal timer is clamped to 5.0 on success")
	_check(w.dormant_timer == 0.0, "dormant timer stays zero while active")
	w.step()
	_check(w.goal_state == ProtoConfig.Goal.SUCCEEDED and _near(w.goal_timer, 5.0), "success state is sticky")
	_check(w.step_count == 301, "step_count counts steps")

	# Dropping below 20 active resets the hold timer.
	var r: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	r.medium_stiffness = 0.0
	r.nutrient_diffusion = 0.0
	r.light = 0.0
	r.metabolism_scale = 0.0
	r.force_strength = 0.0
	r.exchange_rate = 0.0
	for i in 20:
		r.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100 + (i % 4) * 300, 80 + int(i / 4) * 150), 0.9, ProtoConfig.State.CHARGED)
	for i in 120:
		r.step()
	_check(_near(r.goal_timer, 2.0, 0.01), "goal timer reaches 2 seconds while held")
	var victim = r.units[0]
	victim.state = ProtoConfig.State.SPENT
	victim.energy = 0.2 * victim.capacity
	r.step()
	_check(r.active_count == 19, "one unit becoming SPENT leaves 19 active")
	_check(r.goal_timer == 0.0, "dropping below 20 active resets the hold timer")
	_check(r.goal_state == ProtoConfig.Goal.IN_PROGRESS, "dropping below 20 does not win")

	# Reseeding resets goal state and timers.
	w.seed_random(9, 10)
	_check(w.goal_state == ProtoConfig.Goal.IN_PROGRESS, "reseed resets a succeeded goal")
	_check(w.goal_timer == 0.0 and w.dormant_timer == 0.0, "reseed clears goal timers")
	_check(w.time == 0.0 and w.step_count == 0, "reseed resets time and step_count")
	_check(w.unit_count() == 10, "reseed uses the requested count")


func _test_goal_dormancy_and_extinction() -> void:
	# Empty world -> extinction after the first step.
	var e: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	e.medium_stiffness = 0.0
	e.nutrient_diffusion = 0.0
	e.step()
	_check(e.goal_state == ProtoConfig.Goal.EXTINCT, "empty world is EXTINCT after one step")
	_check(e.goal_timer == 0.0 and e.dormant_timer == 0.0, "extinction clears timers")
	_check(_near(e.time, 1.0 / 60.0), "time advances even when empty")
	e.step()
	_check(e.goal_state == ProtoConfig.Goal.EXTINCT and _near(e.time, 2.0 / 60.0), "extinction is sticky and time continues")
	# Clearing a non-empty world resets the goal; empty step extinguishes it again.
	var c: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	c.medium_stiffness = 0.0
	c.nutrient_diffusion = 0.0
	c.seed_random(1, 5)
	c.clear()
	_check(c.goal_state == ProtoConfig.Goal.IN_PROGRESS and c.unit_count() == 0, "clear returns an empty world to in-progress")
	c.step()
	_check(c.goal_state == ProtoConfig.Goal.EXTINCT, "cleared empty world goes EXTINCT on step")

	# Dormancy: no active units for 10 seconds while units still exist.
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	w.light = 0.0
	w.metabolism_scale = 1.0
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400), 0.0, ProtoConfig.State.REST, 0.0)
	_check(w.active_count == 0, "REST-only world has zero active units")
	for i in 599:
		w.step()
	_check(w.goal_state == ProtoConfig.Goal.IN_PROGRESS, "599 steps of dormancy is not enough")
	_check(_near(w.dormant_timer, 599.0 / 60.0, 0.02), "dormancy timer after 599 steps")
	_check(w.goal_timer == 0.0, "hold timer stays zero without active units")
	w.step()
	_check(w.goal_state == ProtoConfig.Goal.DORMANT, "10 seconds without active units triggers dormancy")
	_check(_near(w.dormant_timer, 10.0, 0.0001), "dormancy timer clamps to 10.0")
	w.step()
	_check(w.goal_state == ProtoConfig.Goal.DORMANT and _near(w.dormant_timer, 10.0, 0.0001), "dormancy is sticky")
	_check(u != null, "dormant world still contains units")
	# Any active period breaks a partial dormancy countdown.
	var p: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	p.medium_stiffness = 0.0
	p.nutrient_diffusion = 0.0
	p.light = 0.0
	p.metabolism_scale = 0.0
	p.force_strength = 0.0
	p.exchange_rate = 0.0
	p.seed_random(3, 10)
	for i in 300:
		p.step()
	_check(_near(p.dormant_timer, 5.0, 0.02), "partial dormancy builds with no active units")
	p.units[0].state = ProtoConfig.State.ACTIVE
	p.step()
	_check(p.dormant_timer == 0.0, "an active unit resets the dormancy countdown")
	_check(p.goal_timer == 0.0, "below 20 active the hold timer stays zero")


func _test_dark_world_goes_dormant() -> void:
	# Without light the seeded population has no active units, so it goes dormant.
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	w.light = 0.0
	w.seed_random(7, 80)
	_check(w.active_count == 0, "dark seeded world starts with no active units")
	for i in 600:
		w.step()
	_check(w.goal_state == ProtoConfig.Goal.DORMANT, "dark seeded world goes dormant after 10 seconds")
	_check(w.unit_count() == 80, "dormant seeded world keeps its units")
	var all_rest: bool = true
	for u in w.units:
		if u.state != ProtoConfig.State.REST:
			all_rest = false
	_check(all_rest, "dark seeded units remain REST without light")
	# With light, some seeded units activate and the world does not go dormant.
	var lit: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	lit.medium_stiffness = 0.0
	lit.nutrient_diffusion = 0.0
	lit.light = 1.0
	lit.seed_random(7, 80)
	var saw_active: bool = false
	for i in 600:
		lit.step()
		if lit.active_count > 0:
			saw_active = true
	_check(saw_active, "lit seeded world produces active units")
	_check(lit.goal_state != ProtoConfig.Goal.DORMANT, "lit seeded world is not dormant")


func _test_seed_random() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	w.seed_random(5, 1000)
	_check(w.unit_count() == ProtoConfig.MAX_UNITS, "seed count is clamped to MAX_UNITS")
	_check(w.time == 0.0 and w.step_count == 0, "seed resets time")
	_check(w.goal_state == ProtoConfig.Goal.IN_PROGRESS, "seed resets goal")
	_check(w.goal_timer == 0.0 and w.dormant_timer == 0.0, "seed resets goal timers")
	var seen: Array = [false, false, false, false, false, false]
	var all_ok: bool = true
	for u in w.units:
		seen[u.kind] = true
		if u.state != ProtoConfig.State.REST:
			all_ok = false
		var ratio: float = u.energy / u.capacity
		if ratio < ProtoConfig.SEED_MIN_ENERGY - 1e-5 or ratio > ProtoConfig.SEED_MAX_ENERGY + 1e-5:
			all_ok = false
		if u.pos.x < u.radius - 1e-3 or u.pos.x > w.width - u.radius + 1e-3:
			all_ok = false
		if u.pos.y < u.radius - 1e-3 or u.pos.y > w.height - u.radius + 1e-3:
			all_ok = false
	_check(all_ok, "seeded units are REST with 0.2..0.45 energy inside the world")
	_check(seen[0] and seen[1] and seen[2] and seen[3] and seen[4] and seen[5], "seeded population contains all six kinds")
	_check(w.state_counts[ProtoConfig.State.REST] == ProtoConfig.MAX_UNITS, "all seeded units counted as REST")
	_check(w.active_count == 0, "no seeded unit starts active")
	_check(w.units[0].id == 1 and w.units[1].id == 2, "ids restart after seeding")

	# A second seed gives a different arrangement; reseeding clears old units.
	var before: float = w.units[0].pos.x
	w.seed_random(6, 12)
	_check(w.unit_count() == 12, "reseeding replaces the population")
	_check(w.units[0].pos.x != before, "different seed gives a different first position")
	# Seeding zero units is allowed and later steps extinguish it.
	w.seed_random(1, 0)
	_check(w.unit_count() == 0, "seed with zero units is allowed")
	w.step()
	_check(w.goal_state == ProtoConfig.Goal.EXTINCT, "seeded empty world is extinguished on step")


func _test_determinism() -> void:
	for wrap_mode in [false, true]:
		var a: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
		a.set_wrap(wrap_mode)
		a.seed_random(4242, 80)
		for i in 600:
			a.step()
		var snap_a: Array = a.snapshot()
		var goal_a: int = a.goal_state
		var timer_a: float = a.goal_timer

		var b: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
		b.set_wrap(wrap_mode)
		b.seed_random(4242, 80)
		for i in 600:
			b.step()
		var snap_b: Array = b.snapshot()
		_check(snap_a.size() == a.unit_count() + 1, "snapshot covers every unit plus environment metadata (wrap=%s)" % wrap_mode)
		_check(snap_a == snap_b, "same seed + same steps gives identical snapshots (wrap=%s)" % wrap_mode)
		_check(goal_a == b.goal_state and timer_a == b.goal_timer, "goal progress is deterministic (wrap=%s)" % wrap_mode)
		_check(_near(a.time, 10.0, 0.0001) and a.step_count == 600, "600 steps is 10 seconds (wrap=%s)" % wrap_mode)
		_check(a.unit_count() == 80 + a.births - a.deaths, "unit count matches births and deaths (conjugation is non-lethal) (wrap=%s)" % wrap_mode)


func _cell_center(col: int, row: int, w: ProtoWorld) -> Vector2:
	return Vector2(
		(col + 0.5) * w.width / float(ProtoConfig.ENV_COLS),
		(row + 0.5) * w.height / float(ProtoConfig.ENV_ROWS)
	)


func _test_nutrient_field() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	_check(w.nutrient.size() == ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS, "nutrient field is 32x20")
	var all_full: bool = true
	for value in w.nutrient:
		if not _near(value, ProtoConfig.NUTRIENT_INITIAL, 0.00001):
			all_full = false
	_check(all_full, "nutrient field starts full")
	_check(_near(w.average_nutrient(), 1.0, 0.00001), "average nutrient starts at 1.0")
	_check(w.nutrient_at(Vector2(20, 20)) == ProtoConfig.NUTRIENT_INITIAL, "nutrient_at reads the starting cell")

	# Cell indexing and clamping.
	_check(w.cell_index_at(Vector2(0, 0)) == 0, "top-left maps to cell 0")
	_check(w.cell_index_at(Vector2(39.9, 39.9)) == 0, "39.9,39.9 stays in cell 0")
	_check(w.cell_index_at(Vector2(40.1, 0.0)) == 1, "x past 40 moves one column")
	_check(w.cell_index_at(Vector2(0.0, 40.1)) == ProtoConfig.ENV_COLS, "y past 40 moves one row")
	_check(w.cell_index_at(Vector2(1279.9, 799.9)) == ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS - 1, "bottom-right maps to last cell")
	_check(w.cell_index_at(Vector2(-100, -100)) == 0, "negative positions clamp to first cell")
	_check(w.cell_index_at(Vector2(5000, 5000)) == ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS - 1, "far positions clamp to last cell")

	# Direct read/write with clamping.
	var c := Vector2(60, 20) # col 1, row 0
	w.set_nutrient_at(c, 0.4)
	_check(_near(w.nutrient_at(c), 0.4, 0.00001), "set_nutrient_at writes a cell")
	w.set_nutrient_at(c, 2.0)
	_check(_near(w.nutrient_at(c), 1.0, 0.00001), "set_nutrient_at clamps above 1")
	w.set_nutrient_at(c, -1.0)
	_check(_near(w.nutrient_at(c), 0.0, 0.00001), "set_nutrient_at clamps below 0")

	# paint_nutrient: radius 40 around a cell centre covers itself plus the four
	# orthogonal neighbours whose centres are exactly 40 apart.
	w.reset_nutrient()
	var center := _cell_center(5, 4, w)
	var changed := w.paint_nutrient(center, ProtoConfig.NUTRIENT_BRUSH_RADIUS, -ProtoConfig.NUTRIENT_BRUSH_AMOUNT)
	_check(changed == 5, "paint_nutrient radius 40 changes 5 cells (got %d)" % changed)
	_check(_near(w.nutrient_at(center), 0.75, 0.00001), "paint_nutrient subtracts 0.25 from the centre")
	_check(_near(w.nutrient_at(_cell_center(4, 4, w)), 0.75, 0.00001), "paint_nutrient reaches an orthogonal neighbour")
	_check(_near(w.nutrient_at(_cell_center(4, 3, w)), 1.0, 0.00001), "paint_nutrient leaves diagonals outside radius")
	_check(_near(w.nutrient_at(_cell_center(7, 4, w)), 1.0, 0.00001), "paint_nutrient leaves distant cells alone")
	_check(_near(w.average_nutrient(), (640.0 - 5 * 0.25) / 640.0, 0.00001), "average nutrient reflects painted cells")

	# Repeated depletion clamps at 0 and stops reporting changes.
	for i in 4:
		w.paint_nutrient(center, ProtoConfig.NUTRIENT_BRUSH_RADIUS, -ProtoConfig.NUTRIENT_BRUSH_AMOUNT)
	_check(_near(w.nutrient_at(center), 0.0, 0.00001), "repeated depletion clamps at 0")
	var no_change := w.paint_nutrient(center, ProtoConfig.NUTRIENT_BRUSH_RADIUS, -ProtoConfig.NUTRIENT_BRUSH_AMOUNT)
	_check(no_change == 0, "painting below 0 reports no changed cells")

	# Upper clamp and small radius.
	w.reset_nutrient()
	w.set_nutrient_at(center, 0.9)
	var raised := w.paint_nutrient(center, 0.5, 0.25)
	_check(raised == 1, "paint_nutrient with a tiny radius changes only the centre cell")
	_check(_near(w.nutrient_at(center), 1.0, 0.00001), "fertilizing clamps at 1.0")
	var capped := w.paint_nutrient(center, 0.5, 0.25)
	_check(capped == 0, "painting above 1 reports no changed cells")

	# Wrap-aware painting across the left/right seam.
	w.reset_nutrient()
	w.set_wrap(true)
	var seam_center := Vector2(5.0, 20.0)
	var wrapped_changed := w.paint_nutrient(seam_center, ProtoConfig.NUTRIENT_BRUSH_RADIUS, -0.25)
	_check(wrapped_changed == 2, "wrap painting reaches the cell across the seam (got %d)" % wrapped_changed)
	_check(_near(w.nutrient_at(Vector2(1260, 20)), 0.75, 0.00001), "wrapped neighbour across the seam is reduced")
	w.set_wrap(false)
	w.reset_nutrient()
	var unwrapped_changed := w.paint_nutrient(seam_center, ProtoConfig.NUTRIENT_BRUSH_RADIUS, -0.25)
	_check(unwrapped_changed == 1, "non-wrapped painting ignores the far side (got %d)" % unwrapped_changed)
	_check(_near(w.nutrient_at(Vector2(1260, 20)), 1.0, 0.00001), "non-wrapped far side stays full")

	# reset_nutrient, clear and seed_random restore the field.
	w.set_nutrient_at(center, 0.1)
	w.reset_nutrient()
	_check(_near(w.average_nutrient(), 1.0, 0.00001), "reset_nutrient refills the field")
	w.paint_nutrient(center, ProtoConfig.NUTRIENT_BRUSH_RADIUS, -0.5)
	w.spawn_unit(ProtoConfig.Kind.MOTE, center)
	w.clear()
	_check(_near(w.average_nutrient(), 1.0, 0.00001), "clear resets the nutrient field")
	w.paint_nutrient(center, ProtoConfig.NUTRIENT_BRUSH_RADIUS, -0.5)
	w.seed_random(3, 10)
	_check(_near(w.average_nutrient(), 1.0, 0.00001), "seed_random resets the nutrient field")


func _nutrient_world(regrow: float = 0.0) -> ProtoWorld:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	w.metabolism_scale = 1.0
	w.light = 1.0
	w.nutrient_regrow_rate = regrow
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	return w


func _test_nutrient_modulates_absorption() -> void:
	# q = 0: no light absorption, only the REST leak remains.
	var w := _nutrient_world()
	w.nutrient_use_scale = 0.0
	var p0 := Vector2(100, 100)
	w.set_nutrient_at(p0, 0.0)
	var u0 = w.spawn_unit(ProtoConfig.Kind.MOTE, p0, 0.1, ProtoConfig.State.REST)
	w.step()
	_check(_near(u0.energy, 5.99, 0.0001), "REST at q=0 only leaks (got %.4f)" % u0.energy)
	_check(u0.state == ProtoConfig.State.REST, "REST at q=0 stays REST")

	# q = 0.5 halves light absorption but keeps the leak.
	var w2 := _nutrient_world()
	w2.nutrient_use_scale = 0.0
	var p1 := Vector2(100, 100)
	w2.set_nutrient_at(p1, 0.5)
	var u1 = w2.spawn_unit(ProtoConfig.Kind.MOTE, p1, 0.1, ProtoConfig.State.REST)
	w2.step()
	var q05_expected: float = 6.0 + (ProtoConfig.ABSORB_REST * 0.5 * _avail(w2, u1.pos) - ProtoConfig.LEAK_REST) * 60.0 * ProtoConfig.FIXED_DT
	_check(_near(u1.energy, q05_expected, 0.0001), "REST at q=0.5 absorbs half * availability (got %.4f)" % u1.energy)

	# Two units in different cells use their own cell's nutrient.
	var w3 := _nutrient_world()
	w3.nutrient_use_scale = 0.0
	var low_pos := Vector2(100, 100)
	var high_pos := Vector2(300, 100)
	w3.set_nutrient_at(low_pos, 0.0)
	var low = w3.spawn_unit(ProtoConfig.Kind.MOTE, low_pos, 0.1, ProtoConfig.State.REST)
	var high = w3.spawn_unit(ProtoConfig.Kind.MOTE, high_pos, 0.1, ProtoConfig.State.REST)
	w3.step()
	var high_expected: float = 6.0 + (ProtoConfig.ABSORB_REST * _avail(w3, high.pos) - ProtoConfig.LEAK_REST) * 60.0 * ProtoConfig.FIXED_DT
	_check(_near(low.energy, 5.99, 0.0001) and _near(high.energy, high_expected, 0.0001), "each unit reads the nutrient of its own cell")

	# ACTIVE high and low energy bands both multiply absorption by q.
	var w4 := _nutrient_world()
	w4.nutrient_use_scale = 0.0
	var ah_pos := Vector2(100, 100)
	w4.set_nutrient_at(ah_pos, 0.5)
	var ah = w4.spawn_unit(ProtoConfig.Kind.ROD, ah_pos, 0.65, ProtoConfig.State.ACTIVE)
	w4.step()
	var ah_avail := _avail(w4, ah.pos)
	var ah_expected: float = 0.65 * 90.0 + (ProtoConfig.ABSORB_ACTIVE_HIGH * ProtoConfig.KIND_ABSORB_SCALE[ProtoConfig.Kind.ROD] * pow(0.5, ProtoConfig.KIND_NUTRIENT_EXPONENT[ProtoConfig.Kind.ROD]) * ah_avail - ProtoConfig.METABOLIC_ACTIVE * ProtoConfig.KIND_METABOLISM_SCALE[ProtoConfig.Kind.ROD]) * 90.0 * ProtoConfig.FIXED_DT
	_check(_near(ah.energy, ah_expected, 0.0001), "rod ACTIVE high at q=0.5 uses nutrient^1.15 * availability (got %.4f)" % ah.energy)
	var al_pos := Vector2(300, 100)
	w4.set_nutrient_at(al_pos, 0.5)
	var al = w4.spawn_unit(ProtoConfig.Kind.MOTE, al_pos, 0.3, ProtoConfig.State.ACTIVE)
	w4.step()
	var al_expected: float = 18.0 + (ProtoConfig.ABSORB_ACTIVE_LOW * 0.5 * _avail(w4, al.pos) - ProtoConfig.METABOLIC_ACTIVE) * 60.0 * ProtoConfig.FIXED_DT
	_check(_near(al.energy, al_expected, 0.0001), "ACTIVE low at q=0.5 absorbs half * availability (got %.4f)" % al.energy)

	# CHARGED and SPENT are unaffected by q.
	var w5 := _nutrient_world()
	w5.nutrient_use_scale = 0.0
	var cp := Vector2(100, 100)
	w5.set_nutrient_at(cp, 0.0)
	var ch = w5.spawn_unit(ProtoConfig.Kind.PLATE, cp, 0.75, ProtoConfig.State.CHARGED)
	var sp = w5.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 100), 0.5, ProtoConfig.State.SPENT)
	w5.set_nutrient_at(Vector2(300, 100), 0.0)
	w5.step()
	_check(_near(ch.energy, 89.952, 0.0001), "CHARGED leakage ignores nutrient")
	_check(_near(sp.energy, 30.0, 0.0001), "SPENT is unaffected by nutrient")

	# Metabolism scale still multiplies the nutrient-limited uptake.
	var w6 := _nutrient_world()
	w6.nutrient_use_scale = 0.0
	w6.metabolism_scale = 2.0
	var mp := Vector2(100, 100)
	w6.set_nutrient_at(mp, 0.5)
	var met = w6.spawn_unit(ProtoConfig.Kind.MOTE, mp, 0.1, ProtoConfig.State.REST)
	w6.step()
	var met_expected: float = 6.0 + (ProtoConfig.ABSORB_REST * 0.5 * _avail(w6, met.pos) - ProtoConfig.LEAK_REST) * 2.0 * 60.0 * ProtoConfig.FIXED_DT
	_check(_near(met.energy, met_expected, 0.0001), "metabolism scale doubles nutrient-limited net change (got %.4f)" % met.energy)

	# A zero-nutrient cell keeps REST energy flat once the leak dominates.
	var w7 := _nutrient_world()
	w7.nutrient_use_scale = 0.0
	var zp := Vector2(100, 100)
	w7.set_nutrient_at(zp, 0.0)
	var zr = w7.spawn_unit(ProtoConfig.Kind.MOTE, zp, 0.2, ProtoConfig.State.ACTIVE)
	for i in 80:
		w7.step()
	_check(zr.energy <= 12.0 + 0.0001, "ACTIVE in a barren cell loses energy instead of gaining")
	_check(zr.state == ProtoConfig.State.SPENT, "ACTIVE in a barren cell starves into SPENT")


func _test_nutrient_consumption() -> void:
	# One REST mote in light at q=1: absorbed light energy 0.08, so nutrient
	# drops by 0.08 / NUTRIENT_ENERGY_PER_CELL per step.
	var w := _nutrient_world()
	var p := Vector2(420, 420)
	w.spawn_unit(ProtoConfig.Kind.MOTE, p, 0.1, ProtoConfig.State.REST)
	w.step()
	var rest_cost: float = ProtoConfig.ABSORB_REST * _avail(w, p) / ProtoConfig.NUTRIENT_ENERGY_PER_CELL
	_check(_near(w.nutrient_at(p), 1.0 - rest_cost, 0.00005), "REST consumes absorbed light energy * availability / NUTRIENT_ENERGY_PER_CELL (got %.6f)" % w.nutrient_at(p))

	# Two units in the same cell accumulate consumption.
	var w2 := _nutrient_world()
	var cp := _cell_center(10, 10, w2)
	w2.spawn_unit(ProtoConfig.Kind.MOTE, cp + Vector2(-10, 0), 0.1, ProtoConfig.State.REST)
	w2.spawn_unit(ProtoConfig.Kind.MOTE, cp + Vector2(10, 0), 0.1, ProtoConfig.State.REST)
	w2.step()
	var pair_cost: float = ProtoConfig.ABSORB_REST * _avail(w2, cp) / ProtoConfig.NUTRIENT_ENERGY_PER_CELL * 2.0
	_check(_near(w2.nutrient_at(cp), 1.0 - pair_cost, 0.00005), "two units in one cell sum their consumption (got %.6f)" % w2.nutrient_at(cp))

	# nutrient_use_scale doubles consumption without changing absorption.
	var w3 := _nutrient_world()
	w3.nutrient_use_scale = 2.0
	var p3 := Vector2(420, 420)
	var u3 = w3.spawn_unit(ProtoConfig.Kind.MOTE, p3, 0.1, ProtoConfig.State.REST)
	w3.step()
	var scaled_cost: float = ProtoConfig.ABSORB_REST * _avail(w3, p3) / ProtoConfig.NUTRIENT_ENERGY_PER_CELL * 2.0
	var u3_expected: float = 6.0 + (ProtoConfig.ABSORB_REST * _avail(w3, p3) - ProtoConfig.LEAK_REST) * 60.0 * ProtoConfig.FIXED_DT
	_check(_near(w3.nutrient_at(p3), 1.0 - scaled_cost, 0.00005), "nutrient_use_scale doubles consumption")
	_check(_near(u3.energy, u3_expected, 0.0001), "nutrient_use_scale does not change absorption (got %.4f)" % u3.energy)

	# ACTIVE high vs low energy absorption bands.
	var w4 := _nutrient_world()
	var p4 := Vector2(420, 420)
	w4.spawn_unit(ProtoConfig.Kind.ROD, p4, 0.65, ProtoConfig.State.ACTIVE)
	w4.step()
	var active_high_cost: float = (ProtoConfig.ABSORB_ACTIVE_HIGH * ProtoConfig.KIND_ABSORB_SCALE[ProtoConfig.Kind.ROD] * _avail(w4, p4) * 90.0 / 60.0) / ProtoConfig.NUTRIENT_ENERGY_PER_CELL * ProtoConfig.KIND_NUTRIENT_USE_SCALE[ProtoConfig.Kind.ROD]
	_check(_near(w4.nutrient_at(p4), 1.0 - active_high_cost, 0.00005), "rod ACTIVE high consumes absorbed light energy * availability / NUTRIENT_ENERGY_PER_CELL * 0.9 per step (got %.6f)" % w4.nutrient_at(p4))
	var w5 := _nutrient_world()
	var p5 := Vector2(420, 420)
	w5.spawn_unit(ProtoConfig.Kind.MOTE, p5, 0.3, ProtoConfig.State.ACTIVE)
	w5.step()
	var active_low_cost: float = 0.04 * _avail(w5, p5) / ProtoConfig.NUTRIENT_ENERGY_PER_CELL
	_check(_near(w5.nutrient_at(p5), 1.0 - active_low_cost, 0.00005), "ACTIVE low consumes 0.04 * availability / NUTRIENT_ENERGY_PER_CELL per step (got %.6f)" % w5.nutrient_at(p5))

	# CHARGED and SPENT consume nothing.
	var w6 := _nutrient_world()
	var c6 := Vector2(420, 420)
	var s6 := Vector2(820, 420)
	w6.spawn_unit(ProtoConfig.Kind.PLATE, c6, 0.75, ProtoConfig.State.CHARGED)
	w6.spawn_unit(ProtoConfig.Kind.MOTE, s6, 0.5, ProtoConfig.State.SPENT)
	w6.step()
	_check(_near(w6.nutrient_at(c6), 1.0, 0.00001), "CHARGED consumes no nutrient")
	_check(_near(w6.nutrient_at(s6), 1.0, 0.00001), "SPENT consumes no nutrient")

	# Darkness: no absorption, no consumption, no regrowth.
	var w7 := _nutrient_world(0.2)
	w7.light = 0.0
	var p7 := Vector2(420, 420)
	w7.set_nutrient_at(p7, 0.5)
	w7.spawn_unit(ProtoConfig.Kind.MOTE, p7, 0.1, ProtoConfig.State.REST)
	w7.step()
	_check(_near(w7.nutrient_at(p7), 0.5, 0.00001), "light=0 neither consumes nor regenerates nutrient")

	# Consumption clamps at 0 even when it exceeds the remaining nutrient.
	var w8 := _nutrient_world()
	w8.nutrient_use_scale = 10000.0
	var p8 := Vector2(420, 420)
	w8.set_nutrient_at(p8, 0.05)
	w8.spawn_unit(ProtoConfig.Kind.MOTE, p8, 0.1, ProtoConfig.State.REST)
	w8.step()
	_check(w8.nutrient_at(p8) == 0.0, "nutrient consumption clamps at 0")

	# All units in a step read the step-start nutrient: the first unit's
	# consumption does not starve the second in the same step.
	var w9 := _nutrient_world()
	var cp9 := _cell_center(10, 10, w9)
	var ua = w9.spawn_unit(ProtoConfig.Kind.MOTE, cp9 + Vector2(-10, 0), 0.1, ProtoConfig.State.REST)
	var ub = w9.spawn_unit(ProtoConfig.Kind.MOTE, cp9 + Vector2(10, 0), 0.1, ProtoConfig.State.REST)
	w9.step()
	var share_expected: float = 6.0 + (ProtoConfig.ABSORB_REST * _avail(w9, cp9) - ProtoConfig.LEAK_REST) * 60.0 * ProtoConfig.FIXED_DT
	_check(_near(ua.energy, share_expected, 0.0001) and _near(ub.energy, share_expected, 0.0001), "units in one cell share the step-start nutrient")


func _test_nutrient_regeneration() -> void:
	# Logistic regrowth: q += rate * light * (1 - q) * dt, applied after
	# consumption. Empty worlds also regenerate under light.
	var w := _nutrient_world(0.04)
	var c := Vector2(420, 420)
	w.set_nutrient_at(c, 0.5)
	w.step()
	var expected := 0.5 + 0.04 * 1.0 * ProtoConfig.FIXED_DT * (1.0 - 0.5)
	_check(_near(w.nutrient_at(c), expected, 0.00005), "empty world regenerates nutrient logistically (got %.6f, expected %.6f)" % [w.nutrient_at(c), expected])
	_check(_near(w.nutrient_at(Vector2(100, 100)), 1.0, 0.00001), "cells already at 1.0 stay at 1.0")

	# Light scales regrowth.
	var w2 := _nutrient_world(0.04)
	w2.light = 2.0
	var c2 := Vector2(420, 420)
	w2.set_nutrient_at(c2, 0.5)
	w2.step()
	var expected2 := 0.5 + 2.0 * 0.04 * ProtoConfig.FIXED_DT * 0.5
	_check(_near(w2.nutrient_at(c2), expected2, 0.00005), "regrowth scales with light")

	# No light, no regrowth.
	var w3 := _nutrient_world(0.2)
	w3.light = 0.0
	var c3 := Vector2(420, 420)
	w3.set_nutrient_at(c3, 0.5)
	w3.step()
	_check(_near(w3.nutrient_at(c3), 0.5, 0.00001), "regrowth is frozen in darkness")

	# metabolism_scale does not scale regrowth.
	var w4 := _nutrient_world(0.04)
	w4.metabolism_scale = 2.0
	var c4 := Vector2(420, 420)
	w4.set_nutrient_at(c4, 0.5)
	w4.step()
	_check(_near(w4.nutrient_at(c4), expected, 0.00005), "metabolism scale does not affect regrowth")

	# Zero regrowth rate leaves depleted cells alone.
	var w5 := _nutrient_world(0.0)
	var c5 := Vector2(420, 420)
	w5.set_nutrient_at(c5, 0.5)
	w5.step()
	_check(_near(w5.nutrient_at(c5), 0.5, 0.00001), "zero regrowth rate keeps nutrient unchanged")

	# Consumption happens before regrowth in the same step.
	var w6 := _nutrient_world(0.04)
	var p6 := Vector2(420, 420)
	w6.set_nutrient_at(p6, 0.5)
	w6.spawn_unit(ProtoConfig.Kind.MOTE, p6, 0.1, ProtoConfig.State.REST)
	w6.step()
	var after_consume := 0.5 - 0.04 / ProtoConfig.NUTRIENT_ENERGY_PER_CELL
	var expected6 := after_consume + 0.04 * 1.0 * ProtoConfig.FIXED_DT * (1.0 - after_consume)
	_check(_near(w6.nutrient_at(p6), expected6, 0.00005), "consumption is applied before regrowth (got %.6f, expected %.6f)" % [w6.nutrient_at(p6), expected6])

	# Regrowth never exceeds 1.0 and stabilises there.
	var w7 := _nutrient_world(0.2)
	var c7 := Vector2(420, 420)
	w7.set_nutrient_at(c7, 0.999)
	for i in 6000:
		w7.step()
		if w7.goal_state != ProtoConfig.Goal.IN_PROGRESS:
			break
	# Continue stepping regardless of goal state to exercise regrowth.
	for i in 3000:
		w7.step()
	_check(_near(w7.nutrient_at(c7), 1.0, 0.00001), "regrowth clamps at 1.0")
	_check(_near(w7.average_nutrient(), 1.0, 0.00001), "all cells recover to 1.0")


func _oasis_world() -> ProtoWorld:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	w.light = 0.0
	w.metabolism_scale = 0.0
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	return w


func _test_goal_modes_and_oasis() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	_check(w.goal_mode == ProtoConfig.GoalMode.PETRI_DISH, "default goal mode is the Petri dish challenge")
	var initial_q: Array = [0, 0, 0, 0]
	_check(w.quadrant_active == initial_q, "quadrant counts start at zero")

	# Midline attribution: x < width/2 is left, y < height/2 is top.
	var m := _oasis_world()
	m.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(639, 399), 0.9, ProtoConfig.State.CHARGED)
	m.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 399), 0.9, ProtoConfig.State.CHARGED)
	m.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(639, 400), 0.9, ProtoConfig.State.CHARGED)
	m.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400), 0.9, ProtoConfig.State.CHARGED)
	m.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.1, ProtoConfig.State.REST)
	_check(m.active_count == 4, "CHARGED units count toward active_count and quadrants")
	_check(m.quadrant_active == [1, 1, 1, 1], "quadrant attribution follows the two midlines (got %s)" % str(m.quadrant_active))

	# Switching mode resets goal state/timers but keeps units, time, steps and nutrient.
	var s: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	s.medium_stiffness = 0.0
	s.nutrient_diffusion = 0.0
	s.seed_random(9, 80)
	for i in 30:
		s.step()
	s.paint_nutrient(Vector2(420, 420), 40.0, -0.5)
	for i in 30:
		s.step()
	var units_before: int = s.unit_count()
	var time_before: float = s.time
	var steps_before: int = s.step_count
	var nutrient_before: float = s.average_nutrient()
	s.goal_timer = 1.0
	s.dormant_timer = 2.0
	s.set_goal_mode(ProtoConfig.GoalMode.OASIS)
	_check(s.goal_mode == ProtoConfig.GoalMode.OASIS, "set_goal_mode switches to OASIS")
	_check(s.goal_state == ProtoConfig.Goal.IN_PROGRESS, "switching goal mode resets goal state")
	_check(s.goal_timer == 0.0 and s.dormant_timer == 0.0, "switching goal mode resets goal timers")
	_check(s.unit_count() == units_before and s.time == time_before and s.step_count == steps_before, "switching goal mode keeps units, time and steps")
	_check(_near(s.average_nutrient(), nutrient_before, 0.00001), "switching goal mode keeps the nutrient field")
	s.set_goal_mode(ProtoConfig.GoalMode.PETRI_DISH)
	_check(s.goal_mode == ProtoConfig.GoalMode.PETRI_DISH and s.goal_state == ProtoConfig.Goal.IN_PROGRESS, "sets mode back to PETRI_DISH")
	s.set_goal_mode(99)
	_check(s.goal_mode == ProtoConfig.GoalMode.ECOLOGY, "goal mode is clamped to valid values")

	# Oasis: all four quadrants need at least 5 active units.
	var o := _oasis_world()
	o.set_goal_mode(ProtoConfig.GoalMode.OASIS)
	var positions: Array = [
		Vector2(200, 150), Vector2(240, 150), Vector2(280, 150), Vector2(320, 150), Vector2(360, 150),
		Vector2(900, 150), Vector2(940, 150), Vector2(980, 150), Vector2(1020, 150), Vector2(1060, 150),
		Vector2(200, 600), Vector2(240, 600), Vector2(280, 600), Vector2(320, 600), Vector2(360, 600),
		Vector2(900, 600), Vector2(940, 600), Vector2(980, 600), Vector2(1020, 600),
	]
	for pos in positions:
		o.spawn_unit(ProtoConfig.Kind.MOTE, pos, 0.9, ProtoConfig.State.CHARGED)
	o.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(900, 650), 0.1, ProtoConfig.State.REST)
	for unit in o.units:
		unit.division_cooldown = 1e9
	_check(o.quadrant_active == [5, 5, 5, 4], "test setup has only four active units in bottom-right (got %s)" % str(o.quadrant_active))
	for i in 60:
		o.step()
	_check(o.goal_state == ProtoConfig.Goal.IN_PROGRESS and o.goal_timer == 0.0, "Oasis timer does not advance while a quadrant is short")
	# Adding the fifth active unit in bottom-right enables the hold timer.
	o.units[o.units.size() - 1].state = ProtoConfig.State.CHARGED
	o.units[o.units.size() - 1].energy = 0.9 * o.units[o.units.size() - 1].capacity
	o.step()
	_check(o.quadrant_active == [5, 5, 5, 5], "bottom-right reaches five active units (got %s)" % str(o.quadrant_active))
	_check(o.goal_timer > 0.0 and o.goal_timer < ProtoConfig.GOAL_HOLD_TIME, "Oasis timer advances once all quadrants hold 5")
	for i in 10:
		o.step()
	var partial_timer: float = o.goal_timer
	_check(partial_timer > 0.15 and partial_timer < 0.3, "Oasis hold timer accumulates while the condition holds (got %.3f)" % partial_timer)
	# Losing one active unit resets the hold timer.
	var lost: bool = false
	for unit in o.units:
		if unit.state == ProtoConfig.State.CHARGED and unit.pos.x < o.width * 0.5 and unit.pos.y < o.height * 0.5:
			unit.state = ProtoConfig.State.SPENT
			unit.energy = 0.0
			unit.state_timer = 0.0
			lost = true
			break
	_check(lost, "found a top-left active unit to starve")
	o.step()
	_check(o.quadrant_active[0] == 4, "top-left drops to four active units")
	_check(o.goal_timer == 0.0 and o.goal_state == ProtoConfig.Goal.IN_PROGRESS, "Oasis hold timer resets when a quadrant falls short")
	# Spawn one replacement active unit in the top-left quadrant.
	var replacement = o.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(600, 200), 0.9, ProtoConfig.State.CHARGED)
	replacement.division_cooldown = 1e9
	_check(o.quadrant_active[0] == 5, "replacement restores top-left to five")
	for i in 300:
		o.step()
	_check(o.goal_state == ProtoConfig.Goal.SUCCEEDED, "Oasis succeeds after holding all quadrants for 5 seconds (state=%d)" % o.goal_state)
	_check(_near(o.goal_timer, ProtoConfig.GOAL_HOLD_TIME, 0.0001), "Oasis success timer is clamped to 5.0")

	# Oasis shares extinction and dormancy failure rules.
	var e := _oasis_world()
	e.set_goal_mode(ProtoConfig.GoalMode.OASIS)
	e.step()
	_check(e.goal_state == ProtoConfig.Goal.EXTINCT, "empty Oasis world extinguishes")
	var d := _oasis_world()
	d.set_goal_mode(ProtoConfig.GoalMode.OASIS)
	d.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400), 0.0, ProtoConfig.State.REST)
	for i in 600:
		d.step()
	_check(d.goal_state == ProtoConfig.Goal.DORMANT, "Oasis goes dormant after 10s with no active units")
	_check(_near(d.dormant_timer, ProtoConfig.GOAL_DORMANT_TIME, 0.0001), "Oasis dormancy timer is clamped to 10.0")

	# Random seeding and clearing keep the selected mode but reset field/timers.
	var r := _oasis_world()
	r.set_goal_mode(ProtoConfig.GoalMode.OASIS)
	r.paint_nutrient(Vector2(420, 420), 40.0, -0.5)
	r.goal_timer = 2.0
	r.seed_random(11, 30)
	_check(r.goal_mode == ProtoConfig.GoalMode.OASIS, "seed_random keeps the selected goal mode")
	_check(r.goal_state == ProtoConfig.Goal.IN_PROGRESS and r.goal_timer == 0.0, "seed_random resets goal state and timer in the current mode")
	_check(_near(r.average_nutrient(), 1.0, 0.00001), "seed_random refills nutrient under OASIS")
	r.paint_nutrient(Vector2(420, 420), 40.0, -0.5)
	r.goal_timer = 1.5
	r.clear()
	_check(r.goal_mode == ProtoConfig.GoalMode.OASIS, "clear keeps the selected goal mode")
	_check(r.goal_state == ProtoConfig.Goal.IN_PROGRESS and r.goal_timer == 0.0, "clear resets goal state and timer in the current mode")
	_check(_near(r.average_nutrient(), 1.0, 0.00001), "clear refills nutrient under OASIS")

	# Same Petri behavior under OASIS mode when the Oasis condition is met:
	# reaching the 20-active threshold with balanced quadrants still succeeds.
	var p := _oasis_world()
	p.set_goal_mode(ProtoConfig.GoalMode.PETRI_DISH)
	for i in 20:
		var spawn_pos: Vector2 = positions[i % positions.size()]
		if i >= positions.size():
			spawn_pos = Vector2(1060, 600)
		p.spawn_unit(ProtoConfig.Kind.MOTE, spawn_pos, 0.9, ProtoConfig.State.CHARGED)
	for i in 300:
		p.step()
	_check(p.goal_state == ProtoConfig.Goal.SUCCEEDED, "Petri Dish challenge still succeeds with 20 active units")


func _test_snapshot_environment() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	w.seed_random(21, 20)
	for i in 10:
		w.step()
	var snap: Array = w.snapshot()
	_check(snap.size() == 21, "snapshot has one entry per unit plus environment metadata")
	var meta: Array = snap[snap.size() - 1]
	_check(meta.size() == 62, "snapshot metadata has sixty-two fields")
	_check(meta[0] == w.goal_mode, "snapshot stores goal_mode")
	_check(meta[1] == w.quadrant_active, "snapshot stores quadrant_active")
	_check(meta[2].size() == ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS, "snapshot stores the full nutrient field")
	_check(meta[3] == w.nutrient_regrow_rate and meta[4] == w.nutrient_use_scale, "snapshot stores environment parameters")
	_check(_near(float(meta[29]), w.taxis_strength), "snapshot metadata stores taxis strength")
	var other: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	other.medium_stiffness = 0.0
	other.nutrient_diffusion = 0.0
	other.seed_random(21, 20)
	for i in 10:
		other.step()
	other.paint_nutrient(Vector2(420, 420), 40.0, -0.5)
	_check(w.snapshot() != other.snapshot(), "snapshot differs when only the nutrient field differs")
	var third: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	third.medium_stiffness = 0.0
	third.nutrient_diffusion = 0.0
	third.seed_random(21, 20)
	for i in 10:
		third.step()
	third.set_goal_mode(ProtoConfig.GoalMode.OASIS)
	_check(w.snapshot() != third.snapshot(), "snapshot differs when only the goal mode differs")


func _test_stress_bounds() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.light = 3.0
	w.metabolism_scale = 2.0
	w.force_strength = 120.0
	w.effect_range = 160.0
	w.exchange_rate = 12.0
	w.set_wrap(true)
	w.seed_random(77, 80)
	var ok: bool = true
	for i in 120:
		w.step()
		for u in w.units:
			if not (u.energy >= -1e-5 and u.energy <= u.capacity + 1e-4):
				ok = false
			if not (is_finite(u.pos.x) and is_finite(u.pos.y) and is_finite(u.vel.x) and is_finite(u.vel.y)):
				ok = false
			if u.vel.length() > ProtoConfig.MAX_SPEED * u.genes[ProtoConfig.Gene.MOTILITY] * u.speed_scale + 0.01:
				ok = false
		var total: int = 0
		for c in w.state_counts:
			total += c
		if total != w.unit_count():
			ok = false
	_check(ok, "energy, speed and counts stay bounded under extreme parameters")
	_check(w.unit_count() <= ProtoConfig.MAX_UNITS and w.unit_count() >= 1, "stress run stays within the unit cap and keeps a population")

func _genes(eff: float, mot: float, fec: float, lon: float) -> PackedFloat32Array:
	return PackedFloat32Array([eff, mot, fec, lon])


func _test_genes_spawn_and_seed() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	var d = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200, 200), 0.5)
	_check(d.genes.size() == 4 and d.genes[0] == 1.0 and d.genes[1] == 1.0 and d.genes[2] == 1.0 and d.genes[3] == 1.0, "default spawn genes are all 1.0")
	_check(d.generation == 0 and d.parent_id == 0 and d.lineage_id == d.id, "new founder starts generation 0 with its own lineage")
	_check(d.age == 0.0 and d.division_cooldown == 0.0 and d.conjugation_cooldown == 0.0, "new unit starts with zero age and cooldowns")

	var clamped = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(240, 200), 0.5, ProtoConfig.State.REST, 0.0, _genes(0.0, 5.0, -2.0, 1.2))
	_check(_near(clamped.genes[0], ProtoConfig.GENE_MIN) and _near(clamped.genes[1], ProtoConfig.GENE_MAX) and _near(clamped.genes[2], ProtoConfig.GENE_MIN) and _near(clamped.genes[3], 1.2), "spawn clamps genes to [0.5, 1.5]")
	var wrong = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(280, 200), 0.5, ProtoConfig.State.REST, 0.0, PackedFloat32Array([1.1, 1.1]))
	_check(wrong.genes.size() == 4 and _near(wrong.genes[0], 1.0) and _near(wrong.genes[3], 1.0), "wrong-length gene array falls back to defaults")

	var s: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	s.medium_stiffness = 0.0
	s.nutrient_diffusion = 0.0
	s.seed_random(123, 40)
	var ok_bounds: bool = true
	var sums: Array = [0.0, 0.0, 0.0, 0.0]
	var ok_ids: bool = true
	for unit in s.units:
		if unit.genes.size() != ProtoConfig.GENE_COUNT:
			ok_bounds = false
		for g in ProtoConfig.GENE_COUNT:
			if unit.genes[g] < ProtoConfig.SEED_GENE_MIN or unit.genes[g] > ProtoConfig.SEED_GENE_MAX:
				ok_bounds = false
			sums[g] += unit.genes[g]
		if unit.lineage_id != unit.id or unit.generation != 0 or unit.parent_id != 0:
			ok_ids = false
	_check(ok_bounds, "seed_random genes stay within [0.75, 1.25]")
	_check(ok_ids, "seed_random units are founders of their own lineage")
	_check(s.max_generation == 0 and s.births == 0 and s.deaths == 0 and s.conjugations == 0 and s.evolved_count == 0, "seed_random resets evolution statistics")
	_check(s.living_lineages == 40 and s.unit_count() == 40, "each seeded founder is its own living lineage")
	for g in ProtoConfig.GENE_COUNT:
		_check(_near(s.mean_genes[g], sums[g] / 40.0, 0.00001), "mean_genes[%d] matches the average of all seeded units" % g)
	_check(s.dominant_lineage_count == 1 and s.dominant_lineage_id == 1, "all-equal lineage counts pick the smallest lineage id")
	_check(_near(s.dominant_lineage_mean_generation, 0.0) and s.dominant_lineage_mean_genes == s.units[0].genes, "dominant lineage metrics come from the first unit")

	var t: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	t.medium_stiffness = 0.0
	t.nutrient_diffusion = 0.0
	t.seed_random(123, 40)
	_check(t.snapshot() == s.snapshot(), "same seed gives identical genes and evolution statistics")
	s.clear()
	_check(s.unit_count() == 0 and s.living_lineages == 0 and s.max_generation == 0 and s.evolved_count == 0, "clear resets units and evolution statistics")
	_check(_near(s.mean_genes[0], 0.0) and s.dominant_lineage_count == 0 and s.dominant_lineage_id == 0, "clear zeroes gene and lineage statistics")


func _test_gene_effects() -> void:
	# Efficiency multiplies light uptake.
	var e: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	e.medium_stiffness = 0.0
	e.nutrient_diffusion = 0.0
	e.force_strength = 0.0
	e.exchange_rate = 0.0
	e.metabolism_scale = 1.0
	e.light = 1.0
	e.nutrient_use_scale = 0.0
	var low = e.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.1, ProtoConfig.State.REST, 0.0, _genes(0.5, 1.0, 1.0, 1.0))
	var high = e.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200, 100), 0.1, ProtoConfig.State.REST, 0.0, _genes(1.5, 1.0, 1.0, 1.0))
	e.step()
	var low_avail := _avail(e, low.pos)
	var low_expected: float = 6.0 + (ProtoConfig.ABSORB_REST * low_avail * 0.5 - ProtoConfig.LEAK_REST) * 60.0 * ProtoConfig.FIXED_DT
	var high_expected: float = 6.0 + (ProtoConfig.ABSORB_REST * _avail(e, high.pos) * 1.5 - ProtoConfig.LEAK_REST) * 60.0 * ProtoConfig.FIXED_DT
	_check(_near(low.energy, low_expected, 0.0001), "low efficiency REST gains expected energy (got %.4f)" % low.energy)
	_check(_near(high.energy, high_expected, 0.0001), "high efficiency REST gains expected energy (got %.4f)" % high.energy)
	_check(high.energy > low.energy, "higher efficiency absorbs more light")

	# Motility sets the speed cap and raises movement cost.
	var m: ProtoWorld = _quiet_world()
	var slow = m.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.5, ProtoConfig.State.CHARGED, 0.0, _genes(1.0, 0.5, 1.0, 1.0))
	var fast = m.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 500), 0.5, ProtoConfig.State.CHARGED, 0.0, _genes(1.0, 1.5, 1.0, 1.0))
	slow.vel = Vector2(300, 0)
	fast.vel = Vector2(300, 0)
	m.metabolism_scale = 1.0
	m.step()
	_check(_near(slow.vel.length(), ProtoConfig.MAX_SPEED * 0.5, 0.01), "motility 0.5 caps speed at 80 px/s")
	_check(_near(fast.vel.length(), ProtoConfig.MAX_SPEED * 1.5, 0.01), "motility 1.5 caps speed at 240 px/s")
	_check(fast.pos.x > slow.pos.x, "faster motility unit travels farther in a step")

	var c: ProtoWorld = _quiet_world()
	c.metabolism_scale = 1.0
	var slow_drain = c.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.75, ProtoConfig.State.CHARGED, 0.0, _genes(1.0, 0.5, 1.0, 1.0))
	var fast_drain = c.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200, 100), 0.75, ProtoConfig.State.CHARGED, 0.0, _genes(1.0, 1.5, 1.0, 1.0))
	c.step()
	_check(slow_drain.energy > fast_drain.energy, "more motile CHARGED units pay a higher movement cost")
	_check(_near(slow_drain.energy, 44.975625, 0.0001) and _near(fast_drain.energy, 44.960625, 0.0001), "CHARGED drain uses 0.75 + 0.25 * motility^2")

	# Fecundity sets the division cooldown (high fecundity divides more often).
	var f: ProtoWorld = _quiet_world()
	var slow_breeder = f.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200, 200), 0.9, ProtoConfig.State.CHARGED, 0.0, _genes(1.0, 1.0, 0.5, 1.0))
	var fast_breeder = f.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(800, 200), 0.9, ProtoConfig.State.CHARGED, 0.0, _genes(1.0, 1.0, 1.5, 1.0))
	for u in [slow_breeder, fast_breeder]:
		u.age = 6.0
		u.division_cooldown = 0.0
	f.step()
	_check(f.births == 2 and f.unit_count() == 4, "both eligible units divide in the same step")
	_check(_near(slow_breeder.division_cooldown, 16.0, 0.0001), "fecundity 0.5 gives a 16s division cooldown")
	_check(_near(fast_breeder.division_cooldown, 9.6, 0.0001), "fecundity 1.5 gives a 9.6s division cooldown")

	# Longevity sets lifespan: low longevity dies early, high longevity lives longer.
	var s: ProtoWorld = _quiet_world()
	var short_lived = s.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.5, ProtoConfig.State.REST, 0.0, _genes(1.0, 1.0, 1.0, 0.5))
	var long_lived = s.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(900, 100), 0.5, ProtoConfig.State.REST, 0.0, _genes(1.0, 1.0, 1.0, 1.5))
	for i in 2701:
		s.step()
	_check(s.unit_count() == 1 and s.units[0] == long_lived and s.deaths == 1, "longevity 0.5 dies at 45s while longevity 1.5 survives")
	for i in 5400:
		s.step()
	_check(s.unit_count() == 0 and s.deaths == 2, "longevity 1.5 dies after about 135s")


func _test_division() -> void:
	var w: ProtoWorld = _quiet_world()
	w.rng.seed = 777
	var parent_genes := _genes(0.8, 1.2, 1.4, 1.1)
	var parent = w.spawn_unit(ProtoConfig.Kind.ROD, Vector2(300, 300), 0.9, ProtoConfig.State.CHARGED, 0.5, parent_genes)
	parent.age = 6.0
	parent.division_cooldown = 0.0
	w.step()
	_check(w.unit_count() == 2 and w.births == 1 and w.deaths == 0 and w.conjugations == 0, "eligible CHARGED unit divides into two")
	var child: ProtoWorld.Unit = w.units[1]
	_check(parent.state == ProtoConfig.State.REST and child.state == ProtoConfig.State.REST, "parent and child both enter REST after division")
	var cost: float = ProtoConfig.DIVISION_ENERGY_COST_RATIO * parent.capacity
	var share: float = (0.9 * parent.capacity - cost) * 0.5
	_check(_near(parent.energy, share, 0.0001) and _near(child.energy, share, 0.0001), "division pays 5% cost and splits the rest evenly")
	_check(_near(parent.energy + child.energy, 0.9 * parent.capacity - cost, 0.0001), "division conserves energy minus the cost")
	_check(child.kind == parent.kind and child.generation == 1 and child.lineage_id == parent.lineage_id, "child inherits kind, lineage and generation 1")
	_check(child.parent_id == parent.id and child.age == 0.0 and child.conjugation_cooldown == 0.0, "child records its parent and starts at age 0")
	_check(_near(parent.division_cooldown, 12.0 / (0.5 + 0.5 * 1.4), 0.0001), "parent gets a fecundity-based division cooldown")
	_check(_near(child.division_cooldown, 12.0 / (0.5 + 0.5 * child.genes[ProtoConfig.Gene.FECUNDITY]), 0.0001), "child gets a division cooldown from its own fecundity gene")
	_check(_near(child.pos.distance_to(parent.pos), parent.radius * 2.0 + ProtoConfig.DIVISION_SPAWN_GAP, 0.001), "child spawns just beyond contact (2 * radius + gap)")
	_check(_near((child.vel - parent.vel).length(), ProtoConfig.DIVISION_EJECT_SPEED, 0.001), "division separates the two bodies at the gentle ejection speed")
	_check((child.vel + parent.vel).length() < 0.0001, "division ejection conserves momentum (symmetric speeds)")
	_check(not child.genes[0] == 0.0 and child.genes.size() == ProtoConfig.GENE_COUNT, "child carries a full gene array")
	var genes_ok: bool = true
	for g in ProtoConfig.GENE_COUNT:
		if child.genes[g] < ProtoConfig.GENE_MIN or child.genes[g] > ProtoConfig.GENE_MAX:
			genes_ok = false
		if absf(child.genes[g] - parent_genes[g]) > ProtoConfig.MUTATION_STEP + 0.001:
			genes_ok = false
		if parent.genes[g] != parent_genes[g]:
			genes_ok = false
	_check(genes_ok, "child genes are inherited within +/-0.1 and the parent keeps its genes")
	_check(w.max_generation == 1 and w.living_lineages == 1 and w.unit_count() == 2, "division updates generation and lineage stats")

	# Mutation actually happens over repeated divisions and stays in bounds.
	var mut: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	mut.medium_stiffness = 0.0
	mut.nutrient_diffusion = 0.0
	mut.rng.seed = 2024
	mut.force_strength = 0.0
	mut.exchange_rate = 0.0
	mut.light = 0.0
	mut.metabolism_scale = 0.0
	mut.nutrient_use_scale = 0.0
	var founder = mut.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.9, ProtoConfig.State.CHARGED, 0.0, _genes(1.0, 1.0, 1.0, 1.0))
	founder.age = 6.0
	founder.division_cooldown = 0.0
	var mutated: bool = false
	var bounds_ok: bool = true
	for round_i in 6:
		for unit in mut.units:
			unit.state = ProtoConfig.State.CHARGED
			unit.energy = 0.9 * unit.capacity
			unit.age = 6.0
			unit.division_cooldown = 0.0
			unit.conjugation_cooldown = 1e9
		mut.step()
		for unit in mut.units:
			for g in ProtoConfig.GENE_COUNT:
				if unit.genes[g] < ProtoConfig.GENE_MIN or unit.genes[g] > ProtoConfig.GENE_MAX:
					bounds_ok = false
				if absf(unit.genes[g] - 1.0) > 0.001:
					mutated = true
	_check(mut.unit_count() == 64 and mut.births == 63, "six rounds of doubling produce 64 units")
	_check(bounds_ok, "mutated genes stay within [0.5, 1.5]")
	_check(mutated, "mutation changes at least one gene across repeated divisions")
	_check(mut.living_lineages == 1 and mut.max_generation == 6 and mut.evolved_count == 42, "descendants keep lineage and count as evolved at generation 3+")

	# Eligibility gates.
	var g1: ProtoWorld = _quiet_world()
	var a1 = g1.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.7, ProtoConfig.State.ACTIVE)
	a1.age = 6.0
	g1.step()
	_check(g1.births == 0 and g1.unit_count() == 1, "ACTIVE units do not divide")
	var g2: ProtoWorld = _quiet_world()
	var a2 = g2.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.9, ProtoConfig.State.CHARGED)
	a2.age = 5.0
	g2.step()
	_check(g2.births == 0, "units younger than 6s do not divide")
	var g3: ProtoWorld = _quiet_world()
	var a3 = g3.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.9, ProtoConfig.State.CHARGED)
	a3.age = 6.0
	a3.division_cooldown = 5.0
	g3.step()
	_check(g3.births == 0, "units on division cooldown do not divide")
	var g4: ProtoWorld = _quiet_world()
	var a4 = g4.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.79, ProtoConfig.State.CHARGED)
	a4.age = 6.0
	g4.step()
	_check(g4.births == 0, "units below 80% energy do not divide")
	var g5: ProtoWorld = _quiet_world()
	var a5 = g5.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.79, ProtoConfig.State.CHARGED)
	a5.age = 6.0
	a5.energy = 0.8 * a5.capacity
	g5.step()
	_check(g5.births == 1, "units at exactly 80% energy may divide")

	# Unit cap stops division.
	var cap: ProtoWorld = _quiet_world()
	for i in 600:
		cap.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(20 + (i % 30) * 42, 20 + (i / 30) * 40), 0.5, ProtoConfig.State.REST)
	var last = cap.units[599]
	last.state = ProtoConfig.State.CHARGED
	last.energy = 0.9 * last.capacity
	last.age = 6.0
	last.division_cooldown = 0.0
	cap.step()
	_check(cap.unit_count() == ProtoConfig.MAX_UNITS and cap.births == 0, "unit cap of 600 blocks division")

	# Conjugation is non-lethal and does not block division in the same step.
	var both: ProtoWorld = _quiet_world()
	both.rng.seed = 9
	var fa = both.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.9, ProtoConfig.State.CHARGED)
	var fb = both.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(306, 300), 0.9, ProtoConfig.State.CHARGED)
	for u in [fa, fb]:
		u.age = 6.0
		u.division_cooldown = 0.0
		u.conjugation_cooldown = 0.0
	both.step()
	_check(both.conjugations == 1 and both.births == 2 and both.unit_count() == 4, "conjugation keeps both cells alive and both may divide in the same step")

func _test_conjugation() -> void:
	var w: ProtoWorld = _quiet_world()
	w.rng.seed = 55
	var genes_a: PackedFloat32Array = _genes(0.6, 1.4, 0.7, 1.0)
	var genes_b: PackedFloat32Array = _genes(1.4, 0.6, 1.3, 1.2)
	var a = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.62, ProtoConfig.State.CHARGED, 0.0, genes_a)
	var b = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(310, 300), 0.62, ProtoConfig.State.CHARGED, 0.0, genes_b)
	a.age = 10.0
	b.age = 6.0
	a.generation = 1
	b.generation = 2
	var ea: float = a.energy
	var eb: float = b.energy
	w.step()
	_check(w.unit_count() == 2 and w.conjugations == 1 and w.deaths == 0 and w.births == 0, "two touching CHARGED units conjugate without dying")
	_check(w.units[0] == a and w.units[1] == b and a.kind == ProtoConfig.Kind.MOTE and b.kind == ProtoConfig.Kind.MOTE, "both cells keep their identity and kind")
	_check(_near(a.energy, ea, 0.0001) and _near(b.energy, eb, 0.0001), "conjugation leaves energies unchanged when ratios are equal")
	_check(a.generation == 1 and b.generation == 2, "conjugation does not inflate generation")
	_check(_near(a.age, 10.0 + ProtoConfig.FIXED_DT, 0.001) and _near(b.age, 6.0 + ProtoConfig.FIXED_DT, 0.001), "conjugation leaves ages on their normal clock")
	_check(_near(a.conjugation_cooldown, ProtoConfig.CONJUGATION_COOLDOWN, 0.0001) and _near(b.conjugation_cooldown, ProtoConfig.CONJUGATION_COOLDOWN, 0.0001), "both partners get the conjugation cooldown")
	var genes_ok: bool = true
	var changed: bool = false
	for g in ProtoConfig.GENE_COUNT:
		var ga: float = a.genes[g]
		var gb: float = b.genes[g]
		if absf(ga - genes_a[g]) > ProtoConfig.MUTATION_STEP + 0.001 and absf(ga - genes_b[g]) > ProtoConfig.MUTATION_STEP + 0.001:
			genes_ok = false
		if absf(gb - genes_a[g]) > ProtoConfig.MUTATION_STEP + 0.001 and absf(gb - genes_b[g]) > ProtoConfig.MUTATION_STEP + 0.001:
			genes_ok = false
		if ga < ProtoConfig.GENE_MIN or ga > ProtoConfig.GENE_MAX or gb < ProtoConfig.GENE_MIN or gb > ProtoConfig.GENE_MAX:
			genes_ok = false
		if absf(ga - genes_a[g]) > 0.001 or absf(gb - genes_b[g]) > 0.001:
			changed = true
	_check(genes_ok, "each conjugated gene is a crossover allele from either parent within +/-0.1")
	_check(changed, "conjugation changes at least one inherited gene")
	_check(a.lineage_id != 0 and b.lineage_id != 0, "both cells keep their lineage ids")

	# Mixed kinds conjugate, keep their kinds and equal-ratio energies.
	var mixed: ProtoWorld = _quiet_world()
	mixed.rng.seed = 7
	var m1 = mixed.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.9, ProtoConfig.State.CHARGED)
	var m2 = mixed.spawn_unit(ProtoConfig.Kind.PLATE, Vector2(305, 300), 0.9, ProtoConfig.State.CHARGED)
	m1.age = 6.0
	m2.age = 6.0
	m1.division_cooldown = 1e9
	m2.division_cooldown = 1e9
	var e1: float = m1.energy
	var e2: float = m2.energy
	mixed.step()
	_check(mixed.unit_count() == 2 and mixed.conjugations == 1 and m1.kind == ProtoConfig.Kind.MOTE and m2.kind == ProtoConfig.Kind.PLATE, "mixed kind conjugation keeps both shapes")
	_check(_near(m1.energy, e1, 0.0001) and _near(m2.energy, e2, 0.0001), "mixed conjugation does not clamp or transfer energy at equal ratios")

	# Conditions that block conjugation.
	var nc: ProtoWorld = _quiet_world()
	var na = nc.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.9, ProtoConfig.State.CHARGED)
	var nb = nc.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(306, 300), 0.9, ProtoConfig.State.REST)
	na.age = 6.0
	nb.age = 6.0
	na.division_cooldown = 1e9
	nb.division_cooldown = 1e9
	nc.step()
	_check(nc.conjugations == 0 and nc.unit_count() == 2, "REST touching CHARGED does not conjugate")
	var nf: ProtoWorld = _quiet_world()
	var nfa = nf.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.9, ProtoConfig.State.CHARGED)
	var nfb = nf.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(330, 300), 0.9, ProtoConfig.State.CHARGED)
	nfa.age = 6.0
	nfb.age = 6.0
	nfa.division_cooldown = 1e9
	nfb.division_cooldown = 1e9
	nf.step()
	_check(nf.conjugations == 0 and nf.unit_count() == 2, "CHARGED units beyond contact distance do not conjugate")
	var nc2: ProtoWorld = _quiet_world()
	var x1 = nc2.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.9, ProtoConfig.State.CHARGED)
	var x2 = nc2.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(306, 300), 0.9, ProtoConfig.State.CHARGED)
	x1.age = 6.0
	x2.age = 6.0
	x1.division_cooldown = 1e9
	x2.division_cooldown = 1e9
	x1.conjugation_cooldown = 2.0
	nc2.step()
	_check(nc2.conjugations == 0 and nc2.unit_count() == 2, "conjugation cooldown blocks conjugation")
	var young: ProtoWorld = _quiet_world()
	var y1 = young.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.9, ProtoConfig.State.CHARGED)
	var y2 = young.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(306, 300), 0.9, ProtoConfig.State.CHARGED)
	y1.age = 5.0
	y2.age = 6.0
	y1.division_cooldown = 1e9
	y2.division_cooldown = 1e9
	young.step()
	_check(young.conjugations == 0 and young.unit_count() == 2, "units younger than 6s do not conjugate")

	# Greedy pairing lets one pair conjugate and leaves the third unit untouched.
	var tri: ProtoWorld = _quiet_world()
	tri.rng.seed = 3
	var trio: Array = []
	for i in 3:
		var u = tri.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300 + i, 300), 0.9, ProtoConfig.State.CHARGED)
		u.age = 6.0
		u.division_cooldown = 1e9
		trio.append(u)
	tri.step()
	_check(tri.conjugations == 1 and tri.unit_count() == 3 and trio[2].conjugation_cooldown == 0.0, "three overlapping units conjugate one pair and leave the third untouched")


func _test_senescence_and_death() -> void:
	var w: ProtoWorld = _quiet_world()
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.5, ProtoConfig.State.REST, 0.0, _genes(1.0, 1.0, 1.0, 0.5))
	var cell: int = w.cell_index_at(u.pos)
	w.nutrient[cell] = 0.2
	for i in 2701:
		w.step()
	_check(w.unit_count() == 0 and w.deaths == 1, "unit dies once age reaches its lifespan")
	# The dead unit's energy is returned to the nutrient cell (energy was 30).
	_check(_near(w.nutrient[cell], 0.2 + 30.0 / ProtoConfig.NUTRIENT_ENERGY_PER_CELL * ProtoConfig.DEATH_NUTRIENT_RETURN, 0.00001), "death returns energy to the nutrient field")
	_check(w.state_counts == [0, 0, 0, 0] and w.active_count == 0 and w.living_lineages == 0, "death updates counts and lineage statistics")

	var cl: ProtoWorld = _quiet_world()
	var u2 = cl.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.5, ProtoConfig.State.REST, 0.0, _genes(1.0, 1.0, 1.0, 0.5))
	cl.set_nutrient_at(u2.pos, 0.99)
	for i in 2701:
		cl.step()
	_check(_near(cl.nutrient_at(u2.pos), 1.0, 0.00001), "death nutrient return clamps at 1.0")


func _test_evolution_goal_and_stats() -> void:
	var w: ProtoWorld = _quiet_world()
	w.set_goal_mode(ProtoConfig.GoalMode.EVOLUTION)
	_check(w.goal_mode == ProtoConfig.GoalMode.EVOLUTION and w.goal_state == ProtoConfig.Goal.IN_PROGRESS, "EVOLUTION goal mode can be selected")
	var needed: int = ProtoConfig.GOAL_EVOLUTION_NEEDED
	var units: Array = []
	for i in needed:
		var u = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100 + i * 60, 300), 0.5, ProtoConfig.State.REST)
		u.generation = ProtoConfig.GOAL_EVOLUTION_GENERATION
		units.append(u)
	w._recount()
	_check(w.evolved_count == needed, "units at generation 3+ count as evolved")
	w.step()
	_check(w.goal_state == ProtoConfig.Goal.IN_PROGRESS and _near(w.goal_timer, 1.0 / 60.0, 0.0001), "EVOLUTION hold timer starts when %d evolved units are alive" % needed)
	units[needed - 1].generation = ProtoConfig.GOAL_EVOLUTION_GENERATION - 1
	for i in 10:
		w.step()
	_check(w.goal_timer == 0.0 and w.goal_state == ProtoConfig.Goal.IN_PROGRESS, "dipping below %d evolved units resets the hold timer" % needed)
	units[needed - 1].generation = ProtoConfig.GOAL_EVOLUTION_GENERATION
	for i in 300:
		w.step()
	_check(w.goal_state == ProtoConfig.Goal.SUCCEEDED and _near(w.goal_timer, ProtoConfig.GOAL_HOLD_TIME, 0.0001), "EVOLUTION succeeds after holding %d evolved units for 5s" % needed)

	w.set_goal_mode(ProtoConfig.GoalMode.EVOLUTION)
	_check(w.goal_state == ProtoConfig.Goal.IN_PROGRESS and w.goal_timer == 0.0, "re-selecting EVOLUTION resets goal progress")
	w.seed_random(7, 30)
	_check(w.goal_mode == ProtoConfig.GoalMode.EVOLUTION and w.evolved_count == 0 and w.goal_state == ProtoConfig.Goal.IN_PROGRESS, "seed_random under EVOLUTION keeps mode and resets evolution goal")
	w.clear()
	_check(w.goal_mode == ProtoConfig.GoalMode.EVOLUTION and w.goal_timer == 0.0 and w.max_generation == 0, "clear under EVOLUTION keeps mode and resets stats")

	# Lineage statistics, dominant lineage, and tie-breaking.
	var s: ProtoWorld = _quiet_world()
	var a = s.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.5, ProtoConfig.State.REST, 0.0, _genes(1.0, 1.0, 1.0, 1.0))
	var b = s.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200, 100), 0.5, ProtoConfig.State.REST, 0.0, _genes(1.2, 1.0, 1.0, 1.0))
	var c = s.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 100), 0.5, ProtoConfig.State.REST, 0.0, _genes(1.4, 1.0, 1.0, 1.0))
	var d = s.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(400, 100), 0.5, ProtoConfig.State.REST, 0.0, _genes(0.8, 1.0, 1.0, 1.0))
	b.lineage_id = a.lineage_id
	c.lineage_id = a.lineage_id
	a.generation = 1
	b.generation = 2
	c.generation = 3
	d.generation = 4
	s._recount()
	_check(s.living_lineages == 2, "living_lineages counts distinct lineage ids")
	_check(s.dominant_lineage_id == a.lineage_id and s.dominant_lineage_count == 3, "dominant lineage is the most numerous lineage")
	_check(_near(s.dominant_lineage_mean_generation, 2.0, 0.0001), "dominant lineage mean generation is computed")
	_check(_near(s.dominant_lineage_mean_genes[0], 1.2, 0.0001), "dominant lineage mean efficiency gene is computed")
	_check(_near(s.mean_genes[0], (1.0 + 1.2 + 1.4 + 0.8) / 4.0, 0.0001), "mean_genes averages all living units")
	_check(s.evolved_count == 2, "evolved_count includes every living unit at generation 3+")

	var tie: ProtoWorld = _quiet_world()
	var t1 = tie.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.5)
	var t2 = tie.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200, 100), 0.5)
	var t3 = tie.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 100), 0.5)
	var t4 = tie.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(400, 100), 0.5)
	t2.lineage_id = t1.lineage_id
	t4.lineage_id = t3.lineage_id
	tie._recount()
	_check(tie.dominant_lineage_id == t1.lineage_id and tie.dominant_lineage_count == 2, "equal lineage counts pick the smaller lineage id")

	# Snapshot exposes genes, lifecycle fields and evolution metadata.
	var snap_w: ProtoWorld = _quiet_world()
	var su = snap_w.spawn_unit(ProtoConfig.Kind.PLATE, Vector2(300, 300), 0.4, ProtoConfig.State.REST, 0.0, _genes(1.1, 0.9, 1.3, 0.7))
	su.age = 7.5
	su.generation = 2
	su.parent_id = 99
	su.division_cooldown = 4.0
	su.conjugation_cooldown = 1.0
	snap_w._recount()
	var snap: Array = snap_w.snapshot()
	var entry: Array = snap[0]
	_check(_near(entry[10], 1.1) and _near(entry[11], 0.9) and _near(entry[12], 1.3) and _near(entry[13], 0.7), "snapshot stores all four genes")
	_check(entry[14] == 7.5 and entry[15] == 2 and entry[16] == su.lineage_id and entry[17] == 99, "snapshot stores age, generation, lineage and parent id")
	_check(entry[18] == 4.0 and entry[19] == 1.0, "snapshot stores division and conjugation cooldowns")
	var meta: Array = snap[1]
	_check(meta[5] == snap_w.births and meta[6] == snap_w.deaths and meta[7] == snap_w.conjugations, "snapshot stores birth, death and conjugation counters")
	_check(meta[8] == snap_w.max_generation and meta[9] == snap_w.living_lineages and meta[10] == snap_w.evolved_count, "snapshot stores generation, lineage and evolved statistics")


func _test_v04_kind_tables() -> void:
	_check(ProtoConfig.KIND_COUNT == 6 and ProtoConfig.KIND_NAMES.size() == 6, "six kinds are named")
	var tables: Array = [
		ProtoConfig.KIND_RADIUS, ProtoConfig.KIND_MASS, ProtoConfig.KIND_CAPACITY,
		ProtoConfig.KIND_SPEED_SCALE, ProtoConfig.KIND_METABOLISM_SCALE,
		ProtoConfig.KIND_ABSORB_SCALE, ProtoConfig.KIND_NUTRIENT_USE_SCALE,
		ProtoConfig.KIND_NUTRIENT_EXPONENT, ProtoConfig.KIND_DEATH_RETURN_SCALE,
		ProtoConfig.KIND_LIFESPAN_SCALE, ProtoConfig.KIND_DIVISION_COOLDOWN_SCALE,
	]
	for table in tables:
		var ok: bool = table.size() == ProtoConfig.KIND_COUNT
		for v in table:
			ok = ok and is_finite(float(v)) and float(v) > 0.0
		_check(ok, "kind table has six positive finite entries")
	_check(ProtoConfig.PAIR_WELL_MATRIX.size() == ProtoConfig.KIND_COUNT and ProtoConfig.EXCHANGE_MATRIX.size() == ProtoConfig.KIND_COUNT, "matrices have one row per kind")
	var dims_ok := true
	var finite_ok := true
	var symmetric := true
	for a in ProtoConfig.KIND_COUNT:
		if ProtoConfig.PAIR_WELL_MATRIX[a].size() != ProtoConfig.KIND_COUNT or ProtoConfig.EXCHANGE_MATRIX[a].size() != ProtoConfig.KIND_COUNT:
			dims_ok = false
			continue
		for b in ProtoConfig.KIND_COUNT:
			if not is_finite(ProtoConfig.PAIR_WELL_MATRIX[a][b]) or not is_finite(ProtoConfig.EXCHANGE_MATRIX[a][b]):
				finite_ok = false
			if not _near(ProtoConfig.EXCHANGE_MATRIX[a][b], ProtoConfig.EXCHANGE_MATRIX[b][a]):
				symmetric = false
	_check(dims_ok, "force and exchange matrices are 6x6")
	_check(finite_ok, "matrix coefficients are finite")
	_check(symmetric, "exchange matrix is symmetric")

	_check(ProtoConfig.PAIR_WELL_MATRIX[ProtoConfig.Kind.SPORE][ProtoConfig.Kind.PLATE] > 0.0 and _near(ProtoConfig.PAIR_WELL_MATRIX[ProtoConfig.Kind.SPORE][ProtoConfig.Kind.PLATE], ProtoConfig.PAIR_WELL_MATRIX[ProtoConfig.Kind.PLATE][ProtoConfig.Kind.SPORE]), "spore-plate well depth is symmetric")
	_check(ProtoConfig.PAIR_WELL_MATRIX[ProtoConfig.Kind.MOTE][ProtoConfig.Kind.CRYSTAL] == 0.0 and ProtoConfig.PAIR_WELL_MATRIX[ProtoConfig.Kind.CRYSTAL][ProtoConfig.Kind.MOTE] == 0.0, "crystal and mote form a repulsion-only pair")
	_check(ProtoConfig.PAIR_WELL_MATRIX[ProtoConfig.Kind.PLATE][ProtoConfig.Kind.CRYSTAL] > 0.0 and _near(ProtoConfig.PAIR_WELL_MATRIX[ProtoConfig.Kind.PLATE][ProtoConfig.Kind.CRYSTAL], ProtoConfig.PAIR_WELL_MATRIX[ProtoConfig.Kind.CRYSTAL][ProtoConfig.Kind.PLATE]), "plate and crystal well depth is symmetric")
	_check(ProtoConfig.EXCHANGE_MATRIX[ProtoConfig.Kind.ROD][ProtoConfig.Kind.SPORE] > 1.0 and ProtoConfig.EXCHANGE_MATRIX[ProtoConfig.Kind.PLATE][ProtoConfig.Kind.SPORE] < 1.0, "exchange matrix captures strong and weak sharing pairs")


func _test_v04_spawn_traits() -> void:
	var w: ProtoWorld = _quiet_world()
	var props_ok := true
	var traits_ok := true
	var energy_ok := true
	var count_before: int = w.unit_count()
	for k in ProtoConfig.KIND_COUNT:
		var u = w.spawn_unit(k, Vector2(200.0 + 150.0 * k, 300.0), 0.5)
		if u == null:
			props_ok = false
			continue
		props_ok = props_ok and u.kind == k and _near(u.radius, ProtoConfig.KIND_RADIUS[k]) and _near(u.mass, ProtoConfig.KIND_MASS[k]) and _near(u.capacity, ProtoConfig.KIND_CAPACITY[k])
		traits_ok = traits_ok and _near(u.speed_scale, ProtoConfig.KIND_SPEED_SCALE[k]) and _near(u.kind_metabolism, ProtoConfig.KIND_METABOLISM_SCALE[k]) and _near(u.absorb_scale, ProtoConfig.KIND_ABSORB_SCALE[k]) and _near(u.nutrient_use_kind_scale, ProtoConfig.KIND_NUTRIENT_USE_SCALE[k]) and _near(u.nutrient_exponent, ProtoConfig.KIND_NUTRIENT_EXPONENT[k]) and _near(u.death_return_scale, ProtoConfig.KIND_DEATH_RETURN_SCALE[k]) and _near(u.lifespan_scale, ProtoConfig.KIND_LIFESPAN_SCALE[k]) and _near(u.division_scale, ProtoConfig.KIND_DIVISION_COOLDOWN_SCALE[k])
		energy_ok = energy_ok and _near(u.energy, 0.5 * ProtoConfig.KIND_CAPACITY[k])
	_check(w.unit_count() == count_before + ProtoConfig.KIND_COUNT, "each of the six kinds spawns")
	_check(props_ok, "spawned units take radius, mass and capacity from their kind")
	_check(traits_ok, "spawned units cache all kind trait scales")
	_check(energy_ok, "spawn energy ratio uses the kind capacity")


func _test_v04_kind_speed_caps() -> void:
	for k in ProtoConfig.KIND_COUNT:
		var w: ProtoWorld = _quiet_world()
		var u = w.spawn_unit(k, Vector2(640, 400), 0.5)
		u.vel = Vector2(1000, 0)
		w.step()
		var limit: float = ProtoConfig.MAX_SPEED * 1.0 * ProtoConfig.KIND_SPEED_SCALE[k]
		_check(_near(u.vel.length(), limit, 0.01), "kind %d speed cap includes its speed scale" % k)


func _test_v04_nutrient_kind_scaling() -> void:
	for k in ProtoConfig.KIND_COUNT:
		var capped_ok := true
		for q in [0.5, 1.0]:
			var w: ProtoWorld = _nutrient_world(0.0)
			w.nutrient.fill(q)
			var u = w.spawn_unit(k, Vector2(640, 400), 0.5, ProtoConfig.State.REST)
			var cap: float = u.capacity
			var q_eff: float = pow(q, ProtoConfig.KIND_NUTRIENT_EXPONENT[k])
			var avail: float = _avail(w, Vector2(640, 400))
			var absorb: float = ProtoConfig.ABSORB_REST * q_eff * avail * ProtoConfig.KIND_ABSORB_SCALE[k]
			var mot_cost: float = (ProtoConfig.MOTILITY_COST_BASE + ProtoConfig.MOTILITY_COST_QUADRATIC) * ProtoConfig.KIND_METABOLISM_SCALE[k]
			var expected: float = 0.5 * cap + (absorb - ProtoConfig.LEAK_REST * mot_cost) * cap * ProtoConfig.FIXED_DT
			w.step()
			capped_ok = capped_ok and _near(u.energy, expected, 0.0001)
		_check(capped_ok, "kind %d REST absorption follows its exponent and absorb scale at q=0.5 and q=1" % k)


func _test_v04_kind_consumption() -> void:
	for k in ProtoConfig.KIND_COUNT:
		var w: ProtoWorld = _nutrient_world(0.0)
		w.nutrient.fill(1.0)
		w.nutrient_use_scale = 1.0
		var u = w.spawn_unit(k, Vector2(640, 400), 0.5, ProtoConfig.State.REST)
		var cap: float = u.capacity
		var avail: float = _avail(w, Vector2(640, 400))
		var absorb: float = ProtoConfig.ABSORB_REST * avail * ProtoConfig.KIND_ABSORB_SCALE[k]
		var expected_use: float = absorb * cap * ProtoConfig.FIXED_DT / ProtoConfig.NUTRIENT_ENERGY_PER_CELL * ProtoConfig.KIND_NUTRIENT_USE_SCALE[k]
		var cell: int = w.cell_index_at(Vector2(640, 400))
		w.step()
		_check(_near(w.nutrient[cell], 1.0 - expected_use, 0.0001), "kind %d nutrient consumption includes its use scale" % k)


func _test_v04_kind_charged_leak() -> void:
	for k in ProtoConfig.KIND_COUNT:
		var w: ProtoWorld = _nutrient_world(0.0)
		w.nutrient.fill(1.0)
		var u = w.spawn_unit(k, Vector2(640, 400), 0.75, ProtoConfig.State.CHARGED)
		var e0: float = u.energy
		var cap: float = u.capacity
		var mot_cost: float = (ProtoConfig.MOTILITY_COST_BASE + ProtoConfig.MOTILITY_COST_QUADRATIC) * ProtoConfig.KIND_METABOLISM_SCALE[k]
		var expected: float = e0 - ProtoConfig.LEAK_CHARGED * mot_cost * cap * ProtoConfig.FIXED_DT
		w.step()
		_check(_near(u.energy, expected, 0.0001), "kind %d CHARGED leak follows its metabolism scale" % k)


func _test_v04_lifespan_and_cooldown() -> void:
	for k in ProtoConfig.KIND_COUNT:
		var w: ProtoWorld = _quiet_world()
		var u = w.spawn_unit(k, Vector2(300, 300), 0.5, ProtoConfig.State.REST, 0.0, _genes(1.0, 1.0, 1.2, 0.8))
		var expected_life: float = ProtoConfig.BASE_LIFESPAN * 0.8 * ProtoConfig.KIND_LIFESPAN_SCALE[k]
		var expected_cd: float = ProtoConfig.DIVISION_COOLDOWN / (0.5 + 0.5 * 1.2) * ProtoConfig.KIND_DIVISION_COOLDOWN_SCALE[k]
		_check(_near(w._lifespan_of(u), expected_life, 0.0001), "kind %d lifespan includes its lifespan scale" % k)
		_check(_near(w._division_cooldown_for(u), expected_cd, 0.0001), "kind %d division cooldown includes its cooldown scale" % k)



func _v05_pair_velocities(kind_a: int, kind_b: int, dist: float) -> Array:
	var w: ProtoWorld = _quiet_world()
	w.force_strength = ProtoConfig.DEFAULT_FORCE_STRENGTH
	w.effect_range = ProtoConfig.DEFAULT_EFFECT_RANGE
	w.medium_drag = 0.0
	var a = w.spawn_unit(kind_a, Vector2(400, 400), 0.5)
	var b = w.spawn_unit(kind_b, Vector2(400.0 + dist, 400), 0.5)
	w.step()
	return [a.vel, b.vel]


func _test_v05_lj_pair_matrix() -> void:
	var sp: Array = _v05_pair_velocities(ProtoConfig.Kind.SPORE, ProtoConfig.Kind.PLATE, 30.0)
	_check(sp[0].x > 0.0 and sp[1].x < 0.0, "spore and plate attract weakly beyond r_eq")
	var ps: Array = _v05_pair_velocities(ProtoConfig.Kind.PLATE, ProtoConfig.Kind.SPORE, 30.0)
	_check(ps[0].x > 0.0 and ps[1].x < 0.0, "plate and spore attraction is reciprocal")
	var cm: Array = _v05_pair_velocities(ProtoConfig.Kind.CRYSTAL, ProtoConfig.Kind.MOTE, 40.0)
	_check(cm[0].x < 0.0 and cm[1].x > 0.0, "crystal and mote repel even above r_eq (A=0)")
	var pc: Array = _v05_pair_velocities(ProtoConfig.Kind.PLATE, ProtoConfig.Kind.CRYSTAL, 40.0)
	_check(pc[0].x > 0.0 and pc[1].x < 0.0, "plate and crystal attract beyond r_eq")
	var rs: Array = _v05_pair_velocities(ProtoConfig.Kind.ROD, ProtoConfig.Kind.SPORE, 40.0)
	_check(rs[0].x > 0.0 and rs[1].x < 0.0, "rod and spore attract beyond r_eq")
	var eq: Array = _v05_pair_velocities(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, 14.0)
	_check(_near(eq[0].x, 0.0, 0.0001) and _near(eq[1].x, 0.0, 0.0001), "pair at r_eq feels no LJ force")
	var far: Array = _v05_pair_velocities(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.MOTE, 95.0)
	_check(_near(far[0].x, 0.0, 0.0001) and _near(far[1].x, 0.0, 0.0001), "pair beyond effect range feels no LJ force")

func _medium_world() -> ProtoWorld:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.light = 0.0
	w.metabolism_scale = 0.0
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	w.nutrient_diffusion = 0.0
	w.nutrient_regrow_rate = 0.0
	return w


func _test_v05_medium_initialization() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	var total: int = ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	_check(w.medium_mass.size() == total and w.medium_velocity.size() == total, "medium field arrays cover all grid cells")
	_check(w.solid_fraction.size() == total and w.free_volume.size() == total, "medium derived arrays cover all grid cells")
	_check(w.medium_density.size() == total and w.medium_pressure.size() == total, "medium density and pressure arrays cover all grid cells")
	_check(_near(w.medium_drag, ProtoConfig.MEDIUM_DRAG_DEFAULT), "default medium drag matches config")
	_check(_near(w.medium_stiffness, ProtoConfig.MEDIUM_STIFFNESS_DEFAULT), "default medium stiffness matches config")
	_check(_near(w.nutrient_diffusion, ProtoConfig.NUTRIENT_DIFFUSION_DEFAULT), "default nutrient diffusion matches config")
	var expected_mass: float = ProtoConfig.MEDIUM_REST_DENSITY * w.width * w.height
	_check(_near(w.total_medium_mass(), expected_mass, 0.01), "initial medium mass equals rest density times dish area")
	var empty_pos := Vector2(420, 420)
	_check(_near(w.medium_availability_at(empty_pos), 1.0, 0.00001), "empty cell has full availability")
	_check(_near(w.medium_free_fraction_at(empty_pos), 1.0, 0.00001), "empty cell has full free volume")
	_check(_near(w.cell_solid_fraction_at(empty_pos), 0.0, 0.00001), "empty cell has zero solid fraction")
	_check(_near(w.medium_density_at(empty_pos), ProtoConfig.MEDIUM_REST_DENSITY, 0.00001), "empty cell rests at rest density")
	_check(_near(w.medium_pressure_at(empty_pos), 0.0, 0.00001), "empty cell has zero gauge pressure")
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, empty_pos, 0.5, ProtoConfig.State.REST)
	var cell: int = w.cell_index_at(u.pos)
	var phi: float = PI * ProtoConfig.KIND_RADIUS[ProtoConfig.Kind.MOTE] * ProtoConfig.KIND_RADIUS[ProtoConfig.Kind.MOTE] / (w.width * w.height / float(total))
	var expected_rho: float = w.medium_mass[cell] / ((w.width * w.height / float(total)) * (1.0 - phi))
	_check(w.medium_density_at(empty_pos) > ProtoConfig.MEDIUM_REST_DENSITY, "occupied cell compresses the medium above rest density")
	_check(_near(w.cell_solid_fraction_at(empty_pos), phi, 0.00001), "a unit adds its disc area to the cell's solid fraction")
	_check(_near(w.medium_availability_at(empty_pos), 1.0 - phi, 0.00001), "availability is one minus solid fraction")
	_check(_near(w.medium_free_fraction_at(empty_pos), 1.0 - phi, 0.00001), "free fraction mirrors availability")
	_check(_near(w.free_volume[cell], (w.width * w.height / float(total)) * (1.0 - phi), 0.01), "free volume excludes the solid area")
	_check(_near(w.medium_density[cell], expected_rho, 0.0001), "medium density equals mass over free volume")
	_check(_near(w.medium_pressure_at(empty_pos), w.medium_stiffness * (expected_rho / ProtoConfig.MEDIUM_REST_DENSITY - 1.0), 0.0001), "medium pressure follows the stiffness law")
	_check(w.medium_pressure_at(empty_pos) > 0.0, "occupied cell has positive gauge pressure")
	_check(_near(w.total_medium_mass(), expected_mass, 0.01), "spawning a unit does not change total medium mass")


func _test_v05_medium_solid_fraction_and_overlap() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	var pos := Vector2(420, 420)
	for i in 20:
		w.spawn_unit(ProtoConfig.Kind.CRYSTAL, pos + Vector2(0.01 * i, 0.0), 0.5, ProtoConfig.State.SPENT)
	_check(_near(w.cell_solid_fraction_at(pos), ProtoConfig.MEDIUM_MAX_SOLID_FRACTION, 0.00001), "heavy overlap clamps solid fraction at the configured maximum")
	_check(_near(w.medium_availability_at(pos), 1.0 - ProtoConfig.MEDIUM_MAX_SOLID_FRACTION, 0.00001), "clamped solid fraction leaves the minimum availability")
	_check(w.medium_free_fraction_at(pos) >= 0.05 - 0.00001, "free volume never collapses to zero")
	var w2: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	var p1 := Vector2(420, 420)
	var p2 := Vector2(430, 430)
	var u1 = w2.spawn_unit(ProtoConfig.Kind.MOTE, p1, 0.5, ProtoConfig.State.SPENT)
	w2.spawn_unit(ProtoConfig.Kind.MOTE, p2, 0.5, ProtoConfig.State.SPENT)
	var phi: float = PI * ProtoConfig.KIND_RADIUS[ProtoConfig.Kind.MOTE] * ProtoConfig.KIND_RADIUS[ProtoConfig.Kind.MOTE] / (w2.width * w2.height / float(ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS))
	_check(_near(w2.cell_solid_fraction_at(p1), phi * 2.0, 0.00001), "units sharing a cell add their solid fractions")
	_check(_near(w2.medium_availability_at(Vector2(100, 100)), 1.0, 0.00001), "other cells keep full availability")
	w2.remove_units_within(p1, 1.0)
	_check(w2.unit_count() == 1, "removing units near a cell keeps the far unit")
	_check(_near(w2.cell_solid_fraction_at(p2), phi, 0.00001), "solid fraction updates after removal")


func _test_v05_medium_pressure_and_flow() -> void:
	var w: ProtoWorld = _medium_world()
	var pos := Vector2(420, 420)
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, pos, 0.5, ProtoConfig.State.CHARGED)
	u.division_cooldown = 1e9
	var cell: int = w.cell_index_at(pos)
	var left_idx: int = cell - 1
	var right_idx: int = cell + 1
	var mass0: float = w.total_medium_mass()
	var p0: float = w.medium_pressure_at(pos)
	var centre_mass0: float = w.medium_mass[cell]
	var left_mass0: float = w.medium_mass[cell - 2]
	var right_mass0: float = w.medium_mass[cell + 2]
	w.step()
	_check(w.medium_velocity[left_idx].x < 0.0, "medium flows away from the high-pressure cell on the left")
	_check(w.medium_velocity[right_idx].x > 0.0, "medium flows away from the high-pressure cell on the right")
	_check(_near(w.total_medium_mass(), mass0, 0.01), "medium advection conserves total mass")
	_check(w.medium_mass[cell] < centre_mass0, "advection pushes medium mass out of the occupied cell")
	_check(w.medium_mass[cell - 2] > left_mass0 and w.medium_mass[cell + 2] > right_mass0, "advection carries medium mass outward into nearby cells")
	for i in 60:
		w.step()
	var p1: float = w.medium_pressure_at(pos)
	_check(p1 >= 0.0 and p1 < p0, "pressure relaxes as the medium flows out")
	_check(_near(w.total_medium_mass(), mass0, 0.01), "medium mass stays conserved while pressure relaxes")
	var finite_ok := true
	for v in w.medium_velocity:
		if not is_finite(v.x) or not is_finite(v.y):
			finite_ok = false
	for m in w.medium_mass:
		if not is_finite(m) or m < 0.0:
			finite_ok = false
	_check(finite_ok, "medium mass and velocity stay finite and non-negative")
	_check(w.medium_velocity[left_idx].length() <= ProtoConfig.MEDIUM_MAX_SPEED + 0.001, "medium speed respects its cap")


func _test_v05_medium_drag_scaling() -> void:
	var speeds: Array = []
	for k in [ProtoConfig.Kind.MOTE, ProtoConfig.Kind.CRYSTAL]:
		var w: ProtoWorld = _medium_world()
		w.medium_stiffness = 0.0
		w.medium_drag = 1.0
		var u = w.spawn_unit(k, Vector2(420, 420), 0.75, ProtoConfig.State.CHARGED)
		u.vel = Vector2(50.0, 0.0)
		var expected: float = 50.0 * _drag_damp(w, u)
		w.step()
		_check(_near(u.vel.x, expected, 0.01), "kind %d velocity is damped by density-scaled drag (got %.4f)" % [k, u.vel.x])
		speeds.append(u.vel.x)
	_check(speeds[1] < speeds[0], "a larger solid fraction increases medium density and drag")
	var dry: ProtoWorld = _medium_world()
	dry.medium_stiffness = 0.0
	dry.medium_drag = 0.0
	var d = dry.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(420, 420), 0.75, ProtoConfig.State.CHARGED)
	d.vel = Vector2(50.0, 0.0)
	dry.step()
	_check(_near(d.vel.x, 50.0, 0.01), "zero medium drag leaves velocity unchanged")


func _test_v05_medium_velocity_coupling() -> void:
	var w: ProtoWorld = _medium_world()
	w.medium_drag = 1.0
	var pos := Vector2(420, 420)
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, pos, 0.75, ProtoConfig.State.CHARGED)
	u.division_cooldown = 1e9
	var cell: int = w.cell_index_at(pos)
	w.medium_velocity[cell] = Vector2(60.0, 0.0)
	w.step()
	_check(u.vel.x > 0.0, "a unit gains velocity toward the local medium flow")
	_check(u.pos.x > pos.x, "the medium flow carries the unit downstream")
	_check(u.vel.x < 60.0, "the unit approaches the medium velocity without overshooting it")
	var q: ProtoWorld = _medium_world()
	q.medium_drag = 2.0
	var uq = q.spawn_unit(ProtoConfig.Kind.MOTE, pos, 0.75, ProtoConfig.State.CHARGED)
	uq.division_cooldown = 1e9
	q.medium_velocity[q.cell_index_at(pos)] = Vector2(60.0, 0.0)
	q.step()
	_check(uq.vel.x > u.vel.x, "higher drag couples the unit more strongly to the medium flow")


func _test_v05_medium_advection_and_diffusion() -> void:
	var w: ProtoWorld = _medium_world()
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.5
	w.nutrient.fill(0.0)
	w.free_parts.fill(0.0)
	var src: int = w.cell_index_at(Vector2(420, 420))
	w.set_nutrient_at(Vector2(420, 420), 1.0)
	var right: int = src + 1
	w.step()
	_check(w.nutrient[src] < 1.0, "diffusion lowers a concentrated nutrient cell")
	_check(w.nutrient[right] > 0.0, "diffusion spreads nutrient into a neighbouring cell")
	_check(w.nutrient[right] < w.nutrient[src], "diffusion flows from high to low concentration")
	var in_range := true
	for q in w.nutrient:
		if q < 0.0 or q > 1.0 or not is_finite(q):
			in_range = false
	_check(in_range, "diffused nutrient stays clamped to [0, 1]")
	var dry: ProtoWorld = _medium_world()
	dry.medium_stiffness = 0.0
	dry.nutrient_diffusion = 0.0
	dry.nutrient.fill(0.0)
	dry.free_parts.fill(0.0)
	dry.set_nutrient_at(Vector2(420, 420), 1.0)
	dry.step()
	_check(_near(dry.nutrient[src], 1.0, 0.00001) and _near(dry.nutrient[right], 0.0, 0.00001), "zero diffusion and zero flow leave nutrient untouched")
	# A flow field advects nutrient and medium mass together.
	var fw: ProtoWorld = _medium_world()
	fw.medium_stiffness = 0.0
	fw.nutrient_diffusion = 0.0
	fw.nutrient.fill(0.0)
	fw.free_parts.fill(0.0)
	fw.set_nutrient_at(Vector2(420, 420), 1.0)
	for col in ProtoConfig.ENV_COLS:
		for row in ProtoConfig.ENV_ROWS:
			fw.medium_velocity[row * ProtoConfig.ENV_COLS + col] = Vector2(40.0, 0.0)
	var mass_before: float = fw.total_medium_mass()
	fw.step()
	_check(fw.nutrient[src] < 1.0, "medium flow advects nutrients downstream")
	_check(_near(fw.total_medium_mass(), mass_before, 0.01), "flow advection conserves medium mass")


func _test_v05_medium_availability_limits_absorption() -> void:
	var base: ProtoWorld = _medium_world()
	base.light = 1.0
	base.metabolism_scale = 1.0
	base.medium_stiffness = 0.0
	base.nutrient_use_scale = 0.0
	var bu = base.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.1, ProtoConfig.State.REST)
	base.step()
	var base_gain: float = bu.energy - 6.0
	var crowded: ProtoWorld = _medium_world()
	crowded.light = 1.0
	crowded.metabolism_scale = 1.0
	crowded.medium_stiffness = 0.0
	crowded.nutrient_use_scale = 0.0
	var pos := Vector2(420, 420)
	for i in 20:
		crowded.spawn_unit(ProtoConfig.Kind.CRYSTAL, pos + Vector2(0.01 * i, 0.0), 0.5, ProtoConfig.State.SPENT)
	var cu = crowded.spawn_unit(ProtoConfig.Kind.MOTE, pos, 0.1, ProtoConfig.State.REST)
	_check(_near(crowded.medium_availability_at(pos), 0.05, 0.0001), "crowded cell has minimum availability")
	crowded.step()
	var avail: float = crowded.medium_availability_at(pos)
	var expected: float = 6.0 + (ProtoConfig.ABSORB_REST * avail - ProtoConfig.LEAK_REST) * 60.0 * ProtoConfig.FIXED_DT
	_check(_near(cu.energy, expected, 0.0001), "absorption uses the cell's available nutrient fraction (got %.4f)" % cu.energy)
	_check(cu.energy - 6.0 < base_gain, "crowding reduces net energy gain")


func _test_v05_medium_snapshot_and_reset() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.set_wrap(true)
	w.seed_random(5, 30)
	for i in 5:
		w.step()
	var snap: Array = w.snapshot()
	var meta: Array = snap[snap.size() - 1]
	_check(meta.size() == 62, "snapshot metadata has sixty-two fields")
	_check(meta[11] == w.medium_mass, "snapshot stores a copy of medium mass")
	_check(meta[12] == Array(w.medium_velocity), "snapshot stores medium velocity")
	_check(_near(meta[13], w.medium_drag) and _near(meta[14], w.medium_stiffness) and _near(meta[15], w.nutrient_diffusion), "snapshot stores medium parameters")
	var mass_copy: float = w.medium_mass[0]
	meta[11][0] = 999.0
	_check(_near(w.medium_mass[0], mass_copy), "mutating snapshot medium mass does not affect the world")
	var expected_mass: float = ProtoConfig.MEDIUM_REST_DENSITY * w.width * w.height
	w.clear()
	_check(_near(w.total_medium_mass(), expected_mass, 0.01), "clear resets the medium to rest mass")
	var zero_velocity := true
	for v in w.medium_velocity:
		if v.length_squared() > 0.0:
			zero_velocity = false
	_check(zero_velocity, "clear resets medium velocity to zero")
	_check(_near(w.medium_availability_at(Vector2(420, 420)), 1.0, 0.00001), "clear empties the solid fraction")
	w.paint_nutrient(Vector2(420, 420), 40.0, -0.5)
	w.seed_random(9, 20)
	_check(_near(w.total_medium_mass(), expected_mass, 0.01), "seed_random restores rest medium mass")
	_check(_near(w.medium_availability_at(Vector2(420, 420)), 1.0, 0.00001) or w.unit_count() > 0, "seed_random rebuilds solid fraction from the new units")


func _test_v05_medium_extreme_parameters() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.medium_stiffness = ProtoConfig.MEDIUM_STIFFNESS_MAX
	w.medium_drag = ProtoConfig.MEDIUM_DRAG_MAX
	w.nutrient_diffusion = ProtoConfig.NUTRIENT_DIFFUSION_MAX
	w.light = 1.0
	w.seed_random(77, 80)
	var mass0: float = w.total_medium_mass()
	for i in 120:
		w.step()
	var mass1: float = w.total_medium_mass()
	_check(absf(mass1 - mass0) <= mass0 * 0.001, "extreme medium parameters still conserve total mass")
	var ok := true
	for i in ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS:
		var m: float = w.medium_mass[i]
		var v: Vector2 = w.medium_velocity[i]
		if not is_finite(m) or m < 0.0 or not is_finite(v.x) or not is_finite(v.y):
			ok = false
		if v.length() > ProtoConfig.MEDIUM_MAX_SPEED + 0.01:
			ok = false
		if not is_finite(w.medium_density[i]) or not is_finite(w.medium_pressure[i]) or w.medium_density[i] <= 0.0:
			ok = false
		if w.solid_fraction[i] < 0.0 or w.solid_fraction[i] > ProtoConfig.MEDIUM_MAX_SOLID_FRACTION + 0.0001:
			ok = false
		if w.nutrient[i] < 0.0 or w.nutrient[i] > 1.0 or not is_finite(w.nutrient[i]):
			ok = false
	_check(ok, "extreme parameters keep medium and nutrient fields finite and bounded")
	var units_ok := true
	for u in w.units:
		if not is_finite(u.pos.x) or not is_finite(u.pos.y) or not is_finite(u.vel.x) or not is_finite(u.vel.y):
			units_ok = false
		if u.pos.x < 0.0 or u.pos.x > w.width or u.pos.y < 0.0 or u.pos.y > w.height:
			units_ok = false
		if not is_finite(u.energy) or u.energy < 0.0 or u.energy > u.capacity + 0.001:
			units_ok = false
	_check(units_ok, "extreme parameters keep units finite and in bounds")
	var snap: Array = w.snapshot()
	_check(snap[snap.size() - 1].size() == 62, "extreme world snapshot keeps sixty-two metadata fields")


func _test_v04_exchange_matrix() -> void:
	var pairs: Array = [[ProtoConfig.Kind.ROD, ProtoConfig.Kind.SPORE, 10.0], [ProtoConfig.Kind.PLATE, ProtoConfig.Kind.CRYSTAL, 15.0]]
	for p in pairs:
		var ak: int = p[0]
		var bk: int = p[1]
		var dist: float = p[2]
		var w: ProtoWorld = _nutrient_world(0.0)
		w.force_strength = 0.0
		w.exchange_rate = ProtoConfig.DEFAULT_EXCHANGE_RATE
		w.metabolism_scale = 0.0
		var a = w.spawn_unit(ak, Vector2(600, 400), 0.8, ProtoConfig.State.REST)
		var b = w.spawn_unit(bk, Vector2(600.0 + dist, 400), 0.2, ProtoConfig.State.REST)
		var diff: float = 0.8 - 0.2
		var flow: float = ProtoConfig.DEFAULT_EXCHANGE_RATE * diff * ProtoConfig.FIXED_DT * 0.5 * (a.capacity + b.capacity) * ProtoConfig.EXCHANGE_MATRIX[ak][bk]
		var ea0: float = a.energy
		var eb0: float = b.energy
		w.step()
		_check(_near(a.energy, ea0 - flow, 0.0001) and _near(b.energy, eb0 + flow, 0.0001), "exchange between kinds %d and %d follows the matrix factor" % [ak, bk])


func _test_v04_death_return_scale() -> void:
	for k in ProtoConfig.KIND_COUNT:
		var w: ProtoWorld = _quiet_world()
		w.metabolism_scale = 0.0
		var q0: float = 0.1
		var cell_target: int = w.cell_index_at(Vector2(600, 400))
		w.nutrient.fill(0.0)
		w.nutrient[cell_target] = q0
		var u = w.spawn_unit(k, Vector2(600, 400), 0.5)
		u.age = 1000.0
		var energy0: float = u.energy
		var expected_return: float = energy0 / ProtoConfig.NUTRIENT_ENERGY_PER_CELL * ProtoConfig.DEATH_NUTRIENT_RETURN * ProtoConfig.KIND_DEATH_RETURN_SCALE[k]
		w.step()
		_check(w.unit_count() == 0, "kind %d old unit dies at its lifespan" % k)
		_check(_near(w.nutrient[cell_target], q0 + expected_return, 0.0001), "kind %d death returns nutrient scaled by its return scale" % k)


func _test_v03_determinism() -> void:
	var a: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	a.set_wrap(true)
	a.seed_random(31337, 80)
	for i in 2400:
		a.step()
	var b: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	b.set_wrap(true)
	b.seed_random(31337, 80)
	for i in 2400:
		b.step()
	_check(a.snapshot() == b.snapshot(), "v0.3 lifecycle run is deterministic with identical snapshots")
	_check(a.births == b.births and a.deaths == b.deaths and a.conjugations == b.conjugations, "v0.3 counters are deterministic")
	_check(a.living_lineages == b.living_lineages and a.evolved_count == b.evolved_count and a.dominant_lineage_id == b.dominant_lineage_id, "v0.3 lineage statistics are deterministic")
	var finite_ok: bool = true
	for unit in a.units:
		for g in ProtoConfig.GENE_COUNT:
			if not is_finite(unit.genes[g]):
				finite_ok = false
			if unit.genes[g] < ProtoConfig.GENE_MIN or unit.genes[g] > ProtoConfig.GENE_MAX:
				finite_ok = false
	_check(finite_ok, "all genes stay finite and bounded after 40s")
	_check(a.unit_count() <= ProtoConfig.MAX_UNITS, "population never exceeds the unit cap")

func _sum_parts(parts: PackedFloat32Array, base: int) -> float:
	var total := 0.0
	for k in ProtoConfig.MOLECULE_COUNT:
		total += parts[base + k]
	return total


func _sum_channels(values: PackedFloat32Array) -> float:
	var total := 0.0
	for k in ProtoConfig.MOLECULE_COUNT:
		total += values[k]
	return total


func _test_v06_molecule_fields() -> void:
	var w: ProtoWorld = _quiet_world()
	var cells: int = ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	_check(w.nutrient.size() == cells and w.complex_nutrient.size() == cells, "molecule fields share the nutrient grid size")
	_check(w.free_parts.size() == cells * ProtoConfig.MOLECULE_COUNT and w.complex_parts.size() == cells * ProtoConfig.MOLECULE_COUNT, "monomer part arrays have five channels per cell")
	_check(w.average_complex() == 0.0 and w.total_complex_mass() == 0.0, "complex nutrient starts empty")
	var starts_ok := true
	for cell in cells:
		var base := cell * ProtoConfig.MOLECULE_COUNT
		if not _near(_sum_parts(w.free_parts, base), w.nutrient[cell], 0.0001):
			starts_ok = false
		if not _near(w.free_parts[base], 0.2):
			starts_ok = false
		for k in ProtoConfig.MOLECULE_COUNT:
			if w.complex_parts[base + k] != 0.0:
				starts_ok = false
	_check(starts_ok, "free parts start uniform and sum to the scalar nutrient; complex parts are zero")

	var center := Vector2(220.0, 220.0)
	var cell: int = w.cell_index_at(center)
	var base: int = cell * ProtoConfig.MOLECULE_COUNT
	w.set_nutrient_at(center, 0.5)
	_check(_near(w.nutrient[cell], 0.5) and _near(_sum_parts(w.free_parts, base), 0.5, 0.0001), "setting free nutrient updates total and channel sum")
	_check(_near(w.free_parts[base], 0.1, 0.0001), "setting free nutrient scales existing uniform channels")
	w.set_nutrient_at(center, 2.0)
	_check(_near(w.nutrient[cell], 1.0) and _near(_sum_parts(w.free_parts, base), 1.0, 0.0001), "free nutrient clamps at one")
	w.set_nutrient_at(center, -1.0)
	_check(w.nutrient[cell] == 0.0 and _sum_parts(w.free_parts, base) == 0.0, "free nutrient clamps at zero and zeroes channels")
	w.set_nutrient_at(center, 0.5)
	for k in ProtoConfig.MOLECULE_COUNT:
		w.free_parts[base + k] = 0.0
	w.free_parts[base] = 0.4
	w.free_parts[base + 1] = 0.1
	w.paint_nutrient(center, 40.0, 0.25)
	_check(_near(w.nutrient[cell], 0.75) and _near(w.free_parts[base] / _sum_parts(w.free_parts, base), 0.8, 0.0001), "paint_nutrient scales channels while keeping their ratio")

	w.set_complex_at(center, 0.5, ProtoConfig.Kind.ROD)
	_check(_near(w.complex_nutrient[cell], 0.5) and _near(_sum_parts(w.complex_parts, base), 0.5, 0.0001), "setting complex nutrient updates total and channel sum")
	_check(_near(w.complex_parts[base + ProtoConfig.Kind.ROD], 0.3, 0.0001) and _near(w.complex_parts[base + ProtoConfig.Kind.MOTE], 0.05, 0.0001), "kind profile sets the complex channel composition")
	w.paint_complex(center, 40.0, 0.25, ProtoConfig.Kind.ROD)
	_check(_near(w.complex_nutrient[cell], 0.75) and _near(w.complex_parts[base + ProtoConfig.Kind.ROD], 0.45, 0.0001), "paint_complex adds the kind profile on top of the existing composition")
	w.paint_complex(center, 40.0, 10.0, ProtoConfig.Kind.MOTE)
	_check(_near(w.complex_nutrient[cell], ProtoConfig.COMPLEX_NUTRIENT_MAX) and _near(_sum_parts(w.complex_parts, base), ProtoConfig.COMPLEX_NUTRIENT_MAX, 0.0001), "complex nutrient clamps at its max while channels match")
	w.set_complex_at(center, 0.0)
	w.paint_complex(center, 40.0, 0.25)
	_check(_near(w.complex_parts[base], 0.05, 0.0001) and _near(w.complex_parts[base + 4], 0.05, 0.0001), "default paint_complex uses a uniform composition")
	var outside: int = w.cell_index_at(Vector2(500.0, 500.0))
	_check(_near(w.complex_nutrient[outside], 0.0), "paint_complex leaves cells outside the radius untouched")


func _test_v06_complex_transport() -> void:
	var w: ProtoWorld = _quiet_world()
	w.nutrient_diffusion = 0.3
	var center := Vector2(540.0, 380.0)
	w.set_nutrient_at(Vector2(220.0, 220.0), 0.8)
	w.set_complex_at(center, 0.7, ProtoConfig.Kind.CRYSTAL)
	w._update_medium_fields()
	w._evolve_nutrients(1.0)
	var cells: int = ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	var sums_ok := true
	for cell in cells:
		var base := cell * ProtoConfig.MOLECULE_COUNT
		if not _near(_sum_parts(w.free_parts, base), w.nutrient[cell], 0.0005):
			sums_ok = false
		if not _near(_sum_parts(w.complex_parts, base), w.complex_nutrient[cell], 0.0005):
			sums_ok = false
	_check(sums_ok, "nutrient transport keeps free and complex channel sums equal to their totals")
	var cell: int = w.cell_index_at(center)
	var neighbor: int = cell + 1
	_check(w.complex_nutrient[neighbor] > 0.0, "diffusion spreads complex molecules into neighbour cells")
	_check(_near(w.complex_parts[neighbor * ProtoConfig.MOLECULE_COUNT + ProtoConfig.Kind.CRYSTAL], w.complex_nutrient[neighbor] * 0.6, 0.0005), "transported complex molecules keep the CRYSTAL-rich composition")
	var total_before := w.total_complex_mass()
	_check(total_before > 0.0, "transported complex field keeps mass")
	w.nutrient_diffusion = 0.0
	w.medium_velocity[cell] = Vector2(120.0, 0.0)
	w._evolve_nutrients(0.5)
	var consistent := true
	for c in cells:
		var base := c * ProtoConfig.MOLECULE_COUNT
		if not _near(_sum_parts(w.complex_parts, base), w.complex_nutrient[c], 0.0005):
			consistent = false
	_check(consistent, "medium flow transport keeps complex channel sums consistent")


func _test_v06_aggregates_and_activity() -> void:
	var w: ProtoWorld = _quiet_world()
	var a = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200.0, 200.0), 0.2, ProtoConfig.State.REST)
	var b = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(214.0, 200.0), 0.2, ProtoConfig.State.REST)
	var c = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(400.0, 200.0), 0.2, ProtoConfig.State.REST)
	w.step()
	_check(a.aggregate_size == 2 and b.aggregate_size == 2 and a.aggregate_key == b.aggregate_key, "units within the link distance form one aggregate")
	_check(c.aggregate_size == 1 and c.aggregate_key != a.aggregate_key, "a distant unit stays a solitary aggregate")
	_check(w.aggregate_count == 1 and w.aggregated_units == 2, "aggregate counters report one aggregate of two units")
	_check(_near(w.aggregate_activity_factor(a), 1.0) and _near(w.aggregate_activity_factor(c), ProtoConfig.SOLITARY_ACTIVITY_FACTOR), "aggregate and solitary activity factors differ")
	_check(_near(w.gut_capacity_of(a), ProtoConfig.GUT_CAPACITY_PER_MASS * a.mass), "aggregate gut capacity uses full mass capacity")
	_check(_near(w.gut_capacity_of(c), ProtoConfig.GUT_CAPACITY_PER_MASS * c.mass * ProtoConfig.SOLITARY_ACTIVITY_FACTOR), "solitary gut capacity is scaled down")

	var w2: ProtoWorld = _quiet_world()
	var n1 = w2.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(500.0, 300.0), 0.2, ProtoConfig.State.REST)
	var n2 = w2.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(518.0, 300.0), 0.2, ProtoConfig.State.REST)
	var n3 = w2.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(500.0, 500.0), 0.2, ProtoConfig.State.REST)
	var n4 = w2.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(517.0, 500.0), 0.2, ProtoConfig.State.REST)
	w2.step()
	_check(n1.aggregate_size == 1 and n2.aggregate_size == 1, "units beyond radius sum times link factor do not aggregate")
	_check(n3.aggregate_size == 2 and n4.aggregate_size == 2, "units just inside the link distance aggregate")
	_check(w2.aggregate_count == 1 and w2.aggregated_units == 2, "only the linked pair is counted as an aggregate")


func _test_v06_complex_metabolism() -> void:
	# Own monomer yields energy; all monomers count toward digestion.
	var w: ProtoWorld = _quiet_world()
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200.0, 200.0), 0.2, ProtoConfig.State.REST)
	u.aggregate_size = 2
	w.set_nutrient_at(u.pos, 0.0)
	w.set_complex_at(u.pos, 0.0)
	u.gut[ProtoConfig.Kind.MOTE] = 0.2
	var before: float = u.energy
	w._update_medium_fields()
	w._apply_complex_metabolism(1.0)
	var digest_rate: float = minf(1.0, ProtoConfig.AGGREGATE_DIGEST_RATE * ProtoConfig.KIND_DIGEST_SCALE[ProtoConfig.Kind.MOTE])
	var digested: float = 0.2 * digest_rate
	var expected_gain: float = digested * ProtoConfig.NUTRIENT_ENERGY_PER_CELL * ProtoConfig.DIGEST_ENERGY_YIELD
	_check(_near(u.gut[ProtoConfig.Kind.MOTE], 0.2 - digested, 0.0005), "own monomer is digested from the gut")
	_check(_near(u.energy - before, expected_gain, 0.001), "own monomer digestion yields configured energy")
	_check(_near(w.digest_total, digested, 0.0005) and _sum_channels(u.waste) == 0.0, "matching monomer creates no waste and counts as digested")
	_check(w.uptake_total == 0.0 and w.excrete_total == 0.0, "no uptake or excretion happens with empty environment pools")

	# Foreign monomer becomes waste, then waste is excreted into free nutrient.
	var w2: ProtoWorld = _quiet_world()
	var u2 = w2.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(260.0, 200.0), 0.2, ProtoConfig.State.REST)
	u2.aggregate_size = 2
	w2.set_complex_at(u2.pos, 0.0)
	w2.set_nutrient_at(u2.pos, 0.0)
	u2.gut[ProtoConfig.Kind.ROD] = 0.2
	var e_before: float = u2.energy
	w2._update_medium_fields()
	w2._apply_complex_metabolism(1.0)
	var foreign_digested: float = 0.2 * minf(1.0, ProtoConfig.AGGREGATE_DIGEST_RATE * ProtoConfig.KIND_DIGEST_SCALE[ProtoConfig.Kind.MOTE])
	_check(_near(u2.energy, e_before, 0.0001), "foreign monomer digestion yields no energy")
	_check(_near(u2.waste[ProtoConfig.Kind.ROD], foreign_digested, 0.0005), "foreign monomer is moved to waste")
	var waste_before: float = u2.waste[ProtoConfig.Kind.ROD]
	u2.gut.fill(0.0)
	w2._apply_complex_metabolism(1.0)
	var excrete_rate: float = minf(1.0, ProtoConfig.AGGREGATE_EXCRETE_RATE * ProtoConfig.KIND_EXCRETE_SCALE[ProtoConfig.Kind.MOTE])
	var excreted: float = waste_before * excrete_rate
	_check(_near(u2.waste[ProtoConfig.Kind.ROD], waste_before - excreted, 0.0005), "excretion removes waste from the unit")
	_check(_near(w2.nutrient[w2.cell_index_at(u2.pos)], excreted, 0.0005), "excretion returns monomer mass to free nutrient")
	var u2base: int = w2.cell_index_at(u2.pos) * ProtoConfig.MOLECULE_COUNT
	_check(_near(w2.free_parts[u2base + ProtoConfig.Kind.ROD], excreted, 0.0005), "excretion credits the matching free monomer channel")
	_check(_near(w2.excrete_total, excreted, 0.0005) and _near(w2.nutrient[w2.cell_index_at(u2.pos)], _sum_parts(w2.free_parts, u2base), 0.0005), "excretion updates totals and channel sums")

	# Uptake: aggregates take up faster and hold more than solitary units.
	var wa: ProtoWorld = _quiet_world()
	var ua = wa.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300.0, 300.0), 0.2, ProtoConfig.State.REST)
	ua.aggregate_size = 2
	wa.set_nutrient_at(ua.pos, 0.0)
	wa.set_complex_at(ua.pos, 0.8, ProtoConfig.Kind.MOTE)
	wa._update_medium_fields()
	wa._apply_complex_metabolism(1.0)
	var wb: ProtoWorld = _quiet_world()
	var ub = wb.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300.0, 300.0), 0.2, ProtoConfig.State.REST)
	ub.aggregate_size = 1
	wb.set_nutrient_at(ub.pos, 0.0)
	wb.set_complex_at(ub.pos, 0.8, ProtoConfig.Kind.MOTE)
	wb._update_medium_fields()
	wb._apply_complex_metabolism(1.0)
	var gut_a: float = _sum_channels(ua.gut)
	var gut_b: float = _sum_channels(ub.gut)
	_check(wa.uptake_total > 0.0 and wb.uptake_total > 0.0, "units take up dissolved complex molecules")
	_check(wa.uptake_total > wb.uptake_total and gut_a > gut_b, "aggregate uptake and gut content exceed solitary uptake")
	_check(gut_a <= wa.gut_capacity_of(ua) + 0.0005 and gut_b <= wb.gut_capacity_of(ub) + 0.0005, "gut content never exceeds gut capacity")
	var ca: int = wa.cell_index_at(ua.pos)
	var cba: int = ca * ProtoConfig.MOLECULE_COUNT
	_check(_near(wa.complex_nutrient[ca], 0.8 - wa.uptake_total, 0.0005) and _near(_sum_parts(wa.complex_parts, cba), wa.complex_nutrient[ca], 0.0005), "uptake subtracts complex mass and keeps channel totals consistent")
	_check(_near(wa.complex_parts[cba + ProtoConfig.Kind.MOTE] / wa.complex_nutrient[ca], 0.6, 0.001), "uptake removes channels in proportion to composition")

	# Gut capacity caps uptake even with an over-full gut.
	var wc: ProtoWorld = _quiet_world()
	var uc = wc.spawn_unit(ProtoConfig.Kind.ROD, Vector2(300.0, 300.0), 0.2, ProtoConfig.State.REST)
	uc.aggregate_size = 2
	for k in ProtoConfig.MOLECULE_COUNT:
		uc.gut[k] = 0.2
	wc.set_complex_at(uc.pos, 0.8, ProtoConfig.Kind.ROD)
	wc._update_medium_fields()
	wc._apply_complex_metabolism(1.0)
	_check(_sum_channels(uc.gut) <= wc.gut_capacity_of(uc) + 0.0005, "over-full gut is capped by gut capacity after metabolism")


func _test_v06_lifecycle_parts() -> void:
	# Death returns gut as complex molecules, waste and energy as free nutrient.
	var w: ProtoWorld = _quiet_world()
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300.0, 300.0), 0.2, ProtoConfig.State.REST)
	var cell: int = w.cell_index_at(u.pos)
	var base: int = cell * ProtoConfig.MOLECULE_COUNT
	w.set_nutrient_at(u.pos, 0.0)
	w.set_complex_at(u.pos, 0.0)
	u.gut[ProtoConfig.Kind.MOTE] = 0.1
	u.gut[ProtoConfig.Kind.SPORE] = 0.05
	u.waste[ProtoConfig.Kind.ROD] = 0.04
	var returned_energy: float = u.energy / ProtoConfig.NUTRIENT_ENERGY_PER_CELL * ProtoConfig.DEATH_NUTRIENT_RETURN * u.death_return_scale
	u.age = 9999.0
	var dead: Array = [false]
	w._apply_senescence(ProtoConfig.FIXED_DT, dead)
	_check(dead[0] == true and w.deaths == 1, "aged unit is marked dead")
	_check(_near(w.complex_nutrient[cell], 0.15, 0.0005), "gut returns to the complex nutrient field on death")
	_check(_near(w.complex_parts[base + ProtoConfig.Kind.MOTE], 0.1, 0.0005) and _near(w.complex_parts[base + ProtoConfig.Kind.SPORE], 0.05, 0.0005), "gut channels return with their composition")
	_check(_near(w.nutrient[cell], returned_energy + 0.04, 0.0005), "energy and waste return to free nutrient on death")
	_check(_near(w.free_parts[base + ProtoConfig.Kind.ROD], 0.04 + returned_energy / 5.0, 0.0005) and _near(w.free_parts[base + ProtoConfig.Kind.MOTE], returned_energy / 5.0, 0.0005), "waste credits its own channel while energy returns uniformly")

	# Conjugation keeps each cell's own gut and waste intact.
	var wf: ProtoWorld = _quiet_world()
	wf.rng.seed = 11
	var a = wf.spawn_unit(ProtoConfig.Kind.ROD, Vector2(300.0, 300.0), 0.35, ProtoConfig.State.CHARGED)
	var b = wf.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(306.0, 300.0), 0.35, ProtoConfig.State.CHARGED)
	a.age = 6.0
	b.age = 6.0
	wf.set_complex_at(a.pos, 0.0)
	a.gut[0] = 0.05
	a.gut[1] = 0.02
	b.gut[0] = 0.03
	b.gut[1] = 0.01
	a.waste[2] = 0.02
	b.waste[2] = 0.03
	var ea: float = a.energy
	var eb: float = b.energy
	var dead_f: Array = [false, false]
	var conj_f: Array = [false, false]
	wf._apply_conjugations([[0, 1]], dead_f, conj_f)
	_check(dead_f[0] == false and dead_f[1] == false and conj_f[0] == true and conj_f[1] == true and wf.conjugations == 1, "conjugation keeps both units alive and marks both")
	_check(_near(a.gut[0], 0.05, 0.0005) and _near(a.gut[1], 0.02, 0.0005) and _near(b.gut[0], 0.03, 0.0005) and _near(b.gut[1], 0.01, 0.0005), "conjugation leaves each gut unchanged")
	_check(_near(a.waste[2], 0.02, 0.0005) and _near(b.waste[2], 0.03, 0.0005), "conjugation leaves each waste unchanged")
	_check(_near(a.energy, ea, 0.0001) and _near(b.energy, eb, 0.0001), "conjugation leaves both energies unchanged")
	_check(wf.complex_nutrient[wf.cell_index_at(a.pos)] == 0.0, "conjugation adds nothing to the environment")

	# Division splits gut and waste evenly between parent and child.
	var wd: ProtoWorld = _quiet_world()
	wd.rng.seed = 1234
	var parent = wd.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300.0, 300.0), 0.95, ProtoConfig.State.CHARGED)
	parent.age = 7.0
	parent.division_cooldown = 0.0
	parent.gut[0] = 0.08
	parent.gut[2] = 0.04
	parent.waste[1] = 0.06
	parent.waste[4] = 0.02
	wd._apply_divisions()
	_check(wd.unit_count() == 2 and wd.births == 1, "direct division spawns one child")
	var child = wd.units[1]
	_check(_near(parent.gut[0], 0.04, 0.0005) and _near(child.gut[0], 0.04, 0.0005) and _near(parent.gut[2], 0.02, 0.0005) and _near(child.gut[2], 0.02, 0.0005), "division splits gut channels evenly")
	_check(_near(parent.waste[1], 0.03, 0.0005) and _near(child.waste[1], 0.03, 0.0005) and _near(parent.waste[4], 0.01, 0.0005) and _near(child.waste[4], 0.01, 0.0005), "division splits waste channels evenly")


func _test_v06_snapshot_and_reset() -> void:
	var w: ProtoWorld = _quiet_world()
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300.0, 300.0), 0.4, ProtoConfig.State.REST)
	u.gut[0] = 0.12
	u.waste[2] = 0.07
	w.uptake_total = 1.25
	w.digest_total = 2.5
	w.excrete_total = 0.75
	w._recount()
	var snap: Array = w.snapshot()
	var entry: Array = snap[0]
	var meta: Array = snap[snap.size() - 1]
	_check(entry.size() == 27, "unit snapshot entry has twenty-seven fields")
	_check(meta.size() == 62, "snapshot metadata has sixty-two fields")
	_check(typeof(entry[20]) == TYPE_ARRAY and entry[20].size() == ProtoConfig.MOLECULE_COUNT and _near(float(entry[20][0]), 0.12), "snapshot stores a copy of gut channels")
	_check(typeof(entry[21]) == TYPE_ARRAY and entry[21].size() == ProtoConfig.MOLECULE_COUNT and _near(float(entry[21][2]), 0.07), "snapshot stores a copy of waste channels")
	_check(int(entry[22]) == u.aggregate_size, "snapshot stores aggregate size")
	entry[20][0] = 9.0
	_check(_near(u.gut[0], 0.12), "mutating the snapshot does not mutate unit gut")
	_check(meta[16] == w.complex_nutrient and meta[17] == w.free_parts and meta[18] == w.complex_parts, "snapshot metadata includes complex fields and channels")
	_check(_near(float(meta[19]), 1.25) and _near(float(meta[20]), 2.5) and _near(float(meta[21]), 0.75), "snapshot metadata includes metabolism totals")
	_check(int(meta[22]) == w.aggregate_count and int(meta[23]) == w.aggregated_units, "snapshot metadata includes aggregate counters")

	var t: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	t.medium_stiffness = 0.0
	t.nutrient_diffusion = 0.0
	t.seed_random(4321, 12)
	var cells: int = ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	var seed_ok := true
	for cell in cells:
		var base := cell * ProtoConfig.MOLECULE_COUNT
		if not _near(t.complex_nutrient[cell], ProtoConfig.COMPLEX_INITIAL_RANDOM, 0.0001):
			seed_ok = false
		if not _near(_sum_parts(t.complex_parts, base), t.complex_nutrient[cell], 0.0005):
			seed_ok = false
		if not _near(t.complex_parts[base], ProtoConfig.COMPLEX_INITIAL_RANDOM / 5.0, 0.0001):
			seed_ok = false
		if not _near(_sum_parts(t.free_parts, base), t.nutrient[cell], 0.0005):
			seed_ok = false
	_check(seed_ok, "seed_random fills complex molecules uniformly and keeps free channel totals")
	_check(t.uptake_total == 0.0 and t.digest_total == 0.0 and t.excrete_total == 0.0 and t.aggregate_count == 0 and t.aggregated_units == 0, "seed_random resets complex metabolism and aggregate stats")
	var t2: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	t2.medium_stiffness = 0.0
	t2.nutrient_diffusion = 0.0
	t2.seed_random(4321, 12)
	_check(t.snapshot() == t2.snapshot(), "seeded complex nutrient fields are deterministic")
	t.clear()
	_check(t.total_complex_mass() == 0.0 and t.average_complex() == 0.0, "clear empties complex molecules")
	var cleared_ok := true
	for i in t.complex_parts.size():
		if t.complex_parts[i] != 0.0:
			cleared_ok = false
	for cell in cells:
		var base := cell * ProtoConfig.MOLECULE_COUNT
		if not _near(_sum_parts(t.free_parts, base), t.nutrient[cell], 0.0001):
			cleared_ok = false
	_check(cleared_ok, "clear zeroes complex channels and keeps free channels consistent")
	_check(t.uptake_total == 0.0 and t.digest_total == 0.0 and t.excrete_total == 0.0 and t.aggregate_count == 0 and t.aggregated_units == 0, "clear resets complex metabolism and aggregate stats")


func _set_membrane_cell(w: ProtoWorld, col: int, row: int, value: int) -> void:
	w.painted_membrane_inside[row * ProtoConfig.ENV_COLS + col] = value


func _test_v07_membrane_mask_and_compartments() -> void:
	var w: ProtoWorld = _quiet_world()
	var cells: int = ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	_check(w.membrane_inside.size() == cells and w.membrane_cell_count == 0, "v0.7 world starts with an empty membrane mask")
	_check(_near(w.membrane_permeability, ProtoConfig.MEMBRANE_PERMEABILITY_DEFAULT) and _near(w.membrane_permeability, 0.25), "v0.7 default membrane permeability is 0.25")
	_check(w.compartment_count == 0 and w.enclosed_units == 0, "v0.7 starts with no compartments or enclosed units")

	var center := Vector2(200.0, 200.0)
	var changed: int = w.paint_membrane(center, 100.0, true)
	_check(changed > 0 and w.membrane_cell_count == changed, "painting a membrane brush marks cells and updates the count")
	_check(w.inside_membrane_at(center) and w.membrane_at(center), "a painted brush centre is inside the membrane")
	_check(w.compartment_count == 1, "one painted membrane blob is one compartment")
	var erased: int = w.paint_membrane(center, 100.0, false)
	_check(erased == changed and w.membrane_cell_count == 0 and w.compartment_count == 0, "erasing the same brush removes every membrane cell")
	_check(not w.inside_membrane_at(center), "an erased brush centre is outside the membrane")

	# Diagonal cells do not touch; a bridge cell connects two regions.
	_set_membrane_cell(w, 5, 5, 1)
	_set_membrane_cell(w, 6, 6, 1)
	w._refresh_membranes()
	_check(w.membrane_cell_count == 2 and w.compartment_count == 2, "diagonal membrane cells are separate compartments")
	_set_membrane_cell(w, 6, 5, 1)
	w._refresh_membranes()
	_check(w.membrane_cell_count == 3 and w.compartment_count == 1, "an orthogonally adjacent cell merges compartments")
	_set_membrane_cell(w, 5, 6, 1)
	w._refresh_membranes()
	_check(w.compartment_count == 1, "a filled 2x2 block stays one compartment")

	# Wrap-aware compartment connectivity across the seam.
	w.reset_membranes()
	_set_membrane_cell(w, 0, 7, 1)
	_set_membrane_cell(w, ProtoConfig.ENV_COLS - 1, 7, 1)
	w._refresh_membranes()
	_check(w.compartment_count == 2, "seam membrane cells are separate without wrap")
	w.set_wrap(true)
	_check(w.compartment_count == 1, "set_wrap joins seam membrane cells into one compartment")
	w.set_wrap(false)
	_check(w.compartment_count == 2, "disabling wrap splits the seam cells again")

	# Paint respects wrap distance near the seam.
	w.set_wrap(true)
	w.reset_membranes()
	w.paint_membrane(Vector2(2.0, 100.0), 100.0, true)
	_check(w.inside_membrane_at(Vector2(1278.0, 100.0)), "wrap-aware membrane painting reaches across the seam")
	w.set_wrap(false)
	w.reset_membranes()


func _test_v07_membrane_nutrient_transport() -> void:
	# Diffusion across the membrane scales with permeability; interior/exterior
	# cells that do not touch the membrane still exchange normally.
	for perm in [0.0, 0.25, 1.0]:
		var w: ProtoWorld = _quiet_world()
		w.nutrient_diffusion = 0.5
		w.membrane_permeability = perm
		var cols := ProtoConfig.ENV_COLS
		var inside_col := 8
		var inside_row := 6
		_set_membrane_cell(w, inside_col, inside_row, 1)
		w._refresh_membranes()
		w.nutrient.fill(0.0)
		w.free_parts.fill(0.0)
		var cell := inside_row * cols + inside_col
		var pos := Vector2((inside_col + 0.5) * 40.0, (inside_row + 0.5) * 40.0)
		w.set_nutrient_at(pos, 1.0)
		w._evolve_nutrients(0.5)
		var inside_val: float = w.nutrient[cell]
		var right_val: float = w.nutrient[inside_row * cols + inside_col + 1]
		if perm == 0.0:
			_check(_near(inside_val, 1.0, 0.0001) and _near(right_val, 0.0, 0.0001), "zero permeability blocks all diffusive nutrient exchange across the wall")
		elif perm == 1.0:
			var open_world: ProtoWorld = _quiet_world()
			open_world.nutrient_diffusion = 0.5
			open_world.nutrient.fill(0.0)
			open_world.free_parts.fill(0.0)
			open_world.set_nutrient_at(pos, 1.0)
			open_world._evolve_nutrients(0.5)
			_check(_near(inside_val, open_world.nutrient[cell], 0.0001) and _near(right_val, open_world.nutrient[cell + 1], 0.0001), "permeability 1 diffuses across the wall like open neighbour cells")
		else:
			_check(inside_val < 1.0 and right_val > 0.0 and right_val < 0.25, "partial permeability slows diffusion across the wall")

	# Advection by medium flow must not carry nutrient across a wall.
	var wa: ProtoWorld = _quiet_world()
	_set_membrane_cell(wa, 6, 6, 1)
	wa._refresh_membranes()
	wa.nutrient.fill(0.0)
	wa.free_parts.fill(0.0)
	var c0 := 6 * ProtoConfig.ENV_COLS + 6
	var pa := Vector2(6.5 * 40.0, 6.5 * 40.0)
	wa.set_nutrient_at(pa, 1.0)
	wa.medium_velocity[c0] = Vector2(100.0, 0.0)
	wa._evolve_nutrients(0.5)
	_check(_near(wa.nutrient[c0], 1.0, 0.0001) and _near(wa.nutrient[c0 + 1], 0.0, 0.0001), "medium flow cannot advect nutrient through a zero-permeability-advection wall")

	# Complex monomer channels obey the same wall.
	var wc: ProtoWorld = _quiet_world()
	wc.nutrient_diffusion = 0.5
	_set_membrane_cell(wc, 8, 6, 1)
	wc._refresh_membranes()
	wc.nutrient.fill(0.0)
	wc.free_parts.fill(0.0)
	wc.complex_nutrient.fill(0.0)
	wc.complex_parts.fill(0.0)
	var pc := Vector2(8.5 * 40.0, 6.5 * 40.0)
	wc.set_complex_at(pc, 0.8, ProtoConfig.Kind.SPORE)
	wc._evolve_nutrients(0.5)
	var cc := 6 * ProtoConfig.ENV_COLS + 8
	var cbase := cc * ProtoConfig.MOLECULE_COUNT
	_check(wc.complex_nutrient[cc] < 0.8 and wc.complex_nutrient[cc + 1] > 0.0, "complex molecule diffusion crosses the membrane with default permeability")
	wc.membrane_permeability = 0.0
	wc.complex_parts.fill(0.0)
	wc.complex_nutrient.fill(0.0)
	wc.set_complex_at(pc, 0.8, ProtoConfig.Kind.SPORE)
	wc._evolve_nutrients(0.5)
	_check(_near(wc.complex_nutrient[cc], 0.8, 0.0001) and _near(wc.complex_nutrient[cc + 1], 0.0, 0.0001), "zero-permeability membrane isolates complex nutrient channels")
	_check(wc.complex_parts[cbase + ProtoConfig.Kind.SPORE] > 0.0, "isolated complex channels keep their monomer composition")


func _test_v07_membrane_medium_flow_and_collision() -> void:
	# Medium mass advection is blocked across the membrane even though the
	# medium velocity field is non-zero on one side.
	var w: ProtoWorld = _quiet_world()
	_set_membrane_cell(w, 8, 8, 1)
	w._refresh_membranes()
	w.medium_mass.fill(1.0)
	var c := 8 * ProtoConfig.ENV_COLS + 8
	w.medium_mass[c] = 2.0
	w.medium_mass[c + 1] = 0.5
	w.medium_velocity.fill(Vector2.ZERO)
	w.medium_velocity[c] = Vector2(80.0, 0.0)
	w._evolve_medium(0.1)
	_check(_near(w.medium_mass[c], 2.0, 0.0005) and _near(w.medium_mass[c + 1], 0.5, 0.0005), "medium mass does not cross a membrane wall")
	_check(w.medium_velocity[c + 1].x == 0.0 and w.medium_velocity[c].x > 0.0, "viscosity does not mix velocity across the wall")

	# Pressure gradient ignores neighbours on the other side of a wall.
	var wp: ProtoWorld = _quiet_world()
	_set_membrane_cell(wp, 8, 8, 1)
	wp._refresh_membranes()
	wp.medium_stiffness = 120.0
	wp.medium_pressure.fill(1.0)
	wp.medium_pressure[c] = 1.0
	wp.medium_pressure[c + 1] = 0.0
	wp.medium_density.fill(ProtoConfig.MEDIUM_REST_DENSITY)
	wp._compute_pressure_accel()
	_check(_near(wp._pressure_accel[c].x, 0.0, 0.0001), "pressure gradient does not push across a membrane wall")
	_check(wp._pressure_accel[c + 1].x < 0.0, "outside cells still see pressure gradients among themselves")

	# Unit collision: slide along a wall, bounce on the blocked axis.
	var wc: ProtoWorld = _quiet_world()
	_set_membrane_cell(wc, 5, 5, 1)
	wc._refresh_membranes()
	var u = wc.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(236.0, 220.0), 0.5, ProtoConfig.State.REST)
	u.vel = Vector2(500.0, 100.0)
	var dt := 0.016
	var old_pos: Vector2 = u.pos
	u.pos = old_pos + u.vel * dt
	wc._apply_membrane_collision(u, old_pos, dt)
	_check(wc.inside_membrane_at(u.pos), "a unit crossing a membrane wall is kept on its original side")
	_check(u.pos.x == old_pos.x and u.vel.x < 0.0, "blocked axis is clamped to the pre-step position and bounces")
	_check(u.pos.y > old_pos.y and u.vel.y > 0.0, "tangential axis keeps sliding along the membrane wall")

	# Crossing from outside into the membrane is also blocked.
	var wo: ProtoWorld = _quiet_world()
	_set_membrane_cell(wo, 5, 5, 1)
	wo._refresh_membranes()
	var v = wo.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(244.0, 220.0), 0.5, ProtoConfig.State.REST)
	v.vel = Vector2(-500.0, 0.0)
	var old_o: Vector2 = v.pos
	v.pos = old_o + v.vel * dt
	wo._apply_membrane_collision(v, old_o, dt)
	_check(not wo.inside_membrane_at(v.pos) and v.vel.x > 0.0, "a unit outside cannot enter a membrane cell across the wall")


func _test_v07_membrane_stats_and_snapshot() -> void:
	var w: ProtoWorld = _quiet_world()
	_set_membrane_cell(w, 4, 4, 1)
	_set_membrane_cell(w, 4, 5, 1)
	w._refresh_membranes()
	var inside_pos := Vector2(4.5 * 40.0, 4.5 * 40.0)
	var outside_pos := Vector2(10.5 * 40.0, 10.5 * 40.0)
	w.spawn_unit(ProtoConfig.Kind.MOTE, inside_pos, 0.2, ProtoConfig.State.REST)
	w.spawn_unit(ProtoConfig.Kind.MOTE, outside_pos, 0.2, ProtoConfig.State.REST)
	w._recount()
	_check(w.membrane_cell_count == 2 and w.compartment_count == 1, "membrane statistics count cells and compartments")
	_check(w.enclosed_units == 1, "enclosed_units counts only units inside the membrane mask")

	var snap: Array = w.snapshot()
	var meta: Array = snap[snap.size() - 1]
	_check(snap[0].size() == 27, "membrane snapshot keeps unit entries at twenty-seven fields")
	_check(meta.size() == 62, "membrane snapshot metadata has sixty-two fields")
	_check(meta[24] == w.membrane_inside and _near(float(meta[25]), w.membrane_permeability) and int(meta[26]) == 1 and int(meta[27]) == 1 and int(meta[28]) == 2, "snapshot metadata includes membrane mask, permeability, compartments, enclosed units and cell count")
	_check(_near(float(meta[29]), w.taxis_strength), "snapshot metadata includes taxis strength")

	var w2: ProtoWorld = _quiet_world()
	_set_membrane_cell(w2, 4, 4, 1)
	_set_membrane_cell(w2, 4, 5, 1)
	w2._refresh_membranes()
	w2.spawn_unit(ProtoConfig.Kind.MOTE, inside_pos, 0.2, ProtoConfig.State.REST)
	w2.spawn_unit(ProtoConfig.Kind.MOTE, outside_pos, 0.2, ProtoConfig.State.REST)
	w2._recount()
	w2.membrane_permeability = w.membrane_permeability
	_check(w.snapshot() == w2.snapshot(), "identical membrane worlds produce identical snapshots")
	meta[26] = 99
	meta[24][0] = 1
	_check(w.compartment_count == 1, "mutating snapshot metadata does not mutate world counters")

	w.clear()
	_check(w.membrane_cell_count == 0 and w.compartment_count == 0 and w.enclosed_units == 0, "clear removes all membrane cells and statistics")
	_set_membrane_cell(w, 4, 4, 1)
	w._refresh_membranes()
	w.seed_random(1234, 3)
	_check(w.membrane_cell_count == 0 and w.compartment_count == 0 and w.enclosed_units == 0, "seed_random resets membrane cells and statistics")
	_check(w.inside_membrane_at(Vector2(100.0, 100.0)) == false, "empty membrane mask reports outside everywhere")

	# Membrane worlds remain deterministic across full steps.
	var d1: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	var d2: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	d1.seed_random(777, 8)
	d2.seed_random(777, 8)
	d1.paint_membrane(Vector2(600.0, 400.0), 100.0, true)
	d2.paint_membrane(Vector2(600.0, 400.0), 100.0, true)
	for i in 3:
		d1.step()
		d2.step()
	_check(d1.snapshot() == d2.snapshot(), "seeded membrane worlds stay deterministic across steps")
	_check(d1.membrane_cell_count > 0 and d1.compartment_count >= 1, "painted membrane survives stepping")


func _test_v06_full_step_metabolism() -> void:
	var w: ProtoWorld = _quiet_world()
	var a = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200.0, 200.0), 0.2, ProtoConfig.State.REST)
	var b = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(214.0, 200.0), 0.2, ProtoConfig.State.REST)
	var cell: int = w.cell_index_at(Vector2(207.0, 200.0))
	w.set_nutrient_at(Vector2(207.0, 200.0), 0.0)
	w.set_complex_at(Vector2(207.0, 200.0), 0.6, ProtoConfig.Kind.MOTE)
	var e_a: float = a.energy
	var e_b: float = b.energy
	w.step()
	_check(w.aggregate_count == 1 and w.aggregated_units == 2 and a.aggregate_size == 2 and b.aggregate_size == 2, "full step detects the aggregate before metabolism")
	_check(w.uptake_total > 0.0 and w.digest_total > 0.0, "full step runs uptake and digestion")
	_check(a.energy > e_a and b.energy > e_b, "digested own monomers raise unit energy in a full step")
	_check(_near(w.complex_nutrient[cell], 0.6 - w.uptake_total, 0.001), "full-step uptake matches the drop in complex nutrient")
	_check(_sum_channels(a.waste) >= 0.0 and _sum_channels(a.waste) <= w.aggregate_activity_factor(a) * 10.0, "full-step waste stays within bounds")
	_check(_sum_channels(a.gut) <= w.gut_capacity_of(a) + 0.0005 and _sum_channels(b.gut) <= w.gut_capacity_of(b) + 0.0005, "full-step gut stays within capacity")
	var cells: int = ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS
	var consistent := true
	for c in cells:
		var base := c * ProtoConfig.MOLECULE_COUNT
		if not _near(_sum_parts(w.free_parts, base), w.nutrient[c], 0.0005):
			consistent = false
		if not _near(_sum_parts(w.complex_parts, base), w.complex_nutrient[c], 0.0005):
			consistent = false
	_check(consistent, "full step keeps free and complex channel sums consistent")


func _test_v071_rotation() -> void:
	var w: ProtoWorld = _quiet_world()
	var dt: float = ProtoConfig.FIXED_DT
	var rho: float = w.medium_density_at(Vector2(600.0, 400.0)) / ProtoConfig.MEDIUM_REST_DENSITY

	# Inertia and angular integration for every non-rod kind.
	for kind in ProtoConfig.KIND_COUNT:
		var initial_spin := 0.0 if kind == ProtoConfig.Kind.ROD else 1.0
		var probe = w.spawn_unit(kind, Vector2(100.0 + float(kind) * 180.0, 100.0), 0.5, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), initial_spin)
		_check(_near(probe.inertia, 0.5 * probe.mass * probe.radius * probe.radius, 0.0001), "kind %d caches disc inertia" % kind)
		if kind != ProtoConfig.Kind.ROD:
			var expected_spin: float = 1.0 * exp(-ProtoConfig.ANGULAR_DRAG_SCALE * w.medium_drag * rho * dt)
			w.step()
			_check(_near(probe.ang_vel, expected_spin, 0.001), "non-rod kind %d integrates angular velocity" % kind)
			_check(_near(probe.heading, wrapf(expected_spin * dt, -PI, PI), 0.001), "non-rod kind %d turns its heading by ang_vel*dt" % kind)
			_check(absf(probe.heading) > 0.001, "non-rod kind %d visibly rotates" % kind)
		else:
			w.step()
			_check(probe.ang_vel == 0.0, "resting rod with zero spin keeps zero ang_vel")
			_check(probe.heading == 0.0, "resting rod with zero spin keeps heading")

	# Angular speed cap is scaled per kind.
	var cap_world: ProtoWorld = _quiet_world()
	var fast_mote = cap_world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200.0, 200.0), 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 99.0)
	var fast_crystal = cap_world.spawn_unit(ProtoConfig.Kind.CRYSTAL, Vector2(400.0, 200.0), 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 99.0)
	cap_world.step()
	_check(_near(fast_mote.ang_vel, ProtoConfig.MAX_ANGULAR_SPEED * ProtoConfig.KIND_SPIN_SCALE[ProtoConfig.Kind.MOTE], 0.001), "mote angular speed is capped")
	_check(_near(fast_crystal.ang_vel, ProtoConfig.MAX_ANGULAR_SPEED * ProtoConfig.KIND_SPIN_SCALE[ProtoConfig.Kind.CRYSTAL], 0.001), "crystal angular speed uses its kind scale cap")

	# Medium drag controls angular damping; zero drag preserves the spin.
	var no_drag: ProtoWorld = _quiet_world()
	no_drag.medium_drag = 0.0
	var free_spinner = no_drag.spawn_unit(ProtoConfig.Kind.SPORE, Vector2(400.0, 400.0), 0.2, ProtoConfig.State.REST, 0.25, PackedFloat32Array(), 2.0)
	no_drag.step()
	_check(_near(free_spinner.ang_vel, 2.0, 0.0001), "zero medium drag preserves angular velocity")
	_check(_near(free_spinner.heading, wrapf(0.25 + 2.0 * dt, -PI, PI), 0.001), "zero drag integrates heading directly")
	var heavy_drag: ProtoWorld = _quiet_world()
	heavy_drag.medium_drag = 2.0
	var damped_spinner = heavy_drag.spawn_unit(ProtoConfig.Kind.SPORE, Vector2(400.0, 400.0), 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 2.0)
	heavy_drag.step()
	_check(damped_spinner.ang_vel < free_spinner.ang_vel and damped_spinner.ang_vel > 0.0, "higher medium drag damps spin faster")

	# Heading wraps across -PI/+PI for a freely spinning unit.
	var wrap_world: ProtoWorld = _quiet_world()
	var wrapper = wrap_world.spawn_unit(ProtoConfig.Kind.SPORE, Vector2(400.0, 400.0), 0.2, ProtoConfig.State.REST, PI - 0.01, PackedFloat32Array(), 5.0)
	wrap_world.step()
	_check(wrapper.heading >= -PI and wrapper.heading < PI, "heading stays wrapped inside [-PI, PI]")
	var wrap_expected: float = wrapf(PI - 0.01 + 5.0 * exp(-ProtoConfig.ANGULAR_DRAG_SCALE * wrap_world.medium_drag * rho * dt) * dt, -PI, PI)
	_check(_near(wrapper.heading, wrap_expected, 0.001), "heading wraps by ang_vel*dt across the seam")

	# Rod keeps its velocity-facing steering; only non-rods free-spin.
	var rod_world: ProtoWorld = _quiet_world()
	var rod = rod_world.spawn_unit(ProtoConfig.Kind.ROD, Vector2(400.0, 400.0), 0.5, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 2.0)
	rod.vel = Vector2(0.0, 100.0)
	rod_world.step()
	var rod_expected: float = lerp_angle(0.0, PI / 2.0, 1.0 - exp(-ProtoConfig.HEADING_TURN_RATE * dt))
	_check(_near(rod.heading, rod_expected, 0.001), "moving rod still turns toward velocity")
	_check(rod.ang_vel == 0.0, "moving rod clears residual ang_vel while steering")

	# Tangential contact slip induces spin on both contacting bodies.
	var slip_world: ProtoWorld = _quiet_world()
	var sa = slip_world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300.0, 400.0), 0.2, ProtoConfig.State.REST)
	var sb = slip_world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(311.0, 400.0), 0.2, ProtoConfig.State.REST)
	sa.vel = Vector2(0.0, 50.0)
	sb.vel = Vector2(0.0, -50.0)
	slip_world.step()
	_check(sa.ang_vel < 0.0 and sb.ang_vel < 0.0, "tangential contact slip induces spin on both units")

	# A spinning unit transfers spin to a touching, non-spinning unit.
	var spin_world: ProtoWorld = _quiet_world()
	var s1 = spin_world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(600.0, 400.0), 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 1.0)
	var s2 = spin_world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(611.0, 400.0), 0.2, ProtoConfig.State.REST)
	spin_world.step()
	_check(s1.ang_vel > 0.0 and s1.ang_vel < 1.0, "spinning unit loses part of its angular velocity in contact")
	_check(s2.ang_vel < 0.0, "touching unit gains opposite-signed angular velocity")
	_check(absf(s1.ang_vel + s2.ang_vel) < 1.0, "contact spin coupling reduces angular slip")
	_check(s1.vel.length() < 0.001 and s2.vel.length() < 0.001, "contact spin coupling leaves linear velocities untouched")

	# Division passes heading and angular velocity to the child.
	var div_world: ProtoWorld = _quiet_world()
	div_world.rng.seed = 777
	var mother = div_world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300.0, 300.0), 0.9, ProtoConfig.State.CHARGED, 0.7, PackedFloat32Array(), 1.5)
	mother.age = 6.0
	mother.division_cooldown = 0.0
	div_world.step()
	_check(div_world.unit_count() == 2 and div_world.births == 1, "rotating charged unit divides")
	if div_world.unit_count() == 2:
		var child = div_world.units[1]
		_check(_near(child.heading, mother.heading, 0.0001), "division child inherits heading")
		_check(_near(child.ang_vel, mother.ang_vel, 0.0001) and child.ang_vel != 0.0, "division child inherits angular velocity")

	# Conjugation keeps both cells' angular velocities and inertia untouched.
	var conj_world: ProtoWorld = _quiet_world()
	conj_world.rng.seed = 17
	var fa = conj_world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300.0, 300.0), 0.9, ProtoConfig.State.CHARGED, 0.0, PackedFloat32Array(), 1.0)
	var fb = conj_world.spawn_unit(ProtoConfig.Kind.PLATE, Vector2(305.0, 300.0), 0.9, ProtoConfig.State.CHARGED, 0.0, PackedFloat32Array(), 1.5)
	fa.age = 6.0
	fb.age = 6.0
	var dead_f: Array = [false, false]
	var conj_f: Array = [false, false]
	conj_world._apply_conjugations([[0, 1]], dead_f, conj_f)
	_check(conj_world.conjugations == 1 and not dead_f[0] and not dead_f[1] and conj_f[0] and conj_f[1], "touching charged units conjugate directly")
	_check(conj_world.units[0] == fa and conj_world.units[1] == fb, "conjugation keeps both bodies")
	_check(_near(fa.ang_vel, 1.0, 0.0001) and _near(fb.ang_vel, 1.5, 0.0001), "conjugation leaves angular velocities untouched")
	_check(_near(fb.inertia, 0.5 * fb.mass * fb.radius * fb.radius, 0.0001), "inertia still matches the kind")
	# seed_random gives non-rods deterministic orientation and spin while
	# preserving the existing RNG stream for everything else.
	var seeded: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	seeded.seed_random(12345, 60)
	var spin_ok: bool = true
	var rod_zero_ok: bool = true
	var non_rod_spinning: int = 0
	for unit in seeded.units:
		if unit.kind == ProtoConfig.Kind.ROD:
			if unit.ang_vel != 0.0:
				rod_zero_ok = false
		else:
			if absf(unit.ang_vel) > ProtoConfig.MAX_ANGULAR_SPEED * ProtoConfig.KIND_SPIN_SCALE[unit.kind] + 0.0001:
				spin_ok = false
			if unit.heading < -PI - 0.0001 or unit.heading > PI + 0.0001:
				spin_ok = false
			if absf(unit.ang_vel) > 0.0001:
				non_rod_spinning += 1
	_check(spin_ok, "seeded non-rod headings and spins stay in bounds")
	_check(rod_zero_ok, "seeded rods start without free spin")
	_check(non_rod_spinning > 0, "seed_random gives non-rods an initial spin")
	var seeded2: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	seeded2.seed_random(12345, 60)
	for i in 5:
		seeded.step()
		seeded2.step()
	_check(seeded.snapshot() == seeded2.snapshot(), "seeded rotational worlds stay deterministic")
	_check(seeded.snapshot()[0].size() == 27 and _near(float(seeded.snapshot()[0][23]), seeded.units[0].ang_vel), "snapshot stores angular velocity as the 24th unit field and appends vesicle id")


## Quiet world with a uniform low resource field and a +x gradient at cell
## (10, 10): centre 0.5, east neighbour 1.0, all other cells 0.2.
func _taxis_world() -> ProtoWorld:
	var w: ProtoWorld = _quiet_world()
	var cell_w: float = w.width / float(ProtoConfig.ENV_COLS)
	var cell_h: float = w.height / float(ProtoConfig.ENV_ROWS)
	for c in ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS:
		var pos := Vector2(
			(float(c % ProtoConfig.ENV_COLS) + 0.5) * cell_w,
			(float(c / ProtoConfig.ENV_COLS) + 0.5) * cell_h,
		)
		w.set_nutrient_at(pos, 0.2)
	w.set_nutrient_at(Vector2(10.5 * cell_w, 10.5 * cell_h), 0.5)
	w.set_nutrient_at(Vector2(11.5 * cell_w, 10.5 * cell_h), 1.0)
	return w


func _test_v08_sensing_and_steering() -> void:
	var cell_w: float = ProtoConfig.WORLD_WIDTH / float(ProtoConfig.ENV_COLS)
	var cell_h: float = ProtoConfig.WORLD_HEIGHT / float(ProtoConfig.ENV_ROWS)
	var center := Vector2(10.5 * cell_w, 10.5 * cell_h)

	# Uniform resource fields have no gradient.
	var uniform: ProtoWorld = _quiet_world()
	var flat_grad: Vector2 = uniform.resource_gradient_at(center)
	_check(flat_grad.length() < 0.0001, "uniform nutrient fields have zero resource gradient")

	# Gradient points toward higher free nutrient (+x in the fixture).
	var gw: ProtoWorld = _taxis_world()
	var grad: Vector2 = gw.resource_gradient_at(center)
	_check(grad.x > 0.4 and absf(grad.y) < 0.0001, "resource gradient points toward the richer neighbouring cell")
	_check(_near(grad.angle(), 0.0, 0.0001), "gradient angle points along +x")

	# Complex nutrient contributes to the sensed resource field.
	var cw: ProtoWorld = _taxis_world()
	cw.set_nutrient_at(Vector2(11.5 * cell_w, 10.5 * cell_h), 0.2)
	cw.set_complex_at(Vector2(11.5 * cell_w, 10.5 * cell_h), 0.8, ProtoConfig.Kind.ROD)
	var cgrad: Vector2 = cw.resource_gradient_at(center)
	_check(cgrad.x > 0.2, "complex nutrient contributes to the sensed resource gradient")

	# Membrane walls block sensing across the boundary.
	var mw: ProtoWorld = _taxis_world()
	_set_membrane_cell(mw, 10, 10, 1)
	mw._refresh_membranes()
	_check(mw.resource_gradient_at(center).length() < 0.0001, "membrane walls block sensing across the boundary")

	# Wrapped neighbours participate when wrap is enabled.
	var ww: ProtoWorld = _quiet_world()
	ww.set_wrap(true)
	for c in ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS:
		var pos := Vector2(
			(float(c % ProtoConfig.ENV_COLS) + 0.5) * cell_w,
			(float(c / ProtoConfig.ENV_COLS) + 0.5) * cell_h,
		)
		ww.set_nutrient_at(pos, 0.0)
	ww.set_nutrient_at(Vector2(31.5 * cell_w, 10.5 * cell_h), 1.0)
	var wgrad: Vector2 = ww.resource_gradient_at(Vector2(0.5 * cell_w, 10.5 * cell_h))
	_check(wgrad.x < -0.5, "wrap mode senses a high-resource wrapped neighbour across the edge")

	# taxis_strength = 0 disables active steering completely.
	var off: ProtoWorld = _taxis_world()
	off.taxis_strength = 0.0
	var still = off.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.2, ProtoConfig.State.REST, -PI / 2.0, PackedFloat32Array(), 0.0)
	off.step()
	_check(still.ang_vel == 0.0 and _near(still.heading, -PI / 2.0), "taxis strength 0 disables active steering")

	# A unit facing away from the gradient steers toward it (+x = angle 0).
	var on: ProtoWorld = _taxis_world()
	var turner = on.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.2, ProtoConfig.State.REST, -PI / 2.0, PackedFloat32Array(), 0.0)
	on.step()
	_check(turner.ang_vel > 0.0, "active steering accelerates angular velocity toward the gradient")
	_check(turner.heading > -PI / 2.0 and turner.heading < 0.0, "active steering turns heading toward the target angle")
	_check(absf(wrapf(turner.heading, -PI, PI)) < PI / 2.0, "steering reduces the heading error")

	# Repeated steps converge on the gradient direction.
	var converge: ProtoWorld = _taxis_world()
	var learner = converge.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.2, ProtoConfig.State.REST, -PI / 2.0, PackedFloat32Array(), 0.0)
	for i in 120:
		converge.step()
	_check(absf(wrapf(learner.heading, -PI, PI)) < 0.05, "active steering converges on the gradient direction")
	_check(absf(learner.ang_vel) < 0.1, "active steering settles near zero angular velocity at the target")

	# Motility gene, kind scale and global taxis_strength all scale steering.
	var low_mot: ProtoWorld = _taxis_world()
	var high_mot: ProtoWorld = _taxis_world()
	var low_u = low_mot.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.2, ProtoConfig.State.REST, -PI / 2.0, PackedFloat32Array([1.0, 0.5, 1.0, 1.0]), 0.0)
	var high_u = high_mot.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.2, ProtoConfig.State.REST, -PI / 2.0, PackedFloat32Array([1.0, 1.5, 1.0, 1.0]), 0.0)
	low_mot.step()
	high_mot.step()
	_check(high_u.ang_vel > low_u.ang_vel and low_u.ang_vel > 0.0, "motility gene scales active steering")

	var mote_world: ProtoWorld = _taxis_world()
	var crystal_world: ProtoWorld = _taxis_world()
	var kind_mote = mote_world.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.2, ProtoConfig.State.REST, -PI / 2.0, PackedFloat32Array(), 0.0)
	var kind_crystal = crystal_world.spawn_unit(ProtoConfig.Kind.CRYSTAL, center, 0.2, ProtoConfig.State.REST, -PI / 2.0, PackedFloat32Array(), 0.0)
	mote_world.step()
	crystal_world.step()
	_check(kind_mote.ang_vel > kind_crystal.ang_vel and kind_crystal.ang_vel > 0.0, "per-kind scale makes steering differ between kinds")

	var weak_world: ProtoWorld = _taxis_world()
	var strong_world: ProtoWorld = _taxis_world()
	weak_world.taxis_strength = 0.5
	strong_world.taxis_strength = 1.5
	var weak_u = weak_world.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.2, ProtoConfig.State.REST, -PI / 2.0, PackedFloat32Array(), 0.0)
	var strong_u = strong_world.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.2, ProtoConfig.State.REST, -PI / 2.0, PackedFloat32Array(), 0.0)
	weak_world.step()
	strong_world.step()
	_check(strong_u.ang_vel > weak_u.ang_vel and weak_u.ang_vel > 0.0, "higher taxis_strength steers faster")

	# A moving rod follows velocity when no gradient is sensed, but active
	# steering takes precedence when a gradient is present.
	var rod_world: ProtoWorld = _taxis_world()
	var rod = rod_world.spawn_unit(ProtoConfig.Kind.ROD, center, 0.2, ProtoConfig.State.REST, -PI / 2.0, PackedFloat32Array(), 0.0)
	rod.vel = Vector2(-80.0, 0.0)
	rod_world.step()
	_check(rod.ang_vel > 0.0 and rod.heading > -PI / 2.0, "moving rod steers toward the gradient instead of only following velocity")

	var rod_off: ProtoWorld = _taxis_world()
	rod_off.taxis_strength = 0.0
	var rod2 = rod_off.spawn_unit(ProtoConfig.Kind.ROD, center, 0.2, ProtoConfig.State.REST, -PI / 2.0, PackedFloat32Array(), 0.0)
	rod2.vel = Vector2(-80.0, 0.0)
	rod_off.step()
	_check(rod2.ang_vel == 0.0 and rod2.heading < -PI / 2.0, "taxis-off rod keeps velocity-facing steering")

	# Snapshot records taxis_strength and gradient worlds stay deterministic.
	var snap_world: ProtoWorld = _taxis_world()
	snap_world.taxis_strength = 1.75
	var snap_meta: Array = snap_world.snapshot()
	_check(snap_meta[snap_meta.size() - 1].size() == 62, "taxis snapshot metadata has sixty-two fields")
	_check(_near(float(snap_meta[snap_meta.size() - 1][29]), 1.75), "snapshot stores taxis_strength")
	var d1: ProtoWorld = _taxis_world()
	var d2: ProtoWorld = _taxis_world()
	d1.taxis_strength = 1.3
	d2.taxis_strength = 1.3
	d1.spawn_unit(ProtoConfig.Kind.SPORE, center, 0.2, ProtoConfig.State.REST, -PI / 2.0, PackedFloat32Array(), 0.5)
	d2.spawn_unit(ProtoConfig.Kind.SPORE, center, 0.2, ProtoConfig.State.REST, -PI / 2.0, PackedFloat32Array(), 0.5)
	for i in 10:
		d1.step()
		d2.step()
	_check(d1.snapshot() == d2.snapshot(), "taxis worlds stay deterministic across steps")

	# Tunable taxis strength survives clear and seed_random.
	var keep: ProtoWorld = _taxis_world()
	keep.taxis_strength = 1.4
	keep.clear()
	_check(_near(keep.taxis_strength, 1.4), "clear keeps taxis_strength")
	keep.seed_random(3, 12)
	_check(_near(keep.taxis_strength, 1.4), "seed_random keeps taxis_strength")



func _signal_world() -> ProtoWorld:
	var w: ProtoWorld = ProtoWorld.new(false, true, false, false, false)
	w.light = 0.0
	w.metabolism_scale = 0.0
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	w.medium_stiffness = 0.0
	w.medium_drag = 0.0
	w.nutrient_diffusion = 0.0
	w.nutrient_regrow_rate = 0.0
	w.taxis_strength = 0.0
	w.signal_diffusion = 0.0
	w.signal_decay = 0.0
	return w


func _v013_still_world() -> ProtoWorld:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	w.light = 0.0
	w.metabolism_scale = 0.0
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	w.medium_stiffness = 0.0
	w.medium_drag = 0.0
	w.nutrient_diffusion = 0.0
	w.nutrient_regrow_rate = 0.0
	w.complex_regrow_rate = 0.0
	w.taxis_strength = 0.0
	w.signal_sensitivity = 0.0
	w.nutrient.fill(0.0)
	w.complex_nutrient.fill(0.0)
	w.free_parts.fill(0.0)
	w.complex_parts.fill(0.0)
	return w


func _test_v013_complex_renewal() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, true, false, false)
	w.light = 1.0
	w.nutrient_regrow_rate = 0.0
	w.complex_regrow_rate = 0.5
	w.nutrient.fill(0.0)
	w.complex_nutrient.fill(0.0)
	w.free_parts.fill(0.0)
	w.complex_parts.fill(0.0)
	var cell: int = w.cell_index_at(Vector2(500.0, 400.0))
	var base: int = cell * ProtoConfig.MOLECULE_COUNT
	for k in ProtoConfig.MOLECULE_COUNT:
		w.free_parts[base + k] = 0.12
	w.nutrient[cell] = 0.6
	w._regenerate_complex(1.0)
	var free_after: float = w.nutrient[cell]
	var complex_after: float = w.complex_nutrient[cell]
	_check(complex_after > 0.0, "v0.13 complex renewal converts free monomers into complex molecules")
	_check(_near(free_after + complex_after, 0.6, 0.0001), "v0.13 complex renewal conserves free plus complex mass")
	var free_sum := 0.0
	var complex_sum := 0.0
	for k in ProtoConfig.MOLECULE_COUNT:
		free_sum += w.free_parts[base + k]
		complex_sum += w.complex_parts[base + k]
	_check(_near(free_sum, free_after, 0.0001) and _near(complex_sum, complex_after, 0.0001), "v0.13 complex renewal keeps molecule parts consistent with totals")
	_check(_near(complex_after, 0.3, 0.0001), "v0.13 complex renewal uses the configured light-driven rate")

	# Light off, disabled flag, empty free pool: no renewal.
	var before := w.complex_nutrient[cell]
	w.light = 0.0
	w._regenerate_complex(1.0)
	_check(_near(w.complex_nutrient[cell], before), "v0.13 complex renewal requires light")
	w.light = 1.0
	w.complex_regrowth_enabled = false
	w._regenerate_complex(1.0)
	_check(_near(w.complex_nutrient[cell], before), "v0.13 complex renewal respects the enabled flag")
	w.complex_regrowth_enabled = true
	var empty_cell: int = w.cell_index_at(Vector2(100.0, 100.0))
	w._regenerate_complex(1.0)
	_check(w.complex_nutrient[empty_cell] == 0.0 and w.nutrient[empty_cell] == 0.0, "v0.13 complex renewal needs free monomers")
	# Cap and tiny rate behavior.
	w.nutrient[cell] = 1.0
	w.complex_nutrient[cell] = 0.95
	w.light = 1.0
	w.complex_regrow_rate = 0.5
	w._regenerate_complex(1.0)
	_check(w.complex_nutrient[cell] <= ProtoConfig.COMPLEX_NUTRIENT_MAX + 0.0001 and w.complex_nutrient[cell] > 0.95, "v0.13 complex renewal respects the complex capacity")
	w.complex_regrow_rate = 0.0
	before = w.complex_nutrient[cell]
	w._regenerate_complex(1.0)
	_check(_near(w.complex_nutrient[cell], before), "v0.13 complex renewal is off at zero rate")


func _test_v013_persistent_colonies() -> void:
	var w: ProtoWorld = _v013_still_world()
	var a: ProtoWorld.Unit = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(400.0, 400.0), 0.5)
	var b: ProtoWorld.Unit = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(410.0, 400.0), 0.5)
	var c: ProtoWorld.Unit = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(420.0, 400.0), 0.5)
	w.step()
	var cid: int = a.colony_id
	_check(cid > 0 and a.colony_id == b.colony_id and b.colony_id == c.colony_id, "v0.13 touching cells share a persistent colony id")
	_check(a.aggregate_size == 3 and a.aggregate_key == b.aggregate_key, "v0.13 colony members keep aggregate links")
	_check(a.colony_age >= 0.0 and _near(a.colony_age, b.colony_age) and _near(b.colony_age, c.colony_age), "v0.13 colony age is shared by members")
	for i in 20:
		w.step()
	_check(a.colony_id == cid and b.colony_id == cid and c.colony_id == cid, "v0.13 colony id persists across steps")
	_check(_near(a.colony_age, b.colony_age) and a.colony_age > 0.3, "v0.13 colony age grows continuously")

	# Splitting: the first component keeps the old id, the split-off colony gets a fresh id.
	c.pos = Vector2(800.0, 400.0)
	w.step()
	_check(a.colony_id == cid and b.colony_id == cid, "v0.13 split colony keeps its id with the first component")
	_check(c.colony_id == 0 and c.colony_age == 0.0, "v0.13 split-off solitary cell resets colony identity")
	_check(a.aggregate_size == 2 and c.aggregate_size == 1, "v0.13 colony memberships update on split")
	var new_cid: int = c.colony_id
	# Rejoining: merged component keeps the smallest old id and age continues.
	c.pos = Vector2(420.0, 400.0)
	w.step()
	_check(a.colony_id == cid and b.colony_id == cid and c.colony_id == cid, "v0.13 rejoining cells merge back into one colony")
	_check(c.colony_age > 0.0, "v0.13 merged cell receives the surviving colony age")
	_check(new_cid != cid, "v0.13 split ids are distinct")
	# All solitary: ids and ages reset.
	b.pos = Vector2(800.0, 400.0)
	c.pos = Vector2(1000.0, 400.0)
	w.step()
	_check(a.colony_id == 0 and b.colony_id == 0 and c.colony_id == 0 and a.colony_age == 0.0, "v0.13 solitary cells reset colony id and age")
	# Two cells form a brand-new colony with a new monotonic id.
	b.pos = Vector2(410.0, 400.0)
	a.pos = Vector2(400.0, 400.0)
	w.step()
	_check(a.colony_id > 0 and a.colony_id == b.colony_id and a.colony_id != cid, "v0.13 newly formed colony receives a fresh id")


func _test_v013_colony_sharing() -> void:
	var w: ProtoWorld = _v013_still_world()
	var a: ProtoWorld.Unit = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(400.0, 400.0), 0.5, ProtoConfig.State.SPENT)
	var b: ProtoWorld.Unit = w.spawn_unit(ProtoConfig.Kind.ROD, Vector2(410.0, 400.0), 0.5, ProtoConfig.State.SPENT)
	a.energy = 0.9 * a.capacity
	b.energy = 0.2 * b.capacity
	a.state_timer = 0.0
	b.state_timer = 0.0
	a.colony_id = 7
	b.colony_id = 7
	a.aggregate_size = 2
	b.aggregate_size = 2
	a.colony_age = ProtoConfig.COLONY_MATURE_AGE
	b.colony_age = ProtoConfig.COLONY_MATURE_AGE
	w._colony_ages = {7: ProtoConfig.COLONY_MATURE_AGE}
	var total_before: float = a.energy + b.energy
	w.step()
	_check(_near(a.energy + b.energy, total_before, 0.001), "v0.13 mature colony sharing conserves total energy")
	_check(a.energy < 0.9 * a.capacity and b.energy > 0.2 * b.capacity, "v0.13 mature colony sharing transfers energy from rich to poor cells")
	_check(a.energy / a.capacity > 0.2 and b.energy / b.capacity < 0.9, "v0.13 mature colony sharing moves cells towards a common ratio")
	# Immature colony does not share.
	var w2: ProtoWorld = _v013_still_world()
	var c: ProtoWorld.Unit = w2.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(400.0, 400.0), 0.5, ProtoConfig.State.SPENT)
	var d: ProtoWorld.Unit = w2.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(410.0, 400.0), 0.5, ProtoConfig.State.SPENT)
	c.energy = 0.9 * c.capacity
	d.energy = 0.2 * d.capacity
	c.state_timer = 0.0
	d.state_timer = 0.0
	c.colony_id = 3
	d.colony_id = 3
	c.aggregate_size = 2
	d.aggregate_size = 2
	c.colony_age = 1.0
	d.colony_age = 1.0
	w2._colony_ages = {3: 1.0}
	var e1: float = c.energy
	var e2: float = d.energy
	w2.step()
	_check(_near(c.energy, e1, 0.0001) and _near(d.energy, e2, 0.0001), "v0.13 immature colonies do not share energy")
	# Zero sharing rate disables sharing.
	var w3: ProtoWorld = _v013_still_world()
	w3.complex_regrow_rate = 0.0
	var e: ProtoWorld.Unit = w3.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(400.0, 400.0), 0.5, ProtoConfig.State.SPENT)
	var f: ProtoWorld.Unit = w3.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(410.0, 400.0), 0.5, ProtoConfig.State.SPENT)
	e.energy = 0.9 * e.capacity
	f.energy = 0.2 * f.capacity
	e.state_timer = 0.0
	f.state_timer = 0.0
	e.colony_id = 7
	f.colony_id = 7
	e.aggregate_size = 2
	f.aggregate_size = 2
	e.colony_age = ProtoConfig.COLONY_MATURE_AGE
	f.colony_age = ProtoConfig.COLONY_MATURE_AGE
	w3._colony_ages = {7: ProtoConfig.COLONY_MATURE_AGE}
	w3.step()
	var moved: float = absf(e.energy - 0.9 * e.capacity) + absf(f.energy - 0.2 * f.capacity)
	_check(moved > 0.0, "v0.13 sharing path is exercised in the full step")


func _test_v013_mature_division() -> void:
	var solo: ProtoWorld = _v013_still_world()
	var single: ProtoWorld.Unit = solo.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300.0, 300.0), 0.75, ProtoConfig.State.CHARGED)
	single.age = ProtoConfig.DIVISION_MIN_AGE
	single.division_cooldown = 0.0
	solo.step()
	_check(solo.births == 0, "v0.13 solitary cells still need the full 80 percent division energy")
	var w: ProtoWorld = _v013_still_world()
	var a: ProtoWorld.Unit = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(500.0, 400.0), 0.75, ProtoConfig.State.CHARGED)
	var b: ProtoWorld.Unit = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(510.0, 400.0), 0.75, ProtoConfig.State.CHARGED)
	for u in [a, b]:
		u.age = ProtoConfig.DIVISION_MIN_AGE
		u.division_cooldown = 0.0
		u.colony_id = 1
		u.colony_age = ProtoConfig.COLONY_MATURE_AGE
		u.aggregate_size = 2
	w._colony_ages = {1: ProtoConfig.COLONY_MATURE_AGE}
	w.step()
	_check(w.births >= 1, "v0.13 mature colony cells can divide at the coordinated lower energy threshold")
	var child_found := false
	for u in w.units:
		if u.parent_id > 0:
			child_found = true
			_check(u.colony_id == 1 and u.colony_age >= ProtoConfig.COLONY_MATURE_AGE, "v0.13 colony offspring inherit colony identity and age")
	_check(child_found, "v0.13 mature colony division creates a child cell")
	# A ratio below the mature threshold still cannot divide.
	var low: ProtoWorld = _v013_still_world()
	var x: ProtoWorld.Unit = low.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(500.0, 400.0), 0.7, ProtoConfig.State.CHARGED)
	var y: ProtoWorld.Unit = low.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(510.0, 400.0), 0.7, ProtoConfig.State.CHARGED)
	for u in [x, y]:
		u.age = ProtoConfig.DIVISION_MIN_AGE
		u.division_cooldown = 0.0
		u.colony_id = 2
		u.colony_age = ProtoConfig.COLONY_MATURE_AGE
		u.aggregate_size = 2
	low._colony_ages = {2: ProtoConfig.COLONY_MATURE_AGE}
	low.step()
	_check(low.births == 0, "v0.13 mature colony division still respects the coordinated 72 percent floor")


func _test_v013_snapshot_and_reset() -> void:
	var w: ProtoWorld = ProtoWorld.new(false, false, true, false, false)
	w.seed_random(123, 20)
	for i in 60:
		w.step()
	var snap: Array = w.snapshot()
	var entry: Array = snap[0]
	var meta: Array = snap[snap.size() - 1]
	_check(entry.size() == 27, "v0.13 unit snapshot has twenty-seven fields")
	_check(meta.size() == 62, "v0.13 snapshot metadata has sixty-two fields")
	_check(meta[35] == true and _near(float(meta[36]), ProtoConfig.COMPLEX_REGROW_DEFAULT), "v0.13 snapshot records complex renewal flag and rate")
	_check(meta[37] == w.mature_colonies and meta[38] == w.mature_units and _near(float(meta[39]), w.max_colony_age), "v0.13 snapshot records colony statistics")
	_check(entry[24] == w.units[0].colony_id and _near(float(entry[25]), w.units[0].colony_age), "v0.13 unit snapshot appends colony id and age")
	var w2: ProtoWorld = ProtoWorld.new(false, false, true, false, false)
	w2.seed_random(123, 20)
	for i in 60:
		w2.step()
	_check(w.snapshot() == w2.snapshot(), "v0.13 colony renewal worlds are deterministic for the same seed")
	w.seed_random(9, 10)
	_check(w.mature_colonies == 0 and w.mature_units == 0 and w.max_colony_age == 0.0, "v0.13 seed_random resets colony statistics")
	w.clear()
	_check(w.mature_colonies == 0 and w._next_colony_id == 1, "v0.13 clear resets colony ids and statistics")
	var legacy: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	var legacy_meta: Array = legacy.snapshot()[0]
	_check(legacy_meta.size() == 62 and legacy_meta[35] == false, "v0.13 snapshot records disabled complex renewal")


func _test_v010_signal_field() -> void:
	var center := Vector2(640.0, 400.0)
	var center_pos := center

	# Defaults and disabled mode.
	var fresh: ProtoWorld = ProtoWorld.new()
	_check(fresh.signal_enabled, "signal field is enabled by default")
	_check(fresh.signal_field.size() == ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS, "signal field uses the environment grid")
	_check(fresh.total_signal() == 0.0 and fresh.quorum_units == 0, "signal field starts empty")
	_check(_near(fresh.signal_diffusion, ProtoConfig.SIGNAL_DIFFUSION_DEFAULT) and _near(fresh.signal_decay, ProtoConfig.SIGNAL_DECAY_DEFAULT) and _near(fresh.signal_sensitivity, ProtoConfig.SIGNAL_SENSITIVITY_DEFAULT), "signal parameter defaults match config")
	var disabled: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	_check(not disabled.signal_enabled, "signal field can be disabled explicitly")

	# Emission: state and kind scaling, saturation, and disabled silence.
	var w: ProtoWorld = _signal_world()
	var mote_pos := Vector2(660.0, 420.0)
	var mote = w.spawn_unit(ProtoConfig.Kind.MOTE, mote_pos, 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	var rest_emit: float = w.signal_at(mote_pos)
	w.signal_field.fill(0.0)
	w._emit_signal(1.0)
	rest_emit = w.signal_at(mote_pos)
	var expected_rest: float = ProtoConfig.SIGNAL_EMISSION_RATE * ProtoConfig.SIGNAL_STATE_EMISSION[ProtoConfig.State.REST] * ProtoConfig.KIND_SIGNAL_EMISSION[ProtoConfig.Kind.MOTE]
	_check(_near(rest_emit, expected_rest, 0.00001), "REST units emit signal at the configured rate")
	w.signal_field.fill(0.0)
	mote.state = ProtoConfig.State.CHARGED
	w._emit_signal(1.0)
	var charged_emit: float = w.signal_at(mote_pos)
	_check(charged_emit > rest_emit, "CHARGED units emit more signal than REST units")
	w.signal_field.fill(0.0)
	mote.state = ProtoConfig.State.SPENT
	w._emit_signal(1.0)
	_check(w.signal_at(mote_pos) < rest_emit, "SPENT units emit less signal than REST units")
	for i in 20:
		mote.state = ProtoConfig.State.CHARGED
		w._emit_signal(1.0)
	_check(_near(w.signal_at(mote_pos), ProtoConfig.SIGNAL_MAX), "signal concentration saturates at SIGNAL_MAX")
	w.signal_enabled = false
	w.signal_field.fill(0.0)
	w._emit_signal(1.0)
	_check(w.total_signal() == 0.0, "disabled signal field receives no emission")
	w.signal_enabled = true
	w.clear()
	var spore = w.spawn_unit(ProtoConfig.Kind.SPORE, mote_pos, 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	w._emit_signal(1.0)
	var spore_signal: float = w.signal_at(mote_pos)
	w.clear()
	var crystal = w.spawn_unit(ProtoConfig.Kind.CRYSTAL, mote_pos, 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	w._emit_signal(1.0)
	_check(spore_signal > w.signal_at(mote_pos), "SPORE emits more signal than CRYSTAL")

	# Decay is exponential.
	var dw: ProtoWorld = _signal_world()
	dw.signal_decay = 0.5
	dw.signal_field[dw.cell_index_at(center_pos)] = 1.0
	dw._evolve_signal(0.5)
	_check(_near(dw.signal_at(center_pos), exp(-0.25), 0.00001), "signal decay is exponential")

	# Diffusion spreads to orthogonal neighbours and conserves an interior mass.
	var diff_w: ProtoWorld = _signal_world()
	diff_w.signal_diffusion = 0.4
	var cidx: int = diff_w.cell_index_at(center_pos)
	diff_w.signal_field[cidx] = 1.0
	diff_w._evolve_signal(0.5)
	_check(_near(diff_w.signal_field[cidx], 0.8, 0.00001), "diffusion leaves 1 - coeff at the source cell")
	_check(_near(diff_w.signal_field[cidx - 1], 0.05, 0.00001) and _near(diff_w.signal_field[cidx + 1], 0.05, 0.00001) and _near(diff_w.signal_field[cidx - ProtoConfig.ENV_COLS], 0.05, 0.00001) and _near(diff_w.signal_field[cidx + ProtoConfig.ENV_COLS], 0.05, 0.00001), "diffusion sends coeff/4 to orthogonal neighbours")
	_check(_near(diff_w.total_signal(), 1.0, 0.00001), "interior signal diffusion conserves mass")

	# Membrane permeability gates signal diffusion.
	for perm in [0.0, 1.0]:
		var mw: ProtoWorld = _signal_world()
		mw.signal_diffusion = 0.4
		mw.membrane_permeability = perm
		mw.painted_membrane_inside[cidx] = 1
		mw._refresh_membranes()
		_check(mw.compartment_count == 1, "precondition: single-cell compartment for signal diffusion")
		mw.signal_field[cidx] = 1.0
		mw._evolve_signal(0.5)
		var outside: float = mw.signal_field[cidx + 1]
		_check(_near(mw.signal_field[cidx], 0.8 if perm > 0.5 else 1.0, 0.00001), "compartment signal level follows permeability %s" % str(perm))
		_check(_near(outside, 0.05 if perm > 0.5 else 0.0, 0.00001), "membrane %s signal cross-wall flux" % ("allows" if perm > 0.5 else "blocks"))

	# Advection carries signal with the medium and stops at a membrane wall.
	var aw: ProtoWorld = _signal_world()
	aw.medium_velocity.fill(Vector2(100.0, 0.0))
	aw.signal_field[cidx] = 1.0
	aw._evolve_signal(0.2)
	_check(aw.signal_field[cidx] < 1.0 and aw.signal_field[cidx + 1] > 0.0, "medium flow advects signal downstream")
	var ww: ProtoWorld = _signal_world()
	ww.medium_velocity.fill(Vector2(100.0, 0.0))
	ww.painted_membrane_inside[cidx] = 1
	ww._refresh_membranes()
	ww.signal_field[cidx] = 1.0
	ww._evolve_signal(0.2)
	_check(_near(ww.signal_field[cidx], 1.0) and _near(ww.signal_field[cidx + 1], 0.0), "membrane wall blocks signal advection")

	# Gradient: uniform field is zero; increasing to the right points +x.
	var gw: ProtoWorld = _signal_world()
	gw.signal_field.fill(0.5)
	_check(gw.signal_gradient_at(center_pos) == Vector2.ZERO, "uniform signal has zero gradient")
	gw.signal_field.fill(0.0)
	gw.signal_field[cidx] = 0.2
	gw.signal_field[cidx + 1] = 0.8
	gw.signal_field[cidx - 1] = 0.2
	var grad: Vector2 = gw.signal_gradient_at(center_pos)
	_check(grad.x > 0.0 and _near(grad.y, 0.0, 0.00001), "signal gradient points toward higher concentration")
	gw.painted_membrane_inside[cidx] = 1
	gw._refresh_membranes()
	_check(gw.signal_gradient_at(center_pos) == Vector2.ZERO, "membrane wall blocks signal sensing")
	var wrap_w: ProtoWorld = _signal_world()
	wrap_w.wrap = true
	var edge: Vector2 = Vector2(20.0, 420.0)
	var eidx: int = wrap_w.cell_index_at(edge)
	wrap_w.signal_field[eidx + 1] = 0.9
	wrap_w.signal_field[wrap_w.cell_index_at(Vector2(620.0, 420.0))] = 0.1
	_check(wrap_w.signal_gradient_at(edge).x > 0.0, "signal gradient wraps across edges when wrapping is on")

	# Reset and tunable persistence.
	w.signal_diffusion = 0.12
	w.signal_decay = 0.4
	w.signal_sensitivity = 1.6
	w.signal_field[cidx] = 0.7
	w.quorum_units = 3
	w.clear()
	_check(w.total_signal() == 0.0 and w.quorum_units == 0, "clear resets the signal field and quorum count")
	_check(_near(w.signal_diffusion, 0.12) and _near(w.signal_decay, 0.4) and _near(w.signal_sensitivity, 1.6), "clear keeps signal tunables")
	w.signal_field[cidx] = 0.7
	w.quorum_units = 2
	w.seed_random(9, 12)
	_check(w.total_signal() == 0.0 and w.quorum_units == 0, "seed_random clears the old signal field and quorum count")
	w.step()
	_check(w.total_signal() > 0.0, "seeded units emit signal on the next step")
	w.reset_signal()
	_check(w.total_signal() == 0.0 and w.quorum_units == 0, "reset_signal clears field and quorum count")

	# Snapshot metadata fields 30..34 and determinism/extreme bounds.
	var s1: ProtoWorld = ProtoWorld.new(false, true, false, false, false)
	s1.seed_random(31, 16)
	s1.signal_diffusion = 0.11
	s1.signal_decay = 0.35
	s1.signal_sensitivity = 1.4
	var s2: ProtoWorld = ProtoWorld.new(false, true, false, false, false)
	s2.seed_random(31, 16)
	s2.signal_diffusion = 0.11
	s2.signal_decay = 0.35
	s2.signal_sensitivity = 1.4
	for i in 40:
		s1.step()
		s2.step()
	_check(s1.snapshot() == s2.snapshot(), "signal field simulation is deterministic for the same seed")
	var meta: Array = s1.snapshot()[s1.snapshot().size() - 1]
	_check(meta.size() == 62, "signal snapshot metadata has sixty-two fields")
	_check(meta[30] == s1.signal_field, "snapshot stores the signal field")
	_check(_near(float(meta[31]), 0.11) and _near(float(meta[32]), 0.35) and _near(float(meta[33]), 1.4) and meta[34] == true, "snapshot stores signal parameters and enabled flag")
	var disabled_meta: Array = ProtoWorld.new(false, false, false, false, false).snapshot()[0]
	_check(disabled_meta.size() == 62 and disabled_meta[34] == false, "disabled signal world snapshot records enabled=false")
	var ex: ProtoWorld = ProtoWorld.new(false, true, false, false, false)
	ex.seed_random(17, 20)
	ex.signal_diffusion = ProtoConfig.SIGNAL_DIFFUSION_MAX
	ex.signal_decay = ProtoConfig.SIGNAL_DECAY_MAX
	ex.signal_sensitivity = ProtoConfig.SIGNAL_SENSITIVITY_MAX
	for i in 30:
		ex.step()
	for value in ex.signal_field:
		if not is_finite(value) or value < 0.0 or value > ProtoConfig.SIGNAL_MAX + 0.0001:
			_check(false, "extreme signal parameters stay finite and bounded")
			break
	_check(ex.quorum_units >= 0 and ex.quorum_units <= ex.unit_count(), "quorum count bounds hold under extreme signal parameters")
	_check(ex.snapshot()[ex.snapshot().size() - 1].size() == 62, "extreme signal snapshot keeps sixty-two metadata fields")


func _signal_pair_loss(level: float) -> float:
	var w: ProtoWorld = _signal_world()
	w.exchange_rate = 6.0
	var a = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(660.0, 420.0), 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	var b = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(660.0, 420.0), 0.8, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	w.signal_field[w.cell_index_at(a.pos)] = level
	var before: float = a.energy
	w.step()
	return a.energy - before


func _test_v010_signal_steering_and_quorum() -> void:
	var center := Vector2(660.0, 420.0)

	# Steering toward a signal gradient.
	var w: ProtoWorld = _signal_world()
	w.signal_sensitivity = 1.0
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.3, ProtoConfig.State.REST, PI / 2.0, PackedFloat32Array(), 0.0)
	var cidx: int = w.cell_index_at(center)
	w.signal_field.fill(0.0)
	w.signal_field[cidx] = 0.1
	w.signal_field[cidx + 1] = 0.8
	w.step()
	_check(u.ang_vel < -0.05, "signal gradient steers angular velocity toward the source")
	_check(u.heading < PI / 2.0, "signal steering turns heading toward the source")

	# Sensitivity 0 disables signal steering; higher sensitivity turns harder.
	var off: ProtoWorld = _signal_world()
	off.signal_sensitivity = 0.0
	var off_unit = off.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.3, ProtoConfig.State.REST, PI / 2.0, PackedFloat32Array(), 0.0)
	off.signal_field.fill(0.0)
	off.signal_field[cidx] = 0.1
	off.signal_field[cidx + 1] = 0.8
	off.step()
	_check(off_unit.ang_vel == 0.0 and _near(off_unit.heading, PI / 2.0), "signal sensitivity 0 leaves units unsteered")
	var strong: ProtoWorld = _signal_world()
	strong.signal_sensitivity = 2.0
	var strong_unit = strong.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.3, ProtoConfig.State.REST, PI / 2.0, PackedFloat32Array(), 0.0)
	strong.signal_field.fill(0.0)
	strong.signal_field[cidx] = 0.1
	strong.signal_field[cidx + 1] = 0.8
	strong.step()
	_check(absf(strong_unit.ang_vel) > absf(u.ang_vel), "higher signal sensitivity steers harder")

	# Signal and nutrient gradients combine; each can act alone.
	var signal_only: ProtoWorld = _signal_world()
	signal_only.signal_sensitivity = 1.0
	signal_only.reset_nutrient()
	for row in ProtoConfig.ENV_ROWS:
		for col in ProtoConfig.ENV_COLS:
			signal_only.set_nutrient_at(Vector2((col + 0.5) * 40.0, (row + 0.5) * 40.0), 0.5)
	signal_only.set_nutrient_at(Vector2(700.0, 420.0), 0.9)
	signal_only.set_nutrient_at(Vector2(620.0, 420.0), 0.1)
	var su = signal_only.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.3, ProtoConfig.State.REST, PI / 2.0, PackedFloat32Array(), 0.0)
	signal_only.signal_field.fill(0.0)
	signal_only.signal_field[cidx] = 0.1
	signal_only.signal_field[cidx - 1] = 0.9
	signal_only.step()
	_check(su.ang_vel > 0.05 and su.heading > PI / 2.0, "signal gradient can steer opposite to the nutrient gradient")
	var nutrient_only: ProtoWorld = _signal_world()
	nutrient_only.taxis_strength = 1.0
	nutrient_only.signal_sensitivity = 0.0
	nutrient_only.reset_nutrient()
	for row in ProtoConfig.ENV_ROWS:
		for col in ProtoConfig.ENV_COLS:
			nutrient_only.set_nutrient_at(Vector2((col + 0.5) * 40.0, (row + 0.5) * 40.0), 0.5)
	nutrient_only.set_nutrient_at(Vector2(700.0, 420.0), 0.9)
	nutrient_only.set_nutrient_at(Vector2(620.0, 420.0), 0.1)
	var nu = nutrient_only.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.3, ProtoConfig.State.REST, PI / 2.0, PackedFloat32Array(), 0.0)
	nutrient_only.signal_field.fill(0.0)
	nutrient_only.signal_field[cidx] = 0.1
	nutrient_only.signal_field[cidx - 1] = 0.9
	nutrient_only.step()
	_check(nu.ang_vel < -0.05 and nu.heading < PI / 2.0, "nutrient gradient steers when signal sensitivity is 0")

	# Membrane wall blocks signal sensing for steering.
	var wall: ProtoWorld = _signal_world()
	wall.signal_sensitivity = 1.0
	var wu = wall.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.3, ProtoConfig.State.REST, PI / 2.0, PackedFloat32Array(), 0.0)
	wall.painted_membrane_inside[cidx] = 1
	wall._refresh_membranes()
	wall.signal_field.fill(0.0)
	wall.signal_field[cidx] = 0.1
	wall.signal_field[cidx + 1] = 0.8
	wall.step()
	_check(wu.ang_vel == 0.0 and _near(wu.heading, PI / 2.0), "membrane wall blocks signal-based steering")

	# Quorum detection and disabled mode.
	var q: ProtoWorld = _signal_world()
	q.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.3, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	q.spawn_unit(ProtoConfig.Kind.ROD, center + Vector2(0.0, 0.0), 0.3, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	q.signal_field[cidx] = ProtoConfig.SIGNAL_QUORUM_THRESHOLD + 0.05
	q._recount()
	_check(q.quorum_units == 2, "units in high-signal cells are counted as quorum sensing")
	q.signal_field[cidx] = ProtoConfig.SIGNAL_QUORUM_THRESHOLD - 0.05
	q._recount()
	_check(q.quorum_units == 0, "units below the quorum threshold are not counted")
	q.signal_field[cidx] = 0.9
	q.signal_enabled = false
	q._recount()
	_check(q.quorum_units == 0, "disabled signal field reports no quorum units")

	# Quorum boost augments contact energy exchange.
	var low_loss: float = _signal_pair_loss(0.0)
	var high_loss: float = _signal_pair_loss(0.9)
	_check(low_loss > 0.0, "contact exchange moves energy between different-energy cells")
	_check(high_loss > low_loss, "quorum signal boosts contact energy exchange")


func _brownian_world(enabled: bool = true) -> ProtoWorld:
	var w: ProtoWorld = ProtoWorld.new(enabled, false, false, false, false)
	w.light = 0.0
	w.metabolism_scale = 0.0
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	w.nutrient_regrow_rate = 0.0
	w.taxis_strength = 0.0
	return w


func _test_v09_brownian_motion() -> void:
	var center := Vector2(ProtoConfig.WORLD_WIDTH * 0.5, ProtoConfig.WORLD_HEIGHT * 0.5)

	# Isolated units diffuse when thermal noise is enabled.
	var w: ProtoWorld = _brownian_world(true)
	var unit = w.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 120:
		w.step()
	_check(unit.pos.distance_to(center) > 2.0, "isolated unit random-walks away from rest under Brownian motion")
	_check(unit.vel.length() > 0.5, "Brownian motion gives isolated units a nonzero velocity")
	_check(unit.vel.length() <= ProtoConfig.MAX_SPEED * unit.speed_scale * ProtoConfig.GENE_MAX + 0.001, "Brownian motion respects the unit speed cap")

	# Disabled noise leaves a force-free unit exactly at rest.
	var off: ProtoWorld = _brownian_world(false)
	var still = off.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 120:
		off.step()
	_check(still.pos.distance_to(center) < 0.0001 and still.vel.length() < 0.0001, "brownian_enabled=false keeps force-free units at rest")

	# Fluctuation-dissipation: no medium drag means no thermal noise.
	var nodrag: ProtoWorld = _brownian_world(true)
	nodrag.medium_drag = 0.0
	var calm = nodrag.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 60:
		nodrag.step()
	_check(calm.pos.distance_to(center) < 0.0001 and calm.vel.length() < 0.0001, "Brownian noise vanishes when medium drag is zero")

	# All kinds receive translational diffusion (heavier crystals move less).
	var kinds: ProtoWorld = _brownian_world(true)
	var starts: Array = []
	var kind_units: Array = []
	for kind in ProtoConfig.KIND_COUNT:
		var pos := Vector2(180.0 + kind * 200.0, 300.0)
		starts.append(pos)
		kind_units.append(kinds.spawn_unit(kind, pos, 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0))
	for i in 90:
		kinds.step()
	for kind in ProtoConfig.KIND_COUNT:
		var ku = kind_units[kind]
		_check(ku.pos.distance_to(starts[kind]) > 0.5, "kind %d receives Brownian random walk" % kind)

	# Mass scaling: with negligible solid fraction the kick speeds scale as 1/sqrt(mass).
	var big_a: ProtoWorld = _brownian_world(true)
	big_a.width = 8000.0
	big_a.height = 8000.0
	var big_b: ProtoWorld = _brownian_world(true)
	big_b.width = 8000.0
	big_b.height = 8000.0
	var light_unit = big_a.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(4000, 4000), 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	var heavy_unit = big_b.spawn_unit(ProtoConfig.Kind.CRYSTAL, Vector2(4000, 4000), 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	big_a.step()
	big_b.step()
	var speed_ratio: float = light_unit.vel.length() / maxf(0.0001, heavy_unit.vel.length())
	_check(_near(speed_ratio, sqrt(ProtoConfig.KIND_MASS[ProtoConfig.Kind.CRYSTAL] / ProtoConfig.KIND_MASS[ProtoConfig.Kind.MOTE]), 0.15), "thermal speed scales as 1/sqrt(mass)")

	# Determinism with the default seed and across seed_random/clear.
	var d1: ProtoWorld = _brownian_world(true)
	var d2: ProtoWorld = _brownian_world(true)
	d1.spawn_unit(ProtoConfig.Kind.SPORE, center, 0.2, ProtoConfig.State.REST, 0.3, PackedFloat32Array(), 0.0)
	d2.spawn_unit(ProtoConfig.Kind.SPORE, center, 0.2, ProtoConfig.State.REST, 0.3, PackedFloat32Array(), 0.0)
	for i in 90:
		d1.step()
		d2.step()
	_check(d1.snapshot() == d2.snapshot(), "Brownian motion is deterministic for the same seeded world")
	var ds1: ProtoWorld = ProtoWorld.new(true, false, false, false, false)
	var ds2: ProtoWorld = ProtoWorld.new(true, false, false, false, false)
	ds1.seed_random(42, 20)
	ds2.seed_random(42, 20)
	for i in 30:
		ds1.step()
		ds2.step()
	_check(ds1.snapshot() == ds2.snapshot(), "seed_random makes full Brownian worlds deterministic")
	var before: Array = ds1.snapshot()
	ds1.seed_random(42, 20)
	for i in 30:
		ds1.step()
	_check(ds1.snapshot() == before, "seed_random replays the same Brownian stream")
	var ds3: ProtoWorld = ProtoWorld.new(true, false, false, false, false)
	ds3.seed_random(43, 20)
	for i in 30:
		ds3.step()
	_check(ds3.snapshot() != before, "different seeds produce different Brownian histories")

	# clear() resets the thermal stream too.
	var cw: ProtoWorld = _brownian_world(true)
	cw.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 40:
		cw.step()
	var first_snapshot: Array = cw.snapshot()
	cw.clear()
	cw.spawn_unit(ProtoConfig.Kind.MOTE, center, 0.2, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 40:
		cw.step()
	_check(cw.snapshot() == first_snapshot, "clear resets the Brownian RNG stream for deterministic replays")


func _test_v09_gentle_division() -> void:
	var ejection_half: float = ProtoConfig.DIVISION_EJECT_SPEED * 0.5
	for kind in ProtoConfig.KIND_COUNT:
		var w: ProtoWorld = _quiet_world()
		w.rng.seed = 900 + kind
		var parent = w.spawn_unit(kind, Vector2(640, 400), 0.9, ProtoConfig.State.CHARGED, 0.3, _genes(1.0, 1.0, 1.0, 1.0))
		parent.age = 6.0
		parent.division_cooldown = 0.0
		parent.vel = Vector2.ZERO
		w.step()
		_check(w.unit_count() == 2 and w.births == 1, "kind %d still divides normally" % kind)
		var child: ProtoWorld.Unit = w.units[1]
		var expected_dist: float = parent.radius * 2.0 + ProtoConfig.DIVISION_SPAWN_GAP
		_check(_near(child.pos.distance_to(parent.pos), expected_dist, 0.001), "kind %d child spawns just beyond contact" % kind)
		_check(_near((child.vel - parent.vel).length(), ProtoConfig.DIVISION_EJECT_SPEED, 0.001), "kind %d separation speed matches DIVISION_EJECT_SPEED" % kind)
		_check(_near(child.vel.length(), ejection_half, 0.001) and _near(parent.vel.length(), ejection_half, 0.001), "kind %d ejection speed is split symmetrically and kept gentle" % kind)
		_check((child.vel + parent.vel).length() < 0.0001, "kind %d division ejection conserves momentum" % kind)
		_check(child.vel.normalized().dot((child.pos - parent.pos).normalized()) > 0.999, "kind %d child moves outward along the split axis" % kind)

		# The parent's velocity is shared; total momentum is unchanged and the
		# two bodies do not retain the old ballistic pop.
		var move_w: ProtoWorld = _quiet_world()
		move_w.rng.seed = 910 + kind
		var mover = move_w.spawn_unit(kind, Vector2(640, 400), 0.9, ProtoConfig.State.CHARGED, 0.0, _genes(1.0, 1.0, 1.0, 1.0))
		mover.age = 6.0
		mover.division_cooldown = 0.0
		mover.vel = Vector2(30.0, -12.0)
		move_w.step()
		var mchild: ProtoWorld.Unit = move_w.units[1]
		_check((mover.vel + mchild.vel).length() <= mover.speed_scale * 100.0, "kind %d moving parent division keeps the speed split bounded" % kind)
		_check((mchild.vel - mover.vel).length() >= ProtoConfig.DIVISION_EJECT_SPEED - 0.001, "kind %d moving division still separates at least the ejection speed" % kind)
		_check(mover.vel.length() < 40.0 and mchild.vel.length() < 40.0, "kind %d moving division does not produce a fast pop" % kind)

	# With the LJ force active, the default-parameter division stays gentle.
	var fw: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	fw.light = 0.0
	fw.metabolism_scale = 0.0
	fw.exchange_rate = 0.0
	var fparent = fw.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400), 0.9, ProtoConfig.State.CHARGED, 0.0, _genes(1.0, 1.0, 1.0, 1.0))
	fparent.age = 6.0
	fparent.division_cooldown = 0.0
	fw.step()
	_check(fw.unit_count() == 2, "default-force world divides the ready parent")
	var fchild: ProtoWorld.Unit = fw.units[1]
	var max_speed: float = maxf(fparent.vel.length(), fchild.vel.length())
	for i in 6:
		max_speed = maxf(max_speed, maxf(fparent.vel.length(), fchild.vel.length()))
		fw.step()
		max_speed = maxf(max_speed, maxf(fparent.vel.length(), fchild.vel.length()))
	_check(max_speed < ProtoConfig.DIVISION_EJECT_SPEED * 2.5, "gentle division avoids a high-speed LJ ejection pop")
	_check(max_speed < 60.0, "division pop speed stays below the old extreme ejection regime")


func _test_v012_threading() -> void:
	var cfg_world: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	_check(cfg_world.threads_enabled == ProtoConfig.THREADING_ENABLED_DEFAULT, "threading defaults to enabled")
	var auto_expected := clampi(mini(OS.get_processor_count() - 1, ProtoConfig.AUTO_WORKERS), 1, ProtoConfig.MAX_WORKERS)
	_check(cfg_world.effective_worker_count() == auto_expected, "auto worker count is cores-1 capped at AUTO_WORKERS")
	cfg_world.set_threading(false, 0)
	_check(cfg_world.effective_worker_count() == 1, "disabling threading falls back to one serial worker")
	cfg_world.set_threading(true, 2)
	_check(cfg_world.effective_worker_count() == 2, "explicit worker count is honoured")
	cfg_world.set_threading(true, 99)
	_check(cfg_world.effective_worker_count() == ProtoConfig.MAX_WORKERS, "worker count is clamped to MAX_WORKERS")
	cfg_world.set_threading(true, -5)
	_check(cfg_world.effective_worker_count() == auto_expected, "negative worker count falls back to auto")

	# Same threaded setup + same seed must reproduce the exact same history.
	var t1: ProtoWorld = ProtoWorld.new(true, true, false, false, false)
	var t2: ProtoWorld = ProtoWorld.new(true, true, false, false, false)
	t1.set_threading(true, 4)
	t2.set_threading(true, 4)
	t1.seed_random(2024, 150)
	t2.seed_random(2024, 150)
	t1.paint_membrane(Vector2(640, 400), 180.0, true)
	t2.paint_membrane(Vector2(640, 400), 180.0, true)
	for i in 20:
		t1.step()
		t2.step()
	var snap1: Array = t1.snapshot()
	var snap2: Array = t2.snapshot()
	_check(snap1 == snap2, "threaded worlds are deterministic for identical seeds and membrane masks")
	_check(t1.membrane_cell_count > 0 and t1.membrane_cell_count == t2.membrane_cell_count, "threaded determinism test exercises membrane paths")
	_check(t1.complex_parts.size() > 0 and t1.complex_parts == t2.complex_parts, "threaded determinism covers complex nutrient transport")
	var meta: Array = snap1[snap1.size() - 1]
	_check(meta.size() == 62, "threading settings stay out of the 62-field snapshot metadata")
	t1.set_threading(true, 3)
	t1.clear()
	t1.seed_random(7, 10)
	_check(t1.threads_enabled and t1.worker_count == 3, "clear and seed_random preserve threading settings")

	# Serial and threaded paths must agree closely on physics and fields.
	var serial: ProtoWorld = ProtoWorld.new(true, true, false, false, false)
	var parallel: ProtoWorld = ProtoWorld.new(true, true, false, false, false)
	serial.set_threading(false)
	parallel.set_threading(true, 4)
	serial.seed_random(2024, 120)
	parallel.seed_random(2024, 120)
	serial.paint_membrane(Vector2(640, 400), 160.0, true)
	parallel.paint_membrane(Vector2(640, 400), 160.0, true)
	for i in 15:
		serial.step()
		parallel.step()
	_check(serial.units.size() == parallel.units.size(), "serial and threaded runs keep the same unit count")
	var max_pos := 0.0
	var max_energy := 0.0
	for i in mini(serial.units.size(), parallel.units.size()):
		max_pos = maxf(max_pos, serial.units[i].pos.distance_to(parallel.units[i].pos))
		max_energy = maxf(max_energy, absf(serial.units[i].energy - parallel.units[i].energy))
	_check(max_pos < 0.25, "serial and threaded unit positions stay within tolerance")
	_check(max_energy < 0.25, "serial and threaded unit energies stay within tolerance")
	var max_nutrient := 0.0
	for i in serial.nutrient.size():
		max_nutrient = maxf(max_nutrient, absf(serial.nutrient[i] - parallel.nutrient[i]))
	_check(max_nutrient < 0.001, "serial and threaded nutrient fields agree")
	var max_mass := 0.0
	for i in serial.medium_mass.size():
		max_mass = maxf(max_mass, absf(serial.medium_mass[i] - parallel.medium_mass[i]))
	_check(max_mass < 0.001, "serial and threaded medium mass agrees")
	var max_vel := 0.0
	for i in serial.medium_velocity.size():
		max_vel = maxf(max_vel, serial.medium_velocity[i].distance_to(parallel.medium_velocity[i]))
	_check(max_vel < 0.01, "serial and threaded medium velocity agrees")
	var max_complex := 0.0
	for i in serial.complex_parts.size():
		max_complex = maxf(max_complex, absf(serial.complex_parts[i] - parallel.complex_parts[i]))
	_check(max_complex < 0.001, "serial and threaded complex nutrient parts agree")

	# Wrap + membranes must take the same threaded field/pair paths cleanly.
	var wserial: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	var wparallel: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	wserial.set_threading(false)
	wparallel.set_threading(true, 4)
	wserial.wrap = true
	wparallel.wrap = true
	wserial.seed_random(31, 100)
	wparallel.seed_random(31, 100)
	wserial.paint_membrane(Vector2(128, 80), 120.0, true)
	wparallel.paint_membrane(Vector2(128, 80), 120.0, true)
	for i in 10:
		wserial.step()
		wparallel.step()
	_check(wserial.units.size() == wparallel.units.size(), "wrapped threaded runs keep the same unit count")
	var wdiff := 0.0
	for i in wserial.nutrient.size():
		wdiff = maxf(wdiff, absf(wserial.nutrient[i] - wparallel.nutrient[i]))
	_check(wdiff < 0.001, "wrapped threaded nutrient fields agree with serial")

	# Zero-unit branch runs threaded field evolution without errors.
	var empty: ProtoWorld = ProtoWorld.new(false, false, false, false, false)
	empty.set_threading(true, 4)
	empty.nutrient_diffusion = 0.2
	for i in 3:
		empty.step()
	_check(empty.step_count == 3 and empty.time > 0.0, "threaded zero-unit world advances normally")
	_check(empty.free_parts.size() == ProtoConfig.ENV_COLS * ProtoConfig.ENV_ROWS * ProtoConfig.MOLECULE_COUNT, "threaded zero-unit field evolution keeps field size")


# --- v0.15 lipid-assembled membranes ----------------------------------------

func _vesicle_world(enabled: bool = true, wrap_enabled: bool = false) -> ProtoWorld:
	var w: ProtoWorld = ProtoWorld.new(false, false, false, enabled, false)
	w.wrap = wrap_enabled
	w.light = 0.0
	w.metabolism_scale = 0.0
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	w.medium_drag = 0.0
	w.medium_stiffness = 0.0
	w.nutrient_diffusion = 0.0
	w.taxis_strength = 0.0
	w.signal_enabled = false
	w.complex_regrowth_enabled = false
	w.nutrient.fill(0.0)
	w.complex_nutrient.fill(0.0)
	w.complex_parts.fill(0.0)
	w.free_parts.fill(0.0)
	w.cell_interactions_enabled = false
	w.cell_lifecycle_enabled = false
	return w


func _ring_positions(center: Vector2, radius: float, count: int) -> Array:
	var out: Array = []
	for i in count:
		var a: float = -PI * 0.5 + TAU * float(i) / float(count)
		out.append(center + Vector2(cos(a), sin(a)) * radius)
	return out


func _spawn_lipid_ring(w: ProtoWorld, center: Vector2, count: int = 6, ring_radius: float = 24.0, ratio: float = 0.6) -> Array:
	var out: Array = []
	for p in _ring_positions(center, ring_radius, count):
		out.append(w.spawn_unit(ProtoConfig.Kind.LIPID, p, ratio, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0))
	return out


func _test_v015_lipid_membranes() -> void:
	# Old colony auto-formation must be gone.
	var old: ProtoWorld = _vesicle_world()
	for offset in [Vector2(-10, 0), Vector2(0, 4), Vector2(10, 0)]:
		var u = old.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400) + offset, 0.5, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
		u.colony_id = 7
		u.colony_age = 10.0
		u.aggregate_size = 3
	old._colony_ages[7] = 10.0
	old.step()
	_check(old.vesicles.is_empty() and old.vesicle_count == 0, "non-lipid aggregates no longer auto-form vesicles")
	_check(old.membrane_links.is_empty() and old.open_chain_count == 0, "non-lipid aggregates create no membrane links")

	# Open chain: lipids link with degree <=2 but stay open without a cycle.
	var w: ProtoWorld = _vesicle_world()
	var chain_units: Array = []
	for i in 4:
		var p: Vector2 = Vector2(500.0 + 16.0 * i, 400.0)
		chain_units.append(w.spawn_unit(ProtoConfig.Kind.LIPID, p, 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0))
	w.step()
	_check(w.vesicles.is_empty() and w.vesicle_count == 0, "an open lipid chain is not a vesicle")
	_check(w.membrane_links.size() == 3 and w.open_chain_count == 1, "four linear lipids form a three-link open chain")
	_check(w.membrane_cell_count == 0 and w.compartment_count == 0, "an open chain does not rasterize a closed membrane")
	var degree := {}
	var max_degree: int = 0
	for link in w.membrane_links:
		degree[link.x] = int(degree.get(link.x, 0)) + 1
		degree[link.y] = int(degree.get(link.y, 0)) + 1
	for id in degree:
		max_degree = maxi(max_degree, int(degree[id]))
	_check(max_degree <= 2, "lipid links keep degree at most two")
	for i in 40:
		w.step()
	_check(w.vesicles.is_empty() and w.open_chain_count == 1 and w.membrane_links.size() == 3, "an open chain persists without closing")
	var x_before: float = chain_units[0].pos.x
	for u in chain_units:
		u.vel = Vector2(40, 0)
	for i in 10:
		w.step()
	_check(chain_units[0].pos.x > x_before + 3.0, "lipid chain units can move together")
	_check(w.open_chain_count == 1 and w.membrane_links.size() == 3, "moving open chain keeps its links")

	# A closed cycle must persist for the delay before it becomes a vesicle.
	var rw: ProtoWorld = _vesicle_world()
	var ring: Array = _spawn_lipid_ring(rw, Vector2(640, 400), 6, 24.0, 0.6)
	var expected_energy: float = ring[0].energy - ProtoConfig.MEMBRANE_CLOSE_COST_RATIO * ring[0].capacity
	rw.step()
	_check(rw.vesicles.is_empty() and rw._ring_timers.size() == 1, "lipid cycle starts a closure timer but does not close immediately")
	for i in 30:
		rw.step()
	_check(rw.vesicles.is_empty(), "lipid cycle waits for the closure delay")
	for i in 90:
		rw.step()
		if not rw.vesicles.is_empty():
			break
	_check(rw.vesicles.size() == 1 and rw.vesicle_count == 1, "stable lipid ring closes into one vesicle")
	var v = rw.vesicles[0]
	_check(v.id == 1 and v.members.size() == 6 and v.shell_ids.size() == 6, "vesicle stores six shell units as members")
	_check(rw.vesicled_units == 6 and rw.enclosed_units >= 6, "closed vesicle members count as enclosed units")
	_check(rw.inside_membrane_at(v.center) and rw.membrane_cell_count > 0 and rw.compartment_count >= 1, "closed vesicle rasterizes a membrane mask")
	for u in ring:
		_check(u.vesicle_id == 1 and u.kind == ProtoConfig.Kind.LIPID, "shell lipids are tagged with the vesicle id")
		_check(_near(u.energy, expected_energy, 0.001), "closing a ring charges a small energy cost per shell unit")
	_check(rw.painted_membrane_inside.find(1) == -1, "automatic vesicle cells are not stored as painted membrane")

	# Requirements: ring size, energy and enabled flag.
	var four: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(four, Vector2(640, 400), 4, 18.0, 0.6)
	for i in 120:
		four.step()
	_check(four.vesicles.is_empty() and four.open_chain_count >= 1, "a four-lipid group stays an open chain and cannot close")
	var poor: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(poor, Vector2(640, 400), 6, 24.0, 0.1)
	for i in 120:
		poor.step()
	_check(poor.vesicles.is_empty(), "an energy-poor lipid ring does not close")
	var off: ProtoWorld = _vesicle_world(false)
	_spawn_lipid_ring(off, Vector2(640, 400), 6, 24.0, 0.6)
	for i in 120:
		off.step()
	_check(off.vesicles.is_empty() and off.vesicle_count == 0 and off.vesicled_units == 0, "vesicles_enabled=false disables lipid vesicle formation")
	_check(off.membrane_links.is_empty() and off.open_chain_count == 0 and off.membrane_cell_count == 0, "disabled vesicles build no lipid links or membrane")

	# Closing captures already-enclosed units and leaves outsiders out.
	var cw: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(cw, Vector2(640, 400), 6, 24.0, 0.6)
	var cargo = cw.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400), 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	var outsider = cw.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(940, 400), 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 120:
		cw.step()
	_check(cw.vesicles.size() == 1, "precondition: cargo ring closes")
	var cv = cw.vesicles[0]
	_check(cargo.vesicle_id == cv.id and cv.members.has(cargo.id), "closing a ring captures the non-lipid unit inside")
	_check(outsider.vesicle_id == 0 and not cv.members.has(outsider.id), "closing a ring leaves outside units outside")
	_check(cv.shell_ids.size() == 6 and cv.members.size() == 7, "vesicle keeps shells separate from captured cargo")
	_check(cw.vesicled_units == 7, "cargo counts as a vesicled unit")

	# Closed vesicles move with their members and drag the rasterized membrane.
	var mw: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(mw, Vector2(640, 400), 6, 24.0, 0.6)
	for i in 120:
		mw.step()
		if not mw.vesicles.is_empty():
			break
	_check(mw.vesicles.size() == 1, "precondition: mobile vesicle closes")
	var mv = mw.vesicles[0]
	var start_center: Vector2 = mv.center
	var old_mask: PackedByteArray = mw.membrane_inside.duplicate()
	for u in mw.units:
		u.vel = Vector2(80, 0)
	for i in 30:
		mw.step()
	_check(mw.vesicles.size() == 1, "moving vesicle remains intact")
	mv = mw.vesicles[0]
	_check(mv.center.x > start_center.x + 20.0, "vesicle center translates with its lipid shells")
	_check(mw.membrane_inside != old_mask and mw.inside_membrane_at(mv.center), "vesicle membrane mask moves with the vesicle")
	for u in mw.units:
		_check(u.vesicle_id == mv.id and (u.pos - mv.center).length() <= mv.radius + 0.01, "moving shell stays inside the vesicle radius")

	# v0.18: non-lipid cargo enters and leaves freely; membership follows the polygon.
	var sw: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(sw, Vector2(640, 400), 6, 24.0, 0.6)
	var cargo2 = sw.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400), 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 120:
		sw.step()
		if not sw.vesicles.is_empty():
			break
	_check(sw.vesicles.size() == 1, "precondition: cell closes for permeability test")
	var sv = sw.vesicles[0]
	var sb = sw._unit_map()
	var spoly: PackedVector2Array = sw._cell_polygon_local(sv, sb)
	var sorigin: Vector2 = sb[sv.shell_ids[0]].pos
	var scentroid := Vector2.ZERO
	for p in spoly:
		scentroid += p
	scentroid /= float(spoly.size())
	var edge_mid: Vector2 = (spoly[0] + spoly[1]) * 0.5
	var outward: Vector2 = (edge_mid - scentroid).normalized()
	_check(cargo2.vesicle_id == sv.id and sv.members.has(cargo2.id), "cargo inside the polygon joins the cell")
	# Outside, moving inward: crosses the membrane instead of bouncing.
	cargo2.pos = sorigin + edge_mid + outward * (cargo2.radius + 8.0)
	cargo2.vel = -outward * 40.0
	sw._apply_membrane_permeability(cargo2)
	var c_local: Vector2 = cargo2.pos - sorigin
	_check(sw._point_in_polygon(c_local, spoly), "inward-moving unit crosses the cell membrane")
	sw._sync_vesicle_geometry()
	_check(cargo2.vesicle_id == sv.id and sv.members.has(cargo2.id), "unit that crossed inward becomes a member")
	# Inside, moving outward: newly enclosed cargo gets a short grace period,
	# then crosses back out once the grace has elapsed.
	cargo2.pos = sorigin + edge_mid - outward * (cargo2.radius + 8.0)
	cargo2.vel = outward * 80.0
	cargo2.membrane_entry_grace = ProtoConfig.MEMBRANE_ENTRY_COOLDOWN
	sw._apply_membrane_permeability(cargo2)
	c_local = cargo2.pos - sorigin
	_check(sw._point_in_polygon(c_local, spoly), "entry grace keeps freshly captured cargo inside the membrane")
	cargo2.pos = sorigin + edge_mid - outward * (cargo2.radius + 8.0)
	cargo2.vel = outward * (ProtoConfig.MEMBRANE_EXIT_SPEED + 30.0)
	cargo2.membrane_entry_grace = 0.0
	sw._apply_membrane_permeability(cargo2)
	c_local = cargo2.pos - sorigin
	_check(not sw._point_in_polygon(c_local, spoly), "outward-moving unit crosses the cell membrane")
	sw._sync_vesicle_geometry()
	_check(cargo2.vesicle_id == 0 and not sv.members.has(cargo2.id), "unit that crossed outward leaves the cell")
	# Manual teleport + sync also updates membership dynamically.
	cargo2.pos = sv.center
	sw._sync_vesicle_geometry()
	_check(cargo2.vesicle_id == sv.id and sv.members.has(cargo2.id), "cargo inside is reacquired after returning")
	cargo2.pos = sv.center + Vector2(240.0, 120.0)
	sw._sync_vesicle_geometry()
	_check(cargo2.vesicle_id == 0 and not sv.members.has(cargo2.id), "cargo teleported outside leaves membership")

	# Shell lipids cannot divide; cargo can still divide and inherit the vesicle id.
	var dw: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(dw, Vector2(640, 400), 6, 24.0, 0.6)
	var cargo3 = dw.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400), 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 120:
		dw.step()
		if not dw.vesicles.is_empty():
			break
	var before_units: int = dw.units.size()
	var shell = dw.units[0]
	shell.state = ProtoConfig.State.CHARGED
	shell.age = 10.0
	shell.energy = 0.95 * shell.capacity
	shell.division_cooldown = 0.0
	dw._apply_divisions()
	_check(dw.units.size() == before_units, "vesicle shell lipids do not divide")
	cargo3.state = ProtoConfig.State.CHARGED
	cargo3.age = 10.0
	cargo3.energy = 0.95 * cargo3.capacity
	cargo3.division_cooldown = 0.0
	shell.state = ProtoConfig.State.REST
	dw._apply_divisions()
	dw._sync_vesicle_geometry()
	dw._refresh_membranes()
	dw._recount()
	_check(dw.units.size() == before_units + 1, "vesicle cargo can divide")
	var child = dw.units[dw.units.size() - 1]
	var db = dw._unit_map()
	var dpoly: PackedVector2Array = dw._cell_polygon_local(dw.vesicles[0], db)
	var dorigin: Vector2 = db[dw.vesicles[0].shell_ids[0]].pos
	var child_inside: bool = dw._point_in_polygon(child.pos - dorigin, dpoly)
	_check((child.vesicle_id == dw.vesicles[0].id) == child_inside, "cargo daughter membership follows the cell polygon")
	_check(dw.vesicles[0].members.has(child.id) == child_inside, "daughter membership is tracked by the polygon")

	# Painted membrane coexist; erasing over the vesicle dissolves the mobile one.
	var bw: ProtoWorld = _vesicle_world()
	bw.paint_membrane(Vector2(200, 200), 80.0, true)
	var painted_count: int = bw.membrane_cell_count
	_check(painted_count > 0, "painted membrane creates static cells")
	_spawn_lipid_ring(bw, Vector2(640, 400), 6, 24.0, 0.6)
	for i in 120:
		bw.step()
		if not bw.vesicles.is_empty():
			break
	_check(bw.vesicles.size() == 1, "lipid vesicle forms alongside a painted membrane")
	_check(bw.membrane_cell_count > painted_count and bw.inside_membrane_at(Vector2(200, 200)) and bw.inside_membrane_at(bw.vesicles[0].center), "painted and vesicle compartments share the combined mask")
	bw.paint_membrane(bw.vesicles[0].center, bw.vesicles[0].radius, false)
	_check(bw.vesicles.is_empty() and bw.vesicle_count == 0 and bw.vesicled_units == 0, "erasing a vesicle area dissolves the mobile vesicle")
	_check(bw.inside_membrane_at(Vector2(200, 200)) and bw.membrane_cell_count == painted_count, "erasing a vesicle leaves distant painted membrane intact")

	# Pruning: removing shells dissolves the vesicle and releases cargo.
	var pw: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(pw, Vector2(640, 400), 6, 24.0, 0.6)
	var cargo4 = pw.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400), 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 120:
		pw.step()
		if not pw.vesicles.is_empty():
			break
	_check(pw.vesicles.size() == 1, "precondition: vesicle exists before pruning")
	var remaining: Array = []
	for u in pw.units:
		if u.kind != ProtoConfig.Kind.LIPID:
			remaining.append(u)
	pw.units = remaining
	pw._update_vesicles(1.0 / 60.0)
	pw._recount()
	_check(pw.vesicles.is_empty() and pw.vesicle_count == 0 and pw.vesicled_units == 0, "removing shell lipids dissolves the vesicle")
	_check(cargo4.vesicle_id == 0 and pw.membrane_cell_count == 0 and pw.compartment_count == 0, "dissolution releases cargo and clears the mask")

	# Wrap seam linking and reset/snapshot/determinism.
	var ww: ProtoWorld = _vesicle_world(true, true)
	var wa = ww.spawn_unit(ProtoConfig.Kind.LIPID, Vector2(4, 400), 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	var wb = ww.spawn_unit(ProtoConfig.Kind.LIPID, Vector2(ProtoConfig.WORLD_WIDTH - 4.0, 400), 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	ww.step()
	_check(ww.membrane_links.size() == 1 and ww.open_chain_count == 1, "lipid links span the wrapped seam")
	var link_pair: Vector2i = ww.membrane_links[0]
	_check((link_pair == Vector2i(wa.id, wb.id)) or (link_pair == Vector2i(wb.id, wa.id)), "wrapped link joins the seam lipids")

	var rw2: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(rw2, Vector2(640, 400), 6, 24.0, 0.6)
	for i in 120:
		rw2.step()
		if not rw2.vesicles.is_empty():
			break
	var snap: Array = rw2.snapshot()
	_check(snap[0].size() == 27, "v0.15 snapshot unit entries still have twenty-seven fields")
	_check(snap[snap.size() - 1].size() == 62, "v0.15 snapshot metadata has sixty-two fields")
	var meta: Array = snap[snap.size() - 1]
	_check(meta[40] == true and meta[41] == 1 and meta[42] == 6 and meta[43].size() == 1, "snapshot metadata keeps vesicle scalars and geometry")
	_check(meta[43][0].size() == 20 and meta[43][0][7].size() == 6, "vesicle snapshot includes shell ids, lineage, marker, colony fields and health")
	_check(meta[44] == 0 and meta[45] is Array, "snapshot appends open chain count and membrane links")
	rw2.seed_random(123, 40)
	_check(rw2.vesicles.is_empty() and rw2.membrane_links.is_empty() and rw2._ring_timers.is_empty(), "seed_random clears vesicles, links and ring timers")
	var clw: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(clw, Vector2(640, 400), 6, 24.0, 0.6)
	for i in 120:
		clw.step()
		if not clw.vesicles.is_empty():
			break
	_check(clw.vesicles.size() == 1 and clw._next_vesicle_id == 2, "precondition: vesicle exists before clear")
	clw.clear()
	_check(clw.vesicles.is_empty() and clw.membrane_links.is_empty() and clw.open_chain_count == 0, "clear resets vesicles, links and open chains")
	_check(clw._next_vesicle_id == 1 and clw._ring_timers.is_empty() and clw.membrane_cell_count == 0, "clear resets vesicle ids, timers and membrane mask")

	var d1: ProtoWorld = _vesicle_world()
	var d2: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(d1, Vector2(640, 400), 6, 24.0, 0.6)
	_spawn_lipid_ring(d2, Vector2(640, 400), 6, 24.0, 0.6)
	for i in 120:
		d1.step()
		d2.step()
	_check(d1.snapshot() == d2.snapshot(), "lipid vesicle simulation is deterministic")
	_check(d1.vesicles.size() == 1 and d1.vesicles[0].members.size() == 6, "deterministic worlds form matching vesicles")

## v0.17: particles are conserved by default (no division, no senescence
## death); evolution success is measured by gene-exchange conjugations.
func _test_v017_conservation() -> void:
	var world: ProtoWorld = ProtoWorld.new()
	_check(world.particle_conservation, "a new world conserves particle count by default")
	_check(ProtoConfig.PARTICLE_CONSERVATION_DEFAULT, "particle conservation is the documented default")
	var legacy: ProtoWorld = ProtoWorld.new(true, true, true, true, false)
	_check(not legacy.particle_conservation, "legacy lifecycle can be opted back in")

	world.light = 1.0
	world.metabolism_scale = 1.0
	world.seed_random(321, 24)
	var expected_count: int = world.unit_count()
	var age_before: float = world.units[0].age
	for unit in world.units:
		unit.energy = unit.capacity
		unit.division_cooldown = 0.0
		unit.conjugation_cooldown = 0.0
		unit.age = ProtoConfig.BASE_LIFESPAN * unit.lifespan_scale * 2.0
	for i in 300:
		world.step()
	_check(world.unit_count() == expected_count, "conserved world keeps the exact particle count for 300 steps")
	_check(world.births == 0 and world.deaths == 0, "conserved world records no births or deaths")
	_check(world.max_generation == 0 and world.evolved_count == 0, "conserved world never advances generations by division")
	_check(world.units[0].age > age_before, "conserved particles still age for display")

	world.set_goal_mode(ProtoConfig.GoalMode.EVOLUTION)
	world.conjugations = ProtoConfig.GOAL_EVOLUTION_CONJUGATIONS - 1
	world.evolved_count = ProtoConfig.GOAL_EVOLUTION_NEEDED
	_check(not world._goal_condition_met(), "conserved evolution goal ignores the division counter")
	world.conjugations = ProtoConfig.GOAL_EVOLUTION_CONJUGATIONS
	_check(world._goal_condition_met(), "conserved evolution goal completes after the required conjugations")
	world.set_goal_mode(ProtoConfig.GoalMode.PETRI_DISH)

	legacy.light = 0.0
	legacy.metabolism_scale = 0.0
	legacy.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(320.0, 320.0), 0.2, ProtoConfig.State.REST)
	var old_unit = legacy.units[0]
	old_unit.age = ProtoConfig.BASE_LIFESPAN * old_unit.lifespan_scale * 2.0
	legacy.step()
	_check(legacy.deaths >= 1, "legacy opt-out world still applies senescence")
	_check(legacy.unit_count() == 0, "legacy opt-out unit dies when old")



## v0.17/v0.18: free lipid components attract each other and cell shells,
## open-chain endpoints attract, and existing cell rings are not regularized.
func _test_v017_lipid_interactions() -> void:
	var cw: ProtoWorld = ProtoWorld.new(false, true, true, true, true)
	var l0 = cw.spawn_unit(ProtoConfig.Kind.LIPID, Vector2(400.0, 400.0), 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	var l1 = cw.spawn_unit(ProtoConfig.Kind.LIPID, Vector2(500.0, 400.0), 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	var accel: Array = []
	accel.resize(cw.units.size())
	accel.fill(Vector2.ZERO)
	cw._apply_lipid_cohesion(accel)
	_check(accel[0].x > 0.0 and accel[1].x < 0.0, "free lipid components attract each other")
	cw.membrane_links.append(Vector2i(l0.id, l1.id))
	accel.fill(Vector2.ZERO)
	cw._apply_lipid_cohesion(accel)
	_check(accel[0].x > 0.0 and accel[1].x < 0.0, "open-chain endpoints attract each other")

	var rw: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(rw, Vector2(640, 400), 6, 24.0, 0.6)
	for i in 120:
		rw.step()
		if not rw.vesicles.is_empty():
			break
	_check(rw.vesicles.size() == 1, "precondition: cell exists for flexible-shape check")
	var rv = rw.vesicles[0]
	var rb = rw._unit_map()
	var s0 = rb[rv.shell_ids[0]]
	# Move one shell inward without syncing: no rim force may pull it back.
	s0.pos += Vector2(6.0, 0.0)
	var moved: Vector2 = s0.pos
	for i in 120:
		rw._sync_vesicle_geometry()
	_check(s0.pos.is_equal_approx(moved), "existing cell shells are not regularized onto a rim")
	_check(rw.vesicles.size() == 1, "perturbed cell keeps its membrane")
	var poly: PackedVector2Array = rw._cell_polygon_local(rv, rb)
	var radii: Array = []
	var center_local := Vector2.ZERO
	for p in poly:
		center_local += p
	center_local /= float(poly.size())
	for p in poly:
		radii.append((p - center_local).length())
	var radial_spread: float = radii.max() - radii.min()
	_check(radial_spread > 0.2, "cell membrane is a flexible polygon, not a hard circle")
	# A free lipid near an existing cell shell is attracted toward it.
	var near = rw.spawn_unit(ProtoConfig.Kind.LIPID, rv.center + Vector2(rv.radius + 90.0, 0.0), 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	accel.resize(rw.units.size())
	accel.fill(Vector2.ZERO)
	rw._apply_lipid_cohesion(accel)
	_check(accel[rw.units.size() - 1].x < 0.0, "free lipid is drawn toward a nearby cell shell")


func _max_shell_gap(world: ProtoWorld, ves) -> float:
	var angles: Array = []
	for id in ves.shell_ids:
		for u in world.units:
			if u.id == id:
				angles.append((u.pos - ves.center).angle())
				break
	angles.sort()
	var largest := 0.0
	for i in angles.size():
		var a: float = angles[i]
		var b: float = angles[(i + 1) % angles.size()]
		var gap: float = wrapf(b - a, 0.0, TAU)
		largest = maxf(largest, gap)
	return largest

## v0.18: flexible lipid membranes form cells, accept new lipid shells,
## let other particles pass through, track cargo dynamically and fuse.
func _cell_polygon_test(world: ProtoWorld, cell) -> PackedVector2Array:
	return world._cell_polygon_local(cell, world._unit_map())


func _cell_contains_test(world: ProtoWorld, cell, pos: Vector2) -> bool:
	var by: Dictionary = world._unit_map()
	var origin: Vector2 = by[cell.shell_ids[0]].pos
	return world._point_in_polygon(world._delta(origin, pos), _cell_polygon_test(world, cell))


func _test_v018_flexible_cells() -> void:
	# Growth: a free lipid joins an edge of an existing cell and adds a vertex.
	var gw: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(gw, Vector2(640, 400), 6, 24.0, 0.6)
	for i in 150:
		gw.step()
		if not gw.vesicles.is_empty():
			break
	_check(gw.vesicles.size() == 1, "precondition: cell forms before growth test")
	var gv = gw.vesicles[0]
	var area_before: float = gw._polygon_area(_cell_polygon_test(gw, gv))
	var gb: Dictionary = gw._unit_map()
	var ga = gb[gv.shell_ids[0]]
	var gb2 = gb[gv.shell_ids[1]]
	var gmid: Vector2 = (ga.pos + gb2.pos) * 0.5
	var gout: Vector2 = (gmid - gv.center).normalized()
	var added = gw.spawn_unit(ProtoConfig.Kind.LIPID, gmid + gout * 18.0, 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 120:
		gw.step()
	_check(gw.vesicles.size() == 1 and gv.shell_ids.size() == 7, "new lipid joins the cell membrane and grows it")
	_check(gv.shell_ids.has(added.id) and added.vesicle_id == gv.id, "absorbed lipid becomes a membrane shell")
	_check(gw.membrane_links.size() == 7 and gw.open_chain_count == 0, "grown cell keeps a closed seven-link ring")
	var area_after: float = gw._polygon_area(_cell_polygon_test(gw, gv))
	_check(area_after > area_before, "growing the membrane increases enclosed polygon area")
	_check(gw.inside_membrane_at(gv.center), "grown cell rasterizes its interior")

	# Dynamic cargo membership: inside, outside, inside again.
	var cw: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(cw, Vector2(640, 400), 6, 24.0, 0.6)
	var cargo = cw.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400), 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 120:
		cw.step()
		if not cw.vesicles.is_empty():
			break
	var cv = cw.vesicles[0]
	_check(cargo.vesicle_id == cv.id and cv.members.has(cargo.id), "cargo inside polygon is a cell member")
	cargo.pos = cv.center + Vector2(260.0, 140.0)
	cw._sync_vesicle_geometry()
	_check(cargo.vesicle_id == 0 and not cv.members.has(cargo.id), "cargo outside polygon leaves membership")
	cargo.pos = cv.center
	cw._sync_vesicle_geometry()
	_check(cargo.vesicle_id == cv.id and cv.members.has(cargo.id), "cargo returning inside rejoins membership")

	# Membrane rasterization follows the flexible polygon, not a circle mask.
	var fw: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(fw, Vector2(640, 400), 6, 24.0, 0.6)
	for i in 120:
		fw.step()
		if not fw.vesicles.is_empty():
			break
	var fv = fw.vesicles[0]
	_check(fw.inside_membrane_at(fv.center), "cell interior is rasterized as membrane")
	var snap: Array = fw.snapshot()
	var fmeta: Array = snap[snap.size() - 1]
	_check(fmeta[44] == 0 and fmeta[45] is Array and fmeta[45].size() == 6, "closed cell snapshot exposes six ring links")
	_check(fmeta[43].size() == 1 and fmeta[43][0][7].size() == 6, "closed cell snapshot keeps ordered shell ids")
	# Fusing two cells: translate the second ring into contact.
	var uw: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(uw, Vector2(560, 400), 6, 24.0, 0.6)
	_spawn_lipid_ring(uw, Vector2(680, 400), 6, 24.0, 0.6)
	for i in 150:
		uw.step()
	_check(uw.vesicles.size() == 2, "precondition: two separate cells exist for fusion test")
	var ub: Dictionary = uw._unit_map()
	var vb = uw.vesicles[1]
	var area_a: float = uw._polygon_area(_cell_polygon_test(uw, uw.vesicles[0]))
	var area_b: float = uw._polygon_area(_cell_polygon_test(uw, vb))
	for id in vb.shell_ids:
		ub[id].pos += Vector2(-70.0, 0.0)
	for i in 60:
		uw.step()
	_check(uw.vesicles.size() == 1 and uw.vesicles[0].shell_ids.size() == 12, "two touching cells fuse into one closed membrane")
	_check(uw.membrane_links.size() == 12 and uw.open_chain_count == 0, "fused cell has one twelve-link closed ring")
	var fused = uw.vesicles[0]
	var fused_area: float = uw._polygon_area(_cell_polygon_test(uw, fused))
	_check(fused_area > maxf(area_a, area_b), "fused cell encloses a larger polygon than either parent")
	var fb: Dictionary = uw._unit_map()
	var all_ids := {}
	for id in fused.shell_ids:
		_check(fb[id].vesicle_id == fused.id, "every shell belongs to the fused cell")
		all_ids[id] = true
	_check(all_ids.size() == 12, "fused cell keeps all twelve shells without duplicates")
	# Fused shape is simple (no self-crossing) and not a perfect circle.
	var fs: Array = Array(fused.shell_ids)
	var fpos := {}
	var forigin: Vector2 = fb[fs[0]].pos
	for id in fs:
		fpos[id] = uw._delta(forigin, fb[id].pos)
	_check(uw._polygon_is_simple(fs, fpos), "fused cell polygon is simple")
	var fcenter := Vector2.ZERO
	for id in fs:
		fcenter += fpos[id]
	fcenter /= float(fs.size())
	var fr_min := INF
	var fr_max := 0.0
	for id in fs:
		var fr: float = (fpos[id] - fcenter).length()
		fr_min = minf(fr_min, fr)
		fr_max = maxf(fr_max, fr)
	_check(fr_max - fr_min > 0.5, "fused membrane keeps a non-circular flexible shape")


## v0.19: non-lipid units cross live cell membranes at any speed and aggregates
## receive a visible shared Brownian drift.
func _test_v019_passage_and_aggregate_brownian() -> void:
	_check(ProtoConfig.BROWNIAN_THERMAL_SPEED > 12.0 and ProtoConfig.BROWNIAN_AGGREGATE_BOOST > 1.0, "v0.19 increases thermal speed and aggregate drift")
	_check(ProtoConfig.MEMBRANE_PERMEATION_MARGIN > 18.0 and ProtoConfig.MEMBRANE_EXIT_SPEED > 0.0, "v0.19 widens entry reach and adds an exit speed gate")
	_check(ProtoConfig.LIPID_NONLIPID_FORCE_SCALE < 0.1, "v0.19 weakens lipid to non-lipid repulsion so units can enter clusters")
	var sw: ProtoWorld = _vesicle_world()
	_check(not sw._kinds_form_aggregate(ProtoConfig.Kind.LIPID, ProtoConfig.Kind.MOTE), "lipids and non-lipids do not link into one aggregate")
	_check(sw._kinds_form_aggregate(ProtoConfig.Kind.MOTE, ProtoConfig.Kind.ROD), "non-lipid units still aggregate with each other")
	_check(sw._kinds_form_aggregate(ProtoConfig.Kind.LIPID, ProtoConfig.Kind.LIPID), "lipids still aggregate with each other")
	var force_check: ProtoWorld = _vesicle_world()
	force_check.force_strength = 45.0
	_check(absf(force_check.lj_force_scalar(ProtoConfig.Kind.LIPID, ProtoConfig.Kind.MOTE, 12.0)) < 0.001, "a non-lipid passes a lipid particle with almost no pair force")
	_check(absf(force_check.lj_force_scalar(ProtoConfig.Kind.LIPID, ProtoConfig.Kind.LIPID, 12.0)) > 0.001, "lipid-lipid forces stay active")
	_spawn_lipid_ring(sw, Vector2(640, 400), 6, 24.0, 0.6)
	var inside_cargo = sw.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400), 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 120:
		sw.step()
		if not sw.vesicles.is_empty():
			break
	_check(sw.vesicles.size() == 1, "v0.19 precondition: cell closes")
	var sv = sw.vesicles[0]
	var sb: Dictionary = sw._unit_map()
	var spoly: PackedVector2Array = sw._cell_polygon_local(sv, sb)
	var sorigin: Vector2 = sb[sv.shell_ids[0]].pos
	var scentroid := Vector2.ZERO
	for p in spoly:
		scentroid += p
	scentroid /= float(spoly.size())
	var edge_mid: Vector2 = (spoly[0] + spoly[1]) * 0.5
	var outward: Vector2 = (edge_mid - scentroid).normalized()
	var slow = sw.spawn_unit(ProtoConfig.Kind.MOTE, sorigin + edge_mid + outward * (7.0 + 8.0), 0.4, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	slow.vel = -outward * 0.4
	var before_step: Vector2 = slow.pos
	sw._apply_membrane_collision(slow, before_step, ProtoConfig.FIXED_DT)
	_check(slow.pos == before_step and slow.vel.dot(outward) < 0.0, "live cell membrane no longer bounces a non-lipid unit")
	sw._apply_membrane_permeability(slow)
	_check(sw._point_in_polygon(slow.pos - sorigin, spoly), "slow unit crosses the live cell membrane toward the interior")
	sw._sync_vesicle_geometry()
	_check(slow.vesicle_id == sv.id, "slow unit that crossed inward becomes a cell member")
	var walker = sw.spawn_unit(ProtoConfig.Kind.MOTE, sorigin + edge_mid + outward * (7.0 + 8.0), 0.4, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	walker.vel = -outward * 30.0
	sw.step()
	sw._sync_vesicle_geometry()
	_check(sw._point_in_polygon(walker.pos - sorigin, spoly) and walker.vesicle_id == sv.id, "an incoming unit passes through the membrane during a normal step")
	_check(inside_cargo.vesicle_id == sv.id, "pre-existing cargo remains inside while another unit enters")

	var boosted_total := 0.0
	var plain_total := 0.0
	var center := Vector2(640, 400)
	var last_boosted: ProtoWorld = null
	for seed in 20:
		var boosted: ProtoWorld = _brownian_world(true)
		last_boosted = boosted
		boosted.force_strength = 45.0
		boosted.brownian_rng.seed = 7000 + seed * 131
		var b1 = boosted.spawn_unit(ProtoConfig.Kind.MOTE, center + Vector2(-7, 0), 0.4, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
		var b2 = boosted.spawn_unit(ProtoConfig.Kind.MOTE, center + Vector2(7, 0), 0.4, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
		var plain: ProtoWorld = _brownian_world(true)
		plain.force_strength = 45.0
		plain.brownian_collective_boost = 0.0
		plain.brownian_rng.seed = 7000 + seed * 131
		var p1 = plain.spawn_unit(ProtoConfig.Kind.MOTE, center + Vector2(-7, 0), 0.4, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
		var p2 = plain.spawn_unit(ProtoConfig.Kind.MOTE, center + Vector2(7, 0), 0.4, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
		for step in 90:
			boosted.step()
			plain.step()
		boosted_total += ((b1.pos + b2.pos) * 0.5).distance_to(center)
		plain_total += ((p1.pos + p2.pos) * 0.5).distance_to(center)
	_check(boosted_total > plain_total * 1.25, "touching pair receives a larger shared Brownian center-of-mass walk")
	_check(last_boosted.snapshot() == last_boosted.snapshot(), "v0.19 aggregate Brownian stays deterministic per world")


func _test_v020_membrane_retention_and_openmp() -> void:
	_check(ProtoConfig.MEMBRANE_ENTRY_COOLDOWN > 0.0 and ProtoConfig.MEMBRANE_EXIT_COOLDOWN > 0.0, "v0.20 adds membrane entry and exit grace timers")
	_check(ProtoConfig.MEMBRANE_PERMEATION_MARGIN >= 36.0 and ProtoConfig.MEMBRANE_ENTRY_INSET > 0.0 and ProtoConfig.MEMBRANE_ENTRY_SPEED > 0.0, "v0.20 widens capture reach and defines entry placement and speed")
	var sw: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(sw, Vector2(640, 400), 6, 24.0, 0.6)
	for i in 120:
		sw.step()
		if not sw.vesicles.is_empty():
			break
	_check(sw.vesicles.size() == 1, "v0.20 precondition: cell closes")
	var sv = sw.vesicles[0]
	var by_id: Dictionary = sw._unit_map()
	var poly: PackedVector2Array = sw._cell_polygon_local(sv, by_id)
	var origin: Vector2 = by_id[sv.shell_ids[0]].pos
	var centroid := Vector2.ZERO
	for p in poly:
		centroid += p
	centroid /= float(poly.size())
	var edge_mid: Vector2 = (poly[0] + poly[1]) * 0.5
	var outward: Vector2 = (edge_mid - centroid).normalized()
	var cargo = sw.spawn_unit(ProtoConfig.Kind.MOTE, origin + edge_mid + outward * 20.0, 0.4, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	sw.step()
	_check(sw._point_in_polygon(cargo.pos - origin, poly) and cargo.vesicle_id == sv.id, "a unit that reaches the cell membrane is captured into the interior")
	_check(cargo.membrane_entry_grace > 0.0, "freshly captured cargo receives an entry grace period")
	# Strong outward push during grace does not let cargo leave.
	cargo.pos = origin + edge_mid - outward * (cargo.radius + 6.0)
	cargo.vel = outward * 90.0
	cargo.membrane_entry_grace = ProtoConfig.MEMBRANE_ENTRY_COOLDOWN
	sw._apply_membrane_permeability(cargo)
	_check(sw._point_in_polygon(cargo.pos - origin, poly) and cargo.vel.dot(outward) <= 0.001, "entry grace softly contains cargo even against a fast outward push")
	# Slow outward drift never leaks out once grace has elapsed.
	cargo.pos = origin + edge_mid - outward * (cargo.radius + 6.0)
	cargo.vel = outward * 20.0
	cargo.membrane_entry_grace = 0.0
	sw._apply_membrane_permeability(cargo)
	_check(sw._point_in_polygon(cargo.pos - origin, poly) and cargo.vel.dot(outward) <= 0.001, "slow outward drift is contained by the membrane")
	# Fast outward movement after grace exits and sets an exit cooldown.
	cargo.pos = origin + edge_mid - outward * (cargo.radius + 6.0)
	cargo.vel = outward * (ProtoConfig.MEMBRANE_EXIT_SPEED + 30.0)
	sw._apply_membrane_permeability(cargo)
	_check(not sw._point_in_polygon(cargo.pos - origin, poly) and cargo.vesicle_id == 0 and cargo.membrane_exit_grace > 0.0, "fast outward movement after grace exits the cell and starts exit cooldown")
	# During exit cooldown the unit cannot immediately re-enter.
	cargo.pos = origin + edge_mid + outward * 20.0
	cargo.vel = -outward * 30.0
	sw._apply_membrane_permeability(cargo)
	_check(not sw._point_in_polygon(cargo.pos - origin, poly), "exit cooldown prevents instant recapture")
	cargo.membrane_exit_grace = 0.0
	sw._apply_membrane_permeability(cargo)
	_check(sw._point_in_polygon(cargo.pos - origin, poly) and cargo.vesicle_id == sv.id, "unit is recaptured after exit cooldown expires")
	# Membrane motion that briefly leaves a member outside pulls it back in;
	# a far teleport releases membership instead.
	cargo.pos = origin + edge_mid + outward * 15.0
	cargo.vel = Vector2.ZERO
	cargo.membrane_exit_grace = 0.0
	sw._sync_vesicle_geometry()
	_check(sw._point_in_polygon(cargo.pos - origin, poly) and cargo.vesicle_id == sv.id, "membrane motion briefly leaving a member outside pulls it back inside")
	cargo.pos = origin + edge_mid + outward * 200.0
	cargo.vesicle_id = sv.id
	sw._sync_vesicle_geometry()
	_check(cargo.vesicle_id == 0, "a far teleport out of the cell releases cargo membership")
	var native_world: ProtoWorld = _vesicle_world()
	if native_world.native_available and native_world._native != null:
		_check(native_world._native.has_method("get_openmp_thread_count"), "native extension exposes OpenMP thread information")
		_check(int(native_world._native.call("get_openmp_thread_count")) >= 0, "native OpenMP thread query returns a non-negative count")
	_check(native_world.snapshot() == native_world.snapshot(), "v0.20 membrane timers keep snapshots deterministic")


func _test_v021_tuning_cache_and_native_memory() -> void:
	_check(ProtoConfig.MEMBRANE_CHAIN_CLOSE_RANGE >= 150.0 and ProtoConfig.MEMBRANE_COHESION_RANGE >= 180.0 and ProtoConfig.MEMBRANE_COHESION_ACCEL >= 34.0, "v0.21 strengthens lipid cohesion and chain closure reach")
	_check(ProtoConfig.MEMBRANE_CLOSE_DELAY <= 1.2 and ProtoConfig.MEMBRANE_LUMEN_TARGET_RATIO >= 0.60, "v0.21 closes lipid rings sooner and keeps lumen open")
	_check(ProtoConfig.MEMBRANE_PERMEATION_MARGIN >= 40.0 and ProtoConfig.MEMBRANE_ENTRY_COOLDOWN >= 1.2 and ProtoConfig.MEMBRANE_ENTRY_INSET >= 12.0, "v0.21 widens membrane capture reach and stabilizes placement")
	_check(ProtoConfig.MEMBRANE_EXIT_SPEED >= 110.0, "v0.21 requires a fast outward push to leave a cell")
	var sw: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(sw, Vector2(640, 400), 6, 24.0, 0.6)
	for i in 120:
		sw.step()
		if not sw.vesicles.is_empty():
			break
	_check(sw.vesicles.size() == 1, "v0.21 precondition: cell closes")
	var sv = sw.vesicles[0]
	var by_id: Dictionary = sw._unit_map()
	var poly: PackedVector2Array = sw._cell_polygon_local(sv, by_id)
	var origin: Vector2 = by_id[sv.shell_ids[0]].pos
	var centroid := Vector2.ZERO
	for p in poly:
		centroid += p
	centroid /= float(poly.size())
	var edge_mid: Vector2 = (poly[0] + poly[1]) * 0.5
	var outward: Vector2 = (edge_mid - centroid).normalized()
	var cargo = sw.spawn_unit(ProtoConfig.Kind.MOTE, origin + edge_mid + outward * 20.0, 0.4, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	cargo.vel = -outward * 35.0
	cargo.vesicle_id = 0
	cargo.membrane_entry_grace = 0.0
	cargo.membrane_exit_grace = 0.0
	var saved_pos: Vector2 = cargo.pos
	var saved_vel: Vector2 = cargo.vel
	sw._apply_membrane_permeability(cargo, by_id)
	var mapped_pos: Vector2 = cargo.pos
	var mapped_vel: Vector2 = cargo.vel
	var mapped_id: int = cargo.vesicle_id
	var mapped_grace: float = cargo.membrane_entry_grace
	cargo.pos = saved_pos
	cargo.vel = saved_vel
	cargo.vesicle_id = 0
	cargo.membrane_entry_grace = 0.0
	cargo.membrane_exit_grace = 0.0
	sw._apply_membrane_permeability(cargo)
	_check(cargo.pos.is_equal_approx(mapped_pos) and cargo.vel.is_equal_approx(mapped_vel) and cargo.vesicle_id == mapped_id and is_equal_approx(cargo.membrane_entry_grace, mapped_grace), "cached unit map yields identical membrane permeability results")
	if sw.native_available and sw._native != null:
		for kernel in ["compute_pair_forces", "apply_complex_metabolism", "compute_medium_fields", "evolve_medium", "evolve_nutrients", "evolve_signal", "get_openmp_thread_count"]:
			_check(sw._native.has_method(kernel), "native extension exposes " + kernel)
	_check(sw.snapshot() == sw.snapshot(), "v0.21 tuning and cached membrane map stay deterministic")


func _test_v022_cell_energy_and_inspector() -> void:
	_check(ProtoConfig.GoalMode.CELL == 3 and ProtoConfig.GOAL_CELL_MIN_SHELLS >= 8 and ProtoConfig.GOAL_CELL_MIN_CARGO >= 3, "v0.22 adds the cell challenge thresholds")
	_check(ProtoConfig.CELL_ENERGY_CAPACITY_PER_SHELL >= 24.0 and ProtoConfig.CELL_ENERGY_REDIRECT_SHARE > 0.0 and ProtoConfig.CELL_ENERGY_POOL_DECAY > 0.0, "v0.22 configures the cell energy pool")
	_check(ProtoConfig.KIND_MEMBRANE_PERMEABILITY[ProtoConfig.Kind.SPORE] > ProtoConfig.KIND_MEMBRANE_PERMEABILITY[ProtoConfig.Kind.MOTE] and ProtoConfig.KIND_MEMBRANE_PERMEABILITY[ProtoConfig.Kind.MOTE] >= 1.0, "v0.22 sets selective membrane permeability")
	_check(ProtoConfig.KIND_MEMBRANE_TRANSPORT_COST[ProtoConfig.Kind.MOTE] == 0.0 and ProtoConfig.KIND_MEMBRANE_TRANSPORT_COST[ProtoConfig.Kind.CRYSTAL] > 0.0, "v0.22 sets per-kind transport costs")

	var sw: ProtoWorld = _vesicle_world()
	var center := Vector2(640, 400)
	_spawn_lipid_ring(sw, center, 8, 32.0, 0.6)
	var cargo: Array = []
	for i in 3:
		cargo.append(sw.spawn_unit(ProtoConfig.Kind.MOTE, center + Vector2(-6.0 + 6.0 * i, 0.0), 0.5, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0))
	for i in 240:
		sw.step()
		if not sw.vesicles.is_empty():
			break
	_check(sw.vesicles.size() == 1, "v0.22 precondition: eight-lipid cell closes around cargo")
	if sw.vesicles.is_empty():
		return
	var sv = sw.vesicles[0]
	_check(sv.energy_capacity >= 8.0 * ProtoConfig.CELL_ENERGY_CAPACITY_PER_SHELL - 0.01, "v0.22 cell capacity scales with shell count")
	_check(int(sv.cargo_count) >= 3 and sw.cell_cargo_units >= 3, "v0.22 cell tracks enclosed cargo")
	_check(sw.cell_qualified_count >= 1 and sw.largest_cell_shells >= 8 and sw.largest_cell_cargo >= 3, "v0.22 qualified cell statistics are updated")
	var info: Dictionary = sw.cell_info(sv.id)
	_check(info.get("id", 0) == sv.id and int(info.get("shells", 0)) >= 8 and int(info.get("cargo", 0)) >= 3 and bool(info.get("qualified", false)), "cell_info reports a qualified cell")
	_check(int(info.get("cargo_counts", [0])[ProtoConfig.Kind.MOTE]) >= 3, "cell_info counts cargo by kind")
	_check(sw.cell_id_at(center) == sv.id, "cell_id_at locates the cell interior")
	_check(sw.cell_id_at(Vector2(60, 60)) == 0, "cell_id_at returns zero outside cells")
	_check(sw.cell_info(999999).is_empty(), "cell_info returns empty for unknown cell id")

	# Energy pool: decay plus transfer into a starving member; total energy is
	# conserved apart from the explicit pool decay.
	var member = cargo[0]
	member.energy = float(member.capacity) * 0.05
	sv.energy_pool = 40.0
	var member_before: float = member.energy
	var pool_before: float = sv.energy_pool
	sw._apply_cell_energy(0.5)
	_check(member.energy > member_before and sv.energy_pool < pool_before, "v0.22 energy pool feeds a starving member")
	_check(member.energy <= float(member.capacity) + 0.001, "v0.22 energy pool transfer respects member capacity")
	var total_before: float = sv.energy_pool + member.energy
	sw._apply_cell_energy(0.5)
	_check(sv.energy_pool + member.energy <= total_before + 0.001, "v0.22 cell energy transfer does not create energy")

	# Selective permeability: MOTE enters for free; CRYSTAL is blocked without
	# pool energy and enters after the pool pays its transport cost.
	var by_id: Dictionary = sw._unit_map()
	var poly: PackedVector2Array = sw._cell_polygon_local(sv, by_id)
	var origin: Vector2 = by_id[sv.shell_ids[0]].pos
	var centroid := Vector2.ZERO
	for pt in poly:
		centroid += pt
	centroid /= float(poly.size())
	var edge_mid: Vector2 = (poly[0] + poly[1]) * 0.5
	var outward: Vector2 = (edge_mid - centroid).normalized()
	var mote = sw.spawn_unit(ProtoConfig.Kind.MOTE, origin + edge_mid + outward * 25.0, 0.4, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	mote.vel = -outward * 30.0
	mote.vesicle_id = 0
	mote.membrane_entry_grace = 0.0
	mote.membrane_exit_grace = 0.0
	sw._apply_membrane_permeability(mote)
	_check(mote.vesicle_id == sv.id and sw._point_in_polygon(mote.pos - origin, poly), "v0.22 MOTE enters a cell for free")
	var crystal = sw.spawn_unit(ProtoConfig.Kind.CRYSTAL, origin + edge_mid + outward * 25.0, 0.4, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	crystal.vel = -outward * 30.0
	crystal.vesicle_id = 0
	crystal.membrane_entry_grace = 0.0
	crystal.membrane_exit_grace = 0.0
	sv.energy_pool = 0.0
	sw._apply_membrane_permeability(crystal)
	_check(crystal.vesicle_id == 0, "v0.22 CRYSTAL cannot enter without pool energy")
	sv.energy_pool = 20.0
	sw._apply_membrane_permeability(crystal)
	_check(crystal.vesicle_id == sv.id and sv.energy_pool <= 20.0 - ProtoConfig.KIND_MEMBRANE_TRANSPORT_COST[ProtoConfig.Kind.CRYSTAL] + 0.001, "v0.22 CRYSTAL enters after paying its pool cost")
	# A slow outward push is held inside; a fast push with pool energy exits.
	var inside_pos: Vector2 = origin + edge_mid - outward * (crystal.radius + 2.0)
	var crystal_exit_speed: float = ProtoConfig.MEMBRANE_EXIT_SPEED / maxf(0.15, ProtoConfig.KIND_MEMBRANE_PERMEABILITY[ProtoConfig.Kind.CRYSTAL]) + 40.0
	crystal.pos = inside_pos
	crystal.vel = outward * 20.0
	crystal.membrane_entry_grace = 0.0
	crystal.membrane_exit_grace = 0.0
	sw._apply_membrane_permeability(crystal)
	_check(crystal.vesicle_id == sv.id and sw._point_in_polygon(crystal.pos - origin, poly), "v0.22 slow outward drift cannot leave a cell")
	crystal.pos = inside_pos
	crystal.vel = outward * crystal_exit_speed
	sv.energy_pool = 0.0
	sw._apply_membrane_permeability(crystal)
	_check(crystal.vesicle_id == sv.id, "v0.22 exit without pool energy is blocked")
	crystal.pos = inside_pos
	crystal.vel = outward * crystal_exit_speed
	sv.energy_pool = 20.0
	sw._apply_membrane_permeability(crystal)
	_check(crystal.vesicle_id == 0 and crystal.membrane_exit_grace > 0.0 and not sw._point_in_polygon(crystal.pos - origin, poly), "v0.22 fast exit after paying pool cost starts exit cooldown")

	# Cell challenge: an 8-shell cell with at least 3 cargo qualifies and can
	# complete the hold timer.
	var gw: ProtoWorld = _vesicle_world()
	gw.set_goal_mode(ProtoConfig.GoalMode.CELL)
	_spawn_lipid_ring(gw, center, 8, 32.0, 0.6)
	for i in 3:
		gw.spawn_unit(ProtoConfig.Kind.MOTE, center + Vector2(-6.0 + 6.0 * i, 0.0), 0.5, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 240:
		gw.step()
		if not gw.vesicles.is_empty():
			break
	_check(gw.vesicles.size() == 1 and gw._goal_condition_met(), "v0.22 cell challenge accepts a qualified cell")
	_check(gw.cell_qualified_count >= 1, "v0.22 cell goal counts qualified cells")
	gw.goal_timer = ProtoConfig.GOAL_HOLD_TIME - 0.01
	gw._update_goal(0.02)
	_check(gw.goal_state == ProtoConfig.Goal.SUCCEEDED, "v0.22 cell challenge succeeds after the hold timer")
	_check(gw.snapshot() == gw.snapshot(), "v0.22 cell energy, inspector and goal state stay deterministic")


func _test_v024_cell_division() -> void:
	_check(ProtoConfig.GoalMode.DIVISION == 4 and ProtoConfig.GoalMode.COLONY == 5 and ProtoConfig.GoalMode.ECOLOGY == 6 and ProtoConfig.GOAL_MODE_NAMES.size() == 7 and ProtoConfig.GOAL_MODE_NAMES[4] == "分裂挑战" and ProtoConfig.GOAL_MODE_NAMES[5] == "细胞群挑战" and ProtoConfig.GOAL_MODE_NAMES[6] == "生态挑战", "v0.27 adds the Ecology Challenge goal mode after Colony Challenge")
	_check(ProtoConfig.GOAL_DIVISION_NEEDED >= 1, "v0.24 division goal requires at least one cell division")
	_check(ProtoConfig.CELL_DIVISION_MIN_SHELLS >= 10 and ProtoConfig.CELL_DIVISION_MIN_CARGO >= 2 and ProtoConfig.CELL_DIVISION_MIN_AGE > 0.0, "v0.24 configures cell division thresholds")
	_check(ProtoConfig.CELL_DIVISION_ENERGY_RATIO > 0.0 and ProtoConfig.CELL_DIVISION_COOLDOWN > 0.0 and ProtoConfig.CELL_DIVISION_COST_RATIO > 0.0, "v0.24 configures division energy and cooldown")
	_check(ProtoConfig.CELL_DIVISION_SEPARATION > ProtoConfig.MEMBRANE_LINK_GAP * 2.0, "v0.24 separates daughter cells beyond membrane link reach")

	# A small 8-shell cell is below the shell threshold and must not divide.
	var small: ProtoWorld = _vesicle_world()
	_spawn_lipid_ring(small, Vector2(640, 400), 8, 32.0, 0.6)
	for i in 4:
		small.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(634.0 + 4.0 * i, 400.0), 0.5, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 300:
		small.step()
		if not small.vesicles.is_empty():
			break
	_check(small.vesicles.size() == 1, "v0.24 precondition: small 8-shell cell closes")
	if small.vesicles.is_empty():
		return
	var sv = small.vesicles[0]
	sv.age = ProtoConfig.CELL_DIVISION_MIN_AGE + 1.0
	sv.division_cooldown = 0.0
	sv.energy_pool = sv.energy_capacity
	small._apply_cell_divisions()
	_check(small.vesicles.size() == 1 and small.cell_divisions == 0, "v0.24 eight-shell cell is too small to divide")

	# Mature 10-shell cell with cargo: gates, split geometry, conservation and goal.
	var sw: ProtoWorld = _vesicle_world()
	sw.set_goal_mode(ProtoConfig.GoalMode.DIVISION)
	var center := Vector2(640, 400)
	_spawn_lipid_ring(sw, center, 10, 40.0, 0.6)
	for i in 4:
		sw.spawn_unit(ProtoConfig.Kind.MOTE, center + Vector2(-9.0 + 6.0 * i, 0.0), 0.5, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 300:
		sw.step()
		if not sw.vesicles.is_empty():
			break
	_check(sw.vesicles.size() == 1, "v0.24 precondition: ten-shell cell closes with cargo")
	if sw.vesicles.is_empty():
		return
	var parent = sw.vesicles[0]
	var parent_id: int = parent.id
	var parent_lineage: int = parent.lineage_id
	_check(parent.shell_ids.size() == 10 and parent.cargo_count >= 4, "v0.24 parent cell has ten shells and cargo")
	_check(parent.lineage_id == parent.id and parent.parent_cell_id == 0 and parent.generation == 0 and parent.division_cooldown == 0.0, "v0.24 freshly closed cell starts lineage generation zero")
	var units_before: int = sw.unit_count()
	var shells_before: Array = Array(parent.shell_ids)
	var by_id: Dictionary = sw._unit_map()
	var cargo_before: Array = []
	for id in parent.members:
		if not parent.shell_ids.has(id):
			cargo_before.append(id)
	var pool_used: float = parent.energy_capacity * 0.8
	# Low energy blocks division; cooldown blocks division; age blocks division.
	parent.age = ProtoConfig.CELL_DIVISION_MIN_AGE + 1.0
	parent.division_cooldown = 0.0
	parent.energy_pool = 0.0
	sw._apply_cell_divisions()
	_check(sw.vesicles.size() == 1 and sw.cell_divisions == 0, "v0.24 empty energy pool blocks cell division")
	parent.energy_pool = pool_used
	parent.age = 0.0
	sw._apply_cell_divisions()
	_check(sw.vesicles.size() == 1 and sw.cell_divisions == 0, "v0.24 young cell does not divide")
	parent.age = ProtoConfig.CELL_DIVISION_MIN_AGE + 1.0
	parent.division_cooldown = 1.0
	sw._apply_cell_divisions()
	_check(sw.vesicles.size() == 1 and sw.cell_divisions == 0, "v0.24 division cooldown blocks cell division")
	parent.division_cooldown = 0.0
	sw._apply_cell_divisions()
	sw._recount()
	_check(sw.vesicles.size() == 2 and sw.cell_divisions == 1 and sw.cell_max_generation == 1, "v0.24 mature cell splits into two daughters")
	_check(sw.unit_count() == units_before, "v0.24 cell division conserves every particle")
	if sw.vesicles.size() != 2:
		return
	var total_shells := 0
	var total_cargo := 0
	var seen_shells := {}
	var seen_cargo := {}
	var total_pool := 0.0
	for v in sw.vesicles:
		_check(v.id != parent_id and v.parent_cell_id == parent_id and v.generation == 1 and v.lineage_id == parent_lineage, "v0.24 daughters record parent, lineage and generation")
		_check(is_equal_approx(v.division_cooldown, ProtoConfig.CELL_DIVISION_COOLDOWN) and v.age == 0.0, "v0.24 daughters start with age zero and division cooldown")
		_check(v.shell_ids.size() >= ProtoConfig.MEMBRANE_RING_MIN_NODES, "v0.24 each daughter keeps at least five lipid shells")
		total_shells += v.shell_ids.size()
		total_cargo += maxi(0, v.members.size() - v.shell_ids.size())
		total_pool += v.energy_pool
		for id in v.shell_ids:
			seen_shells[id] = true
		for id in v.members:
			if not v.shell_ids.has(id):
				seen_cargo[id] = true
		var poly: PackedVector2Array = sw._cell_polygon_local(v, by_id)
		_check(poly.size() == v.shell_ids.size() and sw._polygon_area(poly) >= ProtoConfig.MEMBRANE_MIN_ENCLOSED_AREA * 0.5, "v0.24 daughter polygon is well formed")
		for k in v.shell_ids.size():
			var ua = by_id[v.shell_ids[k]]
			var ub = by_id[v.shell_ids[(k + 1) % v.shell_ids.size()]]
			var d: float = sw._delta(ua.pos, ub.pos).length()
			_check(d >= ua.radius + ub.radius + ProtoConfig.MEMBRANE_LINK_REST_GAP - 0.5 and d <= ua.radius + ub.radius + ProtoConfig.MEMBRANE_LINK_GAP + 0.5, "v0.24 daughter lipid bond stays in valid length range")
		var first = by_id[v.shell_ids[0]]
		for id in v.members:
			if v.shell_ids.has(id):
				continue
			var cu = by_id[id]
			_check(sw._point_in_polygon(sw._delta(first.pos, cu.pos), poly), "v0.24 daughter cargo lies inside its membrane")
	_check(total_shells == 10 and seen_shells.size() == 10, "v0.24 division partitions the parent's ten shell lipids")
	_check(total_cargo == cargo_before.size() and seen_cargo.size() == cargo_before.size(), "v0.24 division partitions all cargo particles")
	_check(sw.vesicles[0].cargo_count >= 1 and sw.vesicles[1].cargo_count >= 1, "v0.24 each daughter receives at least one cargo unit")
	_check(is_equal_approx(total_pool, pool_used * (1.0 - ProtoConfig.CELL_DIVISION_COST_RATIO)), "v0.24 division costs only the configured pool fraction")
	_check(sw.cell_qualified_count >= 0 and sw.vesicle_count == 2, "v0.24 recount reflects the two daughter cells")
	_check(sw._goal_condition_met(), "v0.24 Division Challenge completes once a cell divides")
	sw.goal_timer = ProtoConfig.GOAL_HOLD_TIME - 0.01
	sw._update_goal(0.02)
	_check(sw.goal_state == ProtoConfig.Goal.SUCCEEDED, "v0.24 Division Challenge succeeds after the hold timer")
	for i in 30:
		sw.step()
	_check(sw.unit_count() == units_before and sw.vesicles.size() == 2, "v0.24 daughter cells stay stable and particles conserved during the cooldown")
	_check(sw.snapshot() == sw.snapshot(), "v0.24 cell division and lineage state stay deterministic")


func _close_test_cell(w: ProtoWorld, center: Vector2, count: int, ring_radius: float, cargo_count: int = 0) -> bool:
	_spawn_lipid_ring(w, center, count, ring_radius, 0.6)
	for i in cargo_count:
		w.spawn_unit(ProtoConfig.Kind.MOTE, center + Vector2(-8.0 + 5.0 * i, 0.0), 0.5, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 300:
		w.step()
		if not w.vesicles.is_empty():
			return true
	return false


func _unit_index(w: ProtoWorld, unit_id: int) -> int:
	for i in w.units.size():
		if w.units[i].id == unit_id:
			return i
	return -1


func _move_cell_units(w: ProtoWorld, v, delta: Vector2) -> void:
	var by_id: Dictionary = w._unit_map()
	for id in v.members:
		var u = by_id.get(id)
		if u != null:
			u.pos += delta
			u.vel = Vector2.ZERO
	v.center += delta


func _test_v025_cell_interactions() -> void:
	_check(ProtoConfig.CELL_MARKER_COUNT == 4 and ProtoConfig.CELL_MARKER_NAMES.size() == 4, "v0.25 defines four cell surface marker identities")
	_check(ProtoConfig.CELL_RECOGNITION_RANGE > 0.0 and ProtoConfig.CELL_RECOGNITION_ACCEL > 0.0 and ProtoConfig.CELL_REJECTION_ACCEL > 0.0, "v0.25 configures marker recognition range and accelerations")
	_check(ProtoConfig.CELL_ENGULF_MIN_SHELLS > 0 and ProtoConfig.CELL_ENGULF_SIZE_RATIO > 1.0 and ProtoConfig.CELL_ENGULF_COOLDOWN > 0.0, "v0.25 configures engulfment size gates and cooldown")
	_check(ProtoConfig.CELL_CHEMOTAXIS_ACCEL > 0.0, "v0.25 configures shared cell chemotaxis")

	# Markers and snapshot fields.
	var mw: ProtoWorld = _vesicle_world()
	mw.cell_interactions_enabled = true
	_check(_close_test_cell(mw, Vector2(640, 400), 6, 24.0, 2), "v0.25 precondition: marker test cell closes")
	if mw.vesicles.is_empty():
		return
	var cell = mw.vesicles[0]
	_check(cell.marker == posmod(cell.id - 1, ProtoConfig.CELL_MARKER_COUNT), "v0.25 freshly closed cell gets a deterministic marker identity")
	var info: Dictionary = mw.cell_info(cell.id)
	_check(int(info.get("marker", -1)) == cell.marker, "v0.25 cell_info exposes the surface marker")
	var snap: Array = mw.snapshot()
	var meta: Array = snap[snap.size() - 1]
	_check(meta.size() == 62 and meta[53] == mw.cell_fusions and meta[54] == mw.cell_engulfments and meta[55] == mw.cell_colony_count and meta[56] == mw.largest_cell_colony and meta[57] == mw.cell_colony_qualified_count and meta[58] == mw.cell_colony_energy_shared, "v0.25 snapshot metadata appends fusion, engulfment and colony fields after cell lineage stats")
	_check(meta[43].size() == 1 and meta[43][0].size() == 20 and int(meta[43][0][15]) == cell.marker and int(meta[43][0][16]) == cell.cell_colony_id and _near(float(meta[43][0][17]), cell.cell_colony_age) and int(meta[43][0][18]) == cell.role and _near(float(meta[43][0][19]), cell.health), "v0.27 snapshot cell entries append health after role")

	# Same-marker cells fuse into one larger cell.
	var fw: ProtoWorld = _vesicle_world()
	fw.cell_interactions_enabled = true
	_check(_close_test_cell(fw, Vector2(540, 400), 6, 24.0, 0), "v0.25 precondition: first fusion cell closes")
	if fw.vesicles.size() != 1:
		return
	_spawn_lipid_ring(fw, Vector2(760, 400), 6, 24.0, 0.6)
	for i in 300:
		if fw.vesicles.size() >= 2:
			break
		fw.step()
	_check(fw.vesicles.size() == 2, "v0.25 precondition: second fusion cell closes")
	if fw.vesicles.size() != 2:
		return
	var fa = fw.vesicles[0]
	var fb = fw.vesicles[1]
	fa.marker = 0
	fb.marker = 0
	_move_cell_units(fw, fb, Vector2(-200, 0))
	var by_id: Dictionary = fw._unit_map()
	_check(fw._cells_touching(fa, fb, by_id), "v0.25 precondition: moved same-marker cells touch")
	fw._fuse_touching_cells(by_id)
	_check(fw.vesicles.size() == 1 and fw.vesicles[0].shell_ids.size() == 12, "v0.25 same-marker touching cells fuse and keep all twelve shells")
	_check(fw.cell_fusions == 1 and fw.cell_engulfments == 0 and fw.vesicles[0].marker == 0, "v0.25 same-marker fusion counts as fusion and preserves the marker")

	# Different-marker cells of similar size do not fuse.
	var dw: ProtoWorld = _vesicle_world()
	dw.cell_interactions_enabled = true
	_check(_close_test_cell(dw, Vector2(540, 400), 6, 24.0, 0), "v0.25 precondition: first rejection cell closes")
	if dw.vesicles.size() != 1:
		return
	_spawn_lipid_ring(dw, Vector2(760, 400), 6, 24.0, 0.6)
	for i in 300:
		if dw.vesicles.size() >= 2:
			break
		dw.step()
	if dw.vesicles.size() != 2:
		_check(false, "v0.25 precondition: second rejection cell closes")
		return
	var da = dw.vesicles[0]
	var db = dw.vesicles[1]
	da.marker = 0
	db.marker = 1
	_move_cell_units(dw, db, Vector2(-200, 0))
	var dby: Dictionary = dw._unit_map()
	dw._fuse_touching_cells(dby)
	_check(dw.vesicles.size() == 2 and dw.cell_fusions == 0 and dw.cell_engulfments == 0, "v0.25 different-marker cells of similar size do not fuse or engulf")

	# Larger cell engulfs a much smaller different-marker cell.
	var ew: ProtoWorld = _vesicle_world()
	ew.cell_interactions_enabled = true
	_check(_close_test_cell(ew, Vector2(620, 400), 10, 40.0, 0), "v0.25 precondition: large engulfment cell closes")
	if ew.vesicles.size() != 1:
		return
	_spawn_lipid_ring(ew, Vector2(800, 400), 5, 20.0, 0.6)
	for i in 300:
		if ew.vesicles.size() >= 2:
			break
		ew.step()
	if ew.vesicles.size() != 2:
		_check(false, "v0.25 precondition: small engulfment cell closes")
		return
	var large = ew.vesicles[0]
	var small = ew.vesicles[1]
	if large.shell_ids.size() < small.shell_ids.size():
		var tmp = large
		large = small
		small = tmp
	large.marker = 0
	small.marker = 1
	_move_cell_units(ew, small, large.center - small.center)
	var eby: Dictionary = ew._unit_map()
	_check(ew._cells_touching(large, small, eby), "v0.25 precondition: moved different-marker cells touch")
	ew._fuse_touching_cells(eby)
	_check(ew.vesicles.size() == 1 and ew.vesicles[0].shell_ids.size() == 15, "v0.25 larger cell engulfs smaller different-marker cell and keeps all shells")
	_check(ew.cell_engulfments == 1 and ew.cell_fusions == 0, "v0.25 engulfment increments the engulfment counter only")
	_check(ew.vesicles[0].marker == large.marker and ew.vesicles[0].division_cooldown >= ProtoConfig.CELL_ENGULF_COOLDOWN, "v0.25 engulfing cell keeps its marker and receives an engulfment cooldown")

	# Recognition: same marker attracts, different marker repels, cooldown pauses sensing.
	var rw: ProtoWorld = _vesicle_world()
	rw.cell_interactions_enabled = true
	_spawn_lipid_ring(rw, Vector2(500, 400), 6, 24.0, 0.6)
	_spawn_lipid_ring(rw, Vector2(620, 400), 6, 24.0, 0.6)
	for i in 300:
		if rw.vesicles.size() >= 2:
			break
		rw.step()
	if rw.vesicles.size() != 2:
		_check(false, "v0.25 precondition: recognition test cells close")
		return
	var ra = rw.vesicles[0]
	var rb = rw.vesicles[1]
	ra.marker = 0
	rb.marker = 0
	ra.division_cooldown = 0.0
	rb.division_cooldown = 0.0
	var accel: Array = []
	for i in rw.units.size():
		accel.append(Vector2.ZERO)
	var ia: int = _unit_index(rw, ra.shell_ids[0])
	var ib: int = _unit_index(rw, rb.shell_ids[0])
	var ab: Vector2 = (rb.center - ra.center).normalized()
	rw._apply_cell_recognition(accel)
	_check(ia >= 0 and ib >= 0 and accel[ia].dot(ab) > 0.0 and accel[ib].dot(ab) < 0.0, "v0.25 same-marker cells attract each other")
	for i in rw.units.size():
		accel[i] = Vector2.ZERO
	rb.marker = 1
	rw._apply_cell_recognition(accel)
	_check(accel[ia].dot(ab) < 0.0 and accel[ib].dot(ab) > 0.0, "v0.25 different-marker cells repel each other")
	for i in rw.units.size():
		accel[i] = Vector2.ZERO
	ra.division_cooldown = 1.0
	rw._apply_cell_recognition(accel)
	_check(accel[ia].length_squared() == 0.0 and accel[ib].length_squared() == 0.0, "v0.25 division cooldown stops cell recognition")

	# Shared cell chemotaxis follows the nutrient gradient only when taxis is positive.
	var cw: ProtoWorld = _vesicle_world()
	cw.cell_interactions_enabled = true
	_check(_close_test_cell(cw, Vector2(640, 400), 6, 24.0, 0), "v0.25 precondition: chemotaxis cell closes")
	if cw.vesicles.is_empty():
		return
	var cv = cw.vesicles[0]
	cw.nutrient.fill(0.0)
	cw.set_nutrient_at(cv.center + Vector2(32, 0), 1.0)
	cw.taxis_strength = 1.0
	var caccel: Array = []
	for i in cw.units.size():
		caccel.append(Vector2.ZERO)
	var ci: int = _unit_index(cw, cv.members[0])
	cw._apply_cell_chemotaxis(caccel)
	_check(ci >= 0 and caccel[ci].x > 0.0, "v0.25 cell members drift along the nutrient gradient")
	for i in cw.units.size():
		caccel[i] = Vector2.ZERO
	cw.taxis_strength = 0.0
	cw._apply_cell_chemotaxis(caccel)
	_check(caccel[ci].length_squared() == 0.0, "v0.25 zero taxis strength disables cell chemotaxis")

	# Division passes marker identity to both daughters.
	var sw: ProtoWorld = _vesicle_world()
	sw.cell_interactions_enabled = false
	_check(_close_test_cell(sw, Vector2(640, 400), 10, 40.0, 4), "v0.25 precondition: marker inheritance cell closes")
	if sw.vesicles.is_empty():
		return
	var sparent = sw.vesicles[0]
	sparent.marker = 2
	sparent.age = ProtoConfig.CELL_DIVISION_MIN_AGE + 1.0
	sparent.division_cooldown = 0.0
	sparent.energy_pool = sparent.energy_capacity * 0.8
	sw._apply_cell_divisions()
	_check(sw.vesicles.size() == 2 and sw.vesicles[0].marker == 2 and sw.vesicles[1].marker == 2, "v0.25 daughter cells inherit the parent marker")
	sw._recount()
	_check(sw.snapshot() == sw.snapshot(), "v0.25 cell interaction state stays deterministic")


func _sum_float_array(values: PackedFloat32Array) -> float:
	var total := 0.0
	for value in values:
		total += float(value)
	return total


func _max_abs_diff(a, b) -> float:
	var worst := 0.0
	var count := mini(a.size(), b.size())
	for i in count:
		worst = maxf(worst, absf(float(a[i]) - float(b[i])))
	if a.size() != b.size():
		return INF
	return worst


## v0.16: native GDExtension hot kernels must agree with the GDScript
## reference fallback over a mixed scenario (wrap + painted membranes +
## pair forces + metabolism + medium/nutrient/signal transport).
func _test_v016_native_parity() -> void:
	# Lipid chain/ring transitions are discrete and can amplify tiny numeric
	# differences into different link choices; this kernel-parity check keeps
	# vesicles off so it measures the native force/metabolism/field kernels.
	var native_world: ProtoWorld = ProtoWorld.new(true, true, true, false)
	var fallback_world: ProtoWorld = ProtoWorld.new(true, true, true, false)
	_check(native_world.native_available == ClassDB.class_exists("ProtoNative"), "native_available reflects the extension class presence")
	_check(native_world.native_enabled, "native acceleration is enabled by default")
	if not native_world.native_available:
		_check(not native_world._native, "missing extension leaves the native handle empty")
		fallback_world.native_enabled = false
		fallback_world.seed_random(777, 60)
		for i in 5:
			fallback_world.step()
		_check(fallback_world.unit_count() == 60, "fallback path keeps simulating without the extension")
		return
	fallback_world.native_enabled = false
	for w in [native_world, fallback_world]:
		w.seed_random(777, 120)
		w.set_wrap(true)
		w.paint_membrane(Vector2(400, 350), 120.0, true)
		w.paint_membrane(Vector2(900, 500), 90.0, true)
	for i in 60:
		native_world.step()
		fallback_world.step()
	var snap_a: Array = native_world.snapshot()
	var snap_b: Array = fallback_world.snapshot()
	var meta_a: Array = snap_a[snap_a.size() - 1]
	var meta_b: Array = snap_b[snap_b.size() - 1]
	_check(snap_a.size() == snap_b.size(), "native and fallback keep the same unit count over sixty steps")
	_check(native_world.active_count == fallback_world.active_count, "native and fallback agree on active count")
	_check(_near(_sum_float_array(native_world.nutrient), _sum_float_array(fallback_world.nutrient), 0.01), "native and fallback nutrient totals agree")
	_check(_near(_sum_float_array(native_world.complex_nutrient), _sum_float_array(fallback_world.complex_nutrient), 0.01), "native and fallback complex nutrient totals agree")
	_check(_near(_sum_float_array(native_world.medium_mass), _sum_float_array(fallback_world.medium_mass), 0.01), "native and fallback medium mass agree")
	_check(_near(_sum_float_array(native_world.signal_field), _sum_float_array(fallback_world.signal_field), 0.01), "native and fallback signal totals agree")
	_check(meta_a[24] == meta_b[24], "native and fallback agree on the membrane mask")
	_check(_max_abs_diff(meta_a[17], meta_b[17]) < 0.001, "native and fallback free nutrient parts agree")
	_check(_max_abs_diff(meta_a[18], meta_b[18]) < 0.001, "native and fallback complex nutrient parts agree")
	_check(meta_a[41] == meta_b[41] and meta_a[44] == meta_b[44], "native and fallback agree on vesicles and open chains")
	var by_id := {}
	for entry in snap_b.slice(0, snap_b.size() - 1):
		by_id[entry[0]] = entry
	var worst_pos := 0.0
	var worst_energy := 0.0
	var worst_state := 0.0
	for entry in snap_a.slice(0, snap_a.size() - 1):
		if not by_id.has(entry[0]):
			worst_pos = INF
			break
		var other: Array = by_id[entry[0]]
		worst_pos = maxf(worst_pos, absf(float(entry[4]) - float(other[4])) + absf(float(entry[5]) - float(other[5])))
		worst_energy = maxf(worst_energy, absf(float(entry[3]) - float(other[3])))
		if entry[1] != other[1] or entry[2] != other[2]:
			worst_state = INF
	_check(worst_pos < 0.05, "native and fallback unit positions stay within 0.05 px over sixty steps")
	_check(worst_energy < 0.001, "native and fallback unit energies stay within 0.001")
	_check(worst_state == 0.0, "native and fallback agree on unit ids, kinds and states")


func _test_v0241_division_preset() -> void:
	_check(ProtoConfig.DIVISION_PRESET_SEED == 7, "v0.24.1 division preset uses seed 7")
	_check(ProtoConfig.DIVISION_PRESET_UNITS == 300 and ProtoConfig.DIVISION_PRESET_UNITS > ProtoConfig.SEED_UNIT_COUNT, "v0.24.1 division preset seeds more units than the default 80")
	var a: ProtoWorld = ProtoWorld.new()
	var b: ProtoWorld = ProtoWorld.new()
	a.set_goal_mode(ProtoConfig.GoalMode.DIVISION)
	b.set_goal_mode(ProtoConfig.GoalMode.DIVISION)
	a.seed_random(ProtoConfig.DIVISION_PRESET_SEED, ProtoConfig.DIVISION_PRESET_UNITS)
	b.seed_random(ProtoConfig.DIVISION_PRESET_SEED, ProtoConfig.DIVISION_PRESET_UNITS)
	_check(a.unit_count() == ProtoConfig.DIVISION_PRESET_UNITS, "v0.24.1 preset seeds 300 units")
	_check(a.goal_mode == ProtoConfig.GoalMode.DIVISION, "v0.24.1 preset seeding preserves the Division Challenge mode")
	_check(a.goal_state == ProtoConfig.Goal.IN_PROGRESS and a.goal_timer == 0.0 and a.time == 0.0, "v0.24.1 preset starts paused at a fresh goal state")
	_check(a.snapshot() == b.snapshot(), "v0.24.1 preset seeding is deterministic for the same seed and count")
	var c: ProtoWorld = ProtoWorld.new()
	c.set_goal_mode(ProtoConfig.GoalMode.EVOLUTION)
	c.seed_random(ProtoConfig.DIVISION_PRESET_SEED, ProtoConfig.DIVISION_PRESET_UNITS)
	_check(c.goal_mode == ProtoConfig.GoalMode.EVOLUTION and c.unit_count() == ProtoConfig.DIVISION_PRESET_UNITS, "v0.24.1 explicit count keeps the selected mode")
	c.seed_random(ProtoConfig.DIVISION_PRESET_SEED)
	_check(c.unit_count() == ProtoConfig.SEED_UNIT_COUNT, "v0.24.1 default seed_random count remains 80")


func _test_v026_colonies_and_roles() -> void:
	_check(ProtoConfig.GoalMode.COLONY == 5 and ProtoConfig.GoalMode.ECOLOGY == 6 and ProtoConfig.GOAL_MODE_NAMES.size() == 7 and ProtoConfig.GOAL_MODE_NAMES[5] == "细胞群挑战" and ProtoConfig.GOAL_MODE_NAMES[6] == "生态挑战", "v0.27 adds the Ecology Challenge goal mode")
	_check(ProtoConfig.GOAL_COLONY_MIN_CELLS == 2 and ProtoConfig.GOAL_COLONY_MIN_ROLES == 2 and ProtoConfig.CELL_COLONY_RANGE > 0.0 and ProtoConfig.CELL_COLONY_ENERGY_SHARE_RATE > 0.0 and ProtoConfig.CELL_COLONY_SIGNAL_EMISSION > 0.0, "v0.26 configures colony quorum, roles, range, energy sharing and signal emission")
	_check(ProtoConfig.CELL_ROLE_COUNT == 3 and ProtoConfig.CELL_ROLE_ABSORBER != ProtoConfig.CELL_ROLE_MOVER and ProtoConfig.CELL_ROLE_MOVER != ProtoConfig.CELL_ROLE_PROTECTOR and ProtoConfig.CELL_ROLE_PROTECTOR != ProtoConfig.CELL_ROLE_ABSORBER, "v0.26 defines three distinct cell roles")
	_check(ProtoConfig.CELL_ROLE_ABSORBER_UPTAKE_SCALE > 1.0 and ProtoConfig.CELL_ROLE_MOVER_TAXIS_SCALE > 1.0 and ProtoConfig.CELL_ROLE_PROTECTOR_DECAY_SCALE < 1.0 and ProtoConfig.CELL_ROLE_PROTECTOR_ENGULF_RESIST > 1.0, "v0.26 role constants affect uptake, taxis, decay and engulf resistance")
	_check(ProtoConfig.COLOR_CELL_ROLES.size() == ProtoConfig.CELL_ROLE_COUNT, "v0.26 supplies one display colour per cell role")

	var cw: ProtoWorld = _vesicle_world()
	cw.cell_interactions_enabled = false
	_check(_close_test_cell(cw, Vector2(560, 400), 6, 24.0, 2), "v0.26 precondition: first test cell closes")
	_spawn_lipid_ring(cw, Vector2(800, 400), 6, 24.0, 0.6)
	for i in 300:
		cw.step()
		if cw.vesicles.size() >= 2:
			break
	_check(cw.vesicles.size() == 2, "v0.26 precondition: second test cell closes")
	if cw.vesicles.size() < 2:
		return
	var c1 = cw.vesicles[0]
	var c2 = cw.vesicles[1]
	_move_cell_units(cw, c2, Vector2(-120, 0))
	cw._sync_vesicle_geometry()
	cw.cell_interactions_enabled = true
	c1.lineage_id = 77
	c2.lineage_id = 77
	c1.marker = 0
	c2.marker = 0
	c1.cell_colony_id = 0
	c2.cell_colony_id = 0

	# Environment-driven roles.
	cw.signal_enabled = true
	cw.signal_field.fill(0.0)
	cw.signal_field[cw.cell_index_at(c1.center)] = 0.5
	_check(cw._cell_role_for_environment(c1) == ProtoConfig.CELL_ROLE_PROTECTOR, "v0.26 high local signal turns a cell into a protector")
	cw.signal_field.fill(0.0)
	cw.signal_enabled = false
	cw.nutrient.fill(0.0)
	cw.complex_nutrient.fill(0.0)
	var cell_w: float = cw.width / float(ProtoConfig.ENV_COLS)
	cw.nutrient[cw.cell_index_at(c1.center)] = 0.1
	cw.nutrient[cw.cell_index_at(c1.center + Vector2(cell_w, 0.0))] = 0.8
	_check(cw.resource_gradient_at(c1.center).length() >= ProtoConfig.CELL_ROLE_GRADIENT_THRESHOLD and cw._cell_role_for_environment(c1) == ProtoConfig.CELL_ROLE_MOVER, "v0.26 scarce resource with a gradient turns a cell into a mover")
	cw.nutrient.fill(0.5)
	cw.complex_nutrient.fill(0.0)
	_check(cw._cell_role_for_environment(c1) == ProtoConfig.CELL_ROLE_ABSORBER, "v0.26 uniform resource turns a cell into an absorber")
	c1.role_timer = 0.0
	c2.role_timer = 0.0
	cw._update_cell_roles(ProtoConfig.CELL_ROLE_UPDATE_INTERVAL + 0.1)
	_check(c1.role == ProtoConfig.CELL_ROLE_ABSORBER and c2.role == ProtoConfig.CELL_ROLE_ABSORBER, "v0.26 periodic role update assigns absorber roles in a uniform environment")

	# Clonal colony formation, role diversity and Colony Challenge.
	cw._update_cell_colonies(0.0)
	cw._update_cell_colonies(3.0)
	_check(c1.cell_colony_id > 0 and c1.cell_colony_id == c2.cell_colony_id and c1.cell_colony_age >= 3.0 and c2.cell_colony_age >= 3.0, "v0.26 nearby same-lineage cells form a colony with an accumulating age")
	cw._recount()
	_check(cw.cell_colony_count == 1 and cw.largest_cell_colony == 2 and cw.cell_colony_qualified_count == 0, "v0.26 a two-cell colony without role diversity is not qualified")
	c2.role = ProtoConfig.CELL_ROLE_MOVER
	cw._recount()
	_check(cw.cell_colony_qualified_count == 1, "v0.26 a two-cell colony with two roles qualifies")
	var info: Dictionary = cw.cell_info(c1.id)
	_check(int(info.get("cell_colony_id", -1)) == c1.cell_colony_id and int(info.get("role", -1)) == c1.role and _near(float(info.get("cell_colony_age", -1.0)), c1.cell_colony_age), "v0.26 cell_info exposes role and colony fields")
	cw.set_goal_mode(ProtoConfig.GoalMode.COLONY)
	_check(cw._goal_condition_met(), "v0.26 Colony Challenge condition is met by a qualified colony")
	cw._update_goal(ProtoConfig.GOAL_HOLD_TIME + 0.1)
	_check(cw.goal_state == ProtoConfig.Goal.SUCCEEDED, "v0.26 Colony Challenge reaches success after the hold time")

	# Colony energy sharing conserves pool energy (minus decay).
	c1.role = ProtoConfig.CELL_ROLE_ABSORBER
	c2.role = ProtoConfig.CELL_ROLE_ABSORBER
	for u in cw.units:
		u.energy = u.capacity
	c1.energy_pool = c1.energy_capacity * 0.8
	c2.energy_pool = 0.0
	var pool_before: float = c1.energy_pool + c2.energy_pool
	cw.cell_colony_energy_shared = 0.0
	cw._apply_cell_energy(1.0)
	_check(cw.cell_colony_energy_shared > 0.0 and c2.energy_pool > 0.0 and c1.energy_pool < c1.energy_capacity * 0.8 and c1.energy_pool + c2.energy_pool <= pool_before + 0.001, "v0.26 colony energy sharing moves pool energy from rich to poor cells conservatively")

	var snap: Array = cw.snapshot()
	var meta: Array = snap[snap.size() - 1]
	_check(meta.size() == 62 and meta[55] == cw.cell_colony_count and meta[56] == cw.largest_cell_colony and meta[57] == cw.cell_colony_qualified_count and _near(float(meta[58]), cw.cell_colony_energy_shared), "v0.26 snapshot metadata appends four colony fields")
	_check(meta[43].size() == 2 and meta[43][0].size() == 20 and int(meta[43][0][16]) == c1.cell_colony_id and _near(float(meta[43][0][17]), c1.cell_colony_age) and int(meta[43][0][18]) == c1.role and _near(float(meta[43][0][19]), c1.health), "v0.27 snapshot cell entries append health after role")
	_check(cw.snapshot() == snap, "v0.26 colony state is deterministic")


func _test_v027_cell_lifecycle() -> void:
	_check(ProtoConfig.GoalMode.ECOLOGY == 6 and ProtoConfig.GOAL_MODE_NAMES.size() == 7 and ProtoConfig.GOAL_MODE_NAMES[6] == "生态挑战", "v0.27 adds the Ecology Challenge goal mode")
	_check(ProtoConfig.CELL_LIFESPAN > 0.0 and ProtoConfig.CELL_LIFECYCLE_DEFAULT and ProtoConfig.CELL_DEATH_RECYCLE_FRACTION > 0.0, "v0.27 defines lifecycle constants")
	var w: ProtoWorld = _vesicle_world()
	w.cell_lifecycle_enabled = true
	_spawn_lipid_ring(w, Vector2(520, 400), 6, 24.0, 0.6)
	for i in 240:
		w.step()
		if w.vesicles.size() >= 1:
			break
	_check(w.vesicles.size() == 1, "v0.27 precondition: cell closes")
	if w.vesicles.size() < 1:
		return
	var cell = w.vesicles[0]
	w.cell_interactions_enabled = true
	cell.cell_colony_id = 0
	cell.role = ProtoConfig.CELL_ROLE_PROTECTOR
	cell.energy_pool = cell.energy_capacity * 0.75
	cell.health = 1.0
	w._update_cell_lifecycles(30.0)
	_check(_near(cell.health, 0.8, 0.01), "v0.27 protector and energy reserve slow cell aging")
	cell.role = ProtoConfig.CELL_ROLE_ABSORBER
	cell.energy_pool = 0.0
	w._update_cell_lifecycles(10.0)
	_check(_near(cell.health, 0.55, 0.01), "v0.27 starving cells age faster")
	cell.role = ProtoConfig.CELL_ROLE_PROTECTOR
	cell.cell_colony_id = 5
	cell.energy_pool = cell.energy_capacity * 0.75
	w._update_cell_lifecycles(10.0)
	_check(_near(cell.health, 0.5, 0.01), "v0.27 colony protector stack further slows aging")
	w.cell_lifecycle_enabled = false
	var frozen_health: float = cell.health
	w._update_cell_lifecycles(100.0)
	_check(_near(cell.health, frozen_health, 0.0001), "v0.27 disabling lifecycle pauses natural aging")
	var info: Dictionary = w.cell_info(cell.id)
	_check(_near(float(info.get("health", -1.0)), cell.health, 0.0001) and _near(float(info.get("lifespan", -1.0)), ProtoConfig.CELL_LIFESPAN), "v0.27 cell_info exposes health and lifespan")
	w.cell_lifecycle_enabled = true
	cell.cell_colony_id = 0
	cell.role = ProtoConfig.CELL_ROLE_ABSORBER
	cell.health = 0.001
	cell.age = 12.3
	cell.energy_pool = cell.energy_capacity * 0.5
	var pool_before: float = cell.energy_pool
	var units_before: int = w.unit_count()
	var shells_before: int = cell.shell_ids.size()
	w.nutrient.fill(0.0)
	w._update_cell_lifecycles(1.0)
	var expect_recycled: float = pool_before * ProtoConfig.CELL_DEATH_RECYCLE_FRACTION
	_check(w.vesicles.is_empty() and w.cell_deaths == 1, "v0.27 zero health ruptures the cell and counts a natural death")
	_check(w.unit_count() == units_before and units_before >= shells_before, "v0.27 membrane rupture conserves all units as free particles")
	_check(_near(w.cell_recycled_energy, expect_recycled, 0.01), "v0.27 death recycles part of the pool energy")
	var nutr_sum: float = 0.0
	for i in w.nutrient.size():
		nutr_sum += w.nutrient[i]
	_check(_near(nutr_sum, expect_recycled / ProtoConfig.NUTRIENT_ENERGY_PER_CELL, 0.05), "v0.27 recycled energy becomes local free nutrient")
	var released_grace := false
	var released_free := true
	for u in w.units:
		if u.vesicle_id != 0:
			released_free = false
		if u.membrane_entry_grace >= ProtoConfig.CELL_DEATH_RELEASE_GRACE:
			released_grace = true
	_check(released_free and released_grace, "v0.27 released units get membrane release grace")
	w._recount()
	_check(w.cell_deaths == 1 and w.cell_max_age == 0.0, "v0.27 recount keeps cumulative deaths and clears empty cell age")
	var snap: Array = w.snapshot()
	var meta: Array = snap[snap.size() - 1]
	_check(meta.size() == 62 and meta[59] == 1 and _near(float(meta[60]), w.cell_recycled_energy) and _near(float(meta[61]), w.cell_max_age), "v0.27 snapshot metadata appends deaths, recycled energy and max age")
	w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 300), 0.5, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	w.set_goal_mode(ProtoConfig.GoalMode.ECOLOGY)
	w.cell_colony_qualified_count = 1
	w.cell_divisions = 1
	w.cell_deaths = 1
	w._recount()
	w.cell_colony_qualified_count = 1
	w.cell_divisions = 1
	w.cell_deaths = 1
	_check(w._goal_condition_met(), "v0.27 Ecology Challenge needs a qualified colony, divisions and natural deaths")
	w._update_goal(ProtoConfig.GOAL_HOLD_TIME + 0.1)
	_check(w.goal_state == ProtoConfig.Goal.SUCCEEDED, "v0.27 Ecology Challenge reaches success after the hold time")
