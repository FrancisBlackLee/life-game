extends Control
## Main scene: builds the UI, owns the LifeGrid and drives the simulation.

const LifeGrid := preload("res://scripts/life_grid.gd")
const BoardView := preload("res://scripts/board_view.gd")

const DEFAULT_WIDTH := 48
const DEFAULT_HEIGHT := 32
const DEFAULT_SPEED := 8
const MIN_SPEED := 1
const MAX_SPEED := 60
## Upper bound on generations simulated per rendered frame, so a slow frame
## never snowballs into an endless catch-up loop.
const MAX_STEPS_PER_FRAME := 4

const COLOR_BG := Color("0b141c")
const COLOR_PANEL := Color("12222e")
const COLOR_PANEL_BORDER := Color("22394a")
const COLOR_MUTED := Color("86a6b8")
const COLOR_DIM := Color("5f7f91")
const COLOR_ACCENT := Color("5fe0b0")
const COLOR_TEXT := Color("e6f1f5")

# Small starting "garden" so the first launch is not an empty board. Each
# pattern is only placed where it fits, so tiny grids simply stay empty.
const DEMO_PATTERNS := [
	{"origin": Vector2i(2, 2), "cells": [".#.", "..#", "###"]}, # glider
	{
		"origin": Vector2i(9, 2),
		"cells": [".##", "##.", ".#."],
	}, # R-pentomino
	{
		"origin": Vector2i(17, 4),
		"cells": [
			"..###...###..",
			".............",
			"#....#.#....#",
			"#....#.#....#",
			"#....#.#....#",
			"..###...###..",
			".............",
			"..###...###..",
			"#....#.#....#",
			"#....#.#....#",
			"#....#.#....#",
			".............",
			"..###...###..",
		],
	}, # pulsar
]

var _grid: LifeGrid
var _board: BoardView
var _rng := RandomNumberGenerator.new()

var _running: bool = false
var _speed: int = DEFAULT_SPEED
var _step_accumulator: float = 0.0

var _play_button: Button
var _width_spin: SpinBox
var _height_spin: SpinBox
var _speed_slider: HSlider
var _speed_value: Label
var _wrap_button: CheckButton
var _generation_label: Label
var _population_label: Label
var _size_label: Label


func _ready() -> void:
	get_window().min_size = Vector2i(960, 640)
	_rng.randomize()
	_grid = LifeGrid.new(DEFAULT_WIDTH, DEFAULT_HEIGHT)
	_seed_demo()
	theme = _build_theme()
	_build_ui()
	_board.set_grid(_grid)
	_update_stats()


func _seed_demo() -> void:
	for entry in DEMO_PATTERNS:
		var origin: Vector2i = entry["origin"]
		var cells: Array = entry["cells"]
		_grid.place_pattern(cells, origin.x, origin.y)


# --- UI construction -------------------------------------------------------

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = COLOR_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	column.add_child(_build_toolbar())

	_board = BoardView.new()
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.custom_minimum_size = Vector2(400, 240)
	column.add_child(_board)
	_board.edited.connect(_on_board_edited)

	var hint := Label.new()
	hint.text = "左键点击或拖动绘制 · 右键擦除 · 空格 播放/暂停 · N 单步 · R 随机 · C 清空"
	hint.add_theme_color_override("font_color", COLOR_DIM)
	hint.add_theme_font_size_override("font_size", 13)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)


