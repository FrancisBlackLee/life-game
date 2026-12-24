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
	await _test_v04_kinds_and_dock(main)
	_test_controls(main)
	_test_playback_and_keys(main)
	_test_painting(main)
	_test_limit_and_notice(main)
	_test_goal_displays(main)
	_test_v02_tools_and_environment(main)
	await _test_v02_layout(main)
	_test_v02_oasis(main)
	await _test_v03_evolution(main)
	await _test_v03_layout(main)
	_test_v05_medium_controls(main)
	await _test_v05_layout(main)
	await _test_v06_molecules_ui(main)
	await _test_v07_membranes_ui(main)
	await _test_v07_layout(main)
	await _test_v08_taxis_ui(main)
	await _test_v08_layout(main)
	await _test_v10_signal_ui(main)
	await _test_v10_layout(main)
	await _test_v15_lipid_vesicles_ui(main)
	await _test_v14_layout(main)
	await _test_v017_conservation_ui(main)
	await _test_v022_cell_ui(main)
	await _test_v023_language_ui(main)
	await _test_v024_cell_division_ui(main)
	await _test_v0241_division_preset_ui(main)
	await _test_v025_cell_interactions_ui(main)
	await _test_v026_colonies_and_roles_ui(main)
	await _test_v027_cell_lifecycle_ui(main)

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
	_check(main._world.brownian_enabled, "game world enables Brownian motion by default")
	_check(main._view.world == main._world, "view is bound to the world")
	_check(main._world.unit_count() == ProtoConfig.SEED_UNIT_COUNT, "opening scene seeds 80 units")
	_check(main._running == false, "opening scene is paused")
	_check(main._play_button.text == "开始", "play button starts as 开始")
	_check(main._brush_kind == ProtoConfig.Kind.MOTE, "default brush is mote")
	_check(main._view.brush_kind == ProtoConfig.Kind.MOTE, "view brush is mote")
	_check(main._tool == ProtoConfig.Tool.SEED and main._view.tool == ProtoConfig.Tool.SEED, "default tool is SEED")
	_check(main._tool_buttons.size() == 4, "four tool buttons")
	_check(main._tool_buttons[0].button_pressed and not main._tool_buttons[1].button_pressed and not main._tool_buttons[2].button_pressed and not main._tool_buttons[3].button_pressed, "seed tool button is selected")
	_check(main._tool_buttons[3].text == "投喂", "fourth tool button is FEED")
	_check(main._tool_buttons[3].tooltip_text.contains("复杂分子"), "feed tool tooltip explains complex molecules")
	_check(main._world.particle_conservation, "opening world conserves particle count by default")
	var native_expected := "内核  原生C++" if (main._world.native_available and main._world.native_enabled) else "内核  GDScript"
	_check(main._native_label.text == native_expected, "native kernel status label matches the active backend")
	_check(main._evolution_history_label.text.begins_with("粒子数量守恒"), "evolution history reflects particle conservation by default")
	_check(main._membrane_label.text == "区室  0 · 膜内 0 · 细胞 0", "membrane stat label starts empty")
	_check(_near(main._membrane_permeability_slider.value, 0.25) and main._membrane_permeability_value.text == "0.25", "membrane permeability slider default")
	_check(_near(main._world.membrane_permeability, ProtoConfig.MEMBRANE_PERMEABILITY_DEFAULT), "world membrane permeability default")
	_check(_near(main._taxis_strength_slider.value, ProtoConfig.TAXIS_STRENGTH_DEFAULT) and main._taxis_strength_value.text == "%.2f" % ProtoConfig.TAXIS_STRENGTH_DEFAULT, "taxis strength slider default")
	_check(_near(main._world.taxis_strength, ProtoConfig.TAXIS_STRENGTH_DEFAULT), "world taxis strength default")
	_check(main._show_nutrient_button.button_pressed == true and main._view.show_nutrient == true, "nutrient overlay is shown by default")
	_check(main._show_signal_button.button_pressed == true and main._view.show_signal == true, "signal overlay is shown by default")
	_check(main._signal_label.text == "信号  0% · 感应 0", "signal stat label starts empty")
	_check(_near(main._signal_diffusion_slider.value, ProtoConfig.SIGNAL_DIFFUSION_DEFAULT) and main._signal_diffusion_value.text == "%.2f" % ProtoConfig.SIGNAL_DIFFUSION_DEFAULT, "signal diffusion slider default")
	_check(_near(main._signal_decay_slider.value, ProtoConfig.SIGNAL_DECAY_DEFAULT) and main._signal_decay_value.text == "%.2f/s" % ProtoConfig.SIGNAL_DECAY_DEFAULT, "signal decay slider default")
	_check(_near(main._signal_sensitivity_slider.value, ProtoConfig.SIGNAL_SENSITIVITY_DEFAULT) and main._signal_sensitivity_value.text == "%.2f" % ProtoConfig.SIGNAL_SENSITIVITY_DEFAULT, "signal sensitivity slider default")
	_check(_near(main._world.signal_diffusion, ProtoConfig.SIGNAL_DIFFUSION_DEFAULT) and _near(main._world.signal_decay, ProtoConfig.SIGNAL_DECAY_DEFAULT) and _near(main._world.signal_sensitivity, ProtoConfig.SIGNAL_SENSITIVITY_DEFAULT), "world signal parameter defaults")
	_check(_near(main._world.nutrient_regrow_rate, 0.04) and _near(main._world.nutrient_use_scale, 1.0), "world nutrient parameter defaults")
	_check(_near(main._nutrient_regrow_slider.value, 0.04) and main._nutrient_regrow_value.text == "0.04/s", "nutrient regrow slider default")
	_check(_near(main._nutrient_use_slider.value, 1.0) and main._nutrient_use_value.text == "1.00×", "nutrient use slider default")
	_check(main._goal_mode_option.item_count == 7 and main._goal_mode_option.selected == ProtoConfig.GoalMode.PETRI_DISH, "goal mode option defaults to Petri Dish")
	_check(main._goal_mode_option.get_item_text(2) == "演化挑战", "goal mode option includes Evolution Challenge")
	_check(main._world.goal_mode == ProtoConfig.GoalMode.PETRI_DISH, "world goal mode defaults to Petri Dish")
	_check(main._nutrient_label.text == "养分  100%", "nutrient stat label starts at 100 percent")
	_check(main._kind_buttons.size() == 6, "six kind buttons")
	var only_mote: bool = main._kind_buttons[0].button_pressed
	for i in range(1, 6):
		only_mote = only_mote and not main._kind_buttons[i].button_pressed
	_check(only_mote, "only the mote kind button is selected")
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

	# Opening the parameter panel docks it to the right of the dish: the board
	# loses width but keeps its height, and the two never overlap.
	var old_width: float = view.size.x
	var old_height: float = view.size.y
	main._params_button.button_pressed = true
	for i in 4:
		await process_frame
	_check(main._params_panel.visible, "parameter panel becomes visible")
	_check(view.size.x < old_width - 10.0, "parameter panel takes horizontal space from the board")
	_check(view.size.y >= old_height - 1.0, "parameter panel does not shrink the board height")
	var view_rect: Rect2 = view.get_global_rect()
	var panel_rect: Rect2 = main._params_panel.get_global_rect()
	_check(panel_rect.position.x >= view_rect.end.x - 0.5, "parameter panel docks to the right of the board")
	_check(not panel_rect.intersects(view_rect), "parameter panel does not overlap the board")
	_check(panel_rect.position.y >= view_rect.position.y - 0.5 and panel_rect.end.y <= view_rect.end.y + 0.5, "parameter panel shares the canvas row with the board")
	rect = view.world_rect()
	_check(_inside(rect, Rect2(Vector2.ZERO, view.size)), "world rect fits with parameter panel open")
	_check(_near(rect.size.x / rect.size.y, 1.6, 0.02), "aspect kept with parameter panel open")
	_check(view.size.y >= 260.0 - 0.5, "board still has usable minimum height with panel open")

	main._params_button.button_pressed = false
	for i in 4:
		await process_frame
	_check(not main._params_panel.visible, "parameter panel hides again")
	_check(view.size.x >= old_width - 1.0, "board regains width after closing panel")
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame
	rect = view.world_rect()
	_check(_inside(rect, Rect2(Vector2.ZERO, view.size)), "world rect fits after restoring window")
	_check(view.size.y >= 260.0 - 0.5, "board has usable height after restoring the window")


func _test_v04_kinds_and_dock(main) -> void:
	var view = main._view
	# The legend names the two new shapes.
	var legend_text := ""
	for child in main._legend_row.get_children():
		if child is Label:
			legend_text += child.text + " "
	_check(legend_text.contains("孢子") and legend_text.contains("晶粒") and legend_text.contains("膜粒"), "legend lists spore, crystal and lipid shapes")
	for i in ProtoConfig.KIND_COUNT:
		_check(main._kind_buttons[i].text == ProtoConfig.KIND_NAMES[i], "kind button %d shows its name" % i)
		_check(main._kind_buttons[i].tooltip_text.contains("快捷键"), "kind button %d mentions its shortcut" % i)

	# Painting with each new kind seeds a unit of that kind.
	main._clear()
	for kind in [ProtoConfig.Kind.SPORE, ProtoConfig.Kind.CRYSTAL]:
		main._select_kind(kind)
		_check(main._brush_kind == kind and view.brush_kind == kind, "kind %d is selected in the view" % kind)
		main._clear()
		var rect: Rect2 = view.world_rect()
		_click(main, rect.get_center())
		_check(main._world.unit_count() == 1 and main._world.units[0].kind == kind, "painting seeds a unit of kind %d" % kind)
	main._clear()
	main._select_kind(ProtoConfig.Kind.MOTE)

	# At the minimum window size the open parameter panel docks to the right
	# of the dish, inside the scene bounds, without overlapping the dish.
	root.size = Vector2i(1080, 700)
	for i in 4:
		await process_frame
	var width_before: float = view.size.x
	main._params_button.button_pressed = true
	for i in 4:
		await process_frame
	var view_rect: Rect2 = view.get_global_rect()
	var panel_rect: Rect2 = main._params_panel.get_global_rect()
	_check(main._params_panel.visible, "v04 params panel opens")
	_check(panel_rect.position.x >= view_rect.end.x - 0.5, "v04 params panel sits right of the view at 1080x700")
	_check(not panel_rect.intersects(view_rect), "v04 params panel does not overlap the view at 1080x700")
	_check(panel_rect.position.y >= view_rect.position.y - 0.5 and panel_rect.end.y <= view_rect.end.y + 0.5, "v04 params panel shares the canvas row at 1080x700")
	_check(panel_rect.end.x <= main.size.x + 0.5 and panel_rect.end.y <= main.size.y + 0.5, "v04 params panel stays inside the scene at 1080x700")
	_check(view.size.x < width_before - 10.0 and view.size.x >= 480.0 - 0.5 and view.size.y >= 260.0 - 0.5, "v04 board keeps usable size beside the side panel at 1080x700")
	_check(view.size.x > main._params_panel.size.x, "v04 board is wider than the side panel at 1080x700")
	main._params_button.button_pressed = false
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame
	_check(not main._params_panel.visible, "v04 params panel closes")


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
	main._unhandled_key_input(_key(KEY_4))
	_check(main._brush_kind == ProtoConfig.Kind.SPORE and main._kind_buttons[3].button_pressed, "key 4 selects spore")
	main._unhandled_key_input(_key(KEY_5))
	_check(main._brush_kind == ProtoConfig.Kind.CRYSTAL and main._kind_buttons[4].button_pressed, "key 5 selects crystal")
	main._unhandled_key_input(_key(KEY_6))
	_check(main._brush_kind == ProtoConfig.Kind.LIPID and main._kind_buttons[5].button_pressed, "key 6 selects lipid")
	main._kind_buttons[5].pressed.emit()
	_check(main._brush_kind == ProtoConfig.Kind.LIPID and main._view.brush_kind == ProtoConfig.Kind.LIPID, "lipid kind button selects lipid brush")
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


func _cell_world(cx: int, cy: int) -> Vector2:
	return Vector2((float(cx) + 0.5) * 40.0, (float(cy) + 0.5) * 40.0)


func _nutrient(main, cx: int, cy: int) -> float:
	return main._world.nutrient_at(_cell_world(cx, cy))


func _click_cell(main, cx: int, cy: int, button_index: int = MOUSE_BUTTON_LEFT) -> void:
	var local: Vector2 = main._view.world_to_screen(_cell_world(cx, cy))
	main._view._gui_input(_button(local, button_index, true))
	main._view._gui_input(_button(local, button_index, false))


func _quiet_eco(main) -> void:
	# Deterministic scenario isolation: disable thermal random walk while
	# testing goal/energy wiring with hand-placed clusters.
	main._world.brownian_enabled = false
	main._world.signal_enabled = false
	main._world.cell_lifecycle_enabled = false
	if main._lifecycle_button.button_pressed:
		main._lifecycle_button.button_pressed = false
	main._world.vesicles_enabled = false
	main._world.reset_vesicles()
	main._world._refresh_membranes()
	main._light_slider.value = 0.0
	main._force_slider.value = 0.0
	main._exchange_slider.value = 0.0
	main._metabolism_slider.value = 0.25
	main._range_slider.value = 90.0


