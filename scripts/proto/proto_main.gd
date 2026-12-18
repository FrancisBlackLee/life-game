extends Control
## Proto-Life main scene: builds the UI, owns the simulation world and drives
## it from the frame loop, mouse input and keyboard shortcuts.

const ProtoConfig := preload("res://scripts/proto/proto_config.gd")
const ProtoWorld := preload("res://scripts/proto/proto_world.gd")
const ProtoView := preload("res://scripts/proto/proto_view.gd")

var _world: ProtoWorld
var _view: ProtoView
var _rng := RandomNumberGenerator.new()

var _running: bool = false
var _speed: int = ProtoConfig.DEFAULT_SPEED
var _step_accumulator: float = 0.0
var _brush_kind: int = ProtoConfig.Kind.MOTE
var _notice_timer: float = 0.0

# Toolbar.
var _play_button: Button
var _step_button: Button
var _random_button: Button
var _clear_button: Button
var _total_label: Label
var _state_labels: Array = []
var _time_label: Label
var _kind_buttons: Array = []
var _kind_group: ButtonGroup
var _speed_slider: HSlider
var _speed_value: Label
var _wrap_button: CheckButton
var _params_button: Button

# Rule parameter panel (collapsed by default).
var _params_panel: PanelContainer
var _light_slider: HSlider
var _light_value: Label
var _force_slider: HSlider
var _force_value: Label
var _range_slider: HSlider
var _range_value: Label
var _exchange_slider: HSlider
var _exchange_value: Label
var _metabolism_slider: HSlider
var _metabolism_value: Label

# Goal bar.
var _goal_status_label: Label
var _goal_progress: ProgressBar
var _notice_label: Label


func _ready() -> void:
	get_window().min_size = Vector2i(1080, 700)
	_rng.randomize()
	_world = ProtoWorld.new()
	theme = _build_theme()
	_build_ui()
	_view.set_world(_world)
	_select_kind(ProtoConfig.Kind.MOTE)
	_randomize()


# --- UI construction -------------------------------------------------------

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = ProtoConfig.COLOR_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	column.add_child(_build_toolbar())
	_params_panel = _build_params_panel()
	_params_panel.visible = false
	column.add_child(_params_panel)

	_view = ProtoView.new()
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.custom_minimum_size = Vector2(480, 260)
	column.add_child(_view)
	_view.edited.connect(_on_view_edited)
	_view.limit_reached.connect(_on_limit_reached)

	column.add_child(_build_goal_bar())
	column.add_child(_build_legend_row())

	var hint := Label.new()
	hint.text = "左键播种 · 右键擦除 · 空格 播放/暂停 · N 单步 · R 随机 · C 清空 · 1/2/3 选形态"
	hint.add_theme_color_override("font_color", ProtoConfig.COLOR_DIM)
	hint.add_theme_font_size_override("font_size", 13)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)


