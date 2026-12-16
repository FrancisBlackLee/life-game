extends SceneTree
## Headless unit tests for the simulation logic.
## Run with:
##   godot --headless --path . --script res://tests/test_life_grid.gd

const LifeGrid := preload("res://scripts/life_grid.gd")

var _checks := 0
var _failures := 0


func _init() -> void:
	_test_block_is_still_life()
	_test_blinker_oscillates()
	_test_underpopulation_and_overpopulation()
	_test_birth_on_exactly_three_neighbours()
	_test_edges_do_not_wrap_by_default()
	_test_wrap_lets_glider_travel_around()
	_test_glider_walks_one_cell_per_four_generations()
	_test_toggle_and_population_bookkeeping()
	_test_clear()
	_test_resize_preserves_overlap_and_clamps()
	_test_resize_grows_and_keeps_cells()
	_test_resize_can_drop_cells()
	_test_resize_without_preserve_clears()
	_test_wrap_switch_resets_generation_only()
	_test_randomize_is_deterministic_with_seed()
	_test_place_pattern_and_out_of_bounds()
	_test_empty_board_stays_empty()
	_test_size_limits()

	if _failures > 0:
		push_error("%d of %d checks failed" % [_failures, _checks])
		quit(1)
	else:
		print("All %d checks passed." % _checks)
		quit(0)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)


func _pattern_to_grid(rows: Array) -> LifeGrid:
	var grid := LifeGrid.new(maxi(rows[0].length(), 5), maxi(rows.size(), 5))
	grid.place_pattern(rows, 0, 0)
	return grid


func _live_set(grid: LifeGrid) -> Array:
	var live := []
	for y in grid.height:
		for x in grid.width:
			if grid.get_cell(x, y):
				live.append(Vector2i(x, y))
	live.sort()
	return live


func _test_block_is_still_life() -> void:
	var rows := [
		"....",
		".##.",
		".##.",
		"....",
	]
	var grid := _pattern_to_grid(rows)
	var before := _live_set(grid)
	grid.step()
	_check(_live_set(grid) == before, "block must remain unchanged after one step")
	_check(grid.generation == 1, "generation increments after a step")
	_check(grid.population == 4, "block population stays 4")


func _test_blinker_oscillates() -> void:
	var horizontal := [
		".....",
		".....",
		".###.",
		".....",
		".....",
	]
	var vertical := [
		".....",
		"..#..",
		"..#..",
		"..#..",
		".....",
	]
	var grid := _pattern_to_grid(horizontal)
	grid.step()
	_check(_live_set(grid) == _live_set(_pattern_to_grid(vertical)), "horizontal blinker becomes vertical")
	grid.step()
	_check(_live_set(grid) == _live_set(_pattern_to_grid(horizontal)), "vertical blinker becomes horizontal again")
	_check(grid.generation == 2, "blinker generation counts two steps")


func _test_underpopulation_and_overpopulation() -> void:
	# A solid 3x3 block: corners have 3 neighbours (survive), edge middles have
	# 5 and the centre has 8 (both die). The four dead cells just outside each
	# edge middle see exactly 3 neighbours and are born, so 8 cells remain.
	# Place the block at (1,1) so all four birth cells are inside the 5x5 grid.
	var grid := LifeGrid.new(5, 5)
	grid.place_pattern(["###", "###", "###"], 1, 1)
	grid.step()
	_check(not grid.get_cell(2, 2), "overpopulated centre of a 3x3 block dies")
	_check(grid.population == 8, "solid 3x3 evolves into a ring of 8 cells (got %d)" % grid.population)
	_check(grid.get_cell(1, 1), "corner of the 3x3 block survives with 3 neighbours")
	_check(grid.get_cell(2, 0), "dead cell just outside the block is born")
	_check(not grid.get_cell(2, 1), "edge middle with 5 neighbours dies")

	var lone := _pattern_to_grid([
		".....",
		"..#..",
		".....",
		".....",
		".....",
	])
	lone.step()
	_check(lone.population == 0, "lone cell dies of underpopulation")


func _test_birth_on_exactly_three_neighbours() -> void:
	# Living cells (1,0), (0,1) and (1,1): the dead cell (0,0) sees all three,
	# while the dead cell (2,0) only sees (1,0) and (1,1).
	var grid := _pattern_to_grid([
		".#.",
		"##.",
		"...",
	])
	_check(not grid.get_cell(0, 0), "dead cell with 3 neighbours is not alive yet")
	grid.step()
	_check(grid.get_cell(0, 0), "dead cell with exactly 3 neighbours becomes alive")
	_check(not grid.get_cell(2, 0), "dead cell with 2 neighbours stays dead")


func _test_edges_do_not_wrap_by_default() -> void:
	var grid := _pattern_to_grid([
		"#....",
		".....",
		"#....",
		".....",
		"#....",
	])
	grid.step()
	# Without wrapping the three cells on the left edge each see at most 2 neighbours.
	_check(grid.population == 0, "left-edge column without wrap dies out")
	# Cells in opposite corners must not see each other.
	var corners := _pattern_to_grid([
		"#...#",
		".....",
		".....",
		".....",
		"#...#",
	])
	corners.step()
	_check(corners.population == 0, "corner cells do not see each other without wrap")