func _test_v02_tools_and_environment(main) -> void:
	var view = main._view
	main._light_slider.value = 1.0
	main._force_slider.value = 45.0
	main._exchange_slider.value = 6.0
	main._metabolism_slider.value = 1.0
	main._clear()

	# Tool buttons are mutually exclusive and update the view.
	main._tool_buttons[1].pressed.emit()
	_check(main._tool == ProtoConfig.Tool.FERTILIZE and view.tool == ProtoConfig.Tool.FERTILIZE, "fertilize tool button selects FERTILIZE")
	_check(main._tool_buttons[1].button_pressed and not main._tool_buttons[0].button_pressed, "tool buttons are exclusive")
	_check(main._brush_kind == ProtoConfig.Kind.MOTE, "switching tool keeps the brush kind")
	main._tool_buttons[2].pressed.emit()
	_check(main._tool == ProtoConfig.Tool.DEPLETE and view.tool == ProtoConfig.Tool.DEPLETE, "deplete tool button selects DEPLETE")
	main._unhandled_key_input(_key(KEY_Q))
	_check(main._tool == ProtoConfig.Tool.FERTILIZE and main._tool_buttons[1].button_pressed, "Q selects the fertilize tool")
	main._unhandled_key_input(_key(KEY_E))
	_check(main._tool == ProtoConfig.Tool.DEPLETE and main._tool_buttons[2].button_pressed, "E selects the deplete tool")
	main._tool_buttons[3].pressed.emit()
	_check(main._tool == ProtoConfig.Tool.FEED and view.tool == ProtoConfig.Tool.FEED, "feed tool button selects FEED")
	_check(main._tool_buttons[3].button_pressed and not main._tool_buttons[2].button_pressed, "feed tool button is exclusive")
	main._unhandled_key_input(_key(KEY_F))
	_check(main._tool == ProtoConfig.Tool.FEED and main._tool_buttons[3].button_pressed, "F selects the feed tool")
	main._unhandled_key_input(_key(KEY_2))
	_check(main._brush_kind == ProtoConfig.Kind.ROD and main._tool == ProtoConfig.Tool.SEED, "choosing a kind returns to the seed tool")
	_check(main._tool_buttons[0].button_pressed, "seed tool button is pressed after choosing a kind")
	main._unhandled_key_input(_key(KEY_1))
	_check(main._brush_kind == ProtoConfig.Kind.MOTE and main._tool == ProtoConfig.Tool.SEED, "1 selects mote and seed")

	# Overlay toggle.
	main._show_nutrient_button.button_pressed = false
	_check(view.show_nutrient == false, "nutrient toggle hides the overlay")
	main._show_nutrient_button.button_pressed = true
	_check(view.show_nutrient == true, "nutrient toggle shows the overlay again")

	# Fertilize a zero-nutrient board: no units are planted, nutrients rise.
	_quiet_eco(main)
	main._clear()
	_check(main._nutrient_label.text == "养分  100%", "clear resets the nutrient field to full")
	_check(_near(_nutrient(main, 10, 10), 1.0), "clear refills the nutrient field")
	main._world.paint_nutrient(Vector2(640, 400), 2000.0, -1.0)
	main._refresh_view()
	_check(main._nutrient_label.text == "养分  0%", "depleting the whole field empties the nutrient label")
	_check(_near(_nutrient(main, 10, 10), 0.0), "depleted board has no nutrients")
	main._select_tool(ProtoConfig.Tool.FERTILIZE)
	_click_cell(main, 10, 10)
	_check(main._world.unit_count() == 0, "fertilize click does not plant units")
	_check(_near(_nutrient(main, 10, 10), ProtoConfig.NUTRIENT_BRUSH_AMOUNT), "fertilize click raises the target cell nutrient")
	_check(_near(_nutrient(main, 9, 10), ProtoConfig.NUTRIENT_BRUSH_AMOUNT), "fertilize brush reaches adjacent cells")
	_check(_near(_nutrient(main, 9, 9), 0.0), "fertilize brush respects its radius")
	# Drag: motion paints, threshold filters tiny motion.
	var start_local: Vector2 = view.world_to_screen(_cell_world(14, 10))
	view._gui_input(_button(start_local, MOUSE_BUTTON_LEFT, true))
	view._gui_input(_motion(start_local + Vector2(30.0, 0.0), MOUSE_BUTTON_MASK_LEFT))
	_check(_nutrient(main, 14, 9) > 0.0, "fertilize drag paints along the path")
	var first_count: float = _nutrient(main, 15, 10)
	var small_local: Vector2 = start_local + Vector2(30.0 + 2.0, 0.0)
	view._gui_input(_motion(small_local, MOUSE_BUTTON_MASK_LEFT))
	_check(_near(_nutrient(main, 15, 10), first_count), "tiny drag motion is throttled")
	view._gui_input(_button(small_local, MOUSE_BUTTON_LEFT, false))
	_check(view._painting_left == false, "fertilize release stops painting")
	# Label reflects the average nutrient after a refresh.
	main._world.paint_nutrient(Vector2(640, 400), 2000.0, 0.5 - main._world.average_nutrient())
	main._refresh_view()
	_check(main._nutrient_label.text.begins_with("养分  ") and main._nutrient_label.text.ends_with("%"), "nutrient stat label has percent format")
	var expected_pct: int = int(roundf(main._world.average_nutrient() * 100.0))
	_check(main._nutrient_label.text == "养分  %d%%" % expected_pct, "nutrient stat label matches the world average")

	# Deplete lowers nutrients, leaves units alone; right click still erases units.
	main._wrap_button.button_pressed = false
	main._select_tool(ProtoConfig.Tool.SEED)
	_click_cell(main, 20, 15)
	_check(main._world.unit_count() == 1, "seed click plants a unit")
	var before_deplete: float = _nutrient(main, 20, 15)
	main._select_tool(ProtoConfig.Tool.DEPLETE)
	_click_cell(main, 20, 15)
	_check(main._world.unit_count() == 1, "deplete click does not erase units")
	_check(_nutrient(main, 20, 15) < before_deplete, "deplete click lowers the target cell nutrient")
	_check(_near(_nutrient(main, 20, 15), before_deplete - ProtoConfig.NUTRIENT_BRUSH_AMOUNT), "deplete removes the brush amount")
	_click_cell(main, 20, 15, MOUSE_BUTTON_RIGHT)
	_check(main._world.unit_count() == 0, "right click erases units while deplete tool is active")
	# Fertilize never bypasses or consumes the unit cap.
	main._light_slider.value = 0.0
	main._clear()
	for i in ProtoConfig.MAX_UNITS:
		main._world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(30.0 + float(i % 30) * 41.0, 30.0 + float(int(i / 30)) * 40.0), 0.2, ProtoConfig.State.REST)
	main._refresh_view()
	main._select_tool(ProtoConfig.Tool.FERTILIZE)
	_click_cell(main, 5, 5)
	_check(main._world.unit_count() == ProtoConfig.MAX_UNITS, "fertilize at the cap keeps the unit count at the cap")
	_check(main._notice_label.text == "", "fertilize at the cap does not show the unit cap notice")
	_check(_nutrient(main, 5, 5) > 0.0, "fertilize still works at the unit cap")

	# New parameter sliders write through to the world and labels.
	main._nutrient_regrow_slider.value = 0.12
	_check(_near(main._world.nutrient_regrow_rate, 0.12) and main._nutrient_regrow_value.text == "0.12/s", "regrow slider updates the world and label")
	main._nutrient_use_slider.value = 1.5
	_check(_near(main._world.nutrient_use_scale, 1.5) and main._nutrient_use_value.text == "1.50×", "use slider updates the world and label")
	main._nutrient_regrow_slider.value = ProtoConfig.NUTRIENT_REGROW_DEFAULT
	main._nutrient_use_slider.value = ProtoConfig.NUTRIENT_USE_DEFAULT
	_check(main._nutrient_regrow_slider.min_value == ProtoConfig.NUTRIENT_REGROW_MIN and main._nutrient_regrow_slider.max_value == ProtoConfig.NUTRIENT_REGROW_MAX, "regrow slider range matches config")
	_check(main._nutrient_use_slider.min_value == ProtoConfig.NUTRIENT_USE_MIN and main._nutrient_use_slider.max_value == ProtoConfig.NUTRIENT_USE_MAX, "use slider range matches config")

	# Random and clear keep the mode and reset nutrients to the light level.
	main._light_slider.value = 0.6
	main._force_slider.value = 45.0
	main._exchange_slider.value = 6.0
	main._metabolism_slider.value = 1.0
	main._unhandled_key_input(_key(KEY_E))
	_click_random(main)
	_check(_near(main._world.average_nutrient(), 1.0), "random resets the nutrient field to full")
	_check(main._nutrient_label.text == "养分  100%", "nutrient label updates after random")
	_check(main._tool == ProtoConfig.Tool.DEPLETE, "random keeps the active tool")
	main._clear()
	_check(_near(main._world.average_nutrient(), 1.0), "clear resets the nutrient field to full")
	_check(main._tool == ProtoConfig.Tool.DEPLETE, "clear keeps the active tool")
	main._select_tool(ProtoConfig.Tool.FERTILIZE)
	main._clear()
	_check(main._tool == ProtoConfig.Tool.FERTILIZE, "clear keeps the fertilize tool")


func _all_controls_fit(container: Control, area: Rect2, label: String) -> int:
	var bad := 0
	for child in container.get_children():
		if child is Control and child.visible and not (child is PopupMenu):
			var c := child as Control
			if not area.grow(1.0).encloses(c.get_global_rect()):
				bad += 1
				print("  [layout] ", label, " child out of bounds: ", c.name, " ", c.get_global_rect(), " area ", area)
		if child.get_child_count() > 0:
			bad += _all_controls_fit(child, area, label)
	return bad


func _test_v02_layout(main) -> void:
	var view = main._view
	main._params_button.button_pressed = true
	for i in 4:
		await process_frame
	for win_size in [Vector2i(1080, 700), Vector2i(1280, 800)]:
		root.size = win_size
		for i in 4:
			await process_frame
		var toolbar_rect: Rect2 = main._toolbar_panel.get_global_rect()
		_check(toolbar_rect.position.x >= -0.5 and toolbar_rect.end.x <= main.size.x + 0.5, "toolbar fits the logical viewport width at %dx%d" % [win_size.x, win_size.y])
		_check(_all_controls_fit(main._toolbar_panel, toolbar_rect, "toolbar@%dx%d" % [win_size.x, win_size.y]) == 0, "all toolbar controls stay inside the toolbar at %dx%d" % [win_size.x, win_size.y])
		var panel_rect: Rect2 = main._params_panel.get_global_rect()
		_check(_all_controls_fit(main._params_panel, panel_rect, "params@%dx%d" % [win_size.x, win_size.y]) == 0, "all parameter controls stay inside the panel at %dx%d" % [win_size.x, win_size.y])
		var view_global: Rect2 = view.get_global_rect()
		_check(panel_rect.position.x >= view_global.end.x - 0.5, "parameter panel sits right of the view at %dx%d" % [win_size.x, win_size.y])
		_check(not panel_rect.intersects(view_global), "parameter panel does not overlap the view at %dx%d" % [win_size.x, win_size.y])
		_check(panel_rect.end.x <= main.size.x + 0.5 and panel_rect.position.y >= -0.5 and panel_rect.end.y <= main.size.y + 0.5, "parameter panel stays inside the window at %dx%d" % [win_size.x, win_size.y])
		_check(main._goal_mode_option.visible and main._goal_mode_option.get_global_rect().size.x > 20.0, "goal mode selector is visible at %dx%d" % [win_size.x, win_size.y])
		var rect: Rect2 = view.world_rect()
		_check(_inside(rect, Rect2(Vector2.ZERO, view.size)), "world rect fits with all controls open at %dx%d" % [win_size.x, win_size.y])
		_check(view.size.y >= 260.0 - 0.5, "board keeps minimum height with all controls at %dx%d" % [win_size.x, win_size.y])
	main._params_button.button_pressed = false
	for i in 4:
		await process_frame
	_check(not main._params_panel.visible, "parameter panel hide still works")


func _spawn_charged(main, cx: float, cy: float, count: int) -> void:
	for i in count:
		main._world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(cx + float(i % 5) * 30.0, cy + float(int(i / 5)) * 30.0), 0.95, ProtoConfig.State.CHARGED)


func _test_v02_oasis(main) -> void:
	main._wrap_button.button_pressed = false
	_quiet_eco(main)
	main._clear()
	main._light_slider.value = 0.0

	# Switch via the OptionButton.
	main._goal_mode_option.select(ProtoConfig.GoalMode.OASIS)
	main._goal_mode_option.item_selected.emit(ProtoConfig.GoalMode.OASIS)
	_check(main._world.goal_mode == ProtoConfig.GoalMode.OASIS, "goal mode option switches the world to OASIS")
	_check(main._goal_mode_option.selected == ProtoConfig.GoalMode.OASIS, "goal mode option shows OASIS selected")
	_check(main._goal_status_label.text == "等待播种 · 活跃 0/20", "empty oasis shows the waiting prompt")
	_check(main._goal_progress.tooltip_text.contains("绿洲"), "oasis progress tooltip mentions the oasis goal")

	# Quadrant counting through the sub-sampled quadrant grid.
	main._world.clear()
	_spawn_charged(main, 100.0, 80.0, 5)
	for i in 15:
		main._world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(760.0 + float(i % 5) * 30.0, 100.0 + float(int(i / 5)) * 30.0), 0.2, ProtoConfig.State.REST)
	main._refresh_view()
	_check(main._world.quadrant_active == [5, 0, 0, 0], "oasis counts CHARGED units per quadrant")
	_check(main._goal_status_label.text == "象限 5/5 · 0/5 · 0/5 · 0/5 · 连续维持 0.0/5.0 s", "oasis quadrant text shows progress")
	_check(main._goal_progress.value == 0.0, "oasis progress starts empty")

	# Dormancy countdown in oasis mode.
	main._world.clear()
	for i in 20:
		main._world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(100.0 + float(i % 5) * 100.0, 80.0 + float(int(i / 5)) * 120.0), 0.2, ProtoConfig.State.REST)
	main._refresh_view()
	_check(main._goal_status_label.text == "象限 0/5 · 0/5 · 0/5 · 0/5 · 连续维持 0.0/5.0 s", "oasis with only resting units shows the quadrant text")
	for i in 60:
		main._step_button.pressed.emit()
	_check(main._goal_status_label.text == "休眠倒计时 1.0/10.0 s", "oasis dormant countdown advances")
	_check(main._goal_progress.value == 0.0, "oasis dormant progress stays empty")

	# All four quadrants active -> hold -> success.
	main._world.clear()
	_spawn_charged(main, 100.0, 80.0, 5)
	_spawn_charged(main, 760.0, 80.0, 5)
	_spawn_charged(main, 100.0, 480.0, 5)
	_spawn_charged(main, 760.0, 480.0, 5)
	main._refresh_view()
	_check(main._world.active_count == 20, "oasis setup has 20 active units")
	_check(main._world.quadrant_active == [5, 5, 5, 5], "each quadrant has five active units")
	_check(main._goal_status_label.text == "象限 5/5 · 5/5 · 5/5 · 5/5 · 连续维持 0.0/5.0 s", "full oasis text before steps")
	for i in 60:
		main._step_button.pressed.emit()
	_check(main._goal_status_label.text == "象限 5/5 · 5/5 · 5/5 · 5/5 · 连续维持 1.0/5.0 s", "oasis hold text after one second")
	_check(_near(main._goal_progress.value, 1.0), "oasis progress tracks the hold timer")
	for i in 240:
		main._step_button.pressed.emit()
	_check(main._world.goal_state == ProtoConfig.Goal.SUCCEEDED, "five seconds of full quadrants succeeds the oasis")
	_check(main._goal_status_label.text == "绿洲达成 ✓ · 可继续自由观察", "oasis success text shown")
	_check(_near(main._goal_progress.value, 5.0), "oasis success fills the progress bar")
	_check(main._world.unit_count() == 20, "oasis units remain after success")
	var nutrient_before: float = main._world.average_nutrient()

	# Changing the mode resets timing but keeps units and nutrients.
	main._goal_mode_option.select(ProtoConfig.GoalMode.PETRI_DISH)
	main._goal_mode_option.item_selected.emit(ProtoConfig.GoalMode.PETRI_DISH)
	_check(main._world.goal_mode == ProtoConfig.GoalMode.PETRI_DISH, "switching back selects Petri Dish")
	_check(main._world.goal_state == ProtoConfig.Goal.IN_PROGRESS and main._world.goal_timer == 0.0, "switching mode resets goal progress")
	_check(main._world.unit_count() == 20, "switching mode keeps units")
	_check(_near(main._world.average_nutrient(), nutrient_before), "switching mode keeps nutrients")
	_check(main._goal_status_label.text == "活跃 20/20 · 连续维持 0.0/5.0 s", "switching to Petri Dish updates the text immediately")
	_check(main._goal_progress.tooltip_text.contains("群落稳定"), "Petri progress tooltip is restored")
	main._goal_mode_option.select(ProtoConfig.GoalMode.OASIS)
	main._goal_mode_option.item_selected.emit(ProtoConfig.GoalMode.OASIS)
	_check(main._world.goal_mode == ProtoConfig.GoalMode.OASIS, "switch back to OASIS works")
	_check(main._goal_status_label.text.begins_with("象限 5/5 · 5/5 · 5/5 · 5/5"), "switching back to OASIS updates the text immediately")
	_check(main._goal_status_label.text.ends_with("连续维持 0.0/5.0 s"), "switching back resets the hold timer")

	# Random and clear keep OASIS and reset nutrient and timing.
	main._light_slider.value = 1.0
	_click_random(main)
	_check(main._world.goal_mode == ProtoConfig.GoalMode.OASIS, "random keeps OASIS mode")
	_check(_near(main._world.average_nutrient(), 1.0), "random in OASIS resets nutrients to full")
	_check(main._goal_status_label.text.begins_with("象限"), "random in OASIS shows the quadrant text")
	_check(main._goal_progress.tooltip_text.contains("绿洲"), "random keeps the OASIS tooltip")
	main._clear()
	_check(main._world.goal_mode == ProtoConfig.GoalMode.OASIS, "clear keeps OASIS mode")
	_check(main._goal_status_label.text == "等待播种 · 活跃 0/20", "clear in OASIS shows the waiting prompt")
	_check(main._nutrient_label.text == "养分  100%", "clear keeps the nutrient label in sync")

	# Extinction in OASIS uses the shared failure text.
	main._step_button.pressed.emit()
	_check(main._goal_status_label.text == "失败：单元灭绝 · 按「随机播种」重来", "oasis extinction shows the shared failure text")

	# Restore defaults.
	main._goal_mode_option.select(ProtoConfig.GoalMode.PETRI_DISH)
	main._goal_mode_option.item_selected.emit(ProtoConfig.GoalMode.PETRI_DISH)
	main._light_slider.value = 1.0
	main._force_slider.value = 45.0
	main._exchange_slider.value = 6.0
	main._metabolism_slider.value = 1.0
	_click_random(main)