func _build_toolbar() -> PanelContainer:
	var panel := PanelContainer.new()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	panel.add_child(rows)

	# Row 1: simulation controls and live statistics.
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	rows.add_child(row1)

	_play_button = _make_button("开始", true)
	_play_button.custom_minimum_size = Vector2(92, 0)
	_play_button.pressed.connect(_toggle_running)
	row1.add_child(_play_button)

	_step_button = _make_button("单步")
	_step_button.tooltip_text = "暂停并推进一个仿真步"
	_step_button.pressed.connect(_step_once)
	row1.add_child(_step_button)

	_random_button = _make_button("随机播种")
	_random_button.tooltip_text = "清空并随机播下 80 个单元，然后暂停"
	_random_button.pressed.connect(_randomize)
	row1.add_child(_random_button)

	_clear_button = _make_button("清空")
	_clear_button.tooltip_text = "清空培养皿并暂停"
	_clear_button.pressed.connect(_clear)
	row1.add_child(_clear_button)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(spacer)

	_total_label = _make_stat_label(88)
	row1.add_child(_total_label)

	for i in ProtoConfig.STATE_COUNT:
		var label := _make_stat_label(78)
		label.add_theme_color_override("font_color", ProtoConfig.STATE_COLORS[i])
		row1.add_child(label)
		_state_labels.append(label)

	_time_label = _make_stat_label(112)
	row1.add_child(_time_label)

	# Row 2: kind selection, speed, wrap and the rule panel toggle.
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	rows.add_child(row2)

	row2.add_child(_make_caption("形态"))
	_kind_group = ButtonGroup.new()
	for i in ProtoConfig.KIND_COUNT:
		var kind_button := _make_button(ProtoConfig.KIND_NAMES[i])
		kind_button.toggle_mode = true
		kind_button.button_group = _kind_group
		kind_button.custom_minimum_size = Vector2(66, 0)
		kind_button.tooltip_text = "选择播种形态（快捷键 %d）" % (i + 1)
		kind_button.pressed.connect(_select_kind.bind(i))
		row2.add_child(kind_button)
		_kind_buttons.append(kind_button)

	row2.add_child(_make_gap(14))
	row2.add_child(_make_caption("速度"))
	_speed_slider = HSlider.new()
	_speed_slider.min_value = ProtoConfig.SPEED_MIN
	_speed_slider.max_value = ProtoConfig.SPEED_MAX
	_speed_slider.step = 1
	_speed_slider.value = ProtoConfig.DEFAULT_SPEED
	_speed_slider.custom_minimum_size = Vector2(150, 24)
	_speed_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speed_slider.focus_mode = Control.FOCUS_NONE
	_speed_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_speed_slider.value_changed.connect(_on_speed_changed)
	row2.add_child(_speed_slider)

	_speed_value = _make_caption("%d 步/秒" % ProtoConfig.DEFAULT_SPEED)
	_speed_value.custom_minimum_size = Vector2(78, 0)
	row2.add_child(_speed_value)

	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(spacer2)

	_wrap_button = CheckButton.new()
	_wrap_button.text = "边界环绕"
	_wrap_button.tooltip_text = "开启后，越过边界的单元从对边绕回（环形培养皿）"
	_wrap_button.focus_mode = Control.FOCUS_NONE
	_wrap_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_wrap_button.toggled.connect(_on_wrap_toggled)
	row2.add_child(_wrap_button)

	_params_button = _make_button("参数面板")
	_params_button.toggle_mode = true
	_params_button.tooltip_text = "展开或收起 5 个作用力与能量参数"
	_params_button.toggled.connect(_on_params_toggled)
	row2.add_child(_params_button)

	return panel


func _build_params_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(ProtoConfig.COLOR_PANEL, ProtoConfig.COLOR_PANEL_BORDER, 1, 10, 14, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)

	var light_col := _make_param_column(row, "光照", ProtoConfig.LIGHT_MIN, ProtoConfig.LIGHT_MAX, 0.01, ProtoConfig.DEFAULT_LIGHT, "%.2f")
	_light_slider = light_col[0]
	_light_value = light_col[1]
	_light_slider.tooltip_text = "环境光照强度：静息/活化时吸光速率乘以该值"
	_light_slider.value_changed.connect(_on_light_changed)

	var force_col := _make_param_column(row, "作用力强度", ProtoConfig.FORCE_STRENGTH_MIN, ProtoConfig.FORCE_STRENGTH_MAX, 1.0, ProtoConfig.DEFAULT_FORCE_STRENGTH, "%.0f")
	_force_slider = force_col[0]
	_force_value = force_col[1]
	_force_slider.tooltip_text = "中程种类作用力的整体倍率"
	_force_slider.value_changed.connect(_on_force_changed)

	var range_col := _make_param_column(row, "作用范围", ProtoConfig.EFFECT_RANGE_MIN, ProtoConfig.EFFECT_RANGE_MAX, 1.0, ProtoConfig.DEFAULT_EFFECT_RANGE, "%.0f px")
	_range_slider = range_col[0]
	_range_value = range_col[1]
	_range_slider.tooltip_text = "中程作用力能触及的最大距离（逻辑像素）"
	_range_slider.value_changed.connect(_on_range_changed)

	var exchange_col := _make_param_column(row, "能量流动速率", ProtoConfig.EXCHANGE_RATE_MIN, ProtoConfig.EXCHANGE_RATE_MAX, 0.1, ProtoConfig.DEFAULT_EXCHANGE_RATE, "%.1f/s")
	_exchange_slider = exchange_col[0]
	_exchange_value = exchange_col[1]
	_exchange_slider.tooltip_text = "接触单元之间按能量占比差流动的速率"
	_exchange_slider.value_changed.connect(_on_exchange_changed)

	var metabolism_col := _make_param_column(row, "代谢倍率", ProtoConfig.METABOLISM_SCALE_MIN, ProtoConfig.METABOLISM_SCALE_MAX, 0.05, ProtoConfig.DEFAULT_METABOLISM_SCALE, "%.2f×")
	_metabolism_slider = metabolism_col[0]
	_metabolism_value = metabolism_col[1]
	_metabolism_slider.tooltip_text = "统一缩放吸光、代谢与泄漏速率"
	_metabolism_slider.value_changed.connect(_on_metabolism_changed)

	return panel