func _build_toolbar() -> PanelContainer:
	var panel := PanelContainer.new()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)

	# Row 1: simulation controls on the left, live statistics on the right.
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	rows.add_child(row1)

	_play_button = _make_button("开始", true)
	_play_button.custom_minimum_size = Vector2(92, 0)
	_play_button.pressed.connect(_toggle_running)
	row1.add_child(_play_button)

	var step_button := _make_button("单步")
	step_button.pressed.connect(_step_once)
	row1.add_child(step_button)

	var random_button := _make_button("随机")
	random_button.tooltip_text = "随机生成一局并暂停"
	random_button.pressed.connect(_randomize)
	row1.add_child(random_button)

	var clear_button := _make_button("清空")
	clear_button.pressed.connect(_clear)
	row1.add_child(clear_button)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(spacer)

	_generation_label = _make_stat_label(104)
	row1.add_child(_generation_label)
	_population_label = _make_stat_label(104)
	row1.add_child(_population_label)
	_size_label = _make_stat_label(140)
	row1.add_child(_size_label)

	# Row 2: grid dimensions, speed and boundary behaviour.
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	rows.add_child(row2)

	row2.add_child(_make_caption("列数"))
	_width_spin = _make_spin(LifeGrid.MIN_SIZE, LifeGrid.MAX_SIZE, _grid.width)
	_width_spin.value_changed.connect(_on_width_changed)
	row2.add_child(_width_spin)

	row2.add_child(_make_gap(8))
	row2.add_child(_make_caption("行数"))
	_height_spin = _make_spin(LifeGrid.MIN_SIZE, LifeGrid.MAX_SIZE, _grid.height)
	_height_spin.value_changed.connect(_on_height_changed)
	row2.add_child(_height_spin)

	row2.add_child(_make_gap(14))
	row2.add_child(_make_caption("速度"))
	_speed_slider = HSlider.new()
	_speed_slider.min_value = MIN_SPEED
	_speed_slider.max_value = MAX_SPEED
	_speed_slider.step = 1
	_speed_slider.value = DEFAULT_SPEED
	_speed_slider.custom_minimum_size = Vector2(150, 24)
	_speed_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speed_slider.focus_mode = Control.FOCUS_NONE
	_speed_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_speed_slider.value_changed.connect(_on_speed_changed)
	row2.add_child(_speed_slider)

	_speed_value = _make_caption("%d 代/秒" % DEFAULT_SPEED)
	_speed_value.custom_minimum_size = Vector2(72, 0)
	row2.add_child(_speed_value)

	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(spacer2)

	_wrap_button = CheckButton.new()
	_wrap_button.text = "边界环绕"
	_wrap_button.tooltip_text = "开启后，越过边界的细胞从对边绕回（环形网格）"
	_wrap_button.focus_mode = Control.FOCUS_NONE
	_wrap_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_wrap_button.toggled.connect(_on_wrap_toggled)
	row2.add_child(_wrap_button)

	return panel


func _make_button(text: String, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(64, 0)
	if primary:
		button.add_theme_stylebox_override("normal", _box(Color("3fbf9f"), Color("3fbf9f"), 1, 6, 12, 7))
		button.add_theme_stylebox_override("hover", _box(Color("59d8b5"), Color("7fe9cb"), 1, 6, 12, 7))
		button.add_theme_stylebox_override("pressed", _box(Color("2da287"), Color("2da287"), 1, 6, 12, 7))
		button.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), Color("b8ffe8"), 2, 7, 0, 0))
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(key, Color("04211b"))
		button.add_theme_font_size_override("font_size", 16)
	return button


func _make_spin(min_value: int, max_value: int, value: int) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = min_value
	spin.max_value = max_value
	spin.step = 1
	spin.rounded = true
	spin.value = value
	spin.allow_greater = false
	spin.allow_lesser = false
	spin.select_all_on_focus = true
	spin.alignment = HORIZONTAL_ALIGNMENT_CENTER
	spin.custom_minimum_size = Vector2(92, 0)
	spin.mouse_default_cursor_shape = Control.CURSOR_IBEAM
	return spin