func _select_goal_via_ui(main, mode: int) -> void:
	main._goal_mode_option.select(mode)
	main._goal_mode_option.item_selected.emit(mode)


func _test_v03_evolution(main) -> void:
	# The v0.3 evolution challenge assumes the legacy cell lifecycle (division,
	# generations and senescence). The default game now conserves particle count.
	main._world.particle_conservation = false
	main._light_slider.value = 1.0
	main._force_slider.value = 45.0
	main._exchange_slider.value = 6.0
	main._metabolism_slider.value = 1.0
	main._range_slider.value = 90.0
	main._wrap_button.button_pressed = false
	main._params_button.button_pressed = false

	# Evolution panel starts hidden and toggles independently.
	_check(main._evolution_button.text == "演化", "evolution toggle button exists")
	_check(main._evolution_button.button_pressed == false and main._evolution_panel.visible == false, "evolution panel starts hidden")
	main._evolution_button.button_pressed = true
	for i in 3:
		await process_frame
	_check(main._evolution_panel.visible, "evolution button opens the panel")
	main._params_button.button_pressed = true
	for i in 2:
		await process_frame
	_check(main._evolution_panel.visible and main._params_panel.visible, "both panels can be open together")
	main._params_button.button_pressed = false
	for i in 2:
		await process_frame
	_check(main._evolution_panel.visible and not main._params_panel.visible, "closing params keeps evolution panel open")
	main._evolution_button.button_pressed = false
	for i in 2:
		await process_frame
	_check(not main._evolution_panel.visible, "evolution button closes the panel")

	# Empty world labels.
	main._clear()
	_check(main._max_generation_label.text == "世代  0", "generation stat starts at zero")
	_check(main._lineage_label.text == "谱系  0", "lineage stat starts at zero after clear")
	_check(main._evolution_history_label.text == "出生 0 · 衰老 0 · 接合 0 · 最大世代 0 · 现存谱系 0", "empty evolution history text")
	_check(main._evolution_genes_label.text == "平均基因：效率 0.00 · 运动 0.00 · 繁殖 0.00 · 寿命 0.00", "empty average genes text")
	_check(main._evolution_dominant_label.text == "优势谱系：—", "empty dominant lineage text")

	# Third goal mode via the OptionButton.
	_select_goal_via_ui(main, ProtoConfig.GoalMode.EVOLUTION)
	_check(main._world.goal_mode == ProtoConfig.GoalMode.EVOLUTION, "goal mode option switches the world to EVOLUTION")
	_check(main._goal_mode_option.selected == ProtoConfig.GoalMode.EVOLUTION, "goal mode option shows EVOLUTION selected")
	var needed: int = ProtoConfig.GOAL_EVOLUTION_NEEDED
	_check(main._goal_status_label.text == "等待播种 · 世代≥3 0/%d" % needed, "empty evolution goal shows waiting prompt")
	_check(main._goal_progress.tooltip_text.contains("演化"), "evolution goal progress tooltip mentions evolution")

	# One CHARGED generation-3 unit divides on the next UI step.
	main._clear()
	_select_goal_via_ui(main, ProtoConfig.GoalMode.EVOLUTION)
	var parent = main._world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(640.0, 400.0), 0.95, ProtoConfig.State.CHARGED, 0.0, PackedFloat32Array([1.0, 1.0, 1.0, 1.0]))
	parent.age = 7.0
	parent.division_cooldown = 0.0
	parent.generation = 3
	parent.lineage_id = 12
	main._world._recount()
	main._refresh_view()
	_check(main._max_generation_label.text == "世代  0", "top generation label tracks max_generation before division")
	_check(main._lineage_label.text == "谱系  1", "top lineage label tracks lineage before division")
	_check(main._evolution_dominant_label.text == "优势谱系 #12：1 个单元 · 平均世代 3.0", "dominant lineage text before division")
	main._step_button.pressed.emit()
	_check(main._world.births == 1 and main._world.unit_count() == 2, "UI step triggers division and updates world")
	_check(main._max_generation_label.text == "世代  4", "top generation label shows max_generation after division")
	_check(main._lineage_label.text == "谱系  1", "top lineage label shows living lineages after division")
	_check(main._evolution_history_label.text == "出生 1 · 衰老 0 · 接合 0 · 最大世代 4 · 现存谱系 1", "evolution history text after division")
	var mg: PackedFloat32Array = main._world.mean_genes
	var expected_genes := "平均基因：效率 %.2f · 运动 %.2f · 繁殖 %.2f · 寿命 %.2f" % [
		mg[ProtoConfig.Gene.EFFICIENCY], mg[ProtoConfig.Gene.MOTILITY],
		mg[ProtoConfig.Gene.FECUNDITY], mg[ProtoConfig.Gene.LONGEVITY],
	]
	_check(main._evolution_genes_label.text == expected_genes, "average genes text matches world mean genes")
	var expected_dominant := "优势谱系 #%d：%d 个单元 · 平均世代 %.1f" % [
		main._world.dominant_lineage_id, main._world.dominant_lineage_count,
		main._world.dominant_lineage_mean_generation,
	]
	_check(main._evolution_dominant_label.text == expected_dominant, "dominant lineage text matches world stats")
	var anchor = main._world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(200.0, 650.0), 0.95, ProtoConfig.State.CHARGED, 0.0, PackedFloat32Array([1.0, 1.0, 1.0, 1.0]))
	anchor.division_cooldown = 1.0e9
	main._world._recount()
	main._refresh_view()
	_check(main._goal_status_label.text == "世代≥3 2/%d · 连续维持 0.0/5.0 s" % needed, "evolution progress text shows evolved count")

	# Add the remaining generation-3 units so the required evolved count holds the goal.
	for i in needed - 2:
		var extra = main._world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(120.0 + float(i % 4) * 280.0, 100.0 + float(int(i / 4)) * 300.0), 0.95, ProtoConfig.State.CHARGED, 0.0, PackedFloat32Array([1.0, 1.0, 1.0, 1.0]))
		extra.generation = 3
		extra.lineage_id = 100 + i
		extra.division_cooldown = 1.0e9
	main._step_button.pressed.emit()
	_check(main._world.evolved_count == needed, "required evolved units counted")
	_check(main._goal_status_label.text == "世代≥3 %d/%d · 连续维持 0.0/5.0 s" % [needed, needed], "evolution hold text before the hold completes")
	_check(main._goal_progress.value > 0.0, "evolution progress starts filling")
	_check(main._goal_progress.max_value == 5.0, "evolution progress range is 0..5")
	main._world.goal_timer = 4.9
	for i in 10:
		main._step_button.pressed.emit()
	_check(main._world.goal_state == ProtoConfig.Goal.SUCCEEDED, "five seconds of the required evolved units succeeds the evolution goal")
	_check(main._goal_status_label.text == "演化形成 ✓ · 可继续自由观察", "evolution success text shown")
	_check(_near(main._goal_progress.value, 5.0), "evolution success fills the progress bar")
	_check(main._world.unit_count() == needed + 1, "evolution units remain after success")
	var nutrient_before: float = main._world.average_nutrient()
	var units_before: int = main._world.unit_count()

	# Switching mode resets timing but keeps units, nutrients and history.
	_select_goal_via_ui(main, ProtoConfig.GoalMode.PETRI_DISH)
	_check(main._world.goal_mode == ProtoConfig.GoalMode.PETRI_DISH, "switching back selects Petri Dish")
	_check(main._world.goal_state == ProtoConfig.Goal.IN_PROGRESS and main._world.goal_timer == 0.0, "switching mode resets evolution goal progress")
	_check(main._world.unit_count() == units_before, "switching mode keeps units")
	_check(_near(main._world.average_nutrient(), nutrient_before), "switching mode keeps nutrients")
	_check(main._goal_status_label.text.begins_with("活跃 "), "switching to Petri Dish updates the text immediately")
	_check(main._goal_progress.tooltip_text.contains("群落稳定"), "Petri progress tooltip is restored")
	_select_goal_via_ui(main, ProtoConfig.GoalMode.EVOLUTION)
	_check(main._world.goal_mode == ProtoConfig.GoalMode.EVOLUTION, "switch back to EVOLUTION works")
	_check(main._goal_status_label.text.begins_with("世代≥3 %d/%d" % [needed, needed]), "switching back to EVOLUTION updates the text immediately")
	_check(main._goal_status_label.text.ends_with("连续维持 0.0/5.0 s"), "switching back resets the evolution hold timer")

	# Clear and extinction in EVOLUTION.
	main._clear()
	_check(main._world.goal_mode == ProtoConfig.GoalMode.EVOLUTION, "clear keeps EVOLUTION mode")
	_check(main._goal_status_label.text == "等待播种 · 世代≥3 0/%d" % needed, "clear in EVOLUTION shows the waiting prompt")
	_check(main._evolution_dominant_label.text == "优势谱系：—", "clear clears dominant lineage text")
	main._step_button.pressed.emit()
	_check(main._goal_status_label.text == "失败：单元灭绝 · 按「随机播种」重来", "evolution extinction shows the shared failure text")

	# Dormancy countdown in EVOLUTION.
	_quiet_eco(main)
	main._clear()
	_select_goal_via_ui(main, ProtoConfig.GoalMode.EVOLUTION)
	for i in 2:
		main._world.spawn_unit(ProtoConfig.Kind.MOTE, Vector2(300.0 + float(i) * 400.0, 400.0), 0.2, ProtoConfig.State.REST)
	main._refresh_view()
	for i in 120:
		main._step_button.pressed.emit()
	_check(main._goal_status_label.text == "世代≥3 0/%d · 休眠倒计时 2.0/10.0 s" % needed, "evolution dormancy countdown text")
	_check(main._goal_progress.value == 0.0, "evolution dormancy shows an empty progress bar")
	for i in 480:
		main._world.step()
	main._refresh_view()
	_check(main._world.goal_state == ProtoConfig.Goal.DORMANT, "10 seconds without active units goes dormant in EVOLUTION")
	_check(main._goal_status_label.text.begins_with("失败：系统休眠"), "evolution dormant text shown")

	# Random in EVOLUTION resets history, genes and hold timer.
	main._light_slider.value = 1.0
	main._force_slider.value = 45.0
	main._exchange_slider.value = 6.0
	main._metabolism_slider.value = 1.0
	_click_random(main)
	_check(main._world.goal_mode == ProtoConfig.GoalMode.EVOLUTION, "random keeps EVOLUTION mode")
	_check(main._world.goal_state == ProtoConfig.Goal.IN_PROGRESS and main._world.goal_timer == 0.0, "random resets the evolution goal")
	_check(main._world.births == 0 and main._world.deaths == 0 and main._world.conjugations == 0 and main._world.max_generation == 0, "random resets evolution history")
	_check(main._world.evolved_count == 0, "random seed starts at generation zero")
	_check(main._max_generation_label.text == "世代  0", "top generation label resets after random")
	_check(main._lineage_label.text == "谱系  %d" % main._world.living_lineages, "top lineage label matches living lineages after random")
	_check(main._evolution_history_label.text == "出生 0 · 衰老 0 · 接合 0 · 最大世代 0 · 现存谱系 %d" % main._world.living_lineages, "evolution history resets after random")
	_check(main._goal_status_label.text.begins_with("世代≥3 0/%d" % needed), "random in EVOLUTION shows in-progress text")

	# Restore defaults.
	_select_goal_via_ui(main, ProtoConfig.GoalMode.PETRI_DISH)
	main._world.particle_conservation = true
	main._clear()
	main._params_button.button_pressed = false
	main._evolution_button.button_pressed = false


func _test_v03_layout(main) -> void:
	main._params_button.button_pressed = true
	main._evolution_button.button_pressed = true
	for i in 4:
		await process_frame
	_check(main._evolution_panel.visible and main._params_panel.visible, "both panels open for layout checks")
	var view = main._view
	for win_size in [Vector2i(1080, 700), Vector2i(1280, 800)]:
		root.size = win_size
		for i in 4:
			await process_frame
		var toolbar_rect: Rect2 = main._toolbar_panel.get_global_rect()
		_check(toolbar_rect.position.x >= -0.5 and toolbar_rect.end.x <= main.size.x + 0.5, "toolbar fits the logical viewport width at %dx%d" % [win_size.x, win_size.y])
		_check(_all_controls_fit(main._toolbar_panel, toolbar_rect, "toolbar-v03@%dx%d" % [win_size.x, win_size.y]) == 0, "all toolbar controls stay inside the toolbar at %dx%d" % [win_size.x, win_size.y])
		var evo_rect: Rect2 = main._evolution_panel.get_global_rect()
		_check(_all_controls_fit(main._evolution_panel, evo_rect, "evolution@%dx%d" % [win_size.x, win_size.y]) == 0, "all evolution controls stay inside the panel at %dx%d" % [win_size.x, win_size.y])
		var panel_rect: Rect2 = main._params_panel.get_global_rect()
		var view_global: Rect2 = view.get_global_rect()
		_check(panel_rect.position.x >= view_global.end.x - 0.5, "parameter panel sits right of the view at %dx%d with both panels" % [win_size.x, win_size.y])
		_check(not panel_rect.intersects(view_global), "parameter panel does not overlap the view at %dx%d with both panels" % [win_size.x, win_size.y])
		_check(panel_rect.end.x <= main.size.x + 0.5 and panel_rect.end.y <= main.size.y + 0.5, "parameter panel stays inside the window at %dx%d with both panels" % [win_size.x, win_size.y])
		_check(evo_rect.position.x >= -0.5 and evo_rect.end.x <= main.size.x + 0.5, "evolution panel fits the logical viewport width at %dx%d" % [win_size.x, win_size.y])
		_check(main._evolution_button.visible and main._goal_mode_option.visible, "evolution button and goal selector stay visible at %dx%d" % [win_size.x, win_size.y])
		var rect: Rect2 = view.world_rect()
		_check(_inside(rect, Rect2(Vector2.ZERO, view.size)), "world rect fits with both panels open at %dx%d" % [win_size.x, win_size.y])
		_check(_near(rect.size.x / rect.size.y, 1.6, 0.02), "aspect kept with both panels open at %dx%d" % [win_size.x, win_size.y])
		_check(view.size.y >= 260.0 - 0.5, "board keeps minimum height with both panels open at %dx%d" % [win_size.x, win_size.y])
		_check(view.get_global_rect().position.y >= evo_rect.end.y - 0.5, "board starts below the evolution panel at %dx%d" % [win_size.x, win_size.y])
	main._params_button.button_pressed = false
	main._evolution_button.button_pressed = false
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame
	_check(not main._params_panel.visible and not main._evolution_panel.visible, "both panels hide again")
	_check(view.size.y >= 260.0 - 0.5, "board regains usable height after closing panels")


