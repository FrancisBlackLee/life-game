extends SceneTree
## Headless integration tests for the main scene UI: resizing through the
## SpinBoxes, painting with simulated mouse events, and stepping/running.
## Run with:
##   godot --headless --path . --script res://tests/test_ui.gd

const MainScene := preload("res://scenes/main.tscn")

var _checks := 0
var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)


func _live_count_inside(grid, w: int, h: int) -> int:
	var count := 0
	for y in mini(h, grid.height):
		for x in mini(w, grid.width):
			if grid.get_cell(x, y):
				count += 1
	return count


func _press(board, cell: Vector2i, button: int) -> void:
	var point: Vector2 = board.board_rect().position + (Vector2(cell) + Vector2(0.5, 0.5)) * board._cell_size
	var down := InputEventMouseButton.new()
	down.button_index = button
	down.pressed = true
	down.position = point
	board._gui_input(down)


func _release(board, cell: Vector2i, button: int) -> void:
	var point: Vector2 = board.board_rect().position + (Vector2(cell) + Vector2(0.5, 0.5)) * board._cell_size
	var up := InputEventMouseButton.new()
	up.button_index = button
	up.pressed = false
	up.position = point
	board._gui_input(up)


func _move(board, cell: Vector2i, mask: int) -> void:
	var point: Vector2 = board.board_rect().position + (Vector2(cell) + Vector2(0.5, 0.5)) * board._cell_size
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.button_mask = mask
	board._gui_input(motion)


