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
	_test_contact_repulsion_and_matrix()
	_test_energy_exchange()
	_test_energy_rates_and_states()
	_test_state_cycle()
	_test_goal_success_and_reset()
	_test_goal_dormancy_and_extinction()
	_test_dark_world_goes_dormant()
	_test_seed_random()
	_test_determinism()
	_test_stress_bounds()
	if _failures > 0:
		printerr("Proto-World: %d of %d checks failed." % [_failures, _checks])
		quit(1)
	else:
		print("All %d Proto-World checks passed." % _checks)
		quit(0)


## A quiet world: no light, no metabolism, no force, no exchange.
func _quiet_world() -> ProtoWorld:
	var w: ProtoWorld = ProtoWorld.new()
	w.light = 0.0
	w.metabolism_scale = 0.0
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	return w


func _test_initialization() -> void:
	var w: ProtoWorld = ProtoWorld.new()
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
	var w: ProtoWorld = ProtoWorld.new()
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
	var full_world: ProtoWorld = ProtoWorld.new()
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
	w.step()
	var damp: float = exp(-1.0 / 60.0)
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
	wall.vel = Vector2(100, 0)
	s.step()
	_check(_near(wall.pos.x, 1273.0), "soft wall clamps position to width - radius")
	_check(_near(wall.vel.x, -100.0 * damp * 0.5, 0.001), "soft wall reflects with half speed")
	var corner = s.spawn_unit(ProtoConfig.Kind.PLATE, Vector2(10, 10), 0.5)
	corner.vel = Vector2(-80, -80)
	s.step()
	_check(_near(corner.pos.x, 10.0) and _near(corner.pos.y, 10.0), "soft wall clamps top-left corner")
	_check(_near(corner.vel.x, 80.0 * damp * 0.5, 0.001) and _near(corner.vel.y, 80.0 * damp * 0.5, 0.001), "both wall components reflect")
	# Moving away from a wall is not reflected.
	var away = s.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(1273, 600), 0.5)
	away.vel = Vector2(-100, 0)
	s.step()
	_check(away.vel.x < 0.0 and _near(away.vel.x, -100.0 * damp, 0.001), "unit moving away from wall keeps velocity")


func _test_speed_damping_and_heading() -> void:
	var w: ProtoWorld = _quiet_world()
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(600, 400), 0.5)
	u.vel = Vector2(100, 0)
	w.step()
	var damp: float = exp(-1.0 / 60.0)
	_check(_near(u.vel.length(), 100.0 * damp, 0.001), "drag scales speed by exp(-dt)")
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
	# Plate heading is also updated, motes are not.
	var plate = w.spawn_unit(ProtoConfig.Kind.PLATE, Vector2(200, 200), 0.5, ProtoConfig.State.REST, 0.0)
	plate.vel = Vector2(0, -100)
	var mote = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(800, 600), 0.5, ProtoConfig.State.REST, 0.0)
	mote.vel = Vector2(0, -100)
	w.step()
	_check(plate.heading == 0.0, "plate heading is ignored")
	_check(mote.heading == 0.0, "mote heading is ignored")