func _test_v05_medium_controls(main) -> void:
	_check(main._show_medium_button.button_pressed == true and main._view.show_medium == true, "medium overlay is shown by default")
	main._show_nutrient_button.button_pressed = false
	_check(main._view.show_nutrient == false and main._view.show_medium == true, "nutrient and medium overlays toggle independently")
	main._show_medium_button.button_pressed = false
	_check(main._view.show_medium == false, "medium button hides the medium overlay")
	main._show_medium_button.button_pressed = true
	main._show_nutrient_button.button_pressed = true
	_check(main._view.show_medium == true and main._view.show_nutrient == true, "both overlays can be enabled together")
	_check(main._show_medium_button.tooltip_text.contains("密度") and main._show_medium_button.tooltip_text.contains("流"), "medium toggle tooltip explains density and flow")
	main._params_button.button_pressed = true
	_check(main._params_panel.visible, "params panel opens for v05 controls")
	_check(_near(main._medium_drag_slider.value, ProtoConfig.MEDIUM_DRAG_DEFAULT) and main._medium_drag_value.text == "1.00", "medium drag slider default")
	_check(_near(main._medium_stiffness_slider.value, ProtoConfig.MEDIUM_STIFFNESS_DEFAULT) and main._medium_stiffness_value.text == "120", "medium stiffness slider default")
	_check(_near(main._nutrient_diffusion_slider.value, ProtoConfig.NUTRIENT_DIFFUSION_DEFAULT) and main._nutrient_diffusion_value.text == "0.05", "nutrient diffusion slider default")
	_check(_near(main._world.medium_drag, 1.0) and _near(main._world.medium_stiffness, 120.0) and _near(main._world.nutrient_diffusion, 0.05), "world medium defaults match the sliders")
	_check(_near(main._medium_drag_slider.min_value, ProtoConfig.MEDIUM_DRAG_MIN) and _near(main._medium_drag_slider.max_value, ProtoConfig.MEDIUM_DRAG_MAX), "medium drag slider uses its configured range")
	_check(_near(main._medium_stiffness_slider.min_value, ProtoConfig.MEDIUM_STIFFNESS_MIN) and _near(main._medium_stiffness_slider.max_value, ProtoConfig.MEDIUM_STIFFNESS_MAX), "medium stiffness slider uses its configured range")
	_check(_near(main._nutrient_diffusion_slider.min_value, ProtoConfig.NUTRIENT_DIFFUSION_MIN) and _near(main._nutrient_diffusion_slider.max_value, ProtoConfig.NUTRIENT_DIFFUSION_MAX), "nutrient diffusion slider uses its configured range")
	main._medium_drag_slider.value = 2.5
	main._medium_stiffness_slider.value = 240.0
	main._nutrient_diffusion_slider.value = 0.30
	_check(_near(main._world.medium_drag, 2.5) and main._medium_drag_value.text == "2.50", "medium drag slider updates the world and label")
	_check(_near(main._world.medium_stiffness, 240.0) and main._medium_stiffness_value.text == "240", "medium stiffness slider updates the world and label")
	_check(_near(main._world.nutrient_diffusion, 0.30) and main._nutrient_diffusion_value.text == "0.30", "nutrient diffusion slider updates the world and label")
	main._medium_drag_slider.value = 0.0
	main._medium_stiffness_slider.value = 0.0
	main._nutrient_diffusion_slider.value = 0.0
	_check(main._world.medium_drag == 0.0 and main._world.medium_stiffness == 0.0 and main._world.nutrient_diffusion == 0.0, "medium sliders can be zeroed")
	_check(main._medium_drag_slider.tooltip_text.contains("阻力") and main._medium_stiffness_slider.tooltip_text.contains("压力") and main._nutrient_diffusion_slider.tooltip_text.contains("扩散"), "medium sliders carry explanatory tooltips")
	var tips_ok := true
	for i in ProtoConfig.KIND_COUNT:
		var tip: String = main._kind_buttons[i].tooltip_text
		if not tip.contains("介质") or not (tip.contains("吸引") or tip.contains("排斥")) or tip.contains("追逐") or tip.contains("逃离"):
			tips_ok = false
	_check(tips_ok, "kind tooltips describe LJ affinity and medium effects without chase/flee wording")
	main._medium_drag_slider.value = ProtoConfig.MEDIUM_DRAG_DEFAULT
	main._medium_stiffness_slider.value = ProtoConfig.MEDIUM_STIFFNESS_DEFAULT
	main._nutrient_diffusion_slider.value = ProtoConfig.NUTRIENT_DIFFUSION_DEFAULT
	main._params_button.button_pressed = false
	_check(not main._params_panel.visible, "v05 params panel closes after slider checks")


func _test_v05_layout(main) -> void:
	main._params_button.button_pressed = true
	for i in 4:
		await process_frame
	var view = main._view
	for win_size in [Vector2i(1080, 700), Vector2i(1280, 800)]:
		root.size = win_size
		for i in 4:
			await process_frame
		var panel_rect: Rect2 = main._params_panel.get_global_rect()
		_check(panel_rect.position.x >= 0.0 and panel_rect.end.x <= main.size.x + 0.5 and panel_rect.end.y <= main.size.y + 0.5, "v05 params panel stays inside the window at %dx%d" % [win_size.x, win_size.y])
		var view_rect: Rect2 = view.get_global_rect()
		_check(not panel_rect.intersects(view_rect), "v05 params panel does not overlap the view at %dx%d" % [win_size.x, win_size.y])
		for slider in [main._medium_drag_slider, main._medium_stiffness_slider, main._nutrient_diffusion_slider]:
			var slider_rect: Rect2 = slider.get_global_rect()
			_check(slider_rect.size.x > 10.0 and slider_rect.size.y > 5.0 and _inside(slider_rect, panel_rect), "v05 medium slider stays inside the params panel at %dx%d" % [win_size.x, win_size.y])
		_check(view.size.x >= 480.0 - 0.5 and view.size.y >= 260.0 - 0.5, "v05 board keeps usable size beside the taller panel at %dx%d" % [win_size.x, win_size.y])
		var world_rect: Rect2 = view.world_rect()
		_check(_inside(world_rect, Rect2(Vector2.ZERO, view.size)), "v05 world rect fits its view at %dx%d" % [win_size.x, win_size.y])
		_check(_near(world_rect.size.x / world_rect.size.y, 1.6, 0.02), "v05 world aspect stays 1280:800 at %dx%d" % [win_size.x, win_size.y])
	main._params_button.button_pressed = false
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame
	_check(not main._params_panel.visible, "v05 params panel hides again")


func _test_v06_molecules_ui(main) -> void:
	var view = main._view
	var world = main._world
	main._clear()
	_quiet_eco(main)
	main._select_kind(ProtoConfig.Kind.SPORE)
	main._unhandled_key_input(_key(KEY_F))
	_check(main._tool == ProtoConfig.Tool.FEED and main._tool_buttons[3].button_pressed, "F selects FEED after choosing a kind")
	var units_before: int = world.unit_count()
	var free_before: float = world.average_nutrient()
	_click_cell(main, 5, 5)
	_check(world.unit_count() == units_before, "feed click plants no units")
	_check(_near(world.average_nutrient(), free_before), "feed click leaves the free nutrient scalar unchanged")
	_check(world.complex_at(_cell_world(5, 5)) > 0.0, "feed click adds complex molecules at the target cell")
	var cell_base: int = world.cell_index_at(_cell_world(5, 5)) * ProtoConfig.MOLECULE_COUNT
	_check(world.complex_parts[cell_base + ProtoConfig.Kind.SPORE] > 0.0, "feed click uses the current kind as the molecule composition")
	_check(world.complex_parts[cell_base + ProtoConfig.Kind.SPORE] > world.complex_parts[cell_base + ProtoConfig.Kind.MOTE], "feed composition favors the current kind monomer")
	main._refresh_view()
	var expected_molecules: String = "复杂养分 %d%% · 集合体 %d（%d 单元） · 吸收 %.1f · 分解 %.1f · 排泄 %.1f" % [
		int(roundf(world.average_complex() * 100.0)),
		world.aggregate_count, world.aggregated_units,
		world.uptake_total, world.digest_total, world.excrete_total,
	]
	_check(main._evolution_molecules_label.text == expected_molecules, "evolution panel shows complex nutrient and metabolism stats")

	# Feed drag paints complex molecules along the path.
	var start_local: Vector2 = view.world_to_screen(_cell_world(10, 10))
	view._gui_input(_button(start_local, MOUSE_BUTTON_LEFT, true))
	view._gui_input(_motion(start_local + Vector2(60.0, 0.0), MOUSE_BUTTON_MASK_LEFT))
	view._gui_input(_button(start_local + Vector2(60.0, 0.0), MOUSE_BUTTON_LEFT, false))
	_check(world.complex_at(_cell_world(11, 10)) > 0.0, "feed drag paints complex molecules along the path")

	# Clear and random reset the complex field, aggregate stats and totals.
	main._clear()
	main._refresh_view()
	_check(world.total_complex_mass() == 0.0 and world.aggregate_count == 0 and world.aggregated_units == 0, "clear empties complex molecules and aggregate stats")
	_check(world.uptake_total == 0.0 and world.digest_total == 0.0 and world.excrete_total == 0.0, "clear resets metabolism totals")
	_check(main._evolution_molecules_label.text == "复杂养分 0% · 集合体 0（0 单元） · 吸收 0.0 · 分解 0.0 · 排泄 0.0", "empty complex stats text after clear")
	main._light_slider.value = 1.0
	main._force_slider.value = 45.0
	main._exchange_slider.value = 6.0
	main._metabolism_slider.value = 1.0
	_click_random(main)
	_check(world.total_complex_mass() > 0.0, "random seeding adds complex molecules")
	_check(world.uptake_total == 0.0 and world.digest_total == 0.0 and world.excrete_total == 0.0, "random resets metabolism totals")
	_check(main._evolution_molecules_label.text.begins_with("复杂养分 "), "complex stats label updates after random")

	# Both panels stay laid out with the extra molecules label.
	main._params_button.button_pressed = true
	main._evolution_button.button_pressed = true
	for i in 4:
		await process_frame
	for win_size in [Vector2i(1080, 700), Vector2i(1280, 800)]:
		root.size = win_size
		for i in 4:
			await process_frame
		var evo_rect: Rect2 = main._evolution_panel.get_global_rect()
		_check(_all_controls_fit(main._evolution_panel, evo_rect, "evolution-v06@%dx%d" % [win_size.x, win_size.y]) == 0, "all evolution controls fit at %dx%d with the molecules label" % [win_size.x, win_size.y])
		_check(_inside(main._evolution_molecules_label.get_global_rect(), evo_rect), "molecules label stays inside the evolution panel at %dx%d" % [win_size.x, win_size.y])
		_check(main._params_panel.get_global_rect().position.x >= view.get_global_rect().end.x - 0.5, "params panel still docks right of the view at %dx%d" % [win_size.x, win_size.y])
	main._params_button.button_pressed = false
	main._evolution_button.button_pressed = false
	root.size = Vector2i(1280, 800)
	main._select_kind(ProtoConfig.Kind.MOTE)
	main._clear()
	main._params_button.button_pressed = false
	main._evolution_button.button_pressed = false
	for i in 4:
		await process_frame


func _test_v07_membranes_ui(main) -> void:
	var view = main._view
	var world = main._world
	main._clear()
	_quiet_eco(main)
	main._select_kind(ProtoConfig.Kind.MOTE)
	main._select_tool(ProtoConfig.Tool.SEED)

	# Manual membrane painting is gone: there are only four tools and M does
	# nothing. Vesicle membranes are assembled from lipid units instead.
	_check(ProtoConfig.TOOL_NAMES.size() == 4 and not ProtoConfig.TOOL_NAMES.has("划膜"), "membrane painting is not a toolbar tool")
	_check(main._tool_buttons.size() == 4, "toolbar exposes four tools after removing membrane painting")
	main._unhandled_key_input(_key(KEY_M))
	_check(main._tool == ProtoConfig.Tool.SEED and view.tool == ProtoConfig.Tool.SEED, "M no longer selects a manual membrane tool")
	main._unhandled_key_input(_key(KEY_F))
	main._unhandled_key_input(_key(KEY_M))
	_check(main._tool == ProtoConfig.Tool.FEED, "M leaves the current tool unchanged")
	main._select_tool(ProtoConfig.Tool.SEED)
	_click_cell(main, 5, 5)
	_check(world.unit_count() == 1 and world.membrane_cell_count == 0, "seed click plants a unit without painting a membrane")
	_click_cell(main, 5, 5, MOUSE_BUTTON_RIGHT)
	_check(world.unit_count() == 0 and world.membrane_cell_count == 0, "right click erases units and never paints or erases membrane cells")

	# Permeability slider still writes through to the world and label.
	_check(_near(main._membrane_permeability_slider.min_value, 0.0) and _near(main._membrane_permeability_slider.max_value, 1.0), "permeability slider range is 0..1")
	_check(_near(main._membrane_permeability_slider.step, 0.01), "permeability slider step is 0.01")
	main._membrane_permeability_slider.value = 0.0
	_check(_near(world.membrane_permeability, 0.0) and main._membrane_permeability_value.text == "0.00", "permeability 0 updates the world and label")
	main._membrane_permeability_slider.value = 1.0
	_check(_near(world.membrane_permeability, 1.0) and main._membrane_permeability_value.text == "1.00", "permeability 1 updates the world and label")
	main._membrane_permeability_slider.value = 0.4
	_check(_near(world.membrane_permeability, 0.4) and main._membrane_permeability_value.text == "0.40", "fractional permeability updates the world and label")
	_check(main._membrane_permeability_slider.tooltip_text == ProtoConfig.MEMBRANE_PERMEABILITY_TOOL_TIP and main._membrane_permeability_slider.tooltip_text.contains("细胞膜"), "permeability slider tooltip explains the membrane")
	main._membrane_permeability_slider.value = ProtoConfig.MEMBRANE_PERMEABILITY_DEFAULT

	# Clear and random both reset membrane statistics left by internal masks.
	_check(world.membrane_cell_count == 0 and world.compartment_count == 0 and world.enclosed_units == 0, "clear removes membrane cells and stats")
	_check(main._membrane_label.text == "区室  0 · 膜内 0 · 细胞 0", "membrane label resets after clear")
	main._clear()
	main._select_kind(ProtoConfig.Kind.MOTE)
	main._select_tool(ProtoConfig.Tool.SEED)
	await process_frame