func _make_caption(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", COLOR_MUTED)
	label.add_theme_font_size_override("font_size", 14)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


func _make_stat_label(min_width: int) -> Label:
	var label := _make_caption("")
	label.custom_minimum_size = Vector2(min_width, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return label


func _make_gap(width: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(width, 0)
	return gap


# --- Theme -----------------------------------------------------------------

func _box(bg: Color, border: Color, border_width: int, radius: int, margin_h: float, margin_v: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	return sb


func _build_theme() -> Theme:
	var t := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC",
		"Noto Sans CJK SC", "Segoe UI", "sans-serif",
	])
	font.allow_system_fallback = true
	t.default_font = font
	t.default_font_size = 15

	t.set_stylebox("panel", "PanelContainer", _box(COLOR_PANEL, COLOR_PANEL_BORDER, 1, 12, 14, 12))

	# Buttons.
	t.set_stylebox("normal", "Button", _box(Color("1b3040"), Color("2d4d62"), 1, 6, 12, 7))
	t.set_stylebox("hover", "Button", _box(Color("23405a"), Color("3f6a84"), 1, 6, 12, 7))
	t.set_stylebox("pressed", "Button", _box(Color("173b45"), Color("3fbf9f"), 1, 6, 12, 7))
	t.set_stylebox("disabled", "Button", _box(Color("16242e"), Color("223642"), 1, 6, 12, 7))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), COLOR_ACCENT, 2, 7, 0, 0))
	t.set_color("font_color", "Button", COLOR_TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", COLOR_ACCENT)
	t.set_color("font_focus_color", "Button", COLOR_TEXT)
	t.set_color("font_hover_pressed_color", "Button", COLOR_ACCENT)
	t.set_color("font_disabled_color", "Button", COLOR_DIM)

	# Text fields (SpinBox uses LineEdit internally).
	t.set_stylebox("normal", "LineEdit", _box(Color("0d1a24"), Color("2a4558"), 1, 6, 8, 5))
	t.set_stylebox("focus", "LineEdit", _box(Color("0d1a24"), COLOR_ACCENT, 1, 6, 8, 5))
	t.set_stylebox("read_only", "LineEdit", _box(Color("14232e"), Color("223642"), 1, 6, 8, 5))
	t.set_color("font_color", "LineEdit", COLOR_TEXT)
	t.set_color("font_selected_color", "LineEdit", Color("04211b"))
	t.set_color("selection_color", "LineEdit", COLOR_ACCENT)
	t.set_color("caret_color", "LineEdit", COLOR_ACCENT)
	t.set_color("font_placeholder_color", "LineEdit", COLOR_DIM)

	# Slider track.
	t.set_stylebox("slider", "HSlider", _box(Color("1c3344"), Color("1c3344"), 0, 3, 0, 3))
	t.set_stylebox("grabber_area", "HSlider", _box(Color("3fbf9f"), Color("3fbf9f"), 0, 3, 0, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(Color("5fe0b0"), Color("5fe0b0"), 0, 3, 0, 3))
	t.set_color("font_color", "CheckButton", COLOR_MUTED)
	t.set_color("font_hover_color", "CheckButton", COLOR_TEXT)
	t.set_color("font_pressed_color", "CheckButton", COLOR_TEXT)
	t.set_color("font_hover_pressed_color", "CheckButton", COLOR_TEXT)
	t.set_color("font_focus_color", "CheckButton", COLOR_TEXT)

	t.set_stylebox("panel", "TooltipPanel", _box(Color("0d1a24"), Color("3a5c72"), 1, 6, 8, 6))
	t.set_color("font_color", "TooltipLabel", COLOR_TEXT)
	return t


# --- Actions ---------------------------------------------------------------

func _set_running(running: bool) -> void:
	_running = running
	_step_accumulator = 0.0
	_play_button.text = "暂停" if running else "开始"


func _toggle_running() -> void:
	_set_running(not _running)


func _step_once() -> void:
	_set_running(false)
	_grid.step()
	_refresh_view()


func _randomize() -> void:
	_set_running(false)
	_grid.randomize(_rng)
	_refresh_view()


func _clear() -> void:
	_set_running(false)
	_grid.clear()
	_refresh_view()


func _resize_grid(new_width: int, new_height: int) -> void:
	_grid.resize(new_width, new_height, true)
	_step_accumulator = 0.0
	_refresh_view()


func _refresh_view() -> void:
	_board.refresh()
	_update_stats()


func _update_stats() -> void:
	_generation_label.text = "代数  %d" % _grid.generation
	_population_label.text = "存活  %d" % _grid.population
	_size_label.text = "网格  %d × %d" % [_grid.width, _grid.height]
	_wrap_button.set_pressed_no_signal(_grid.wrap)


# --- Signal handlers -------------------------------------------------------

func _on_board_edited() -> void:
	_refresh_view()


func _on_width_changed(value: float) -> void:
	_resize_grid(int(round(value)), _grid.height)


func _on_height_changed(value: float) -> void:
	_resize_grid(_grid.width, int(round(value)))


func _on_speed_changed(value: float) -> void:
	_speed = int(round(value))
	_speed_value.text = "%d 代/秒" % _speed


func _on_wrap_toggled(enabled: bool) -> void:
	_grid.set_wrap(enabled)
	_step_accumulator = 0.0
	_update_stats()


# --- Frame loop and shortcuts ----------------------------------------------

func _process(delta: float) -> void:
	if not _running or _grid.population == 0:
		return
	_step_accumulator += delta * _speed
	var steps := 0
	while _step_accumulator >= 1.0 and steps < MAX_STEPS_PER_FRAME:
		_step_accumulator -= 1.0
		_grid.step()
		steps += 1
	if _step_accumulator >= 1.0:
		_step_accumulator = 0.0
	if steps > 0:
		_refresh_view()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	match key.keycode:
		KEY_SPACE:
			_toggle_running()
		KEY_N:
			_step_once()
		KEY_R:
			_randomize()
		KEY_C:
			_clear()
		_:
			return
	get_viewport().set_input_as_handled()