func _make_param_column(parent: HBoxContainer, title: String, min_value: float, max_value: float, step: float, value: float, fmt: String) -> Array:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	box.add_child(head)
	var name_label := _make_caption(title)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var value_label := _make_caption(fmt % value)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(value_label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(140, 22)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	box.add_child(slider)
	parent.add_child(box)
	return [slider, value_label]


func _build_goal_bar() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(ProtoConfig.COLOR_PANEL, ProtoConfig.COLOR_PANEL_BORDER, 1, 10, 14, 7))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)

	var caption := _make_caption("培养皿挑战")
	caption.add_theme_color_override("font_color", ProtoConfig.COLOR_TEXT)
	row.add_child(caption)

	_goal_status_label = _make_caption("")
	_goal_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal_status_label.clip_text = true
	row.add_child(_goal_status_label)

	_goal_progress = ProgressBar.new()
	_goal_progress.min_value = 0.0
	_goal_progress.max_value = ProtoConfig.GOAL_HOLD_TIME
	_goal_progress.step = 0.01
	_goal_progress.value = 0.0
	_goal_progress.show_percentage = false
	_goal_progress.custom_minimum_size = Vector2(170, 10)
	_goal_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_goal_progress.focus_mode = Control.FOCUS_NONE
	_goal_progress.tooltip_text = "维持群落稳定的进度（需要 20 个活跃单元并保持 5 秒）"
	row.add_child(_goal_progress)

	_notice_label = Label.new()
	_notice_label.text = ""
	_notice_label.add_theme_color_override("font_color", ProtoConfig.COLOR_WARN)
	_notice_label.add_theme_font_size_override("font_size", 13)
	_notice_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_notice_label)

	return panel


func _build_legend_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)

	var shape := _make_caption("形态  球粒 · 圆   杆体 · 胶囊   片体 · 方形")
	shape.add_theme_font_size_override("font_size", 13)
	row.add_child(shape)

	var sep := _make_caption("|")
	sep.add_theme_color_override("font_color", ProtoConfig.COLOR_PANEL_BORDER)
	row.add_child(sep)

	var states_caption := _make_caption("状态")
	states_caption.add_theme_font_size_override("font_size", 13)
	row.add_child(states_caption)
	for i in ProtoConfig.STATE_COUNT:
		var label := _make_caption(ProtoConfig.STATE_NAMES[i])
		label.add_theme_color_override("font_color", ProtoConfig.STATE_COLORS[i])
		label.add_theme_font_size_override("font_size", 13)
		row.add_child(label)
	return row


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