func _test_v07_layout(main) -> void:
	var view = main._view
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame
	main._params_button.button_pressed = true
	main._evolution_button.button_pressed = true
	for i in 4:
		await process_frame
	for win_size in [Vector2i(1080, 700), Vector2i(1280, 800)]:
		root.size = win_size
		for i in 4:
			await process_frame
		var toolbar_rect: Rect2 = main._toolbar_panel.get_global_rect()
		_check(_all_controls_fit(main._toolbar_panel, toolbar_rect, "toolbar-v07@%dx%d" % [win_size.x, win_size.y]) == 0, "toolbar with membrane controls fits at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(main._membrane_label.get_global_rect(), toolbar_rect), "membrane stat label stays inside the toolbar at %dx%d" % [win_size.x, win_size.y])
		var panel_rect: Rect2 = main._params_panel.get_global_rect()
		_check(_all_controls_fit(main._params_panel, panel_rect, "params-v07@%dx%d" % [win_size.x, win_size.y]) == 0, "params panel with permeability slider fits at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(main._membrane_permeability_slider.get_global_rect(), panel_rect), "permeability slider stays inside the params panel at %dx%d" % [win_size.x, win_size.y])
		_check(panel_rect.position.x >= view.get_global_rect().end.x - 0.5, "params panel still docks right of the view at %dx%d" % [win_size.x, win_size.y])
		_check(panel_rect.end.x <= main.size.x + 0.5 and panel_rect.end.y <= main.size.y + 0.5, "params panel stays inside the window at %dx%d" % [win_size.x, win_size.y])
		_check(view.size.x >= 480.0 - 0.5 and view.size.y >= 260.0 - 0.5, "board keeps usable size with membrane controls at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(view.world_rect(), Rect2(Vector2.ZERO, view.size)), "world rect fits with membrane controls at %dx%d" % [win_size.x, win_size.y])
	main._params_button.button_pressed = false
	main._evolution_button.button_pressed = false
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame


func _test_v08_taxis_ui(main) -> void:
	var world = main._world
	main._clear()
	_quiet_eco(main)
	main._select_tool(ProtoConfig.Tool.SEED)
	main._select_kind(ProtoConfig.Kind.MOTE)

	# Taxis strength slider range, step and tooltip.
	_check(_near(main._taxis_strength_slider.min_value, ProtoConfig.TAXIS_STRENGTH_MIN) and _near(main._taxis_strength_slider.max_value, ProtoConfig.TAXIS_STRENGTH_MAX), "taxis strength slider range matches config")
	_check(_near(main._taxis_strength_slider.step, 0.01), "taxis strength slider step is 0.01")
	_check(main._taxis_strength_slider.tooltip_text == ProtoConfig.TAXIS_STRENGTH_TOOL_TIP and main._taxis_strength_slider.tooltip_text.contains("梯度"), "taxis strength slider tooltip explains sensing")

	# Slider values write through to the world and label.
	main._taxis_strength_slider.value = 0.0
	_check(_near(world.taxis_strength, 0.0) and main._taxis_strength_value.text == "0.00", "taxis strength 0 disables sensing in the world")
	main._taxis_strength_slider.value = ProtoConfig.TAXIS_STRENGTH_MAX
	_check(_near(world.taxis_strength, ProtoConfig.TAXIS_STRENGTH_MAX) and main._taxis_strength_value.text == "%.2f" % ProtoConfig.TAXIS_STRENGTH_MAX, "maximum taxis strength updates the world and label")
	main._taxis_strength_slider.value = 0.75
	_check(_near(world.taxis_strength, 0.75) and main._taxis_strength_value.text == "0.75", "fractional taxis strength updates the world and label")
	main._taxis_strength_slider.value = ProtoConfig.TAXIS_STRENGTH_DEFAULT

	# A unit seeded with taxis off keeps its heading because no steering acts.
	main._taxis_strength_slider.value = 0.0
	_click_cell(main, 10, 10)
	_check(world.unit_count() == 1, "precondition: a unit is seeded for the steering UI check")
	var seeded = world.units[0]
	seeded.heading = -PI / 2.0
	seeded.ang_vel = 0.0
	world.step()
	_check(seeded.ang_vel == 0.0 and _near(seeded.heading, -PI / 2.0), "taxis strength 0 through the slider leaves seeded units unsteered")

	# Clear and random keep the current taxis setting.
	main._taxis_strength_slider.value = 1.5
	main._clear()
	_check(_near(world.taxis_strength, 1.5) and main._taxis_strength_value.text == "1.50", "clear keeps the taxis strength setting")
	_click_random(main)
	_check(_near(world.taxis_strength, 1.5) and _near(main._taxis_strength_slider.value, 1.5), "random seeding keeps the taxis strength setting")

	main._taxis_strength_slider.value = ProtoConfig.TAXIS_STRENGTH_DEFAULT
	main._select_tool(ProtoConfig.Tool.SEED)
	main._select_kind(ProtoConfig.Kind.MOTE)
	main._clear()
	await process_frame


func _test_v08_layout(main) -> void:
	var view = main._view
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame
	main._params_button.button_pressed = true
	main._evolution_button.button_pressed = true
	for i in 4:
		await process_frame
	for win_size in [Vector2i(1080, 700), Vector2i(1280, 800)]:
		root.size = win_size
		for i in 4:
			await process_frame
		var toolbar_rect: Rect2 = main._toolbar_panel.get_global_rect()
		_check(_all_controls_fit(main._toolbar_panel, toolbar_rect, "toolbar-v08@%dx%d" % [win_size.x, win_size.y]) == 0, "toolbar with taxis controls fits at %dx%d" % [win_size.x, win_size.y])
		var panel_rect: Rect2 = main._params_panel.get_global_rect()
		_check(_all_controls_fit(main._params_panel, panel_rect, "params-v08@%dx%d" % [win_size.x, win_size.y]) == 0, "params panel with taxis slider fits at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(main._taxis_strength_slider.get_global_rect(), panel_rect), "taxis strength slider stays inside the params panel at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(main._membrane_permeability_slider.get_global_rect(), panel_rect), "permeability slider stays inside the params panel at %dx%d" % [win_size.x, win_size.y])
		_check(panel_rect.position.x >= view.get_global_rect().end.x - 0.5, "params panel still docks right of the view with taxis controls at %dx%d" % [win_size.x, win_size.y])
		_check(panel_rect.end.x <= main.size.x + 0.5 and panel_rect.end.y <= main.size.y + 0.5, "params panel stays inside the window with taxis controls at %dx%d" % [win_size.x, win_size.y])
		_check(view.size.x >= 480.0 - 0.5 and view.size.y >= 260.0 - 0.5, "board keeps usable size with taxis controls at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(view.world_rect(), Rect2(Vector2.ZERO, view.size)), "world rect fits with taxis controls at %dx%d" % [win_size.x, win_size.y])
	main._params_button.button_pressed = false
	main._evolution_button.button_pressed = false
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame



func _test_v10_signal_ui(main) -> void:
	var world = main._world
	main._clear()
	_quiet_eco(main)
	main._select_tool(ProtoConfig.Tool.SEED)
	main._select_kind(ProtoConfig.Kind.MOTE)
	_check(main._signal_label.text == "信号  0% · 感应 0", "clear resets the signal stat label")

	# Signal overlay toggle.
	_check(main._show_signal_button.button_pressed and main._view.show_signal, "signal overlay starts on")
	_check(main._show_signal_button.tooltip_text == ProtoConfig.SIGNAL_OVERLAY_TOOL_TIP and main._show_signal_button.tooltip_text.contains("信息素"), "signal overlay toggle tooltip explains the overlay")
	main._show_signal_button.button_pressed = false
	_check(main._view.show_signal == false and main._show_signal_button.button_pressed == false, "signal overlay toggle hides the signal field")
	_check(main._view.show_nutrient and main._view.show_medium, "hiding signal overlay leaves other overlays unchanged")
	main._show_signal_button.button_pressed = true
	_check(main._view.show_signal == true, "signal overlay toggle shows the signal field")

	# Slider ranges, steps and tooltips.
	_check(_near(main._signal_diffusion_slider.min_value, ProtoConfig.SIGNAL_DIFFUSION_MIN) and _near(main._signal_diffusion_slider.max_value, ProtoConfig.SIGNAL_DIFFUSION_MAX) and _near(main._signal_diffusion_slider.step, 0.01), "signal diffusion slider range and step")
	_check(_near(main._signal_decay_slider.min_value, ProtoConfig.SIGNAL_DECAY_MIN) and _near(main._signal_decay_slider.max_value, ProtoConfig.SIGNAL_DECAY_MAX) and _near(main._signal_decay_slider.step, 0.01), "signal decay slider range and step")
	_check(_near(main._signal_sensitivity_slider.min_value, ProtoConfig.SIGNAL_SENSITIVITY_MIN) and _near(main._signal_sensitivity_slider.max_value, ProtoConfig.SIGNAL_SENSITIVITY_MAX) and _near(main._signal_sensitivity_slider.step, 0.01), "signal sensitivity slider range and step")
	_check(main._signal_diffusion_slider.tooltip_text == ProtoConfig.SIGNAL_DIFFUSION_TOOL_TIP and main._signal_diffusion_slider.tooltip_text.contains("扩散"), "signal diffusion tooltip explains spreading")
	_check(main._signal_decay_slider.tooltip_text == ProtoConfig.SIGNAL_DECAY_TOOL_TIP and main._signal_decay_slider.tooltip_text.contains("衰减"), "signal decay tooltip explains fading")
	_check(main._signal_sensitivity_slider.tooltip_text == ProtoConfig.SIGNAL_SENSITIVITY_TOOL_TIP and main._signal_sensitivity_slider.tooltip_text.contains("梯度"), "signal sensitivity tooltip explains sensing")

	# Slider values write through to the world and the labels.
	main._signal_diffusion_slider.value = 0.0
	_check(_near(world.signal_diffusion, 0.0) and main._signal_diffusion_value.text == "0.00", "signal diffusion 0 updates the world and label")
	main._signal_diffusion_slider.value = ProtoConfig.SIGNAL_DIFFUSION_MAX
	_check(_near(world.signal_diffusion, ProtoConfig.SIGNAL_DIFFUSION_MAX) and main._signal_diffusion_value.text == "%.2f" % ProtoConfig.SIGNAL_DIFFUSION_MAX, "maximum signal diffusion updates the world and label")
	main._signal_diffusion_slider.value = 0.21
	_check(_near(world.signal_diffusion, 0.21) and main._signal_diffusion_value.text == "0.21", "fractional signal diffusion updates the world and label")
	main._signal_diffusion_slider.value = ProtoConfig.SIGNAL_DIFFUSION_DEFAULT

	main._signal_decay_slider.value = 0.0
	_check(_near(world.signal_decay, 0.0) and main._signal_decay_value.text == "0.00/s", "signal decay 0 updates the world and label")
	main._signal_decay_slider.value = ProtoConfig.SIGNAL_DECAY_MAX
	_check(_near(world.signal_decay, ProtoConfig.SIGNAL_DECAY_MAX) and main._signal_decay_value.text == "%.2f/s" % ProtoConfig.SIGNAL_DECAY_MAX, "maximum signal decay updates the world and label")
	main._signal_decay_slider.value = 0.66
	_check(_near(world.signal_decay, 0.66) and main._signal_decay_value.text == "0.66/s", "fractional signal decay updates the world and label")
	main._signal_decay_slider.value = ProtoConfig.SIGNAL_DECAY_DEFAULT

	main._signal_sensitivity_slider.value = 0.0
	_check(_near(world.signal_sensitivity, 0.0) and main._signal_sensitivity_value.text == "0.00", "signal sensitivity 0 updates the world and label")
	main._signal_sensitivity_slider.value = ProtoConfig.SIGNAL_SENSITIVITY_MAX
	_check(_near(world.signal_sensitivity, ProtoConfig.SIGNAL_SENSITIVITY_MAX) and main._signal_sensitivity_value.text == "%.2f" % ProtoConfig.SIGNAL_SENSITIVITY_MAX, "maximum signal sensitivity updates the world and label")
	main._signal_sensitivity_slider.value = 0.55
	_check(_near(world.signal_sensitivity, 0.55) and main._signal_sensitivity_value.text == "0.55", "fractional signal sensitivity updates the world and label")
	main._signal_sensitivity_slider.value = ProtoConfig.SIGNAL_SENSITIVITY_DEFAULT

	# Clear and random seeding keep the current signal settings.
	main._signal_diffusion_slider.value = 0.15
	main._signal_decay_slider.value = 0.5
	main._signal_sensitivity_slider.value = 1.5
	main._clear()
	_check(_near(world.signal_diffusion, 0.15) and _near(world.signal_decay, 0.5) and _near(world.signal_sensitivity, 1.5), "clear keeps signal settings")
	_check(_near(main._signal_diffusion_slider.value, 0.15) and _near(main._signal_decay_slider.value, 0.5) and _near(main._signal_sensitivity_slider.value, 1.5), "clear keeps signal slider values")
	_click_random(main)
	_check(_near(world.signal_diffusion, 0.15) and _near(world.signal_decay, 0.5) and _near(world.signal_sensitivity, 1.5), "random seeding keeps signal settings")

	# Quorum stat readout reflects the world.
	main._clear()
	main._signal_diffusion_slider.value = ProtoConfig.SIGNAL_DIFFUSION_DEFAULT
	main._signal_decay_slider.value = ProtoConfig.SIGNAL_DECAY_DEFAULT
	main._signal_sensitivity_slider.value = ProtoConfig.SIGNAL_SENSITIVITY_DEFAULT
	world.signal_enabled = true
	_click_cell(main, 10, 10)
	_check(world.unit_count() == 1, "precondition: a unit is seeded for the signal stat check")
	world.signal_field.fill(0.5)
	world._recount()
	main._update_stats()
	_check(main._signal_label.text == "信号  50% · 感应 1", "signal stat label reports average concentration and quorum units")
	_check(main._signal_label.text.contains("%") and main._signal_label.tooltip_text.contains("阈值"), "signal stat label is percentage based and explained")

	# Disabled signals leave the field empty and quorum at zero after stepping.
	world.signal_enabled = false
	world.signal_field.fill(0.0)
	world._recount()
	world.step()
	main._update_stats()
	_check(world.total_signal() == 0.0 and world.quorum_units == 0 and main._signal_label.text == "信号  0% · 感应 0", "disabled signal mode keeps field and stat zero")

	world.signal_enabled = true
	main._select_tool(ProtoConfig.Tool.SEED)
	main._select_kind(ProtoConfig.Kind.MOTE)
	main._clear()
	await process_frame


func _test_v10_layout(main) -> void:
	var view = main._view
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame
	main._params_button.button_pressed = true
	main._evolution_button.button_pressed = true
	for i in 4:
		await process_frame
	for win_size in [Vector2i(1080, 700), Vector2i(1280, 800)]:
		root.size = win_size
		for i in 4:
			await process_frame
		var toolbar_rect: Rect2 = main._toolbar_panel.get_global_rect()
		_check(_all_controls_fit(main._toolbar_panel, toolbar_rect, "toolbar-v10@%dx%d" % [win_size.x, win_size.y]) == 0, "toolbar with signal controls fits at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(main._signal_label.get_global_rect(), toolbar_rect), "signal stat label stays inside the toolbar at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(main._show_signal_button.get_global_rect(), toolbar_rect), "signal overlay toggle stays inside the toolbar at %dx%d" % [win_size.x, win_size.y])
		var panel_rect: Rect2 = main._params_panel.get_global_rect()
		_check(_all_controls_fit(main._params_panel, panel_rect, "params-v10@%dx%d" % [win_size.x, win_size.y]) == 0, "params panel with signal sliders fits at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(main._signal_diffusion_slider.get_global_rect(), panel_rect), "signal diffusion slider stays inside the params panel at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(main._signal_decay_slider.get_global_rect(), panel_rect), "signal decay slider stays inside the params panel at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(main._signal_sensitivity_slider.get_global_rect(), panel_rect), "signal sensitivity slider stays inside the params panel at %dx%d" % [win_size.x, win_size.y])
		_check(panel_rect.position.x >= view.get_global_rect().end.x - 0.5, "params panel still docks right of the view with signal controls at %dx%d" % [win_size.x, win_size.y])
		_check(panel_rect.end.x <= main.size.x + 0.5 and panel_rect.end.y <= main.size.y + 0.5, "params panel stays inside the window with signal controls at %dx%d" % [win_size.x, win_size.y])
		_check(view.size.x >= 480.0 - 0.5 and view.size.y >= 260.0 - 0.5, "board keeps usable size with signal controls at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(view.world_rect(), Rect2(Vector2.ZERO, view.size)), "world rect fits with signal controls at %dx%d" % [win_size.x, win_size.y])
	main._params_button.button_pressed = false
	main._evolution_button.button_pressed = false
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x - 0.5 \
		and inner.position.y >= outer.position.y - 0.5 \
		and inner.end.x <= outer.end.x + 0.5 \
		and inner.end.y <= outer.end.y + 0.5


func _spawn_ui_lipid_ring(world, center: Vector2 = Vector2(640, 400), count: int = 6, ring_radius: float = 24.0, ratio: float = 0.6) -> void:
	for i in count:
		var a: float = -PI * 0.5 + TAU * float(i) / float(count)
		var p: Vector2 = center + Vector2(cos(a), sin(a)) * ring_radius
		world.spawn_unit(ProtoConfig.Kind.LIPID, p, ratio, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)


func _test_v017_conservation_ui(main) -> void:
	main._world.particle_conservation = true
	main._clear()
	var expected_native := "内核  原生C++" if (main._world.native_available and main._world.native_enabled) else "内核  GDScript"
	_check(main._native_label.text == expected_native, "native kernel label is refreshed with stats")
	var was_native: bool = main._world.native_enabled
	main._world.native_enabled = false
	main._refresh_view()
	_check(main._native_label.text == "内核  GDScript", "kernel label falls back to GDScript")
	main._world.native_enabled = was_native
	main._refresh_view()

	_select_goal_via_ui(main, ProtoConfig.GoalMode.EVOLUTION)
	var need: int = ProtoConfig.GOAL_EVOLUTION_CONJUGATIONS
	_check(main._goal_status_label.text == "等待播种 · 接合≥%d 0/%d" % [need, need], "conservation evolution waiting prompt")
	_click_random(main)
	_check(main._world.unit_count() == ProtoConfig.SEED_UNIT_COUNT, "random seed still sets the expected particle count")
	_check(main._evolution_history_label.text == "粒子数量守恒 · 接合 0 · 现存谱系 %d" % main._world.living_lineages, "evolution history names particle conservation")
	_check(main._goal_status_label.text.begins_with("接合≥%d 0/%d" % [need, need]), "conservation evolution progress shows conjugation count")
	_check(main._goal_progress.tooltip_text.contains("次接合"), "conservation evolution tooltip explains conjugations")
	_check(main._max_generation_label.text == "世代  0", "conservation mode keeps generation display at zero")
	var count_before: int = main._world.unit_count()
	for i in 30:
		main._world.step()
	main._refresh_view()
	_check(main._world.unit_count() == count_before and main._world.births == 0 and main._world.deaths == 0, "UI step loop leaves particle count conserved")
	main._world.conjugations = need - 1
	main._refresh_view()
	_check(main._goal_status_label.text.begins_with("接合≥%d %d/%d" % [need, need - 1, need]), "evolution progress counts conjugations")
	main._world.conjugations = need
	main._world.goal_timer = ProtoConfig.GOAL_HOLD_TIME - 0.1
	main._refresh_view()
	for i in 10:
		main._world.step()
	main._refresh_view()
	_check(main._world.goal_state == ProtoConfig.Goal.SUCCEEDED and main._goal_status_label.text == "演化形成 ✓ · 可继续自由观察", "conservation evolution goal succeeds after conjugations")
	_select_goal_via_ui(main, ProtoConfig.GoalMode.PETRI_DISH)
	main._clear()


func _test_v022_cell_ui(main) -> void:
	var view = main._view
	var world = main._world
	main._clear()
	_quiet_eco(main)
	world.vesicles_enabled = true
	world.reset_vesicles()
	world.reset_membranes()
	world.brownian_enabled = false
	_select_goal_via_ui(main, ProtoConfig.GoalMode.CELL)
	_check(main._goal_mode_option.item_count == 7 and main._goal_mode_option.get_item_text(3) == "细胞挑战" and main._goal_mode_option.get_item_text(4) == "分裂挑战", "v0.22 goal selector includes the cell and division challenges")
	_check(main._goal_mode_option.selected == ProtoConfig.GoalMode.CELL and world.goal_mode == ProtoConfig.GoalMode.CELL, "v0.22 cell challenge can be selected in the UI")
	_check(main._goal_status_label.text == "等待播种 · 达标细胞 0/1", "v0.22 cell challenge waiting prompt")
	_check(main._goal_progress.tooltip_text.contains("细胞挑战"), "v0.22 cell challenge tooltip explains the target")
	var center := Vector2(world.width * 0.5, world.height * 0.5)
	for i in 8:
		var angle: float = -PI * 0.5 + TAU * float(i) / 8.0
		world.spawn_unit(ProtoConfig.Kind.LIPID, center + Vector2(cos(angle), sin(angle)) * 32.0, 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 3:
		world.spawn_unit(ProtoConfig.Kind.MOTE, center + Vector2(-6.0 + 6.0 * i, 0.0), 0.5, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 240:
		world.step()
		if not world.vesicles.is_empty():
			break
	main._refresh_view()
	_check(world.vesicles.size() == 1 and world.cell_qualified_count == 1, "v0.22 precondition: qualified cell exists in UI world")
	_check(main._cell_label.text == "内腔  3 · 池能 0 · 达标 1 · 分裂 0 · 细胞群 0 · 死亡 0", "v0.27 cell stats label shows lumen, pool, qualified, division, colony and death counts")
	_check(main._goal_status_label.text.begins_with("达标细胞 1/1"), "v0.22 cell challenge progress shows qualified cells")
	_check(main._inspect_button.toggle_mode and main._inspect_button.tooltip_text.contains("细胞"), "v0.22 inspector toggle is present with a tooltip")
	_check(main._inspector_panel.visible == false and main._inspector_panel.get_parent() == view, "v0.22 inspector overlay starts hidden inside the view")
	main._inspect_button.button_pressed = true
	_check(main._inspect_mode and view.inspect_mode, "v0.22 toggling the inspector enables inspect mode")
	_check(main._inspector_panel.visible == false, "v0.22 inspector waits for a cell click")
	var cell = world.vesicles[0]
	var click_pos: Vector2 = view.world_to_screen(center)
	view._gui_input(_button(click_pos, MOUSE_BUTTON_LEFT, true))
	view._gui_input(_button(click_pos, MOUSE_BUTTON_LEFT, false))
	main._refresh_view()
	_check(main._selected_cell_id == cell.id and view.selected_cell_id == cell.id, "v0.22 clicking a cell selects it in inspect mode")
	_check(main._inspector_panel.visible and main._inspector_title.text.contains("细胞 #%d" % cell.id), "v0.22 inspector panel shows the selected cell")
	_check(main._inspector_body.text.contains("内腔 3 个单元") and main._inspector_body.text.contains("胞质能"), "v0.22 inspector body lists cargo and energy pool")
	var count_before: int = world.unit_count()
	var empty_pos: Vector2 = view.world_to_screen(Vector2(40.0, 40.0))
	view._gui_input(_button(empty_pos, MOUSE_BUTTON_LEFT, true))
	view._gui_input(_button(empty_pos, MOUSE_BUTTON_LEFT, false))
	main._refresh_view()
	_check(world.unit_count() == count_before, "v0.22 inspect-mode click does not paint units")
	_check(main._selected_cell_id == 0 and not main._inspector_panel.visible, "v0.22 clicking empty space clears the inspector selection")
	view._gui_input(_button(click_pos, MOUSE_BUTTON_LEFT, true))
	view._gui_input(_button(click_pos, MOUSE_BUTTON_LEFT, false))
	main._refresh_view()
	world.goal_timer = ProtoConfig.GOAL_HOLD_TIME - 0.1
	for i in 10:
		world.step()
	main._refresh_view()
	_check(world.goal_state == ProtoConfig.Goal.SUCCEEDED and main._goal_status_label.text == "细胞形成 ✓ · 可继续自由观察", "v0.22 cell challenge reports success in the UI")
	main._inspect_button.button_pressed = false
	_check(not main._inspect_mode and not view.inspect_mode and main._selected_cell_id == 0 and not main._inspector_panel.visible, "v0.22 toggling the inspector off clears selection")
	_select_goal_via_ui(main, ProtoConfig.GoalMode.PETRI_DISH)
	main._clear()


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if (c >= 0x4E00 and c <= 0x9FFF) or (c >= 0x3000 and c <= 0x303F) or (c >= 0xFF00 and c <= 0xFFEF):
			return true
	return false


func _test_v023_language_ui(main) -> void:
	var view = main._view
	var world = main._world
	_check(main._language == "zh", "v0.23 default UI language is Chinese")
	_check(main._lang_button != null and main._lang_button.text == "English" and main._goal_bar_panel.is_ancestor_of(main._lang_button), "v0.23 goal bar has an English toggle button")
	_check(main._lang_button.tooltip_text == "切换到英文界面", "v0.23 Chinese language tooltip")
	main._clear()
	_quiet_eco(main)
	world.vesicles_enabled = true
	world.reset_vesicles()
	world.reset_membranes()
	world.brownian_enabled = false
	_select_goal_via_ui(main, ProtoConfig.GoalMode.CELL)
	var center := Vector2(world.width * 0.5, world.height * 0.5)
	for i in 8:
		var angle: float = -PI * 0.5 + TAU * float(i) / 8.0
		world.spawn_unit(ProtoConfig.Kind.LIPID, center + Vector2(cos(angle), sin(angle)) * 32.0, 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 3:
		world.spawn_unit(ProtoConfig.Kind.MOTE, center + Vector2(-6.0 + 6.0 * i, 0.0), 0.5, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 240:
		world.step()
		if not world.vesicles.is_empty():
			break
	main._refresh_view()
	_check(world.vesicles.size() == 1, "v0.23 precondition: cell exists for English inspector")
	main._inspect_button.button_pressed = true
	main._on_cell_picked(world.vesicles[0].id)
	var units_before: int = world.unit_count()
	var time_before: float = world.time
	var goal_before: int = world.goal_mode
	var tool_before: int = main._tool
	var kind_before: int = main._brush_kind
	var zh_history: String = main._evolution_history_label.text
	var zh_goal: String = main._goal_status_label.text
	var zh_title: String = main._inspector_title.text
	var zh_body: String = main._inspector_body.text
	var zh_membrane: String = main._membrane_label.text
	main._lang_button.pressed.emit()
	_check(main._language == "en" and main._lang_button.text == "中文", "v0.23 toggle switches to English and button label becomes 中文")
	_check(main._play_button.text == "Start" and main._tool_buttons[0].text == "Seed" and main._tool_buttons[3].text == "Feed", "v0.23 buttons translate to English")
	_check(main._kind_buttons[0].text == "Mote" and main._kind_buttons[5].text == "Lipid" and main._membrane_label.text.begins_with("Compartments") and main._cell_label.text.begins_with("Lumen"), "v0.23 kinds and stats translate to English")
	_check(main._goal_mode_option.item_count == 7 and main._goal_mode_option.get_item_text(3) == "Cell Challenge" and main._goal_mode_option.get_item_text(4) == "Division Challenge" and main._goal_mode_option.selected == ProtoConfig.GoalMode.CELL, "v0.23 goal selector items translate and keep selection")
	_check(main._goal_status_label.text.contains("Qualified cells 1/1") and main._goal_status_label.text.contains("Max shells 8/8") and main._goal_status_label.text.contains("Max cargo 3/3"), "v0.23 goal progress translates to English with same numbers")
	_check(main._goal_progress.tooltip_text.contains("Cell Challenge progress"), "v0.23 goal tooltip translates to English")
	_check(main._evolution_history_label.text.begins_with("Particle conservation") and main._evolution_genes_label.text.begins_with("Mean genes:"), "v0.23 evolution rows translate to English")
	_check(main._inspector_title.text.begins_with("Cell #%d" % world.vesicles[0].id) and main._inspector_title.text.contains("Qualified"), "v0.23 inspector title translates to English")
	_check(main._inspector_body.text.contains("Lumen 3 units") and main._inspector_body.text.contains("Cytoplasmic energy"), "v0.23 inspector body translates to English")
	_check(main._kind_buttons[0].tooltip_text.contains("Hotkey 1") and main._kind_buttons[5].tooltip_text.contains("Lipid (membrane former)"), "v0.23 kind tooltips translate to English")
	_check(main._tool_buttons[1].tooltip_text.contains("radius") and main._inspect_button.tooltip_text.begins_with("When enabled"), "v0.23 tool and inspector tooltips translate to English")
	main._show_notice_key("notice.limit", [ProtoConfig.MAX_UNITS])
	_check(main._notice_label.text.contains("Unit cap") and not _has_cjk(main._notice_label.text), "v0.23 dynamic notice translates to English")
	main._clear_notice()
	main._speed = 42
	main._on_speed_changed(42.0)
	_check(main._speed_value.text == "42 steps/s", "v0.23 speed readout translates to English")
	main._speed = ProtoConfig.DEFAULT_SPEED
	main._on_speed_changed(float(ProtoConfig.DEFAULT_SPEED))
	_check(world.unit_count() == units_before and _near(world.time, time_before) and world.goal_mode == goal_before and main._tool == tool_before and main._brush_kind == kind_before, "v0.23 language switch preserves world and tool state")
	_check(not _has_cjk(root.title), "v0.23 window title is English in English mode")
	for node in main.find_children("*", "Control", true, false):
		var c := node as Control
		if c == null or c == main._lang_button:
			continue
		_check(not _has_cjk(c.tooltip_text), "v0.23 English tooltip has no Chinese: %s" % c.tooltip_text)
		if c is Label:
			_check(not _has_cjk((c as Label).text), "v0.23 English label has no Chinese: %s" % (c as Label).text)
		elif c is Button and not (c is OptionButton):
			_check(not _has_cjk((c as Button).text), "v0.23 English button has no Chinese: %s" % (c as Button).text)
	for i in main._goal_mode_option.item_count:
		_check(not _has_cjk(main._goal_mode_option.get_item_text(i)), "v0.23 English goal option has no Chinese")
	main._params_button.button_pressed = true
	main._evolution_button.button_pressed = true
	for win_size in [Vector2i(1080, 700), Vector2i(1280, 800)]:
		root.size = win_size
		for i in 4:
			await process_frame
		var toolbar_rect: Rect2 = main._toolbar_panel.get_global_rect()
		_check(_all_controls_fit(main._toolbar_panel, toolbar_rect, "toolbar-v23@%dx%d" % [win_size.x, win_size.y]) == 0, "v0.23 English toolbar fits at %dx%d" % [win_size.x, win_size.y])
		var goal_rect: Rect2 = main._goal_bar_panel.get_global_rect()
		_check(_all_controls_fit(main._goal_bar_panel, goal_rect, "goalbar-v23@%dx%d" % [win_size.x, win_size.y]) == 0, "v0.23 English goal bar fits at %dx%d" % [win_size.x, win_size.y])
		var panel_rect: Rect2 = main._params_panel.get_global_rect()
		_check(panel_rect.end.x <= main.size.x + 0.5 and panel_rect.end.y <= main.size.y + 0.5, "v0.23 English params panel stays inside the window at %dx%d" % [win_size.x, win_size.y])
		_check(panel_rect.position.x >= view.get_global_rect().end.x - 0.5, "v0.23 English params panel still docks right of the view at %dx%d" % [win_size.x, win_size.y])
		_check(view.size.x >= 480.0 - 0.5 and view.size.y >= 260.0 - 0.5, "v0.23 English board keeps usable size at %dx%d" % [win_size.x, win_size.y])
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame
	main._lang_button.pressed.emit()
	_check(main._language == "zh" and main._lang_button.text == "English", "v0.23 toggle returns to Chinese")
	_check(main._play_button.text == "开始" and main._tool_buttons[3].text == "投喂" and main._kind_buttons[0].text == "球粒", "v0.23 Chinese static labels restored")
	_check(main._goal_mode_option.get_item_text(3) == "细胞挑战" and main._goal_status_label.text == zh_goal, "v0.23 Chinese goal text restored with same progress")
	_check(main._inspector_title.text == zh_title and main._inspector_body.text == zh_body and main._membrane_label.text == zh_membrane and main._evolution_history_label.text == zh_history, "v0.23 Chinese inspector, stats and evolution text restored")
	_check(main._goal_mode_option.selected == ProtoConfig.GoalMode.CELL, "v0.23 goal selection survives round-trip language switch")
	main._inspect_button.button_pressed = false
	main._params_button.button_pressed = false
	main._evolution_button.button_pressed = false
	_select_goal_via_ui(main, ProtoConfig.GoalMode.PETRI_DISH)
	main._clear()


func _test_v024_cell_division_ui(main) -> void:
	var view = main._view
	var world = main._world
	main._clear()
	_quiet_eco(main)
	world.vesicles_enabled = true
	world.reset_vesicles()
	world.reset_membranes()
	world.brownian_enabled = false
	_select_goal_via_ui(main, ProtoConfig.GoalMode.DIVISION)
	_check(main._goal_mode_option.item_count == 7 and main._goal_mode_option.get_item_text(4) == "分裂挑战", "v0.24 goal selector includes the division challenge")
	_check(main._goal_mode_option.selected == ProtoConfig.GoalMode.DIVISION and world.goal_mode == ProtoConfig.GoalMode.DIVISION, "v0.24 division challenge can be selected in the UI")
	_check(main._goal_status_label.text == "等待播种 · 分裂 0/1", "v0.24 division challenge waiting prompt")
	_check(main._goal_progress.tooltip_text.contains("分裂挑战"), "v0.24 division challenge tooltip explains the target")
	var center := Vector2(world.width * 0.5, world.height * 0.5)
	for i in 10:
		var angle: float = -PI * 0.5 + TAU * float(i) / 10.0
		world.spawn_unit(ProtoConfig.Kind.LIPID, center + Vector2(cos(angle), sin(angle)) * 40.0, 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 4:
		world.spawn_unit(ProtoConfig.Kind.MOTE, center + Vector2(-9.0 + 6.0 * i, 0.0), 0.5, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	for i in 300:
		world.step()
		if not world.vesicles.is_empty():
			break
	main._refresh_view()
	_check(world.vesicles.size() == 1 and world.vesicles[0].cargo_count >= 4, "v0.24 precondition: ten-shell cell with cargo exists in UI world")
	if world.vesicles.is_empty():
		return
	var cell = world.vesicles[0]
	cell.age = ProtoConfig.CELL_DIVISION_MIN_AGE + 1.0
	cell.division_cooldown = 0.0
	cell.energy_pool = cell.energy_capacity * 0.8
	var units_before: int = world.unit_count()
	world._apply_cell_divisions()
	world._recount()
	main._refresh_view()
	_check(world.vesicles.size() == 2 and world.cell_divisions == 1 and world.unit_count() == units_before, "v0.24 UI division splits the cell and conserves particles")
	_check(main._cell_label.text.contains("分裂 1"), "v0.24 cell stats label includes cumulative divisions")
	_check(main._goal_status_label.text.begins_with("分裂 1/1"), "v0.24 division challenge progress shows completed divisions")
	world.goal_timer = ProtoConfig.GOAL_HOLD_TIME - 0.1
	world._update_goal(0.2)
	main._refresh_view()
	_check(world.goal_state == ProtoConfig.Goal.SUCCEEDED and main._goal_status_label.text == "细胞分裂达成 ✓ · 可继续自由观察", "v0.24 division challenge reports success in the UI")
	main._inspect_button.button_pressed = true
	main._on_cell_picked(world.vesicles[0].id)
	main._refresh_view()
	_check(main._inspector_panel.visible and main._inspector_body.text.contains("世代 1") and main._inspector_body.text.contains("细胞谱系"), "v0.24 cell inspector shows daughter generation and lineage")
	var daughter_title: String = main._inspector_title.text
	var daughter_body: String = main._inspector_body.text
	main._lang_button.pressed.emit()
	_check(main._language == "en" and main._goal_mode_option.item_count == 7 and main._goal_mode_option.get_item_text(4) == "Division Challenge", "v0.24 English goal selector includes Division Challenge")
	_check(main._goal_status_label.text == "Cell division complete ✓ · Continue observing freely", "v0.24 division challenge success text translates to English")
	_check(main._cell_label.text.contains("Divisions 1") and main._inspector_body.text.contains("Generation 1") and main._inspector_body.text.contains("Cell lineage"), "v0.24 divisions and daughter lineage translate to English")
	for i in main._goal_mode_option.item_count:
		_check(not _has_cjk(main._goal_mode_option.get_item_text(i)), "v0.24 English division option has no Chinese")
	main._lang_button.pressed.emit()
	_check(main._language == "zh" and main._goal_mode_option.get_item_text(4) == "分裂挑战", "v0.24 division option restores to Chinese")
	_check(main._inspector_title.text == daughter_title and main._inspector_body.text == daughter_body, "v0.24 daughter inspector text survives language round trip")
	main._inspect_button.button_pressed = false
	_select_goal_via_ui(main, ProtoConfig.GoalMode.PETRI_DISH)
	main._clear()


func _test_v0241_division_preset_ui(main) -> void:
	var world = main._world
	main._clear()
	_select_goal_via_ui(main, ProtoConfig.GoalMode.PETRI_DISH)
	main._refresh_view()
	await process_frame
	_check(not main._division_preset_button.visible, "v0.24.1 division preset button is hidden outside Division Challenge")
	_check(main._random_button.tooltip_text == "清空并随机播下 80 个单元，然后暂停", "v0.24.1 random tooltip names 80 units in other modes")
	_select_goal_via_ui(main, ProtoConfig.GoalMode.DIVISION)
	main._refresh_view()
	await process_frame
	_check(main._division_preset_button.visible and main._division_preset_button.text == "分裂预设", "v0.24.1 division preset button appears in Division Challenge")
	_check(main._division_preset_button.tooltip_text == "载入分裂预设：种子 7、300 单元（暂停，按开始运行）", "v0.24.1 division preset tooltip explains seed 7 and 300 units")
	_check(main._random_button.tooltip_text == "清空并随机播下 300 个单元，然后暂停", "v0.24.1 random tooltip names 300 units in Division Challenge")
	_check(_all_controls_fit(main._goal_bar_panel, main._goal_bar_panel.get_global_rect(), "goalbar-zh") == 0, "v0.24.1 division preset control fits the Chinese goal bar")
	_click_random(main)
	_check(world.goal_mode == ProtoConfig.GoalMode.DIVISION and world.unit_count() == ProtoConfig.DIVISION_PRESET_UNITS and not main._running, "v0.24.1 random seeding uses 300 units and pauses in Division Challenge")
	_check(world.time == 0.0 and world.goal_state == ProtoConfig.Goal.IN_PROGRESS, "v0.24.1 division random seeding resets the challenge clock")
	main._division_preset_button.pressed.emit()
	main._refresh_view()
	await process_frame
	_check(world.goal_mode == ProtoConfig.GoalMode.DIVISION and world.unit_count() == ProtoConfig.DIVISION_PRESET_UNITS, "v0.24.1 preset loads 300 units in Division Challenge")
	_check(world.time == 0.0 and world.goal_timer == 0.0 and world.goal_state == ProtoConfig.Goal.IN_PROGRESS and not main._running, "v0.24.1 preset loads paused at a fresh goal state")
	_check(main._notice_label.text == "分裂预设已载入 · 种子 7 · 300 单元", "v0.24.1 preset confirmation notice is shown")
	_check(main._goal_status_label.text.begins_with("分裂 0/1"), "v0.24.1 division preset starts with progress 0/1")
	main._lang_button.pressed.emit()
	main._refresh_view()
	await process_frame
	_check(main._language == "en", "v0.24.1 language switches to English with preset active")
	_check(main._division_preset_button.text == "Division preset" and not _has_cjk(main._division_preset_button.text), "v0.24.1 division preset button translates to English")
	_check(main._division_preset_button.tooltip_text == "Load the Division Challenge preset: seed 7 · 300 units, paused (press Start to run)" and not _has_cjk(main._division_preset_button.tooltip_text), "v0.24.1 division preset tooltip translates to English")
	_check(main._random_button.tooltip_text == "Clear and randomly seed 300 units, then pause" and not _has_cjk(main._random_button.tooltip_text), "v0.24.1 English random tooltip uses 300 units in Division Challenge")
	_check(main._notice_label.text == "Division preset loaded · Seed 7 · 300 units", "v0.24.1 preset notice translates to English")
	_check(main._goal_status_label.text.begins_with("Divisions 0/1"), "v0.24.1 division goal prompt translates to English")
	for win_size in [Vector2i(1080, 700), Vector2i(1280, 800)]:
		root.size = win_size
		for i in 4:
			await process_frame
		var goal_rect: Rect2 = main._goal_bar_panel.get_global_rect()
		_check(goal_rect.end.x <= main.size.x + 0.5, "v0.24.1 goal bar fits the viewport at %dx%d" % [win_size.x, win_size.y])
		_check(_all_controls_fit(main._goal_bar_panel, goal_rect, "goalbar@%dx%d" % [win_size.x, win_size.y]) == 0, "v0.24.1 goal bar controls fit at %dx%d with the preset button" % [win_size.x, win_size.y])
	root.size = Vector2i(1280, 800)
	main._lang_button.pressed.emit()
	main._refresh_view()
	await process_frame
	_check(main._language == "zh" and main._division_preset_button.text == "分裂预设", "v0.24.1 division preset button restores to Chinese")
	_select_goal_via_ui(main, ProtoConfig.GoalMode.PETRI_DISH)
	main._refresh_view()
	await process_frame
	_check(not main._division_preset_button.visible and main._random_button.tooltip_text == "清空并随机播下 80 个单元，然后暂停", "v0.24.1 leaving Division Challenge hides preset and restores 80-unit random tooltip")
	main._clear()
	await process_frame



func _test_v025_cell_interactions_ui(main) -> void:
	var world = main._world
	main._clear()
	_select_goal_via_ui(main, ProtoConfig.GoalMode.PETRI_DISH)
	_quiet_eco(main)
	world.metabolism_scale = 0.0
	world.medium_stiffness = 0.0
	world.medium_drag = 0.0
	world.nutrient_diffusion = 0.0
	world.vesicles_enabled = true
	world.cell_interactions_enabled = true
	world.reset_vesicles()
	main._refresh_view()
	_quiet_eco(main)
	world.vesicles_enabled = true
	world.cell_interactions_enabled = true
	world.reset_vesicles()
	_spawn_ui_lipid_ring(world, Vector2(640, 400), 8, 28.0, 0.6)
	_run_ui_lipid_ring(world, 180)
	_check(world.vesicles.size() == 1, "v0.25 UI precondition: eight-shell cell closes")
	if world.vesicles.is_empty():
		return
	var cell = world.vesicles[0]
	main._inspect_button.button_pressed = true
	main._on_cell_picked(cell.id)
	main._refresh_view()
	await process_frame
	var zh_body: String = main._inspector_body.text
	_check(zh_body.contains("表面标记 A") and zh_body.contains("融合 0 · 吞噬 0"), "v0.25 inspector shows surface marker and interaction counters in Chinese")
	main._lang_button.pressed.emit()
	main._refresh_view()
	await process_frame
	var en_body: String = main._inspector_body.text
	_check(main._language == "en" and en_body.contains("Marker A") and en_body.contains("Fusions 0") and en_body.contains("Engulfments 0"), "v0.25 inspector translates marker and interaction counters in English")
	main._lang_button.pressed.emit()
	main._inspect_button.button_pressed = false
	main._on_cell_picked(0)
	main._clear()
	world.cell_interactions_enabled = true
	await process_frame


func _run_ui_lipid_ring(world, frames: int = 120) -> void:
	for i in frames:
		world.step()
		if not world.vesicles.is_empty():
			return


func _test_v15_lipid_vesicles_ui(main) -> void:
	var view = main._view
	var world = main._world
	main._clear()
	_quiet_eco(main)
	world.metabolism_scale = 0.0
	world.medium_stiffness = 0.0
	world.medium_drag = 0.0
	world.nutrient_diffusion = 0.0
	world.vesicles_enabled = true
	world.reset_vesicles()
	world.reset_membranes()
	main._select_kind(ProtoConfig.Kind.LIPID)
	main._select_tool(ProtoConfig.Tool.SEED)
	_check(main._brush_kind == ProtoConfig.Kind.LIPID and main._kind_buttons[5].button_pressed, "lipid kind can be selected for painting")
	_click_cell(main, 10, 10)
	main._refresh_view()
	_check(world.units.size() == 1 and world.units[0].kind == ProtoConfig.Kind.LIPID, "seed tool places a lipid unit")
	main._clear()
	world.reset_vesicles()
	world.reset_membranes()
	world.vesicles_enabled = true
	_spawn_ui_lipid_ring(world)
	_run_ui_lipid_ring(world)
	main._refresh_view()
	_check(world.vesicles.size() == 1 and world.vesicle_count == 1, "a stable lipid ring closes through the world step used by the UI")
	_check(world.membrane_links.size() == 6 and world.open_chain_count == 0, "closed ring becomes a six-link cell membrane")
	_check(world.membrane_cell_count > 0, "closed vesicle adds movable membrane cells")
	_check(world.painted_membrane_inside.find(1) == -1, "vesicle cells do not come from manual painting")
	_check(main._membrane_label.text == "区室  %d · 膜内 %d · 细胞 1" % [world.compartment_count, world.enclosed_units], "membrane stat label reflects the lipid vesicle")
	_check(world.vesicled_units == 6 and world.enclosed_units >= 6, "lipid shell units are tracked as enclosed and vesicled units")

	# Right click erases units; removing two shell lipids makes the vesicle
	# invalid and the next world step releases its remaining cargo.
	_click_cell(main, 16, 9, MOUSE_BUTTON_RIGHT)
	_click_cell(main, 16, 10, MOUSE_BUTTON_RIGHT)
	_check(world.unit_count() == 4, "right click erases shell lipid units")
	world.step()
	main._refresh_view()
	_check(world.vesicles.is_empty() and world.vesicle_count == 0 and world.vesicled_units == 0, "a broken lipid ring dissolves on the next step")
	for u in world.units:
		_check(u.vesicle_id == 0, "dissolving a vesicle releases its units")
	_check(main._membrane_label.text == "区室  %d · 膜内 %d · 细胞 0" % [world.compartment_count, world.enclosed_units], "vesicle count clears in the membrane stat label")

	# Open chain appears in world state, reports no vesicle, and resets with clear/random.
	main._clear()
	world.reset_vesicles()
	world.reset_membranes()
	world.vesicles_enabled = true
	for i in 4:
		world.spawn_unit(ProtoConfig.Kind.LIPID, Vector2(500.0 + 16.0 * i, 400.0), 0.6, ProtoConfig.State.REST, 0.0, PackedFloat32Array(), 0.0)
	world.step()
	main._refresh_view()
	_check(world.vesicles.is_empty() and world.membrane_links.size() == 3 and world.open_chain_count == 1, "open lipid chain is tracked without forming a vesicle")
	_check(main._membrane_label.text == "区室  0 · 膜内 0 · 细胞 0", "open chain keeps vesicle count at zero")
	main._clear()
	main._refresh_view()
	_check(world.membrane_links.is_empty() and world.open_chain_count == 0 and world.membrane_cell_count == 0, "clear removes open lipid chains and timers")
	main._refresh_view()
	_spawn_ui_lipid_ring(world)
	_run_ui_lipid_ring(world)
	main._refresh_view()
	_check(world.vesicles.size() == 1, "precondition: vesicle exists before random")
	_click_random(main)
	main._refresh_view()
	_check(world.vesicles.is_empty() and world.membrane_links.is_empty() and world.vesicle_count == 0 and world.vesicled_units == 0, "random seeding removes lipid vesicles and open chains")
	_check(world.membrane_cell_count == 0 and world.painted_membrane_inside.find(1) == -1, "random seeding starts with no static or vesicle membrane")
	_check(main._membrane_label.text == "区室  0 · 膜内 0 · 细胞 0", "membrane label resets after random")
	main._select_kind(ProtoConfig.Kind.MOTE)
	main._select_tool(ProtoConfig.Tool.SEED)
	main._clear()
	await process_frame


func _test_v14_layout(main) -> void:
	var view = main._view
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame
	main._params_button.button_pressed = true
	main._evolution_button.button_pressed = true
	for i in 4:
		await process_frame
	for win_size in [Vector2i(1080, 700), Vector2i(1280, 800)]:
		root.size = win_size
		for i in 4:
			await process_frame
		var toolbar_rect: Rect2 = main._toolbar_panel.get_global_rect()
		_check(_all_controls_fit(main._toolbar_panel, toolbar_rect, "toolbar-v14@%dx%d" % [win_size.x, win_size.y]) == 0, "toolbar with vesicle stat fits at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(main._membrane_label.get_global_rect(), toolbar_rect), "membrane/vesicle stat label stays inside the toolbar at %dx%d" % [win_size.x, win_size.y])
		var panel_rect: Rect2 = main._params_panel.get_global_rect()
		_check(panel_rect.end.x <= main.size.x + 0.5 and panel_rect.end.y <= main.size.y + 0.5, "params panel stays inside the window at %dx%d" % [win_size.x, win_size.y])
		_check(panel_rect.position.x >= view.get_global_rect().end.x - 0.5, "params panel still docks right of the view at %dx%d" % [win_size.x, win_size.y])
		_check(view.size.x >= 480.0 - 0.5 and view.size.y >= 260.0 - 0.5, "board keeps usable size with vesicle controls at %dx%d" % [win_size.x, win_size.y])
		_check(_inside(view.world_rect(), Rect2(Vector2.ZERO, view.size)), "world rect fits with vesicle controls at %dx%d" % [win_size.x, win_size.y])
	main._params_button.button_pressed = false
	main._evolution_button.button_pressed = false
	root.size = Vector2i(1280, 800)
	for i in 4:
		await process_frame


func _test_v026_colonies_and_roles_ui(main) -> void:
	var world = main._world
	main._clear()
	_select_goal_via_ui(main, ProtoConfig.GoalMode.COLONY)
	_quiet_eco(main)
	world.metabolism_scale = 0.0
	world.medium_stiffness = 0.0
	world.medium_drag = 0.0
	world.nutrient_diffusion = 0.0
	world.vesicles_enabled = true
	world.cell_interactions_enabled = false
	world.reset_vesicles()
	main._refresh_view()
	_check(main._goal_mode_option.item_count == 7 and main._goal_mode_option.get_item_text(5) == "细胞群挑战", "v0.26 Chinese goal selector includes Colony Challenge")
	_check(main._goal_mode_option.selected == ProtoConfig.GoalMode.COLONY and world.goal_mode == ProtoConfig.GoalMode.COLONY, "v0.26 Colony Challenge can be selected in the UI")
	_check(main._goal_status_label.text == "等待播种 · 达标细胞群 0/1", "v0.26 Colony Challenge waiting prompt")
	_check(main._goal_progress.tooltip_text.contains("细胞群挑战"), "v0.26 Colony Challenge tooltip explains the target")

	_spawn_ui_lipid_ring(world, Vector2(520, 400), 6, 24.0, 0.6)
	_run_ui_lipid_ring(world, 180)
	_spawn_ui_lipid_ring(world, Vector2(800, 400), 6, 24.0, 0.6)
	for i in 180:
		world.step()
		if world.vesicles.size() >= 2:
			break
	_check(world.vesicles.size() == 2, "v0.26 UI precondition: two cells close")
	if world.vesicles.size() < 2:
		return
	var c1 = world.vesicles[0]
	var c2 = world.vesicles[1]
	var by_id: Dictionary = world._unit_map()
	for id in c2.members:
		if by_id.has(id):
			by_id[id].pos += Vector2(-120.0, 0.0)
			by_id[id].vel = Vector2.ZERO
	world._sync_vesicle_geometry()
	c1.lineage_id = 55
	c2.lineage_id = 55
	c1.marker = 0
	c2.marker = 0
	c1.cell_colony_id = 0
	c2.cell_colony_id = 0
	world.cell_interactions_enabled = true
	world._update_cell_colonies(0.0)
	world._update_cell_colonies(3.0)
	c1.role = ProtoConfig.CELL_ROLE_ABSORBER
	c2.role = ProtoConfig.CELL_ROLE_MOVER
	world._recount()
	main._refresh_view()
	_check(world.cell_colony_count == 1 and world.cell_colony_qualified_count == 1, "v0.26 UI precondition: a role-diverse clonal colony qualifies")
	_check(main._cell_label.text.contains("细胞群 1"), "v0.26 cell stats label includes colony count")
	_check(main._goal_status_label.text.begins_with("达标细胞群 1/1"), "v0.26 colony challenge progress shows qualified colonies")
	world.goal_timer = ProtoConfig.GOAL_HOLD_TIME - 0.1
	world._update_goal(0.2)
	main._refresh_view()
	_check(world.goal_state == ProtoConfig.Goal.SUCCEEDED and main._goal_status_label.text == "细胞群形成 ✓ · 可继续自由观察", "v0.26 colony challenge reports success in the UI")
	main._inspect_button.button_pressed = true
	main._on_cell_picked(c1.id)
	main._refresh_view()
	await process_frame
	var zh_body: String = main._inspector_body.text
	_check(zh_body.contains("分工角色 吸收者") and zh_body.contains("细胞群 #") and zh_body.contains("群龄"), "v0.26 inspector shows role and colony age in Chinese")
	main._lang_button.pressed.emit()
	main._refresh_view()
	await process_frame
	var en_body: String = main._inspector_body.text
	_check(main._language == "en" and main._goal_mode_option.item_count == 7 and main._goal_mode_option.get_item_text(5) == "Colony Challenge", "v0.26 English goal selector includes Colony Challenge")
	_check(main._goal_status_label.text == "Colony formed ✓ · Continue observing freely", "v0.26 colony challenge success text translates to English")
	_check(main._goal_progress.tooltip_text.contains("Colony Challenge progress"), "v0.26 colony challenge tooltip translates to English")
	_check(main._cell_label.text.contains("Colonies 1"), "v0.26 cell stats label translates colony count to English")
	_check(en_body.contains("Role Absorber") and en_body.contains("Colony #") and en_body.contains("Colony age"), "v0.26 inspector translates role and colony info to English")
	for i in main._goal_mode_option.item_count:
		_check(not _has_cjk(main._goal_mode_option.get_item_text(i)), "v0.26 English colony goal option has no Chinese")
	main._lang_button.pressed.emit()
	main._inspect_button.button_pressed = false
	main._on_cell_picked(0)
	_select_goal_via_ui(main, ProtoConfig.GoalMode.PETRI_DISH)
	main._clear()
	world.cell_interactions_enabled = true
	await process_frame


func _test_v027_cell_lifecycle_ui(main) -> void:
	var world = main._world
	main._clear()
	_select_goal_via_ui(main, ProtoConfig.GoalMode.ECOLOGY)
	_quiet_eco(main)
	world.metabolism_scale = 0.0
	world.medium_stiffness = 0.0
	world.medium_drag = 0.0
	world.nutrient_diffusion = 0.0
	world.vesicles_enabled = true
	world.cell_interactions_enabled = false
	world.reset_vesicles()
	world.cell_lifecycle_enabled = true
	main._lifecycle_button.button_pressed = true
	main._refresh_view()
	_check(main._goal_mode_option.item_count == 7 and main._goal_mode_option.get_item_text(6) == "生态挑战", "v0.27 Chinese goal selector includes Ecology Challenge")
	_check(main._goal_mode_option.selected == ProtoConfig.GoalMode.ECOLOGY and world.goal_mode == ProtoConfig.GoalMode.ECOLOGY, "v0.27 Ecology Challenge can be selected in the UI")
	_check(main._goal_status_label.text == "等待播种 · 生态 0/1 · 分裂 0/1 · 死亡 0/1", "v0.27 Ecology Challenge waiting prompt")
	_check(main._goal_progress.tooltip_text.contains("生态挑战"), "v0.27 Ecology Challenge tooltip explains the target")
	_check(main._random_button.tooltip_text.contains("300"), "v0.27 Ecology Challenge adapts random seeding density")
	_check(main._lifecycle_button.text == "生命周期" and main._lifecycle_button.button_pressed, "v0.27 lifecycle toggle appears in the toolbar")
	_spawn_ui_lipid_ring(world, Vector2(520, 400), 6, 24.0, 0.6)
	_run_ui_lipid_ring(world, 240)
	_check(world.vesicles.size() == 1, "v0.27 UI precondition: cell closes")
	if world.vesicles.size() < 1:
		return
	var cell = world.vesicles[0]
	cell.health = 0.4
	cell.age = 42.0
	cell.energy_pool = cell.energy_capacity * 0.5
	cell.cell_colony_id = 0
	world.cell_interactions_enabled = true
	world._recount()
	main._refresh_view()
	_check(main._cell_label.text.contains("死亡 0") and main._cell_label.text.contains("细胞群 0"), "v0.27 cell stats label includes cumulative deaths")
	main._inspect_button.button_pressed = true
	main._on_cell_picked(cell.id)
	main._refresh_view()
	await process_frame
	var zh_body: String = main._inspector_body.text
	_check(zh_body.contains("健康 40%") and zh_body.contains("寿命 60 s"), "v0.27 inspector shows health and lifespan in Chinese")
	main._lang_button.pressed.emit()
	main._refresh_view()
	await process_frame
	var en_body: String = main._inspector_body.text
	_check(main._language == "en" and main._goal_mode_option.item_count == 7 and main._goal_mode_option.get_item_text(6) == "Ecology Challenge", "v0.27 English goal selector includes Ecology Challenge")
	_check(main._lifecycle_button.text == "Lifecycle", "v0.27 lifecycle toggle translates to English")
	_check(main._goal_progress.tooltip_text.contains("Ecology Challenge progress"), "v0.27 Ecology Challenge tooltip translates to English")
	_check(main._cell_label.text.begins_with("Lumen") and main._cell_label.text.contains("Deaths 0"), "v0.27 cell stats label translates deaths to English")
	_check(en_body.contains("Health 40%") and en_body.contains("Lifespan 60 s"), "v0.27 inspector translates health and lifespan to English")
	for i in main._goal_mode_option.item_count:
		_check(not _has_cjk(main._goal_mode_option.get_item_text(i)), "v0.27 English ecology goal option has no Chinese")
	main._lang_button.pressed.emit()
	main._refresh_view()
	cell.health = 0.001
	world._update_cell_lifecycles(1.0)
	world.cell_deaths = 1
	world.cell_divisions = 1
	world.cell_colony_qualified_count = 1
	world.goal_timer = ProtoConfig.GOAL_HOLD_TIME - 0.1
	world._update_goal(0.2)
	main._refresh_view()
	_check(world.goal_state == ProtoConfig.Goal.SUCCEEDED and main._goal_status_label.text == "生态循环达成 ✓ · 可继续自由观察", "v0.27 Ecology Challenge reports success in the UI")
	_check(main._cell_label.text.contains("死亡 1"), "v0.27 cell stats label updates cumulative deaths")
	main._inspect_button.button_pressed = false
	main._on_cell_picked(0)
	main._lifecycle_button.button_pressed = false
	_select_goal_via_ui(main, ProtoConfig.GoalMode.PETRI_DISH)
	main._clear()
	world.cell_interactions_enabled = true
	world.cell_lifecycle_enabled = true
	await process_frame
