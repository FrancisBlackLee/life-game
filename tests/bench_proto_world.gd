extends SceneTree
## Performance benchmark for the Proto-Life simulation core.
## Run: godot --headless --path . --script res://tests/bench_proto_world.gd
##
## Targets (AGENTS / plan M3): 300 units sustain at least 60 steps/s on the dev
## machine, and the world does not crash up to 600 units (default cap).

const ProtoWorld = preload("res://scripts/proto/proto_world.gd")
const ProtoConfig = preload("res://scripts/proto/proto_config.gd")

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ok := true
	print("Proto-Life benchmark (headless, one step = 1/60 s of simulated time)")
	print("case                             units  steps  total_ms  ms/step  steps/s  x_realtime")
	ok = _bench("80 units x 600 steps (default)", 80, 600, {}, true) and ok
	ok = _bench("300 units x 300 steps (default)", 300, 300, {}, true) and ok
	ok = _bench("600 units x 120 steps (default)", 600, 120, {}, false) and ok
	ok = _bench("600 units x 120 (stress params)", 600, 120, {
		"light": 3.0, "force_strength": 120.0, "effect_range": 160.0,
		"exchange_rate": 12.0, "metabolism_scale": ProtoConfig.METABOLISM_SCALE_MAX,
		"medium_drag": ProtoConfig.MEDIUM_DRAG_MAX,
		"medium_stiffness": ProtoConfig.MEDIUM_STIFFNESS_MAX,
		"nutrient_diffusion": ProtoConfig.NUTRIENT_DIFFUSION_MAX,
	}, false) and ok
	if ok:
		print("All Proto-Life benchmark targets passed.")
	else:
		print("BENCHMARK FAILED: see rows marked FAIL.")
	quit(0 if ok else 1)


func _bench(label: String, unit_count: int, steps: int, overrides: Dictionary, require_realtime: bool) -> bool:
	var world: ProtoWorld = ProtoWorld.new()
	world.seed_random(424242, unit_count)
	for key in overrides:
		world.set(key, overrides[key])
	var start := Time.get_ticks_usec()
	for i in steps:
		world.step()
	var elapsed_usec := Time.get_ticks_usec() - start
	var total_ms := elapsed_usec / 1000.0
	var ms_per_step := total_ms / float(steps)
	var steps_per_sec := 1000.0 / maxf(ms_per_step, 0.0001)
	var realtime := steps_per_sec / 60.0
	var ok := ms_per_step > 0.0
	if require_realtime:
		ok = ok and steps_per_sec >= 60.0
	print("%-32s %6d %6d %9.1f %8.3f %8.1f %9.1fx%s" % [
		label, world.units.size(), steps, total_ms, ms_per_step, steps_per_sec, realtime,
		"" if ok else "  FAIL",
	])
	return ok