func _make_caption(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", ProtoConfig.COLOR_MUTED)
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

	t.set_stylebox("panel", "PanelContainer", _box(ProtoConfig.COLOR_PANEL, ProtoConfig.COLOR_PANEL_BORDER, 1, 12, 14, 12))

	t.set_stylebox("normal", "Button", _box(Color("1b3040"), Color("2d4d62"), 1, 6, 12, 7))
	t.set_stylebox("hover", "Button", _box(Color("23405a"), Color("3f6a84"), 1, 6, 12, 7))
	t.set_stylebox("pressed", "Button", _box(Color("173b45"), Color("3fbf9f"), 1, 6, 12, 7))
	t.set_stylebox("disabled", "Button", _box(Color("16242e"), Color("223642"), 1, 6, 12, 7))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), ProtoConfig.COLOR_ACCENT, 2, 7, 0, 0))
	t.set_color("font_color", "Button", ProtoConfig.COLOR_TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", ProtoConfig.COLOR_ACCENT)
	t.set_color("font_focus_color", "Button", ProtoConfig.COLOR_TEXT)
	t.set_color("font_hover_pressed_color", "Button", ProtoConfig.COLOR_ACCENT)
	t.set_color("font_disabled_color", "Button", ProtoConfig.COLOR_DIM)

	t.set_stylebox("normal", "LineEdit", _box(Color("0d1a24"), Color("2a4558"), 1, 6, 8, 5))
	t.set_stylebox("focus", "LineEdit", _box(Color("0d1a24"), ProtoConfig.COLOR_ACCENT, 1, 6, 8, 5))
	t.set_stylebox("read_only", "LineEdit", _box(Color("14232e"), Color("223642"), 1, 6, 8, 5))
	t.set_color("font_color", "LineEdit", ProtoConfig.COLOR_TEXT)
	t.set_color("font_selected_color", "LineEdit", Color("04211b"))
	t.set_color("selection_color", "LineEdit", ProtoConfig.COLOR_ACCENT)
	t.set_color("caret_color", "LineEdit", ProtoConfig.COLOR_ACCENT)
	t.set_color("font_placeholder_color", "LineEdit", ProtoConfig.COLOR_DIM)

	t.set_stylebox("slider", "HSlider", _box(Color("1c3344"), Color("1c3344"), 0, 3, 0, 3))
	t.set_stylebox("grabber_area", "HSlider", _box(Color("3fbf9f"), Color("3fbf9f"), 0, 3, 0, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(Color("5fe0b0"), Color("5fe0b0"), 0, 3, 0, 3))
	t.set_color("font_color", "CheckButton", ProtoConfig.COLOR_MUTED)
	t.set_color("font_hover_color", "CheckButton", ProtoConfig.COLOR_TEXT)
	t.set_color("font_pressed_color", "CheckButton", ProtoConfig.COLOR_TEXT)
	t.set_color("font_hover_pressed_color", "CheckButton", ProtoConfig.COLOR_TEXT)
	t.set_color("font_focus_color", "CheckButton", ProtoConfig.COLOR_TEXT)

	t.set_stylebox("background", "ProgressBar", _box(Color("0d1a24"), Color("22394a"), 1, 4, 0, 0))
	t.set_stylebox("fill", "ProgressBar", _box(ProtoConfig.COLOR_ACCENT, ProtoConfig.COLOR_ACCENT, 0, 4, 0, 0))

	t.set_stylebox("panel", "TooltipPanel", _box(Color("0d1a24"), Color("3a5c72"), 1, 6, 8, 6))
	t.set_color("font_color", "TooltipLabel", ProtoConfig.COLOR_TEXT)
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
	_world.step()
	_refresh_view()


func _randomize() -> void:
	_set_running(false)
	_world.seed_random(_rng.randi())
	_clear_notice()
	_refresh_view()


func _clear() -> void:
	_set_running(false)
	_world.clear()
	_clear_notice()
	_refresh_view()


func _select_kind(kind: int) -> void:
	_brush_kind = clampi(kind, 0, ProtoConfig.KIND_COUNT - 1)
	_view.set_brush_kind(_brush_kind)
	for i in _kind_buttons.size():
		var button: Button = _kind_buttons[i]
		button.set_pressed_no_signal(i == _brush_kind)


func _refresh_view() -> void:
	_view.refresh()
	_update_stats()


func _update_stats() -> void:
	_total_label.text = "单元  %d" % _world.unit_count()
	for i in ProtoConfig.STATE_COUNT:
		var label: Label = _state_labels[i]
		label.text = "%s  %d" % [ProtoConfig.STATE_NAMES[i], _world.state_counts[i]]
	_time_label.text = "时间  %.1f s" % _world.time
	_update_goal_display()


func _update_goal_display() -> void:
	var needed: int = ProtoConfig.GOAL_ACTIVE_NEEDED
	var hold: float = ProtoConfig.GOAL_HOLD_TIME
	var dormant: float = ProtoConfig.GOAL_DORMANT_TIME
	var color := ProtoConfig.COLOR_MUTED
	var text := ""
	var progress := 0.0
	match _world.goal_state:
		ProtoConfig.Goal.IN_PROGRESS:
			progress = _world.goal_timer
			if _world.unit_count() == 0:
				text = "等待播种 · 活跃 0/%d" % needed
				color = ProtoConfig.COLOR_DIM
			elif _world.active_count == 0 and _world.dormant_timer > 0.0:
				text = "活跃 0/%d · 休眠倒计时 %.1f/%.1f s" % [needed, _world.dormant_timer, dormant]
				color = ProtoConfig.COLOR_WARN
			else:
				text = "活跃 %d/%d · 连续维持 %.1f/%.1f s" % [_world.active_count, needed, _world.goal_timer, hold]
		ProtoConfig.Goal.SUCCEEDED:
			text = "群落稳定 ✓ · 可继续自由观察"
			color = ProtoConfig.COLOR_GOOD
			progress = hold
		ProtoConfig.Goal.EXTINCT:
			text = "失败：单元灭绝 · 按「随机播种」重来"
			color = ProtoConfig.COLOR_BAD
		ProtoConfig.Goal.DORMANT:
			text = "失败：系统休眠（连续 %.0f 秒无活跃单元）· 按「随机播种」重来" % dormant
			color = ProtoConfig.COLOR_BAD
	_goal_status_label.text = text
	_goal_status_label.add_theme_color_override("font_color", color)
	_goal_progress.value = progress


func _show_notice(text: String) -> void:
	_notice_label.text = text
	_notice_timer = 2.5


func _clear_notice() -> void:
	_notice_label.text = ""
	_notice_timer = 0.0


# --- Signal handlers -------------------------------------------------------

func _on_view_edited() -> void:
	_update_stats()


func _on_limit_reached() -> void:
	_show_notice("已达单元上限 %d，无法继续播种" % ProtoConfig.MAX_UNITS)


func _on_speed_changed(value: float) -> void:
	_speed = clampi(int(round(value)), ProtoConfig.SPEED_MIN, ProtoConfig.SPEED_MAX)
	_speed_value.text = "%d 步/秒" % _speed


func _on_wrap_toggled(enabled: bool) -> void:
	_world.set_wrap(enabled)


func _on_params_toggled(pressed: bool) -> void:
	_params_panel.visible = pressed


func _on_light_changed(value: float) -> void:
	_world.light = value
	_light_value.text = "%.2f" % value


func _on_force_changed(value: float) -> void:
	_world.force_strength = value
	_force_value.text = "%.0f" % value


func _on_range_changed(value: float) -> void:
	_world.effect_range = value
	_range_value.text = "%.0f px" % value


func _on_exchange_changed(value: float) -> void:
	_world.exchange_rate = value
	_exchange_value.text = "%.1f/s" % value


func _on_metabolism_changed(value: float) -> void:
	_world.metabolism_scale = value
	_metabolism_value.text = "%.2f×" % value


# --- Frame loop and shortcuts ----------------------------------------------

func _process(delta: float) -> void:
	if _notice_timer > 0.0:
		_notice_timer -= delta
		if _notice_timer <= 0.0:
			_clear_notice()
	if not _running:
		return
	_step_accumulator += delta * _speed
	var steps := 0
	while _step_accumulator >= 1.0 and steps < ProtoConfig.MAX_STEPS_PER_FRAME:
		_step_accumulator -= 1.0
		_world.step()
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
		KEY_1, KEY_KP_1:
			_select_kind(ProtoConfig.Kind.MOTE)
		KEY_2, KEY_KP_2:
			_select_kind(ProtoConfig.Kind.ROD)
		KEY_3, KEY_KP_3:
			_select_kind(ProtoConfig.Kind.PLATE)
		_:
			return
	get_viewport().set_input_as_handled()
