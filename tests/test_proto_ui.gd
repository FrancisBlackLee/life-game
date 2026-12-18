extends SceneTree
## Integration tests for the Proto-Life scene: UI wiring, painting, goals.

const ProtoConfig = preload("res://scripts/proto/proto_config.gd")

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


func _button(position: Vector2, button_index: int, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = button_index
	event.pressed = pressed
	return event


func _motion(position: Vector2, mask: int) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	event.button_mask = mask
	return event


func _key(keycode: int, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	event.echo = echo
	return event


func _click_random(main) -> void:
	main._random_button.pressed.emit()


func _click(main, local: Vector2) -> void:
	var view = main._view
	view._gui_input(_button(local, MOUSE_BUTTON_LEFT, true))
	view._gui_input(_button(local, MOUSE_BUTTON_LEFT, false))


func _run() -> void:
	var scene: PackedScene = load("res://scenes/proto.tscn")
	_check(scene != null, "proto.tscn loads")
	var main = scene.instantiate()
	root.add_child(main)
	for i in 6:
		await process_frame

	await _test_initial_state(main)
	await _test_layout(main)
	_test_controls(main)
	_test_playback_and_keys(main)
	_test_painting(main)
	_test_limit_and_notice(main)
	_test_goal_displays(main)

	main.queue_free()
	await process_frame
	if _failures > 0:
		printerr("Proto-UI: %d of %d checks failed." % [_failures, _checks])
		quit(1)
	else:
		print("All %d Proto-UI checks passed." % _checks)
		quit(0)


func _test_initial_state(main) -> void:
	_check(main._world != null and main._view != null, "main creates world and view")
	_check(main._view.world == main._world, "view is bound to the world")
	_check(main._world.unit_count() == ProtoConfig.SEED_UNIT_COUNT, "opening scene seeds 80 units")
	_check(main._running == false, "opening scene is paused")
	_check(main._play_button.text == "开始", "play button starts as 开始")
	_check(main._brush_kind == ProtoConfig.Kind.MOTE, "default brush is mote")
	_check(main._view.brush_kind == ProtoConfig.Kind.MOTE, "view brush is mote")
	_check(main._kind_buttons.size() == 3, "three kind buttons")
	_check(main._kind_buttons[0].button_pressed and not main._kind_buttons[1].button_pressed and not main._kind_buttons[2].button_pressed, "mote kind button is selected")
	_check(main._speed == 60 and _near(main._speed_slider.value, 60.0), "default speed is 60 steps/s")
	_check(main._speed_value.text == "60 步/秒", "speed label")
	_check(main._wrap_button.button_pressed == false and main._world.wrap == false, "wrap off at start")
	_check(main._params_button.button_pressed == false and main._params_panel.visible == false, "parameter panel starts hidden")
	_check(main._total_label.text == "单元  80", "unit total label")
	_check(main._time_label.text == "时间  0.0 s", "time label")
	for i in ProtoConfig.STATE_COUNT:
		var expected := "%s  %d" % [ProtoConfig.STATE_NAMES[i], main._world.state_counts[i]]
		_check(main._state_labels[i].text == expected, "state label %d shows count" % i)
	_check(main._state_labels[0].text == "静息  80", "seeded units are REST in the state label")
	_check(main._goal_status_label.text == "活跃 0/20 · 连续维持 0.0/5.0 s" or main._goal_status_label.text == "等待播种 · 活跃 0/20", "initial goal text is present")
	_check(main._goal_progress.value == 0.0, "goal progress starts at zero")
	# Default sliders and values.
	_check(_near(main._light_slider.value, 1.0) and main._light_value.text == "1.00", "light slider default")
	_check(_near(main._force_slider.value, 45.0) and main._force_value.text == "45", "force slider default")
	_check(_near(main._range_slider.value, 90.0) and main._range_value.text == "90 px", "range slider default")
	_check(_near(main._exchange_slider.value, 6.0) and main._exchange_value.text == "6.0/s", "exchange slider default")
	_check(_near(main._metabolism_slider.value, 1.0) and main._metabolism_value.text == "1.00×", "metabolism slider default")
	_check(_near(main._world.light, 1.0) and _near(main._world.force_strength, 45.0), "sliders match world defaults")
	_check(_near(main._world.effect_range, 90.0) and _near(main._world.exchange_rate, 6.0) and _near(main._world.metabolism_scale, 1.0), "world parameter defaults")
	# View transforms.
	var view = main._view
	var rect: Rect2 = view.world_rect()
	_check(rect.size.x > 0.0 and rect.size.y > 0.0, "view has a positive world rect")
	_check(_near(rect.size.x / rect.size.y, 1.6, 0.02), "world rect keeps 1280:800 aspect")
	_check(_inside(rect, Rect2(Vector2.ZERO, view.size)), "world rect fits inside the view")
	_check(rect.position.x >= 0.0 and rect.position.y >= 0.0, "world rect origin is inside the view")
	_check((_near(rect.end.x, view.size.x, 1.0) or _near(rect.end.y, view.size.y, 1.0)), "world rect fills one view dimension")
	_check(view.world_to_screen(Vector2(0, 0)).distance_to(rect.position) < 0.01, "world origin maps to rect origin")
	_check(view.world_to_screen(Vector2(1280, 800)).distance_to(rect.end) < 0.01, "world far corner maps to rect end")
	var probe: Vector2 = view.screen_to_world(view.world_to_screen(Vector2(321, 123)))
	_check(probe.distance_to(Vector2(321, 123)) < 0.01, "screen/world transform round-trips")
	await process_frame


func _test_layout(main) -> void:
	# Shrink to the minimum supported window size; the board must stay fitted.
	var view = main._view
	root.size = Vector2i(1080, 700)
	for i in 4:
		await process_frame
	var rect: Rect2 = view.world_rect()
	_check(_inside(rect, Rect2(Vector2.ZERO, view.size)), "world rect fits at minimum window size")
	_check(_near(rect.size.x / rect.size.y, 1.6, 0.02), "aspect kept at minimum window size")
	_check(view.size.y >= 260.0 - 0.5, "board keeps minimum height at 1080x700")

	# Opening the parameter panel must not overlap or push the board off-screen.
	var old_height: float = view.size.y
	main._params_button.button_pressed = true
	for i in 4:
		await process_frame
	_check(main._params_panel.visible, "parameter panel becomes visible")
	_check(view.size.y < old_height - 10.0, "parameter panel takes vertical space from the board")
	rect = view.world_rect()
	_check(_inside(rect, Rect2(Vector2.ZERO, view.size)), "world rect fits with parameter panel open")
	_check(_near(rect.size.x / rect.size.y, 1.6, 0.02), "aspect kept with parameter panel open")
	_check(view.size.y >= 260.0 - 0.5, "board still has usable minimum height with panel open")

	main._params_button.button_pressed = false
	for i in 4:
		await process_frame
	_check(not main._params_panel.visible, "parameter panel hides again")
	_check(view.size.y >= old_height - 1.0, "board regains space after closing panel")
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame
	rect = view.world_rect()
	_check(_inside(rect, Rect2(Vector2.ZERO, view.size)), "world rect fits after restoring window")
	_check(view.size.y >= 260.0 - 0.5, "board has usable height after restoring the window")


func _test_controls(main) -> void:
	# Kind buttons and number keys.
	main._kind_buttons[1].pressed.emit()
	_check(main._brush_kind == ProtoConfig.Kind.ROD and main._view.brush_kind == ProtoConfig.Kind.ROD, "rod kind button selects rod brush")
	_check(main._kind_buttons[1].button_pressed and not main._kind_buttons[0].button_pressed, "kind button group updates pressed state")
	main._unhandled_key_input(_key(KEY_3))
	_check(main._brush_kind == ProtoConfig.Kind.PLATE and main._kind_buttons[2].button_pressed, "key 3 selects plate")
	main._unhandled_key_input(_key(KEY_1))
	_check(main._brush_kind == ProtoConfig.Kind.MOTE and main._kind_buttons[0].button_pressed, "key 1 selects mote")
	main._unhandled_key_input(_key(KEY_KP_2))
	_check(main._brush_kind == ProtoConfig.Kind.ROD, "keypad 2 selects rod")
	main._select_kind(ProtoConfig.Kind.MOTE)

	# Speed slider.
	main._speed_slider.value = 30.0
	_check(main._speed == 30 and main._speed_value.text == "30 步/秒", "speed slider changes speed and label")
	main._speed_slider.value = 60.0
	_check(main._speed == 60 and main._speed_value.text == "60 步/秒", "speed slider restores 60")

	# Wrap toggle.
	main._wrap_button.button_pressed = true
	_check(main._world.wrap == true, "wrap toggle enables wrap")
	main._wrap_button.button_pressed = false
	_check(main._world.wrap == false, "wrap toggle disables wrap")

	# Parameter panel and sliders.
	main._params_button.button_pressed = true
	_check(main._params_panel.visible, "params button opens panel")
	main._params_button.button_pressed = false
	_check(not main._params_panel.visible, "params button closes panel")
	main._light_slider.value = 2.5
	_check(_near(main._world.light, 2.5) and main._light_value.text == "2.50", "light slider drives world")
	main._force_slider.value = 100.0
	_check(_near(main._world.force_strength, 100.0) and main._force_value.text == "100", "force slider drives world")
	main._range_slider.value = 120.0
	_check(_near(main._world.effect_range, 120.0) and main._range_value.text == "120 px", "range slider drives world")
	main._exchange_slider.value = 9.5
	_check(_near(main._world.exchange_rate, 9.5) and main._exchange_value.text == "9.5/s", "exchange slider drives world")
	main._metabolism_slider.value = 1.5
	_check(_near(main._world.metabolism_scale, 1.5) and main._metabolism_value.text == "1.50×", "metabolism slider drives world")
	# Slider extremes.
	main._light_slider.value = 0.0
	main._force_slider.value = 0.0
	main._range_slider.value = 40.0
	main._exchange_slider.value = 0.0
	main._metabolism_slider.value = 0.25
	_check(_near(main._world.light, 0.0) and _near(main._world.force_strength, 0.0), "sliders accept zero values")
	_check(_near(main._world.effect_range, 40.0) and _near(main._world.exchange_rate, 0.0) and _near(main._world.metabolism_scale, 0.25), "sliders accept minimum values")
	main._light_slider.value = 1.0
	main._force_slider.value = 45.0
	main._range_slider.value = 90.0
	main._exchange_slider.value = 6.0
	main._metabolism_slider.value = 1.0
	_check(_near(main._world.light, 1.0) and _near(main._world.metabolism_scale, 1.0), "sliders restored to defaults")


func _test_playback_and_keys(main) -> void:
	# Random reseed through the button resets time and pauses.
	_click_random(main)
	_check(main._world.unit_count() == ProtoConfig.SEED_UNIT_COUNT, "random button seeds 80 units")
	_check(main._world.step_count == 0 and main._running == false, "random button resets time and pauses")

	main._play_button.pressed.emit()
	_check(main._running == true and main._play_button.text == "暂停", "play button starts the simulation")
	# Manual _process calls drive the fixed-step accumulator without real frames.
	main._world.clear()
	main._world.seed_random(123, 80)
	main._process(0.5)
	_check(main._world.step_count == 4, "0.5s at 60 steps/s is capped to 4 steps per frame")
	_check(_near(main._world.time, 4.0 / 60.0, 0.0001), "time advances by simulated steps")
	main._process(0.5)
	_check(main._world.step_count == 8, "another capped frame adds 4 more steps")
	main._process(0.01)
	_check(main._world.step_count == 8, "small frame below one step does not step")
	main._process(0.01)
	_check(main._world.step_count == 9, "accumulated fractional time triggers a step")
	_check(main._time_label.text == "时间  %.1f s" % main._world.time, "time label refreshes while playing")
	_check(main._world.time > 0.0, "time advanced while playing via accumulator")
	_check(main._total_label.text == "单元  80", "total label refreshes while playing")
	main._play_button.pressed.emit()
	_check(main._running == false and main._play_button.text == "开始", "play button pauses")
	main._process(0.5)
	_check(main._world.step_count == 9, "paused simulation ignores _process")

	# Step button pauses and advances exactly one step.
	main._play_button.pressed.emit()
	main._step_button.pressed.emit()
	_check(main._running == false and main._play_button.text == "开始", "step button pauses")
	_check(main._world.step_count == 10, "step button advances one generation")
	_check(_near(main._world.time, 10.0 / 60.0, 0.0001), "step button advances time")

	# Keyboard shortcuts.
	main._unhandled_key_input(_key(KEY_SPACE))
	_check(main._running == true, "space starts the simulation")
	main._unhandled_key_input(_key(KEY_SPACE))
	_check(main._running == false, "space pauses the simulation")
	main._unhandled_key_input(_key(KEY_N))
	_check(main._world.step_count == 11 and main._running == false, "N performs one step")
	# Key release and echo are ignored.
	main._unhandled_key_input(_key(KEY_N, false))
	main._unhandled_key_input(_key(KEY_N, true, true))
	_check(main._world.step_count == 11, "key release and echo are ignored")
	# Unknown keys are ignored.
	main._unhandled_key_input(_key(KEY_Z))
	_check(main._world.step_count == 11, "unknown key is ignored")

	# Clear via C.
	main._unhandled_key_input(_key(KEY_C))
	_check(main._world.unit_count() == 0, "C clears the world")
	_check(main._world.step_count == 0 and main._world.time == 0.0, "C resets time")
	_check(main._total_label.text == "单元  0", "clear updates total label")
	_check(main._time_label.text == "时间  0.0 s", "clear updates time label")
	_check(main._goal_status_label.text == "等待播种 · 活跃 0/20", "empty world shows the waiting prompt")
	# Stepping an empty world extinguishes it.
	main._step_button.pressed.emit()
	_check(main._world.goal_state == ProtoConfig.Goal.EXTINCT, "empty world extinguishes on step")
	_check(main._goal_status_label.text.begins_with("失败：单元灭绝"), "extinct goal text shown")

	# R reseeds and resets the goal display.
	main._unhandled_key_input(_key(KEY_R))
	_check(main._world.unit_count() == ProtoConfig.SEED_UNIT_COUNT, "R reseeds the world")
	_check(main._world.goal_state == ProtoConfig.Goal.IN_PROGRESS, "R resets the goal")
	_check(main._world.time == 0.0 and main._world.step_count == 0, "R resets time")
	_check(main._goal_status_label.text.begins_with("活跃"), "goal text returns to in-progress")
	_check(main._goal_progress.value == 0.0, "goal progress resets")
	_check(main._time_label.text == "时间  0.0 s", "time label resets after R")


func _test_painting(main) -> void:
	var view = main._view
	main._clear()
	main._select_kind(ProtoConfig.Kind.MOTE)
	var rect: Rect2 = view.world_rect()
	var scale_x: float = rect.size.x / 1280.0
	var center: Vector2 = rect.get_center()
	var w_center: Vector2 = view.screen_to_world(center)

	# Hover.
	view._gui_input(_motion(center, 0))
	_check(view._hover_valid == true, "hover inside the board is valid")
	_check(view._hover_world.distance_to(w_center) < 0.01, "hover reports world coordinates")
	view._gui_input(_motion(Vector2(1, 1), 0))
	_check(view._hover_valid == false, "hover in the view margin is invalid")

	# Left press plants at the pointer; motion plants at spacing; small move skipped.
	view._gui_input(_button(center, MOUSE_BUTTON_LEFT, true))
	_check(main._world.unit_count() == 1, "left press plants one unit")
	_check(main._world.units[0].kind == ProtoConfig.Kind.MOTE, "planted unit uses the selected kind")
	_check(main._world.units[0].pos.distance_to(w_center) < 1.0, "unit is planted at the pointer")
	_check(check_energy(main._world.units[0], 0.35), "planted unit has 35 percent energy")
	_check(main._world.units[0].state == ProtoConfig.State.REST, "planted unit starts REST")
	_check(main._total_label.text == "单元  1", "planting updates the total label")
	_check(main._state_labels[0].text == "静息  1", "planting updates the REST label")

	var p2: Vector2 = center + Vector2(60.0 * scale_x, 0.0)
	view._gui_input(_motion(p2, MOUSE_BUTTON_MASK_LEFT))
	_check(main._world.unit_count() == 2, "dragging plants another unit past the spacing threshold")
	_check(main._world.units[1].pos.distance_to(view.screen_to_world(p2)) < 1.0, "second unit planted at motion position")

	var p_small: Vector2 = p2 + Vector2(8.0 * scale_x, 0.0)
	view._gui_input(_motion(p_small, MOUSE_BUTTON_MASK_LEFT))
	_check(main._world.unit_count() == 2, "dragging inside the spacing threshold does not plant")
	view._gui_input(_button(p_small, MOUSE_BUTTON_LEFT, false))
	_check(view._painting_left == false, "left release stops painting")

	# Motion after release with a stale mask must not plant.
	var p4: Vector2 = center + Vector2(100.0 * scale_x, 60.0 * scale_x)
	view._gui_input(_motion(p4, MOUSE_BUTTON_MASK_LEFT))
	_check(main._world.unit_count() == 2, "motion after release does not plant")

	# Right press erases the unit under the pointer.
	view._gui_input(_button(p2, MOUSE_BUTTON_RIGHT, true))
	_check(main._world.unit_count() == 1, "right press erases units at the pointer")
	_check(view._painting_right == true, "right press starts erasing")
	view._gui_input(_motion(center, MOUSE_BUTTON_MASK_RIGHT))
	_check(main._world.unit_count() == 0, "right drag erases along the path")
	view._gui_input(_button(center, MOUSE_BUTTON_RIGHT, false))
	_check(view._painting_right == false, "right release stops erasing")
	_check(main._total_label.text == "单元  0", "erasing updates the total label")
	# Erasing empty space is harmless.
	view._gui_input(_button(center, MOUSE_BUTTON_RIGHT, true))
	view._gui_input(_button(center, MOUSE_BUTTON_RIGHT, false))
	_check(main._world.unit_count() == 0, "erasing empty space removes nothing")

	# Clicks outside the board are ignored.
	var outside: Vector2 = Vector2(1, 1)
	view._gui_input(_button(outside, MOUSE_BUTTON_LEFT, true))
	view._gui_input(_button(outside, MOUSE_BUTTON_RIGHT, true))
	view._gui_input(_button(outside, MOUSE_BUTTON_LEFT, false))
	view._gui_input(_button(outside, MOUSE_BUTTON_RIGHT, false))
	_check(main._world.unit_count() == 0, "clicks outside the board are ignored")

	# Selected kind is used when planting (rod).
	main._select_kind(ProtoConfig.Kind.ROD)
	view._gui_input(_button(center, MOUSE_BUTTON_LEFT, true))
	view._gui_input(_button(center, MOUSE_BUTTON_LEFT, false))
	_check(main._world.unit_count() == 1 and main._world.units[0].kind == ProtoConfig.Kind.ROD, "rod brush plants a rod")
	_check(main._state_labels[0].text == "静息  1", "rod starts REST")

	# Wrap painting near the seam still lands inside the torus.
	main._wrap_button.button_pressed = true
	main._clear()
	# World x=0 maps to rect.position.x; click exactly on the right edge inside.
	view._gui_input(_button(Vector2(rect.position.x + 0.5, center.y), MOUSE_BUTTON_LEFT, true))
	view._gui_input(_button(Vector2(rect.position.x + 0.5, center.y), MOUSE_BUTTON_LEFT, false))
	_check(main._world.unit_count() == 1, "wrap seam click plants a unit")
	if main._world.unit_count() == 1:
		var u = main._world.units[0]
		_check(u.pos.x >= 0.0 and u.pos.x < 5.0, "wrap seam plant lands near x=0")
	main._wrap_button.button_pressed = false


func check_energy(unit, ratio: float) -> bool:
	return absf(unit.energy / unit.capacity - ratio) < 0.0001


func _test_limit_and_notice(main) -> void:
	main._clear()
	main._select_kind(ProtoConfig.Kind.MOTE)
	# Fill to 599 in code, then use clicks to reach and exceed the cap.
	for i in 599:
		main._world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(20.0 + float(i % 25) * 50.0, 20.0 + float(int(i / 25)) * 30.0), 0.35)
	main._refresh_view()
	var view = main._view
	var rect: Rect2 = view.world_rect()
	var a: Vector2 = rect.position + Vector2(0.45, 0.45) * rect.size
	var b: Vector2 = rect.position + Vector2(0.55, 0.55) * rect.size
	_click(main, a)
	_check(main._world.unit_count() == ProtoConfig.MAX_UNITS, "clicking at 599 fills the world to 600")
	_check(main._total_label.text == "单元  600", "total label shows 600")
	_check(main._notice_label.text == "", "no notice when the cap is exactly reached")
	_check(view._painting_left == false, "click helper releases the mouse")
	_click(main, b)
	_check(main._world.unit_count() == ProtoConfig.MAX_UNITS, "click at cap does not add a unit")
	_check(main._notice_label.text == "已达单元上限 600，无法继续播种", "cap click shows the limit notice")
	_check(main._notice_timer > 0.0, "limit notice starts a timer")
	_check(view._painting_left == false, "click at cap still releases the mouse")
	# Dragging while full does not bypass the cap.
	view._gui_input(_button(a, MOUSE_BUTTON_LEFT, true))
	view._gui_input(_motion(rect.get_center(), MOUSE_BUTTON_MASK_LEFT))
	view._gui_input(_button(rect.get_center(), MOUSE_BUTTON_LEFT, false))
	_check(main._world.unit_count() == ProtoConfig.MAX_UNITS, "dragging at cap keeps 600 units")
	# Notice expires via _process.
	main._process(3.0)
	_check(main._notice_label.text == "", "limit notice expires after 2.5 seconds")
	# Random and clear actions also clear the notice immediately.
	_click(main, a)
	_check(main._notice_label.text != "", "notice reappears on a capped click")
	_click_random(main)
	_check(main._notice_label.text == "" and main._notice_timer == 0.0, "random clears the notice immediately")
	_check(main._world.unit_count() == ProtoConfig.SEED_UNIT_COUNT, "random after cap restores 80 units")
	main._clear()


func _test_goal_displays(main) -> void:
	# Set quiet parameters through the sliders: no light, no force, no exchange.
	main._light_slider.value = 0.0
	main._force_slider.value = 0.0
	main._exchange_slider.value = 0.0
	main._range_slider.value = 90.0
	main._metabolism_slider.value = 0.25
	main._clear()

	# 20 CHARGED units -> in-progress hold text and progress.
	for i in 20:
		main._world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100.0 + float(i % 4) * 300.0, 80.0 + float(int(i / 4)) * 150.0), 0.9, ProtoConfig.State.CHARGED)
	main._refresh_view()
	_check(main._world.active_count == 20, "20 charged units are active")
	_check(main._total_label.text == "单元  20", "total label shows 20")
	_check(main._state_labels[2].text == "储能  20", "CHARGED state label shows 20")
	_check(main._goal_status_label.text == "活跃 20/20 · 连续维持 0.0/5.0 s", "in-progress hold text before steps")
	for i in 60:
		main._step_button.pressed.emit()
	_check(main._world.goal_timer > 0.99 and main._world.goal_timer < 1.01, "UI stepping advances the hold timer to 1 second")
	_check(main._goal_status_label.text == "活跃 20/20 · 连续维持 1.0/5.0 s", "in-progress hold text after 1 second")
	_check(main._goal_progress.value > 0.99 and main._goal_progress.value < 1.01, "goal progress bar tracks the hold timer")
	_check(main._goal_progress.min_value == 0.0 and _near(main._goal_progress.max_value, 5.0), "goal progress range is 0..5")
	# Finish the hold.
	for i in 240:
		main._step_button.pressed.emit()
	_check(main._world.goal_state == ProtoConfig.Goal.SUCCEEDED, "5 seconds of 20 active units succeeds")
	_check(main._goal_status_label.text == "群落稳定 ✓ · 可继续自由观察", "success text shown")
	_check(_near(main._goal_progress.value, 5.0), "success fills the progress bar")
	_check(main._total_label.text == "单元  20", "units remain after success")
	# Random resets the goal display.
	_click_random(main)
	_check(main._world.goal_state == ProtoConfig.Goal.IN_PROGRESS, "random resets after success")
	_check(main._goal_status_label.text.begins_with("活跃"), "goal text returns to in-progress after random")
	_check(main._goal_progress.value == 0.0, "progress resets after random")

	# Dormancy countdown text, then the dormant end state.
	main._clear()
	for i in 20:
		main._world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100.0 + float(i % 4) * 300.0, 80.0 + float(int(i / 4)) * 150.0), 0.2, ProtoConfig.State.REST)
	main._refresh_view()
	_check(main._goal_status_label.text == "活跃 0/20 · 连续维持 0.0/5.0 s" or main._goal_status_label.text.begins_with("活跃 0/20"), "zero active units with no timer shows the hold text")
	for i in 120:
		main._step_button.pressed.emit()
	_check(main._world.dormant_timer > 1.99 and main._world.dormant_timer < 2.01, "dormancy timer reaches 2 seconds")
	_check(main._goal_status_label.text == "活跃 0/20 · 休眠倒计时 2.0/10.0 s", "dormancy countdown text")
	_check(main._goal_progress.value == 0.0, "dormancy shows an empty progress bar")
	for i in 480:
		main._world.step()
	main._refresh_view()
	_check(main._world.goal_state == ProtoConfig.Goal.DORMANT, "10 seconds without active units goes dormant")
	_check(main._goal_status_label.text == "失败：系统休眠（连续 10 秒无活跃单元）· 按「随机播种」重来", "dormant text shown")
	_check(main._goal_progress.value == 0.0, "dormant progress bar stays empty")
	# Clearing a dormant world resets to waiting prompt.
	main._clear()
	_check(main._goal_status_label.text == "等待播种 · 活跃 0/20", "clear shows the waiting prompt")
	_check(main._goal_progress.value == 0.0, "waiting progress bar is empty")
	# Stepping the cleared world shows extinction.
	main._step_button.pressed.emit()
	_check(main._goal_status_label.text == "失败：单元灭绝 · 按「随机播种」重来", "extinct text shown in UI")
	_check(main._goal_progress.value == 0.0, "extinct progress bar is empty")
	# Random from the extinct state returns to a normal run.
	_click_random(main)
	_check(main._world.goal_state == ProtoConfig.Goal.IN_PROGRESS, "random recovers from extinction")
	_check(main._goal_status_label.text.begins_with("活跃"), "goal text returns to in-progress after extinction")
	# Restore defaults for any later tests.
	main._light_slider.value = 1.0
	main._force_slider.value = 45.0
	main._exchange_slider.value = 6.0
	main._metabolism_slider.value = 1.0


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x - 0.5 \
		and inner.position.y >= outer.position.y - 0.5 \
		and inner.end.x <= outer.end.x + 0.5 \
		and inner.end.y <= outer.end.y + 0.5