func _test_wrap_lets_glider_travel_around() -> void:
	# Glider at (3,3) fills the bottom-right 3x3 corner of a 6x6 torus. After
	# four generations it has translated by (+1,+1) modulo 6.
	var grid := LifeGrid.new(6, 6, true)
	grid.place_pattern([".#.", "..#", "###"], 3, 3)
	for i in 4:
		grid.step()
	var expected := [
		Vector2i(0, 0), Vector2i(4, 0), Vector2i(5, 0),
		Vector2i(5, 4), Vector2i(0, 5),
	]
	expected.sort()
	_check(_live_set(grid) == expected, "glider wraps across both edges intact")
	_check(grid.population == 5, "wrapped glider keeps 5 cells")
	_check(grid.generation == 4, "wrapped glider generation count is 4")
	# Without wrapping the same corner glider loses cells at the edge, so it
	# cannot complete the wrap-around translation.
	var flat := LifeGrid.new(6, 6, false)
	flat.place_pattern([".#.", "..#", "###"], 3, 3)
	for i in 4:
		flat.step()
	_check(_live_set(flat) != expected, "the same glider does not wrap when wrapping is off")


func _test_glider_walks_one_cell_per_four_generations() -> void:
	var grid := LifeGrid.new(12, 12)
	grid.place_pattern([".#.", "..#", "###"], 1, 1)
	for i in 4:
		grid.step()
	var expected := LifeGrid.new(12, 12)
	expected.place_pattern([".#.", "..#", "###"], 2, 2)
	_check(_live_set(grid) == _live_set(expected), "glider translates by (+1,+1) every 4 generations")
	_check(grid.population == 5, "glider population stays 5")
	_check(grid.generation == 4, "glider generation count is 4")


func _test_toggle_and_population_bookkeeping() -> void:
	var grid := LifeGrid.new()
	_check(grid.population == 0, "new grid is empty")
	_check(grid.toggle_cell(3, 4), "toggling a dead cell returns true")
	_check(grid.get_cell(3, 4), "toggled cell is alive")
	_check(grid.population == 1, "population increments on birth")
	_check(not grid.set_cell(3, 4, true), "setting an already-alive cell reports no change")
	_check(grid.population == 1, "population does not double count")
	_check(grid.toggle_cell(3, 4), "toggling a live cell returns true")
	_check(not grid.get_cell(3, 4), "toggled cell is dead")
	_check(grid.population == 0, "population decrements on death")
	_check(not grid.set_cell(-1, 0, true), "out-of-bounds writes are rejected")
	_check(not grid.set_cell(grid.width, 0, true), "x == width is out of bounds")
	_check(not grid.set_cell(0, grid.height, true), "y == height is out of bounds")
	_check(not grid.toggle_cell(-1, -1), "out-of-bounds toggles are rejected")
	_check(grid.population == 0, "rejected writes leave population untouched")


func _test_clear() -> void:
	var grid := _pattern_to_grid([".#.", "..#", "###"])
	grid.step()
	grid.clear()
	_check(grid.population == 0, "clear empties the population")
	_check(grid.generation == 0, "clear resets the generation")
	_check(_live_set(grid).is_empty(), "clear leaves no living cells")


func _test_resize_preserves_overlap_and_clamps() -> void:
	var grid := LifeGrid.new(8, 8)
	grid.place_pattern([".#.", "..#", "###"], 0, 0)
	grid.set_cell(7, 7, true)
	grid.step()
	var live_before := _live_set(grid)
	_check(grid.generation > 0, "fixture was advanced before resize")
	# Shrink: cells outside the new bounds are dropped, the inside ones stay.
	grid.resize(5, 5, true)
	_check(grid.width == 5 and grid.height == 5, "grid shrinks to the minimum 5x5")
	_check(not grid.get_cell(7, 7), "cell outside the new bounds is gone")
	_check(grid.generation == 0, "resize resets the generation")
	var expected := 0
	for cell in live_before:
		if cell.x < 5 and cell.y < 5:
			expected += 1
			_check(grid.get_cell(cell.x, cell.y), "overlapping living cell preserved at %s" % cell)
	_check(expected > 0, "fixture has living cells inside the overlap")
	_check(grid.population == expected, "population equals preserved cells (got %d, want %d)" % [grid.population, expected])
	# Requests outside the allowed range are clamped.
	grid.resize(1, 9999, false)
	_check(grid.width == LifeGrid.MIN_SIZE, "width clamps to MIN_SIZE")
	_check(grid.height == LifeGrid.MAX_SIZE, "height clamps to MAX_SIZE")
	_check(grid.cells.size() == grid.width * grid.height, "cell buffer matches dimensions")
	# Resizing to the same size keeps the board untouched.
	var before := grid.cells.duplicate()
	grid.generation = 7
	grid.resize(grid.width, grid.height, true)
	_check(grid.cells == before, "same-size resize leaves cells untouched")
	_check(grid.generation == 7, "same-size resize keeps the generation")