func _test_contact_repulsion_and_matrix() -> void:
	# Overlapping units separate and accelerate apart.
	var w: ProtoWorld = _quiet_world()
	var a = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.35)
	var b = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(110, 100), 0.35)
	w.step()
	_check(a.pos.distance_to(b.pos) > 10.5, "overlapping units are pushed apart")
	_check(a.vel.x < 0.0 and b.vel.x > 0.0, "contact repulsion accelerates both apart")
	_check(_near(a.vel.y, 0.0) and _near(b.vel.y, 0.0), "contact repulsion is along the center line")

	# Asymmetric matrix: mote flees a plate while the plate chases the mote.
	var m: ProtoWorld = _quiet_world()
	m.force_strength = 45.0
	m.effect_range = 90.0
	var fm = m.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(500, 400), 0.5, ProtoConfig.State.ACTIVE)
	var fp = m.spawn_unit(ProtoConfig.Kind.PLATE, Vector2(580, 400), 0.5, ProtoConfig.State.ACTIVE)
	m.step()
	var damp: float = exp(-1.0 / 60.0)
	# distance 80, range 90 -> weight 2/9, matrix[PLATE][MOTE] = -0.3, matrix[MOTE][PLATE] = 0.7
	var expected_mote: float = 45.0 * -0.3 * (2.0 / 9.0) / 1.0 / 60.0 * damp
	var expected_plate: float = -45.0 * 0.7 * (2.0 / 9.0) / 3.0 / 60.0 * damp
	_check(_near(fm.vel.x, expected_mote, 0.001), "mote is repelled by plate with matrix weight")
	_check(_near(fp.vel.x, expected_plate, 0.001), "plate is attracted to mote with matrix weight")
	_check(fm.vel.x < 0.0 and fp.vel.x < 0.0, "both accelerate left in this arrangement")
	_check(_near(fm.vel.y, 0.0) and _near(fp.vel.y, 0.0), "matrix force is along the center line")

	# Outside effect range there is no force.
	var f: ProtoWorld = _quiet_world()
	f.force_strength = 45.0
	f.effect_range = 90.0
	var fa = f.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(500, 400), 0.5)
	var fb = f.spawn_unit(ProtoConfig.Kind.PLATE, Vector2(600, 400), 0.5)
	f.step()
	_check(_near(fa.vel.x, 0.0) and _near(fa.vel.y, 0.0), "no force beyond effect range (a)")
	_check(_near(fb.vel.x, 0.0) and _near(fb.vel.y, 0.0), "no force beyond effect range (b)")

	# Mote + rod pair is mutually attractive, so they close the gap.
	var g: ProtoWorld = _quiet_world()
	g.force_strength = 45.0
	g.effect_range = 90.0
	var gm = g.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(500, 400), 0.5)
	var gr = g.spawn_unit(ProtoConfig.Kind.ROD, Vector2(560, 400), 0.5)
	g.step()
	_check(gm.vel.x > 0.0 and gr.vel.x < 0.0, "mote and rod attract each other")

	# Force strength zero removes all mid-range force but keeps contact repulsion.
	var c: ProtoWorld = _quiet_world()
	c.force_strength = 0.0
	c.effect_range = 90.0
	var ca = c.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(500, 400), 0.5)
	var cb = c.spawn_unit(ProtoConfig.Kind.ROD, Vector2(560, 400), 0.5)
	c.step()
	_check(_near(ca.vel.x, 0.0) and _near(cb.vel.x, 0.0), "zero force strength disables mid-range force")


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
	var w: ProtoWorld = ProtoWorld.new()
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	w.metabolism_scale = 1.0
	w.light = 1.0

	# REST: (+0.08 - 0.01) * cap per second.
	var rest = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.1, ProtoConfig.State.REST)
	w.step()
	_check(_near(rest.energy, 6.07, 0.0001), "REST absorbs 8% and leaks 1%")
	_check(rest.state == ProtoConfig.State.REST, "REST stays REST below 0.6")

	# ACTIVE high ratio (>= 0.6): (0.16 - 0.10) * cap per second.
	var act_hi = w.spawn_unit(ProtoConfig.Kind.ROD, Vector2(200, 100), 0.65, ProtoConfig.State.ACTIVE)
	w.step()
	_check(_near(act_hi.energy, 58.59, 0.0001), "ACTIVE high absorbs 16% and spends 10%")
	_check(act_hi.state == ProtoConfig.State.ACTIVE, "ACTIVE high stays ACTIVE below 0.8")

	# ACTIVE low ratio (< 0.6): (0.04 - 0.10) * cap per second.
	var act_lo = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300, 100), 0.3, ProtoConfig.State.ACTIVE)
	w.step()
	_check(_near(act_lo.energy, 17.94, 0.0001), "ACTIVE low absorbs 4% and spends 10%")
	_check(act_lo.state == ProtoConfig.State.ACTIVE, "ACTIVE low stays ACTIVE above 0.15")

	# CHARGED: leaks 3% * metabolism per second.
	var charged = w.spawn_unit(ProtoConfig.Kind.PLATE, Vector2(400, 100), 0.75, ProtoConfig.State.CHARGED)
	w.step()
	_check(_near(charged.energy, 89.94, 0.0001), "CHARGED leaks 3% per second")
	_check(charged.state == ProtoConfig.State.CHARGED, "CHARGED stays CHARGED above 0.5")

	# SPENT does not absorb light.
	var spent = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(500, 100), 0.5, ProtoConfig.State.SPENT)
	w.step()
	_check(_near(spent.energy, 30.0), "SPENT neither absorbs nor leaks")
	_check(spent.state == ProtoConfig.State.SPENT, "SPENT holds for its dwell time")

	# Metabolism scale multiplies rates.
	var scaled: ProtoWorld = ProtoWorld.new()
	scaled.force_strength = 0.0
	scaled.exchange_rate = 0.0
	scaled.metabolism_scale = 2.0
	scaled.light = 1.0
	var fast = scaled.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.1, ProtoConfig.State.REST)
	scaled.step()
	_check(_near(fast.energy, 6.14, 0.0001), "metabolism scale doubles net REST change")

	# Darkness removes absorption; REST only leaks.
	var dark: ProtoWorld = ProtoWorld.new()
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
	var hi = c.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.799, ProtoConfig.State.ACTIVE)
	c.step()
	_check(hi.state == ProtoConfig.State.CHARGED, "ACTIVE crossing 0.8 becomes CHARGED")
	var lo = c.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200, 100), 0.151, ProtoConfig.State.ACTIVE)
	c.step()
	_check(lo.state == ProtoConfig.State.SPENT, "ACTIVE crossing 0.15 becomes SPENT")
	# CHARGED crossing 0.5 becomes ACTIVE.
	var d: ProtoWorld = _quiet_world()
	d.metabolism_scale = 1.0
	d.light = 1.0
	var ch = d.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100, 100), 0.5004, ProtoConfig.State.CHARGED)
	d.step()
	_check(ch.state == ProtoConfig.State.ACTIVE, "CHARGED crossing 0.5 becomes ACTIVE")
	# Energy never leaves [0, capacity].
	_check(rest.energy >= 0.0 and rest.energy <= rest.capacity, "energy stays within bounds")