func _run() -> void:
	var main = MainScene.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var board = main._board
	var grid = main._grid

	# --- Defaults -------------------------------------------------------
	_check(grid.width == 48 and grid.height == 32, "default grid is 48x32")
	_check(grid.population == 58, "demo garden starts with 58 living cells (got %d)" % grid.population)
	_check(main._size_label.text == "网格  48 × 32", "size label shows default size: '%s'" % main._size_label.text)
	_check(main._play_button.text == "开始", "play button starts as 开始")
	_check(board._cell_size >= 10, "board cells are comfortably sized (got %d)" % board._cell_size)
	var rect = board.board_rect()
	_check(board.size.x > 0 and board.size.y > 0, "board control has a laid-out size")
	_check(rect.size.x <= board.size.x + 0.5 and rect.size.y <= board.size.y + 0.5, "board fits inside its control")

	# --- Grow the grid through the SpinBoxes ----------------------------
	var cells_before = grid.cells.duplicate()
	main._width_spin.value = 64
	main._height_spin.value = 40
	await process_frame
	_check(grid.width == 64 and grid.height == 40, "spinboxes resize the grid to 64x40")
	_check(grid.population == 58, "growing keeps all living cells")
	_check(main._size_label.text == "网格  64 × 40", "size label follows the spinboxes: '%s'" % main._size_label.text)
	_check(grid.generation == 0, "resize resets generation")
	# Old living cells stay at the same coordinates in the wider stride.
	var preserved := 0
	for y in 32:
		for x in 48:
			if cells_before[y * 48 + x] != 0:
				preserved += 1
				if not grid.get_cell(x, y):
					preserved -= 1
	_check(preserved == 58, "every original living cell is still at its old coordinate")
	_check(main._width_spin.value == 64 and main._height_spin.value == 40, "spinboxes keep their values")
	await process_frame
	_check(board._cell_size >= 10, "board relayouts after growing")
	_check(board.board_rect().size.x <= board.size.x + 0.5, "grown board still fits its control")

	# --- Shrink so some living cells are cut away -----------------------
	main._width_spin.value = 20
	main._height_spin.value = 12
	await process_frame
	_check(grid.width == 20 and grid.height == 12, "spinboxes shrink the grid to 20x12")
	var inside := _live_count_inside(grid, 20, 12)
	_check(inside > 0 and inside < 58, "shrinking keeps only cells inside the new bounds (kept %d)" % inside)
	_check(grid.population == inside, "population after shrinking matches kept cells")
	_check(main._population_label.text == "存活  %d" % inside, "population label follows shrinking")

	# --- SpinBox limits --------------------------------------------------
	main._width_spin.value = 999
	await process_frame
	_check(main._width_spin.value <= 200, "width spinbox clamps at the maximum (got %d)" % int(main._width_spin.value))
	_check(grid.width == int(main._width_spin.value), "grid width never exceeds the spinbox maximum")
	main._width_spin.value = 1
	await process_frame
	_check(main._width_spin.value >= 5, "width spinbox clamps at the minimum (got %d)" % int(main._width_spin.value))
	_check(grid.width == int(main._width_spin.value), "grid width never drops below the spinbox minimum")

	# --- Back to a known empty board for painting tests ------------------
	main._clear()
	await process_frame
	_check(grid.population == 0, "clear empties the board")
	_check(main._width_spin.value == 5 and grid.width == 5, "width stayed at the spinbox minimum")
	main._width_spin.value = 48
	main._height_spin.value = 32
	main._clear()
	await process_frame
	_check(grid.width == 48 and grid.height == 32, "fixture is 48x32 again")
	board._update_layout()

	# --- Click to toggle -------------------------------------------------
	_press(board, Vector2i(3, 4), MOUSE_BUTTON_LEFT)
	_check(grid.get_cell(3, 4), "left click on a dead cell brings it alive")
	_check(grid.population == 1, "population label source increments after click")
	_check(main._population_label.text == "存活  1", "population label updates after click")
	_release(board, Vector2i(3, 4), MOUSE_BUTTON_LEFT)

	# --- Click again to kill --------------------------------------------
	_press(board, Vector2i(3, 4), MOUSE_BUTTON_LEFT)
	_check(not grid.get_cell(3, 4), "clicking a living cell kills it")
	_release(board, Vector2i(3, 4), MOUSE_BUTTON_LEFT)

	# --- Drag paints the state decided on press --------------------------
	_press(board, Vector2i(5, 5), MOUSE_BUTTON_LEFT)
	_move(board, Vector2i(6, 5), MOUSE_BUTTON_MASK_LEFT)
	_move(board, Vector2i(7, 5), MOUSE_BUTTON_MASK_LEFT)
	_move(board, Vector2i(7, 6), MOUSE_BUTTON_MASK_LEFT)
	_release(board, Vector2i(7, 6), MOUSE_BUTTON_LEFT)
	_check(grid.get_cell(5, 5) and grid.get_cell(6, 5) and grid.get_cell(7, 5) and grid.get_cell(7, 6), "left drag paints living cells along the path")
	_check(grid.population == 4, "drag creates exactly four cells")

	# --- A drag that starts on a living cell erases while moving ---------
	_press(board, Vector2i(5, 5), MOUSE_BUTTON_LEFT)
	_move(board, Vector2i(6, 5), MOUSE_BUTTON_MASK_LEFT)
	_move(board, Vector2i(7, 5), MOUSE_BUTTON_MASK_LEFT)
	_release(board, Vector2i(7, 5), MOUSE_BUTTON_LEFT)
	_check(not grid.get_cell(5, 5) and not grid.get_cell(6, 5) and not grid.get_cell(7, 5), "drag that starts on a living cell erases instead")
	_check(grid.get_cell(7, 6), "cells off the drag path are untouched")
	_check(grid.population == 1, "only the off-path cell remains")

	# --- Right click / right drag erases regardless ----------------------
	_press(board, Vector2i(10, 10), MOUSE_BUTTON_LEFT)
	_release(board, Vector2i(10, 10), MOUSE_BUTTON_LEFT)
	_press(board, Vector2i(11, 10), MOUSE_BUTTON_LEFT)
	_release(board, Vector2i(11, 10), MOUSE_BUTTON_LEFT)
	_check(grid.population == 3, "fixture has three living cells")
	_press(board, Vector2i(7, 6), MOUSE_BUTTON_RIGHT)
	_move(board, Vector2i(10, 10), MOUSE_BUTTON_MASK_RIGHT)
	_move(board, Vector2i(11, 10), MOUSE_BUTTON_MASK_RIGHT)
	_release(board, Vector2i(11, 10), MOUSE_BUTTON_RIGHT)
	_check(grid.population == 0, "right drag erases every living cell it touches")

	# --- Clicks outside the board are ignored ----------------------------
	var outside := InputEventMouseButton.new()
	outside.button_index = MOUSE_BUTTON_LEFT
	outside.pressed = true
	outside.position = Vector2(1, 1)
	board._gui_input(outside)
	_check(grid.population == 0, "click outside the board does not paint")
	var outside_up := InputEventMouseButton.new()
	outside_up.button_index = MOUSE_BUTTON_LEFT
	outside_up.pressed = false
	outside_up.position = Vector2(1, 1)
	board._gui_input(outside_up)

	# --- Step on a blinker through the same code path as the button ------
	main._clear()
	grid.place_pattern(["...", "###", "..."], 4, 3)
	main._update_stats()
	_check(grid.population == 3, "fixture: horizontal blinker")
	_check(grid.generation == 0, "generation starts at 0 before stepping")
	main._step_once()
	await process_frame
	_check(grid.generation == 1, "step advances one generation")
	_check(grid.get_cell(5, 3) and grid.get_cell(5, 4) and grid.get_cell(5, 5), "blinker is vertical after one step")
	_check(main._generation_label.text == "代数  1", "generation label updates after step: '%s'" % main._generation_label.text)
	_check(main._play_button.text == "开始", "stepping leaves the simulation paused")

	# --- Run loop: _process advances at the configured speed -------------
	main._speed_slider.value = 10
	_check(main._speed == 10, "speed slider updates the speed")
	_check(main._speed_value.text == "10 代/秒", "speed label updates: '%s'" % main._speed_value.text)
	main._toggle_running()
	_check(main._play_button.text == "暂停", "play button switches to 暂停 while running")
	# One frame at 10 generations/sec should advance exactly one generation.
	main._process(0.1)
	_check(grid.generation == 2, "0.1s at 10 gen/s advances one generation (got %d)" % grid.generation)
	# A long frame is capped at MAX_STEPS_PER_FRAME steps per call.
	var gen_before = grid.generation
	main._process(0.25)
	_check(grid.generation - gen_before == 2, "0.25s at 10 gen/s advances 2 generations (got %d)" % (grid.generation - gen_before))
	# A very long frame (e.g. after a hiccup) must not run away.
	gen_before = grid.generation
	main._process(100.0)
	_check(grid.generation - gen_before <= main.MAX_STEPS_PER_FRAME, "long frame is capped at %d steps" % main.MAX_STEPS_PER_FRAME)
	main._toggle_running()
	_check(main._play_button.text == "开始", "pausing flips the button back to 开始")
	var gen_paused = grid.generation
	main._process(1.0)
	_check(grid.generation == gen_paused, "no steps happen while paused")

	# --- Randomize pauses and fills the grid ----------------------------
	main._toggle_running()
	main._randomize()
	await process_frame
	_check(main._play_button.text == "开始", "randomize pauses the simulation")
	_check(grid.population > 0, "randomize creates living cells")
	_check(grid.generation == 0, "randomize resets the generation")
	_check(grid.population == int(main._population_label.text.split("  ")[1]), "population label matches after randomize")

	# --- Wrap toggle -----------------------------------------------------
	main._wrap_button.button_pressed = true
	await process_frame
	_check(grid.wrap, "wrap button enables wrapping")
	_check(grid.generation == 0, "toggling wrap resets the generation")
	main._wrap_button.button_pressed = false
	await process_frame
	_check(not grid.wrap, "wrap button disables wrapping")

	# --- Keyboard shortcuts ----------------------------------------------
	main._clear()
	_check(grid.population == 0, "clear empties the board before the shortcut checks")
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	main._unhandled_key_input(space)
	_check(main._running, "space starts the simulation when nothing is focused")
	main._unhandled_key_input(space)
	_check(not main._running, "space pauses the simulation again")
	var step_key := InputEventKey.new()
	step_key.keycode = KEY_N
	step_key.pressed = true
	main._unhandled_key_input(step_key)
	_check(grid.generation == 1, "N key steps one generation")

	if _failures > 0:
		push_error("%d of %d UI checks failed" % [_failures, _checks])
		quit(1)
	else:
		print("All %d UI checks passed." % _checks)
		quit(0)