func _test_resize_grows_and_keeps_cells() -> void:
	var grid := LifeGrid.new(5, 5)
	grid.set_cell(0, 0, true)
	grid.set_cell(4, 4, true)
	grid.resize(9, 7, true)
	_check(grid.width == 9 and grid.height == 7, "grid grows to 9x7")
	_check(grid.get_cell(0, 0) and grid.get_cell(4, 4), "existing cells stay at the same coordinates")
	_check(grid.population == 2, "growing preserves the population")
	# The newly added region must be dead and addressable.
	_check(not grid.get_cell(8, 6), "new cells are dead")
	_check(grid.set_cell(8, 6, true), "new cells can be written after growing")


func _test_resize_can_drop_cells() -> void:
	var grid := LifeGrid.new(10, 10)
	grid.set_cell(1, 1, true)
	grid.set_cell(8, 8, true)
	grid.resize(5, 5, true)
	_check(grid.population == 1, "shrinking drops cells outside the new bounds")
	_check(grid.get_cell(1, 1), "cell inside the new bounds survives shrinking")
	_check(not grid.get_cell(8, 8), "cell outside the new bounds is gone")


func _test_resize_without_preserve_clears() -> void:
	var grid := _pattern_to_grid([".#.", "..#", "###"])
	grid.resize(6, 6, false)
	_check(grid.population == 0, "resize without preserve clears the board")
	_check(_live_set(grid).is_empty(), "no living cells remain after non-preserving resize")


func _test_wrap_switch_resets_generation_only() -> void:
	var grid := _pattern_to_grid([".#.", "..#", "###"])
	grid.set_cell(2, 2, true)
	for i in 3:
		grid.step()
	var live_before := _live_set(grid)
	grid.set_wrap(true)
	_check(grid.wrap, "wrap flag is enabled")
	_check(grid.generation == 0, "switching wrap resets the generation")
	_check(_live_set(grid) == live_before, "switching wrap keeps the living cells")
	grid.set_wrap(true)
	_check(grid.generation == 0, "no-op wrap switch leaves state alone")
	# A 2x2 block in a wrapping grid is still a still life.
	var block := LifeGrid.new(5, 5, true)
	block.place_pattern([".##.", ".##."], 1, 1)
	block.step()
	_check(block.population == 4, "block is a still life with wrap")


func _test_randomize_is_deterministic_with_seed() -> void:
	var a := LifeGrid.new(20, 15)
	var b := LifeGrid.new(20, 15)
	var rng_a := RandomNumberGenerator.new()
	rng_a.seed = 123456
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = 123456
	a.randomize(rng_a, 0.4)
	b.randomize(rng_b, 0.4)
	_check(a.cells == b.cells, "same seed produces the same board")
	_check(a.population == b.population, "same seed produces the same population")
	_check(a.population > 0 and a.population < a.cells.size(), "random board is neither empty nor full")
	_check(a.generation == 0, "randomize resets the generation")
	var rng_c := RandomNumberGenerator.new()
	rng_c.seed = 999
	a.randomize(rng_c, 1.0)
	_check(a.population == a.cells.size(), "density 1.0 fills the board")
	a.randomize(rng_c, 0.0)
	_check(a.population == 0, "density 0.0 empties the board")


func _test_place_pattern_and_out_of_bounds() -> void:
	var grid := LifeGrid.new(5, 5)
	var placed := grid.place_pattern([".#.", "..#", "###"], 0, 0)
	_check(placed == 5, "pattern places five cells")
	_check(grid.population == 5, "population matches placed cells")
	var overlap := grid.place_pattern([".#.", "..#", "###"], 0, 0)
	_check(overlap == 0, "re-placing the same pattern changes nothing")
	_check(grid.population == 5, "population still five after overlap")
	var clipped := grid.place_pattern(["#######", "#######"], 3, 4)
	_check(clipped == 2, "pattern cells outside the grid are ignored")
	_check(grid.get_cell(4, 4), "clipped pattern lands on the last row/column")
	_check(grid.population == 7, "population counts only in-bounds placements")


func _test_empty_board_stays_empty() -> void:
	var grid := LifeGrid.new(7, 7)
	grid.step()
	grid.step()
	_check(grid.population == 0, "empty board stays empty")
	_check(grid.generation == 2, "empty board still counts generations")


func _test_size_limits() -> void:
	var too_small := LifeGrid.new(-5, 0)
	_check(too_small.width == LifeGrid.MIN_SIZE and too_small.height == LifeGrid.MIN_SIZE, "constructor clamps small sizes up")
	_check(too_small.cells.size() == LifeGrid.MIN_SIZE * LifeGrid.MIN_SIZE, "constructor allocates clamped size")
	var too_big := LifeGrid.new(100000, 100000)
	_check(too_big.width == LifeGrid.MAX_SIZE and too_big.height == LifeGrid.MAX_SIZE, "constructor clamps large sizes down")
	too_big.set_cell(LifeGrid.MAX_SIZE - 1, LifeGrid.MAX_SIZE - 1, true)
	too_big.step()
	_check(too_big.generation == 1, "maximum-size grid can step")