func _test_state_cycle() -> void:
	# A lone unit in light runs a full cycle REST -> ACTIVE -> CHARGED -> ACTIVE -> SPENT -> REST.
	var w: ProtoWorld = ProtoWorld.new()
	w.light = 1.0
	w.metabolism_scale = 1.0
	w.force_strength = 0.0
	w.exchange_rate = 0.0
	var u = w.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640, 400), 0.0, ProtoConfig.State.REST)
	var transitions: Array = [u.state]
	var times: Array = [0.0]
	var in_bounds: bool = true
	for i in 2400:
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
		_check(cycle_time > 25.0 and cycle_time < 35.0, "full cycle takes roughly 30 seconds (got %.2f)" % cycle_time)
		var stages: Array = []
		for k in range(1, 6):
			stages.append(times[k] - times[k - 1])
		# REST charge ~8.6s, ACTIVE charge ~3.3s, CHARGED drain ~10s, ACTIVE drain ~5.8s, SPENT dwell 2.5s
		_check(stages[0] > 7.0 and stages[0] < 10.0, "REST stage duration (%.2f)" % stages[0])
		_check(stages[1] > 2.5 and stages[1] < 5.0, "ACTIVE charge duration (%.2f)" % stages[1])
		_check(stages[2] > 8.0 and stages[2] < 12.0, "CHARGED drain duration (%.2f)" % stages[2])
		_check(stages[3] > 4.0 and stages[3] < 8.0, "ACTIVE drain duration (%.2f)" % stages[3])
		_check(_near(stages[4], 2.5, 0.05), "SPENT dwell is 2.5 seconds (%.2f)" % stages[4])
	_check(in_bounds, "energy stays within bounds across the cycle")


func _test_goal_success_and_reset() -> void:
	var w: ProtoWorld = ProtoWorld.new()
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
	var r: ProtoWorld = ProtoWorld.new()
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
	var e: ProtoWorld = ProtoWorld.new()
	e.step()
	_check(e.goal_state == ProtoConfig.Goal.EXTINCT, "empty world is EXTINCT after one step")
	_check(e.goal_timer == 0.0 and e.dormant_timer == 0.0, "extinction clears timers")
	_check(_near(e.time, 1.0 / 60.0), "time advances even when empty")
	e.step()
	_check(e.goal_state == ProtoConfig.Goal.EXTINCT and _near(e.time, 2.0 / 60.0), "extinction is sticky and time continues")
	# Clearing a non-empty world resets the goal; empty step extinguishes it again.
	var c: ProtoWorld = ProtoWorld.new()
	c.seed_random(1, 5)
	c.clear()
	_check(c.goal_state == ProtoConfig.Goal.IN_PROGRESS and c.unit_count() == 0, "clear returns an empty world to in-progress")
	c.step()
	_check(c.goal_state == ProtoConfig.Goal.EXTINCT, "cleared empty world goes EXTINCT on step")

	# Dormancy: no active units for 10 seconds while units still exist.
	var w: ProtoWorld = ProtoWorld.new()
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
	var p: ProtoWorld = ProtoWorld.new()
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
	var w: ProtoWorld = ProtoWorld.new()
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
	var lit: ProtoWorld = ProtoWorld.new()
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
	var w: ProtoWorld = ProtoWorld.new()
	w.seed_random(5, 1000)
	_check(w.unit_count() == ProtoConfig.MAX_UNITS, "seed count is clamped to MAX_UNITS")
	_check(w.time == 0.0 and w.step_count == 0, "seed resets time")
	_check(w.goal_state == ProtoConfig.Goal.IN_PROGRESS, "seed resets goal")
	_check(w.goal_timer == 0.0 and w.dormant_timer == 0.0, "seed resets goal timers")
	var seen: Array = [false, false, false]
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
	_check(all_ok, "seeded units are REST with 0.2..0.6 energy inside the world")
	_check(seen[0] and seen[1] and seen[2], "seeded population contains all three kinds")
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
		var a: ProtoWorld = ProtoWorld.new()
		a.set_wrap(wrap_mode)
		a.seed_random(4242, 80)
		for i in 600:
			a.step()
		var snap_a: Array = a.snapshot()
		var goal_a: int = a.goal_state
		var timer_a: float = a.goal_timer

		var b: ProtoWorld = ProtoWorld.new()
		b.set_wrap(wrap_mode)
		b.seed_random(4242, 80)
		for i in 600:
			b.step()
		var snap_b: Array = b.snapshot()
		_check(snap_a.size() == 80, "snapshot covers every unit (wrap=%s)" % wrap_mode)
		_check(snap_a == snap_b, "same seed + same steps gives identical snapshots (wrap=%s)" % wrap_mode)
		_check(goal_a == b.goal_state and timer_a == b.goal_timer, "goal progress is deterministic (wrap=%s)" % wrap_mode)
		_check(_near(a.time, 10.0, 0.0001) and a.step_count == 600, "600 steps is 10 seconds (wrap=%s)" % wrap_mode)
		_check(a.units.size() == 80, "no unit is lost by stepping (wrap=%s)" % wrap_mode)


func _test_stress_bounds() -> void:
	var w: ProtoWorld = ProtoWorld.new()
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
			if u.vel.length() > ProtoConfig.MAX_SPEED + 0.01:
				ok = false
		var total: int = 0
		for c in w.state_counts:
			total += c
		if total != w.unit_count():
			ok = false
	_check(ok, "energy, speed and counts stay bounded under extreme parameters")
	_check(w.unit_count() == 80, "stress run keeps unit count")
