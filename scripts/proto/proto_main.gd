extends Control
## Proto-Life main scene: builds the UI, owns the simulation world and drives
## it from the frame loop, mouse input and keyboard shortcuts.

const ProtoConfig := preload("res://scripts/proto/proto_config.gd")
const ProtoWorld := preload("res://scripts/proto/proto_world.gd")
const ProtoView := preload("res://scripts/proto/proto_view.gd")
const ProtoI18n := preload("res://scripts/proto/proto_i18n.gd")

var _world: ProtoWorld
var _view: ProtoView
var _rng := RandomNumberGenerator.new()

var _running: bool = false
var _speed: int = ProtoConfig.DEFAULT_SPEED
var _step_accumulator: float = 0.0
var _brush_kind: int = ProtoConfig.Kind.MOTE
var _tool: int = ProtoConfig.Tool.SEED
var _notice_timer: float = 0.0
var _notice_key: String = ""
var _notice_args: Array = []
var _language: String = ProtoI18n.DEFAULT_LANGUAGE

# Toolbar.
var _toolbar_panel: PanelContainer
var _play_button: Button
var _step_button: Button
var _random_button: Button
var _clear_button: Button
var _lang_button: Button
var _total_label: Label
var _state_labels: Array = []
var _time_label: Label
var _kind_buttons: Array = []
var _kind_group: ButtonGroup
var _tool_buttons: Array = []
var _tool_group: ButtonGroup
var _speed_slider: HSlider
var _speed_value: Label
var _show_nutrient_button: CheckButton
var _show_medium_button: CheckButton
var _show_signal_button: CheckButton
var _wrap_button: CheckButton
var _params_button: Button
var _evolution_button: Button
var _nutrient_label: Label
var _membrane_label: Label
var _cell_label: Label
var _signal_label: Label
var _inspect_button: Button
var _lifecycle_button: Button
var _inspect_mode: bool = false
var _selected_cell_id: int = 0
var _max_generation_label: Label
var _native_label: Label
var _lineage_label: Label
var _legend_row: HFlowContainer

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
var _nutrient_regrow_slider: HSlider
var _nutrient_regrow_value: Label
var _nutrient_use_slider: HSlider
var _nutrient_use_value: Label
var _medium_drag_slider: HSlider
var _medium_drag_value: Label
var _medium_stiffness_slider: HSlider
var _medium_stiffness_value: Label
var _nutrient_diffusion_slider: HSlider
var _nutrient_diffusion_value: Label
var _membrane_permeability_slider: HSlider
var _membrane_permeability_value: Label
var _taxis_strength_slider: HSlider
var _taxis_strength_value: Label
var _signal_diffusion_slider: HSlider
var _signal_diffusion_value: Label
var _signal_decay_slider: HSlider
var _signal_decay_value: Label
var _signal_sensitivity_slider: HSlider
var _signal_sensitivity_value: Label

# Evolution statistics panel (collapsed by default).
var _evolution_panel: PanelContainer
var _evolution_history_label: Label
var _evolution_genes_label: Label
var _evolution_dominant_label: Label
var _evolution_molecules_label: Label

# Cell inspector overlay (child of the dish view).
var _inspector_panel: PanelContainer
var _inspector_title: Label
var _inspector_body: Label

# Goal bar.
var _goal_bar_panel: PanelContainer
var _goal_mode_option: OptionButton
var _division_preset_button: Button
var _goal_status_label: Label
var _goal_progress: ProgressBar
var _notice_label: Label


func _ready() -> void:
	get_window().min_size = Vector2i(1080, 700)
	_rng.randomize()
	_world = ProtoWorld.new()
	theme = _build_theme()
	_build_ui()
	_register_translations()
	_apply_language()
	_view.set_world(_world)
	_view.set_show_nutrient(_show_nutrient_button.button_pressed)
	_view.set_show_medium(_show_medium_button.button_pressed)
	_view.set_show_signal(_show_signal_button.button_pressed)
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

	_evolution_panel = _build_evolution_panel()
	_evolution_panel.visible = false
	column.add_child(_evolution_panel)

	# Canvas area: the dish takes all remaining width; the rule panel docks on
	# the right and narrows the dish horizontally while it is open.
	var stage := HBoxContainer.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.add_theme_constant_override("separation", 10)
	column.add_child(stage)

	_view = ProtoView.new()
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.custom_minimum_size = Vector2(480, 260)
	stage.add_child(_view)
	_view.edited.connect(_on_view_edited)
	_view.limit_reached.connect(_on_limit_reached)
	_view.cell_picked.connect(_on_cell_picked)
	_inspector_panel = _build_inspector_panel()
	_view.add_child(_inspector_panel)

	_params_panel = _build_params_panel()
	_params_panel.visible = false
	_params_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	stage.add_child(_params_panel)

	_goal_bar_panel = _build_goal_bar()
	column.add_child(_goal_bar_panel)
	column.add_child(_build_legend_row())

	var hint := Label.new()
	hint.text = "左键 播种/施肥/除养/投喂 · 右键 擦除 · 空格 播放/暂停 · N 单步 · R 随机 · C 清空 · 1/2/3/4/5/6 选形态 · Q 施肥 · E 除养 · F 投喂"
	hint.add_theme_color_override("font_color", ProtoConfig.COLOR_DIM)
	hint.add_theme_font_size_override("font_size", 13)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)


func _build_toolbar() -> PanelContainer:
	var panel := PanelContainer.new()
	_toolbar_panel = panel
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
	_random_button.set_meta("tr_skip_tip", true)
	_random_button.pressed.connect(_randomize)
	row1.add_child(_random_button)

	_clear_button = _make_button("清空")
	_clear_button.tooltip_text = "清空培养皿并暂停"
	_clear_button.pressed.connect(_clear)
	row1.add_child(_clear_button)

	# Statistics flow to the right of the controls; it wraps onto a second
	# line at narrow window widths instead of overflowing the toolbar.
	var stats_flow := HFlowContainer.new()
	stats_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_flow.alignment = FlowContainer.ALIGNMENT_END
	stats_flow.add_theme_constant_override("h_separation", 8)
	stats_flow.add_theme_constant_override("v_separation", 4)
	row1.add_child(stats_flow)

	_total_label = _make_stat_label(80)
	stats_flow.add_child(_total_label)

	for i in ProtoConfig.STATE_COUNT:
		var label := _make_stat_label(68)
		label.add_theme_color_override("font_color", ProtoConfig.STATE_COLORS[i])
		stats_flow.add_child(label)
		_state_labels.append(label)

	_time_label = _make_stat_label(106)
	stats_flow.add_child(_time_label)

	_nutrient_label = _make_stat_label(84)
	_nutrient_label.add_theme_color_override("font_color", ProtoConfig.COLOR_BRUSH_FERTILIZE)
	stats_flow.add_child(_nutrient_label)

	_native_label = _make_stat_label(120)
	_native_label.tooltip_text = "当前模拟内核：ProtoNative C++ GDExtension 或 GDScript 回退"
	stats_flow.add_child(_native_label)

	_max_generation_label = _make_stat_label(80)
	_max_generation_label.add_theme_color_override("font_color", ProtoConfig.COLOR_ACCENT)
	_max_generation_label.tooltip_text = "当前存活单元中的最高世代"
	stats_flow.add_child(_max_generation_label)

	_lineage_label = _make_stat_label(80)
	_lineage_label.add_theme_color_override("font_color", ProtoConfig.COLOR_TEXT)
	_lineage_label.tooltip_text = "当前存活的不同谱系数量"
	stats_flow.add_child(_lineage_label)

	_membrane_label = _make_stat_label(176)
	_membrane_label.add_theme_color_override("font_color", ProtoConfig.COLOR_MEMBRANE)
	_membrane_label.tooltip_text = "被细胞膜完全围住的封闭区室数量、处于区室内的存活单元数量，以及由膜粒环闭合形成的可移动细胞数量"
	stats_flow.add_child(_membrane_label)

	_cell_label = _make_stat_label(176)
	_cell_label.add_theme_color_override("font_color", ProtoConfig.COLOR_ACCENT)
	_cell_label.tooltip_text = "细胞内腔中的非膜粒单元总数、全部细胞共享能量池的总储量、达标细胞数量、累计细胞分裂次数、细胞群数量与累计细胞死亡数"
	stats_flow.add_child(_cell_label)

	_signal_label = _make_stat_label(112)
	_signal_label.add_theme_color_override("font_color", ProtoConfig.COLOR_SIGNAL_HIGH)
	_signal_label.tooltip_text = "培养皿平均信息素浓度，以及处于群体感应阈值以上的存活单元数量"
	stats_flow.add_child(_signal_label)

	# Row 2 (wrapping flow): kinds, tools, speed, nutrient overlay, wrap and
	# the rule panel toggle. The flow container wraps gracefully at 1080 width.
	var row2 := HFlowContainer.new()
	row2.add_theme_constant_override("h_separation", 8)
	row2.add_theme_constant_override("v_separation", 8)
	rows.add_child(row2)

	row2.add_child(_make_caption("形态"))
	_kind_group = ButtonGroup.new()
	var kind_tips: Array = [
		"球粒（中性基线）：轻重均衡，吸光/代谢/耗养取默认值；与球粒、杆体、孢子强吸引，与片体弱吸引，与晶粒仅短程排斥；受介质阻力与压力影响。快捷键 %d",
		"杆体（追光者）：吸光 +15%%、耗养 -10%%，偏好高养分格（吸光随养分^1.15）；与球粒、孢子强吸引，与片体中等吸引，与晶粒仅短程排斥；受介质阻力与压力影响。快捷键 %d",
		"片体（储能箱）：移动慢、代谢低、耐贫养、死亡归还 +30%%；与同形态强吸引，与晶粒/杆体等中等或弱吸引，与孢子弱吸引；受介质阻力与压力影响。快捷键 %d",
		"孢子（速生者）：移动快、吸光强、代谢高、寿命短、繁殖冷却短；与杆体/球粒强吸引，与同形态较强吸引，与片体弱吸引，与晶粒仅短程排斥；受介质阻力与压力影响。快捷键 %d",
		"晶粒（回收者）：移动最慢、代谢低、寿命长、死亡归还 +50%%；与同形态、片体吸引，与球粒、杆体、孢子仅短程排斥；受介质阻力与压力影响。快捷键 %d",
		"膜粒（成膜者）：受介质阻力与压力影响，与其他膜粒吸引并连接成开放膜链；稳定围成环后会闭合成可移动细胞，膜可吸收新膜粒长大，其他单元可穿过膜进出；同标记相邻细胞融合，异标记大细胞可吞噬小细胞；同谱系子细胞黏附成细胞群并分化出吸收/运动/防御分工。快捷键 %d",
	]
	for i in ProtoConfig.KIND_COUNT:
		var kind_button := _make_button(ProtoConfig.KIND_NAMES[i])
		kind_button.toggle_mode = true
		kind_button.button_group = _kind_group
		kind_button.custom_minimum_size = Vector2(58, 0)
		kind_button.set_meta("tr_skip_tip", true)
		kind_button.tooltip_text = kind_tips[i] % (i + 1)
		kind_button.pressed.connect(_select_kind.bind(i))
		row2.add_child(kind_button)
		_kind_buttons.append(kind_button)

	row2.add_child(_make_gap(6))

	row2.add_child(_make_caption("工具"))
	_tool_group = ButtonGroup.new()
	var tool_tips: Array = [
		"向光标位置播种当前形态（左键拖动连续播种）",
		"左键拖动增加养分：半径 %.0f px 内每格 +%.2f" % [ProtoConfig.NUTRIENT_BRUSH_RADIUS, ProtoConfig.NUTRIENT_BRUSH_AMOUNT],
		"左键拖动消耗养分：半径 %.0f px 内每格 -%.2f" % [ProtoConfig.NUTRIENT_BRUSH_RADIUS, ProtoConfig.NUTRIENT_BRUSH_AMOUNT],
		"左键拖动投放复杂分子：半径 %.0f px 内每格 +%.2f，组成跟随当前形态" % [ProtoConfig.COMPLEX_BRUSH_RADIUS, ProtoConfig.COMPLEX_BRUSH_AMOUNT],
	]
	for i in ProtoConfig.TOOL_NAMES.size():
		var tool_button := _make_button(ProtoConfig.TOOL_NAMES[i])
		tool_button.toggle_mode = true
		tool_button.button_group = _tool_group
		tool_button.custom_minimum_size = Vector2(58, 0)
		tool_button.set_meta("tr_skip_tip", true)
		tool_button.tooltip_text = tool_tips[i]
		tool_button.pressed.connect(_select_tool.bind(i))
		row2.add_child(tool_button)
		_tool_buttons.append(tool_button)

	row2.add_child(_make_gap(6))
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
	_speed_value.set_meta("tr_skip_text", true)
	_speed_value.custom_minimum_size = Vector2(78, 0)
	row2.add_child(_speed_value)

	_show_nutrient_button = CheckButton.new()
	_show_nutrient_button.text = "显示养分"
	_show_nutrient_button.button_pressed = true
	_show_nutrient_button.tooltip_text = "显示或隐藏棋盘背后的养分场叠层（越绿养分越充足）"
	_show_nutrient_button.focus_mode = Control.FOCUS_NONE
	_show_nutrient_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_show_nutrient_button.toggled.connect(_on_show_nutrient_toggled)
	row2.add_child(_show_nutrient_button)

	_show_medium_button = CheckButton.new()
	_show_medium_button.text = "显示介质"
	_show_medium_button.button_pressed = true
	_show_medium_button.tooltip_text = "显示或隐藏介质叠层：蓝色越深密度越高，亮线表示流向"
	_show_medium_button.focus_mode = Control.FOCUS_NONE
	_show_medium_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_show_medium_button.toggled.connect(_on_show_medium_toggled)
	row2.add_child(_show_medium_button)

	_show_signal_button = CheckButton.new()
	_show_signal_button.text = "显示信号"
	_show_signal_button.button_pressed = true
	_show_signal_button.tooltip_text = ProtoConfig.SIGNAL_OVERLAY_TOOL_TIP
	_show_signal_button.focus_mode = Control.FOCUS_NONE
	_show_signal_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_show_signal_button.toggled.connect(_on_show_signal_toggled)
	row2.add_child(_show_signal_button)

	_wrap_button = CheckButton.new()
	_wrap_button.text = "边界环绕"
	_wrap_button.tooltip_text = "开启后，越过边界的单元从对边绕回（环形培养皿）"
	_wrap_button.focus_mode = Control.FOCUS_NONE
	_wrap_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_wrap_button.toggled.connect(_on_wrap_toggled)
	row2.add_child(_wrap_button)

	_evolution_button = _make_button("演化")
	_evolution_button.toggle_mode = true
	_evolution_button.tooltip_text = "展开或收起遗传与演化统计"
	_evolution_button.toggled.connect(_on_evolution_toggled)
	row2.add_child(_evolution_button)

	_params_button = _make_button("参数面板")
	_params_button.toggle_mode = true
	_params_button.tooltip_text = "展开或收起画布右侧的环境、能量与介质参数"
	_params_button.toggled.connect(_on_params_toggled)
	row2.add_child(_params_button)

	_inspect_button = _make_button("细胞检查")
	_inspect_button.toggle_mode = true
	_inspect_button.tooltip_text = ProtoConfig.CTRL_INSPECT_TOOL_TIP
	_inspect_button.toggled.connect(_on_inspect_toggled)
	row2.add_child(_inspect_button)

	_lifecycle_button = _make_button("生命周期")
	_lifecycle_button.toggle_mode = true
	_lifecycle_button.button_pressed = _world.cell_lifecycle_enabled
	_lifecycle_button.tooltip_text = "开启后细胞随时间衰老，健康度归零时膜破裂并释放全部单元，部分池能回收为局部养分；关闭后暂停自然衰老与死亡"
	_lifecycle_button.toggled.connect(_on_lifecycle_toggled)
	row2.add_child(_lifecycle_button)

	return panel


func _build_params_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(ProtoConfig.COLOR_PANEL, ProtoConfig.COLOR_PANEL_BORDER, 1, 10, 14, 10))
	panel.custom_minimum_size = Vector2(440, 0)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(grid)

	var light_col := _make_param_column(grid, "光照", ProtoConfig.LIGHT_MIN, ProtoConfig.LIGHT_MAX, 0.01, ProtoConfig.DEFAULT_LIGHT, "%.2f")
	_light_slider = light_col[0]
	_light_value = light_col[1]
	_light_slider.tooltip_text = "环境光照强度：静息/活化时吸光速率乘以该值"
	_light_slider.value_changed.connect(_on_light_changed)

	var force_col := _make_param_column(grid, "作用力强度", ProtoConfig.FORCE_STRENGTH_MIN, ProtoConfig.FORCE_STRENGTH_MAX, 1.0, ProtoConfig.DEFAULT_FORCE_STRENGTH, "%.0f")
	_force_slider = force_col[0]
	_force_value = force_col[1]
	_force_slider.tooltip_text = "中程种类作用力的整体倍率"
	_force_slider.value_changed.connect(_on_force_changed)

	var range_col := _make_param_column(grid, "作用范围", ProtoConfig.EFFECT_RANGE_MIN, ProtoConfig.EFFECT_RANGE_MAX, 1.0, ProtoConfig.DEFAULT_EFFECT_RANGE, "%.0f px")
	_range_slider = range_col[0]
	_range_value = range_col[1]
	_range_slider.tooltip_text = "中程作用力能触及的最大距离（逻辑像素）"
	_range_slider.value_changed.connect(_on_range_changed)

	var exchange_col := _make_param_column(grid, "能量流动速率", ProtoConfig.EXCHANGE_RATE_MIN, ProtoConfig.EXCHANGE_RATE_MAX, 0.1, ProtoConfig.DEFAULT_EXCHANGE_RATE, "%.1f/s")
	_exchange_slider = exchange_col[0]
	_exchange_value = exchange_col[1]
	_exchange_slider.tooltip_text = "接触单元之间按能量占比差流动的速率"
	_exchange_slider.value_changed.connect(_on_exchange_changed)

	var metabolism_col := _make_param_column(grid, "代谢倍率", ProtoConfig.METABOLISM_SCALE_MIN, ProtoConfig.METABOLISM_SCALE_MAX, 0.05, ProtoConfig.DEFAULT_METABOLISM_SCALE, "%.2f×")
	_metabolism_slider = metabolism_col[0]
	_metabolism_value = metabolism_col[1]
	_metabolism_slider.tooltip_text = "统一缩放吸光、代谢与泄漏速率"
	_metabolism_slider.value_changed.connect(_on_metabolism_changed)

	var regrow_col := _make_param_column(grid, "养分再生", ProtoConfig.NUTRIENT_REGROW_MIN, ProtoConfig.NUTRIENT_REGROW_MAX, 0.01, ProtoConfig.NUTRIENT_REGROW_DEFAULT, "%.2f/s")
	_nutrient_regrow_slider = regrow_col[0]
	_nutrient_regrow_value = regrow_col[1]
	_nutrient_regrow_slider.tooltip_text = "光照驱动下养分向满值的逻辑斯蒂再生速率"
	_nutrient_regrow_slider.value_changed.connect(_on_nutrient_regrow_changed)

	var use_col := _make_param_column(grid, "耗养倍率", ProtoConfig.NUTRIENT_USE_MIN, ProtoConfig.NUTRIENT_USE_MAX, 0.05, ProtoConfig.NUTRIENT_USE_DEFAULT, "%.2f×")
	_nutrient_use_slider = use_col[0]
	_nutrient_use_value = use_col[1]
	_nutrient_use_slider.tooltip_text = "缩放吸光造成的养分消耗，不影响吸光本身"
	_nutrient_use_slider.value_changed.connect(_on_nutrient_use_changed)

	var drag_col := _make_param_column(grid, "介质阻力", ProtoConfig.MEDIUM_DRAG_MIN, ProtoConfig.MEDIUM_DRAG_MAX, 0.1, ProtoConfig.MEDIUM_DRAG_DEFAULT, "%.2f")
	_medium_drag_slider = drag_col[0]
	_medium_drag_value = drag_col[1]
	_medium_drag_slider.tooltip_text = "单元与介质相对速度受到的阻力倍率（按局部介质密度缩放）"
	_medium_drag_slider.value_changed.connect(_on_medium_drag_changed)

	var stiffness_col := _make_param_column(grid, "介质刚度", ProtoConfig.MEDIUM_STIFFNESS_MIN, ProtoConfig.MEDIUM_STIFFNESS_MAX, 5.0, ProtoConfig.MEDIUM_STIFFNESS_DEFAULT, "%.0f")
	_medium_stiffness_slider = stiffness_col[0]
	_medium_stiffness_value = stiffness_col[1]
	_medium_stiffness_slider.tooltip_text = "介质被单元占据体积压缩后产生压力的刚度；0 表示关闭压力流动"
	_medium_stiffness_slider.value_changed.connect(_on_medium_stiffness_changed)

	var diffusion_col := _make_param_column(grid, "养分扩散", ProtoConfig.NUTRIENT_DIFFUSION_MIN, ProtoConfig.NUTRIENT_DIFFUSION_MAX, 0.01, ProtoConfig.NUTRIENT_DIFFUSION_DEFAULT, "%.2f")
	_nutrient_diffusion_slider = diffusion_col[0]
	_nutrient_diffusion_value = diffusion_col[1]
	_nutrient_diffusion_slider.tooltip_text = "溶解在介质中的养分向邻近格扩散的速率"
	_nutrient_diffusion_slider.value_changed.connect(_on_nutrient_diffusion_changed)

	var membrane_col := _make_param_column(grid, "膜通透性", ProtoConfig.MEMBRANE_PERMEABILITY_MIN, ProtoConfig.MEMBRANE_PERMEABILITY_MAX, 0.01, ProtoConfig.MEMBRANE_PERMEABILITY_DEFAULT, "%.2f")
	_membrane_permeability_slider = membrane_col[0]
	_membrane_permeability_value = membrane_col[1]
	_membrane_permeability_slider.tooltip_text = ProtoConfig.MEMBRANE_PERMEABILITY_TOOL_TIP
	_membrane_permeability_slider.value_changed.connect(_on_membrane_permeability_changed)

	var taxis_col := _make_param_column(grid, "趋性强度", ProtoConfig.TAXIS_STRENGTH_MIN, ProtoConfig.TAXIS_STRENGTH_MAX, 0.01, ProtoConfig.TAXIS_STRENGTH_DEFAULT, "%.2f")
	_taxis_strength_slider = taxis_col[0]
	_taxis_strength_value = taxis_col[1]
	_taxis_strength_slider.tooltip_text = ProtoConfig.TAXIS_STRENGTH_TOOL_TIP
	_taxis_strength_slider.value_changed.connect(_on_taxis_strength_changed)

	var signal_diffusion_col := _make_param_column(grid, "信号扩散", ProtoConfig.SIGNAL_DIFFUSION_MIN, ProtoConfig.SIGNAL_DIFFUSION_MAX, 0.01, ProtoConfig.SIGNAL_DIFFUSION_DEFAULT, "%.2f")
	_signal_diffusion_slider = signal_diffusion_col[0]
	_signal_diffusion_value = signal_diffusion_col[1]
	_signal_diffusion_slider.tooltip_text = ProtoConfig.SIGNAL_DIFFUSION_TOOL_TIP
	_signal_diffusion_slider.value_changed.connect(_on_signal_diffusion_changed)

	var signal_decay_col := _make_param_column(grid, "信号衰减", ProtoConfig.SIGNAL_DECAY_MIN, ProtoConfig.SIGNAL_DECAY_MAX, 0.01, ProtoConfig.SIGNAL_DECAY_DEFAULT, "%.2f/s")
	_signal_decay_slider = signal_decay_col[0]
	_signal_decay_value = signal_decay_col[1]
	_signal_decay_slider.tooltip_text = ProtoConfig.SIGNAL_DECAY_TOOL_TIP
	_signal_decay_slider.value_changed.connect(_on_signal_decay_changed)

	var signal_sensitivity_col := _make_param_column(grid, "信号敏感度", ProtoConfig.SIGNAL_SENSITIVITY_MIN, ProtoConfig.SIGNAL_SENSITIVITY_MAX, 0.01, ProtoConfig.SIGNAL_SENSITIVITY_DEFAULT, "%.2f")
	_signal_sensitivity_slider = signal_sensitivity_col[0]
	_signal_sensitivity_value = signal_sensitivity_col[1]
	_signal_sensitivity_slider.tooltip_text = ProtoConfig.SIGNAL_SENSITIVITY_TOOL_TIP
	_signal_sensitivity_slider.value_changed.connect(_on_signal_sensitivity_changed)

	return panel


func _build_evolution_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(ProtoConfig.COLOR_PANEL, ProtoConfig.COLOR_PANEL_BORDER, 1, 10, 14, 8))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 18)
	flow.add_theme_constant_override("v_separation", 4)
	panel.add_child(flow)

	_evolution_history_label = _make_caption("")
	_evolution_history_label.add_theme_font_size_override("font_size", 13)
	flow.add_child(_evolution_history_label)

	_evolution_genes_label = _make_caption("")
	_evolution_genes_label.add_theme_font_size_override("font_size", 13)
	flow.add_child(_evolution_genes_label)

	_evolution_dominant_label = _make_caption("")
	_evolution_dominant_label.add_theme_color_override("font_color", ProtoConfig.COLOR_ACCENT)
	_evolution_dominant_label.add_theme_font_size_override("font_size", 13)
	flow.add_child(_evolution_dominant_label)

	_evolution_molecules_label = _make_caption("")
	_evolution_molecules_label.add_theme_color_override("font_color", ProtoConfig.COLOR_COMPLEX)
	_evolution_molecules_label.add_theme_font_size_override("font_size", 13)
	flow.add_child(_evolution_molecules_label)

	return panel


func _build_inspector_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Color(0.05, 0.09, 0.13, 0.94), ProtoConfig.COLOR_VESICLE, 1, 8, 12, 8))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(300, 0)
	panel.position = Vector2(12, 12)
	panel.visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	_inspector_title = _make_caption("")
	_inspector_title.add_theme_color_override("font_color", ProtoConfig.COLOR_ACCENT)
	_inspector_title.add_theme_font_size_override("font_size", 14)
	_inspector_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_inspector_title)
	_inspector_body = _make_caption("")
	_inspector_body.add_theme_color_override("font_color", ProtoConfig.COLOR_TEXT)
	_inspector_body.add_theme_font_size_override("font_size", 13)
	_inspector_body.custom_minimum_size = Vector2(276, 0)
	_inspector_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_inspector_body)
	return panel


func _make_param_column(parent: Container, title: String, min_value: float, max_value: float, step: float, value: float, fmt: String) -> Array:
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
	slider.custom_minimum_size = Vector2(120, 22)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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

	_goal_mode_option = OptionButton.new()
	_goal_mode_option.set_meta("tr_skip_text", true)
	_goal_mode_option.set_meta("tr_skip_tip", true)
	for i in ProtoConfig.GOAL_MODE_NAMES.size():
		_goal_mode_option.add_item(_t("goal.mode.%d" % i))
	_goal_mode_option.selected = ProtoConfig.GoalMode.PETRI_DISH
	_goal_mode_option.focus_mode = Control.FOCUS_NONE
	_goal_mode_option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_goal_mode_option.tooltip_text = _t("tip.goal_mode")
	_goal_mode_option.item_selected.connect(_on_goal_mode_selected)
	row.add_child(_goal_mode_option)

	_division_preset_button = _make_button("分裂预设")
	_division_preset_button.tooltip_text = "载入分裂预设：种子 7、300 单元（暂停，按开始运行）"
	_division_preset_button.focus_mode = Control.FOCUS_NONE
	_division_preset_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_division_preset_button.visible = false
	_division_preset_button.pressed.connect(_load_division_preset)
	row.add_child(_division_preset_button)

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
	_goal_progress.set_meta("tr_skip_tip", true)
	_goal_progress.tooltip_text = _tf("tip.goal_progress.default", [ProtoConfig.GOAL_ACTIVE_NEEDED, ProtoConfig.GOAL_HOLD_TIME])
	row.add_child(_goal_progress)

	_notice_label = Label.new()
	_notice_label.text = ""
	_notice_label.add_theme_color_override("font_color", ProtoConfig.COLOR_WARN)
	_notice_label.add_theme_font_size_override("font_size", 13)
	_notice_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_notice_label)

	_lang_button = _make_button("English")
	_lang_button.custom_minimum_size = Vector2(72, 0)
	_lang_button.set_meta("tr_skip_text", true)
	_lang_button.set_meta("tr_skip_tip", true)
	_lang_button.pressed.connect(_on_language_pressed)
	row.add_child(_lang_button)

	return panel


func _build_legend_row() -> HFlowContainer:
	var row := HFlowContainer.new()
	_legend_row = row
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 14)
	row.add_theme_constant_override("v_separation", 2)

	var shape := _make_caption("形态  球粒 · 圆   杆体 · 胶囊   片体 · 方形   孢子 · 菱形   晶粒 · 六边形   膜粒 · 圆环")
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

	t.set_stylebox("normal", "OptionButton", _box(Color("1b3040"), Color("2d4d62"), 1, 6, 12, 7))
	t.set_stylebox("hover", "OptionButton", _box(Color("23405a"), Color("3f6a84"), 1, 6, 12, 7))
	t.set_stylebox("pressed", "OptionButton", _box(Color("173b45"), Color("3fbf9f"), 1, 6, 12, 7))
	t.set_stylebox("focus", "OptionButton", _box(Color(0, 0, 0, 0), ProtoConfig.COLOR_ACCENT, 2, 7, 0, 0))
	t.set_color("font_color", "OptionButton", ProtoConfig.COLOR_TEXT)
	t.set_color("font_hover_color", "OptionButton", Color.WHITE)
	t.set_color("font_pressed_color", "OptionButton", ProtoConfig.COLOR_ACCENT)
	t.set_color("font_focus_color", "OptionButton", ProtoConfig.COLOR_TEXT)
	t.set_color("font_hover_pressed_color", "OptionButton", ProtoConfig.COLOR_ACCENT)
	t.set_stylebox("panel", "PopupMenu", _box(Color("0f1c27"), Color("2d4d62"), 1, 6, 4, 4))
	t.set_stylebox("hover", "PopupMenu", _box(Color("23405a"), Color("3f6a84"), 1, 4, 6, 4))
	t.set_color("font_color", "PopupMenu", ProtoConfig.COLOR_TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)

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


# --- Localization ----------------------------------------------------------

func _t(key: String) -> String:
	return ProtoI18n.text(key, _language)


func _tf(key: String, args: Array) -> String:
	var template := _t(key)
	if args.is_empty():
		return template
	return template % args


func _tool_tip(index: int) -> String:
	var args: Array = []
	if index == ProtoConfig.Tool.FERTILIZE or index == ProtoConfig.Tool.DEPLETE:
		args = [ProtoConfig.NUTRIENT_BRUSH_RADIUS, ProtoConfig.NUTRIENT_BRUSH_AMOUNT]
	elif index == ProtoConfig.Tool.FEED:
		args = [ProtoConfig.COMPLEX_BRUSH_RADIUS, ProtoConfig.COMPLEX_BRUSH_AMOUNT]
	return _tf("tip.tool.%d" % index, args)


func _register_translations() -> void:
	for node in find_children("*", "Control", true, false):
		var control := node as Control
		if control == null:
			continue
		if control is Label or control is Button:
			if not control.has_meta("tr_skip_text"):
				var source_text := ""
				if control is Label:
					source_text = (control as Label).text
				else:
					source_text = (control as Button).text
				if not source_text.is_empty():
					control.set_meta("tr_source_text", source_text)
		if not control.has_meta("tr_skip_tip") and not control.tooltip_text.is_empty():
			control.set_meta("tr_source_tip", control.tooltip_text)


func _apply_language() -> void:
	for node in find_children("*", "Control", true, false):
		var control := node as Control
		if control == null:
			continue
		if control.has_meta("tr_source_text"):
			var source_text: String = str(control.get_meta("tr_source_text"))
			if control is Label:
				(control as Label).text = ProtoI18n.literal(source_text, _language)
			elif control is Button:
				(control as Button).text = ProtoI18n.literal(source_text, _language)
		if control.has_meta("tr_source_tip"):
			var source_tip: String = str(control.get_meta("tr_source_tip"))
			control.tooltip_text = ProtoI18n.literal(source_tip, _language)
	for i in _kind_buttons.size():
		var kind_button: Button = _kind_buttons[i]
		kind_button.tooltip_text = _tf("tip.kind.%d" % i, [i + 1])
	for i in _tool_buttons.size():
		var tool_button: Button = _tool_buttons[i]
		tool_button.tooltip_text = _tool_tip(i)
	_rebuild_goal_mode_items()
	_goal_mode_option.tooltip_text = _t("tip.goal_mode")
	_lang_button.text = ProtoI18n.language_button_label(_language)
	_lang_button.tooltip_text = _t("tip.lang")
	_play_button.text = _t("action.pause") if _running else _t("action.start")
	_speed_value.text = _tf("speed.value", [_speed])
	if _notice_timer > 0.0 and _notice_key != "":
		_notice_label.text = _tf(_notice_key, _notice_args)
	get_window().title = _t("window.title")
	_update_stats()


func _rebuild_goal_mode_items() -> void:
	var mode_index: int = ProtoConfig.GoalMode.PETRI_DISH
	if _world != null:
		mode_index = clampi(_world.goal_mode, 0, ProtoConfig.GOAL_MODE_NAMES.size() - 1)
	_goal_mode_option.clear()
	for i in ProtoConfig.GOAL_MODE_NAMES.size():
		_goal_mode_option.add_item(_t("goal.mode.%d" % i))
	_goal_mode_option.select(mode_index)


func _on_language_pressed() -> void:
	_set_language("en" if _language == "zh" else "zh")


func _set_language(language: String) -> void:
	_language = ProtoI18n.normalize(language)
	_apply_language()


# --- Actions ---------------------------------------------------------------

func _set_running(running: bool) -> void:
	_running = running
	_step_accumulator = 0.0
	_play_button.text = _t("action.pause") if running else _t("action.start")


func _toggle_running() -> void:
	_set_running(not _running)


func _step_once() -> void:
	_set_running(false)
	_world.step()
	_refresh_view()


func _randomize() -> void:
	_set_running(false)
	var count: int = ProtoConfig.DIVISION_PRESET_UNITS if _world.goal_mode == ProtoConfig.GoalMode.DIVISION or _world.goal_mode == ProtoConfig.GoalMode.ECOLOGY else ProtoConfig.SEED_UNIT_COUNT
	_world.seed_random(_rng.randi(), count)
	_clear_notice()
	_refresh_view()


func _load_division_preset() -> void:
	_set_running(false)
	_select_goal_mode(ProtoConfig.GoalMode.DIVISION)
	_world.seed_random(ProtoConfig.DIVISION_PRESET_SEED, ProtoConfig.DIVISION_PRESET_UNITS)
	_show_notice_key("notice.division_preset", [ProtoConfig.DIVISION_PRESET_SEED, ProtoConfig.DIVISION_PRESET_UNITS])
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
	_select_tool(ProtoConfig.Tool.SEED)


func _select_tool(tool: int) -> void:
	_tool = clampi(tool, ProtoConfig.Tool.SEED, ProtoConfig.Tool.FEED)
	_view.set_tool(_tool)
	for i in _tool_buttons.size():
		var button: Button = _tool_buttons[i]
		button.set_pressed_no_signal(i == _tool)


func _select_goal_mode(mode: int) -> void:
	var selected_mode := clampi(mode, ProtoConfig.GoalMode.PETRI_DISH, ProtoConfig.GoalMode.ECOLOGY)
	_world.set_goal_mode(selected_mode)
	_goal_mode_option.select(selected_mode)
	_update_goal_display()


func _refresh_view() -> void:
	_view.refresh()
	_update_stats()


func _update_stats() -> void:
	_total_label.text = _tf("total", [_world.unit_count()])
	for i in ProtoConfig.STATE_COUNT:
		var label: Label = _state_labels[i]
		label.text = _tf("state", [_t("state.%d" % i), _world.state_counts[i]])
	_time_label.text = _tf("time", [_world.time])
	_nutrient_label.text = _tf("nutrient", [int(roundf(_world.average_nutrient() * 100.0))])
	_max_generation_label.text = _tf("generation", [_world.max_generation])
	_lineage_label.text = _tf("lineage", [_world.living_lineages])
	if _world.native_available and _world.native_enabled:
		_native_label.text = _t("native_cpp")
		_native_label.add_theme_color_override("font_color", ProtoConfig.COLOR_ACCENT)
	else:
		_native_label.text = _t("native_gdscript")
		_native_label.add_theme_color_override("font_color", ProtoConfig.COLOR_WARN)
	_membrane_label.text = _tf("membrane", [_world.compartment_count, _world.enclosed_units, _world.vesicle_count])
	_cell_label.text = _tf("cell", [_world.cell_cargo_units, _world.cell_energy_total, _world.cell_qualified_count, _world.cell_divisions, _world.cell_colony_count, _world.cell_deaths])
	_signal_label.text = _tf("signal", [int(roundf(_world.average_signal() * 100.0)), _world.quorum_units])
	_update_evolution_display()
	_update_goal_display()
	_refresh_inspector()


func _update_evolution_display() -> void:
	var mg: PackedFloat32Array = _world.mean_genes
	if _world.particle_conservation:
		_evolution_history_label.text = _tf("evolution.conserved", [
			_world.conjugations, _world.living_lineages,
		])
	else:
		_evolution_history_label.text = _tf("evolution.legacy", [
			_world.births, _world.deaths, _world.conjugations,
			_world.max_generation, _world.living_lineages,
		])
	_evolution_genes_label.text = _tf("evolution.genes", [
		mg[ProtoConfig.Gene.EFFICIENCY], mg[ProtoConfig.Gene.MOTILITY],
		mg[ProtoConfig.Gene.FECUNDITY], mg[ProtoConfig.Gene.LONGEVITY],
	])
	if _world.dominant_lineage_count <= 0:
		_evolution_dominant_label.text = _t("evolution.no_dominant")
	else:
		_evolution_dominant_label.text = _tf("evolution.dominant", [
			_world.dominant_lineage_id, _world.dominant_lineage_count,
			_world.dominant_lineage_mean_generation,
		])
	_evolution_molecules_label.text = _tf("evolution.molecules", [
		int(roundf(_world.average_complex() * 100.0)),
		_world.aggregate_count, _world.aggregated_units,
		_world.uptake_total, _world.digest_total, _world.excrete_total,
	])


func _update_goal_display() -> void:
	var needed: int = ProtoConfig.GOAL_ACTIVE_NEEDED
	var hold: float = ProtoConfig.GOAL_HOLD_TIME
	var dormant: float = ProtoConfig.GOAL_DORMANT_TIME
	var per_quadrant: int = ProtoConfig.GOAL_OASIS_PER_QUADRANT
	var color := ProtoConfig.COLOR_MUTED
	var text := ""
	var progress := 0.0
	var is_oasis: bool = _world.goal_mode == ProtoConfig.GoalMode.OASIS
	var is_evolution: bool = _world.goal_mode == ProtoConfig.GoalMode.EVOLUTION
	var is_cell: bool = _world.goal_mode == ProtoConfig.GoalMode.CELL
	var is_division: bool = _world.goal_mode == ProtoConfig.GoalMode.DIVISION
	var is_colony: bool = _world.goal_mode == ProtoConfig.GoalMode.COLONY
	var is_ecology: bool = _world.goal_mode == ProtoConfig.GoalMode.ECOLOGY
	_division_preset_button.visible = is_division
	var random_units: int = ProtoConfig.DIVISION_PRESET_UNITS if is_division or is_ecology else ProtoConfig.SEED_UNIT_COUNT
	_random_button.tooltip_text = _tf("tip.random", [random_units])
	var division_need: int = ProtoConfig.GOAL_DIVISION_NEEDED
	var colony_need: int = ProtoConfig.GOAL_COLONY_NEEDED
	var colony_min_cells: int = ProtoConfig.GOAL_COLONY_MIN_CELLS
	var colony_min_roles: int = ProtoConfig.GOAL_COLONY_MIN_ROLES
	var ecology_need: int = ProtoConfig.GOAL_ECOLOGY_NEEDED
	var ecology_min_divisions: int = ProtoConfig.GOAL_ECOLOGY_MIN_DIVISIONS
	var ecology_min_deaths: int = ProtoConfig.GOAL_ECOLOGY_MIN_DEATHS
	var cell_need: int = ProtoConfig.GOAL_CELL_NEEDED
	var cell_shells: int = ProtoConfig.GOAL_CELL_MIN_SHELLS
	var cell_cargo: int = ProtoConfig.GOAL_CELL_MIN_CARGO
	var conserved: bool = _world.particle_conservation
	var evo_need: int = ProtoConfig.GOAL_EVOLUTION_CONJUGATIONS if conserved else ProtoConfig.GOAL_EVOLUTION_NEEDED
	var evo_gen: int = ProtoConfig.GOAL_EVOLUTION_GENERATION
	var evo_count: int = _world.conjugations if conserved else _world.evolved_count
	if is_oasis:
		_goal_progress.tooltip_text = _tf("goal.tip.oasis", [per_quadrant, hold])
	elif is_evolution:
		if conserved:
			_goal_progress.tooltip_text = _tf("goal.tip.evolution_conserved", [evo_need, hold])
		else:
			_goal_progress.tooltip_text = _tf("goal.tip.evolution_legacy", [evo_need, evo_gen, hold])
	elif is_cell:
		_goal_progress.tooltip_text = _tf("goal.tip.cell", [cell_need, cell_shells, cell_cargo, hold])
	elif is_division:
		_goal_progress.tooltip_text = _tf("goal.tip.division", [division_need, hold])
	elif is_colony:
		_goal_progress.tooltip_text = _tf("goal.tip.colony", [colony_need, colony_min_cells, colony_min_roles, hold])
	elif is_ecology:
		_goal_progress.tooltip_text = _tf("goal.tip.ecology", [ecology_need, ecology_min_divisions, ecology_min_deaths, hold])
	else:
		_goal_progress.tooltip_text = _tf("goal.tip.petri", [needed, hold])
	match _world.goal_state:
		ProtoConfig.Goal.IN_PROGRESS:
			progress = _world.goal_timer
			if _world.unit_count() == 0:
				if is_evolution:
					if conserved:
						text = _tf("goal.wait.evolution_conserved", [evo_need, 0, evo_need])
					else:
						text = _tf("goal.wait.evolution_legacy", [evo_gen, 0, evo_need])
				elif is_cell:
					text = _tf("goal.wait.cell", [cell_need])
				elif is_division:
					text = _tf("goal.wait.division", [division_need])
				elif is_colony:
					text = _tf("goal.wait.colony", [colony_need])
				elif is_ecology:
					text = _tf("goal.wait.ecology", [ecology_need, ecology_min_divisions, ecology_min_deaths])
				else:
					text = _tf("goal.wait.other", [needed])
				color = ProtoConfig.COLOR_DIM
			elif _world.active_count == 0 and _world.dormant_timer > 0.0:
				if is_oasis:
					text = _tf("goal.dormant.oasis", [_world.dormant_timer, dormant])
				elif is_evolution:
					if conserved:
						text = _tf("goal.dormant.evolution_conserved", [evo_need, evo_count, evo_need, _world.dormant_timer, dormant])
					else:
						text = _tf("goal.dormant.evolution_legacy", [evo_gen, evo_count, evo_need, _world.dormant_timer, dormant])
				elif is_cell:
					text = _tf("goal.dormant.cell", [_world.cell_qualified_count, cell_need, _world.dormant_timer, dormant])
				elif is_division:
					text = _tf("goal.dormant.division", [_world.cell_divisions, division_need, _world.dormant_timer, dormant])
				elif is_colony:
					text = _tf("goal.dormant.colony", [_world.cell_colony_qualified_count, colony_need, _world.dormant_timer, dormant])
				elif is_ecology:
					text = _tf("goal.dormant.ecology", [_world.cell_colony_qualified_count, ecology_need, _world.cell_divisions, ecology_min_divisions, _world.cell_deaths, ecology_min_deaths, _world.dormant_timer, dormant])
				else:
					text = _tf("goal.dormant.other", [needed, _world.dormant_timer, dormant])
				color = ProtoConfig.COLOR_WARN
			elif is_oasis:
				var q: Array = _world.quadrant_active
				text = _tf("goal.active.oasis", [
					q[0], per_quadrant, q[1], per_quadrant, q[2], per_quadrant, q[3], per_quadrant,
					_world.goal_timer, hold,
				])
			elif is_evolution:
				if conserved:
					text = _tf("goal.active.evolution_conserved", [evo_need, evo_count, evo_need, _world.goal_timer, hold])
				else:
					text = _tf("goal.active.evolution_legacy", [evo_gen, evo_count, evo_need, _world.goal_timer, hold])
			elif is_cell:
				text = _tf("goal.active.cell", [
					_world.cell_qualified_count, cell_need, _world.largest_cell_shells, cell_shells,
					_world.largest_cell_cargo, cell_cargo, _world.goal_timer, hold,
				])
			elif is_division:
				text = _tf("goal.active.division", [_world.cell_divisions, division_need, _world.goal_timer, hold])
			elif is_colony:
				text = _tf("goal.active.colony", [_world.cell_colony_qualified_count, colony_need, _world.largest_cell_colony, _world.goal_timer, hold])
			elif is_ecology:
				text = _tf("goal.active.ecology", [_world.cell_colony_qualified_count, ecology_need, _world.cell_divisions, ecology_min_divisions, _world.cell_deaths, ecology_min_deaths, _world.goal_timer, hold])
			else:
				text = _tf("goal.active.other", [_world.active_count, needed, _world.goal_timer, hold])
		ProtoConfig.Goal.SUCCEEDED:
			if is_oasis:
				text = _t("goal.success.oasis")
			elif is_evolution:
				text = _t("goal.success.evolution")
			elif is_cell:
				text = _t("goal.success.cell")
			elif is_division:
				text = _t("goal.success.division")
			elif is_colony:
				text = _t("goal.success.colony")
			elif is_ecology:
				text = _t("goal.success.ecology")
			else:
				text = _t("goal.success.other")
			color = ProtoConfig.COLOR_GOOD
			progress = hold
		ProtoConfig.Goal.EXTINCT:
			text = _t("goal.extinct")
			color = ProtoConfig.COLOR_BAD
		ProtoConfig.Goal.DORMANT:
			text = _tf("goal.dormant_fail", [dormant])
			color = ProtoConfig.COLOR_BAD
	_goal_status_label.text = text
	_goal_status_label.add_theme_color_override("font_color", color)
	_goal_progress.value = progress


func _show_notice_key(key: String, args: Array = []) -> void:
	_notice_key = key
	_notice_args = args
	_notice_label.text = _tf(key, args)
	_notice_timer = 2.5


func _clear_notice() -> void:
	_notice_label.text = ""
	_notice_timer = 0.0
	_notice_key = ""
	_notice_args = []


# --- Signal handlers -------------------------------------------------------

func _on_view_edited() -> void:
	_update_stats()


func _on_inspect_toggled(enabled: bool) -> void:
	_inspect_mode = enabled
	_view.set_inspect_mode(enabled)
	if not enabled:
		_selected_cell_id = 0
		_view.set_selected_cell(0)
	_refresh_inspector()


func _on_cell_picked(cell_id: int) -> void:
	if not _inspect_mode:
		return
	_selected_cell_id = cell_id
	_view.set_selected_cell(cell_id)
	_refresh_inspector()


func _refresh_inspector() -> void:
	if not _inspect_mode or _selected_cell_id == 0:
		_inspector_panel.visible = false
		return
	var info: Dictionary = _world.cell_info(_selected_cell_id)
	if info.is_empty():
		_selected_cell_id = 0
		_view.set_selected_cell(0)
		_inspector_panel.visible = false
		return
	var counts: Array = info["cargo_counts"]
	var center: Vector2 = info["center"]
	var qualified: String = _t("inspector.qualified") if info["qualified"] else ""
	var marker_names: Array = ProtoConfig.CELL_MARKER_NAMES
	var marker_name: String = str(marker_names[posmod(int(info.get("marker", 0)), marker_names.size())])
	var role_name: String = _t("role.%d" % int(info.get("role", ProtoConfig.CELL_ROLE_ABSORBER)))
	_inspector_title.text = _tf("inspector.title", [info["id"], info["shells"], qualified])
	_inspector_body.text = _tf("inspector.body", [
		info["cargo"], counts[ProtoConfig.Kind.MOTE], counts[ProtoConfig.Kind.ROD], counts[ProtoConfig.Kind.PLATE], counts[ProtoConfig.Kind.SPORE], counts[ProtoConfig.Kind.CRYSTAL],
		info["energy_pool"], info["energy_capacity"], info["age"], info["colony_id"],
		info["generation"], info["lineage_id"], info["division_cooldown"],
		center.x, center.y, info["radius"],
		marker_name, _world.cell_fusions, _world.cell_engulfments,
		role_name, info["cell_colony_id"], info["cell_colony_age"],
		float(info.get("health", 1.0)) * 100.0, float(info.get("lifespan", ProtoConfig.CELL_LIFESPAN)),
	])
	_inspector_panel.visible = true


func _on_lifecycle_toggled(enabled: bool) -> void:
	_world.cell_lifecycle_enabled = enabled
	_refresh_view()


func _on_limit_reached() -> void:
	_show_notice_key("notice.limit", [ProtoConfig.MAX_UNITS])


func _on_speed_changed(value: float) -> void:
	_speed = clampi(int(round(value)), ProtoConfig.SPEED_MIN, ProtoConfig.SPEED_MAX)
	_speed_value.text = _tf("speed.value", [_speed])


func _on_wrap_toggled(enabled: bool) -> void:
	_world.set_wrap(enabled)


func _on_params_toggled(pressed: bool) -> void:
	_params_panel.visible = pressed


func _on_evolution_toggled(pressed: bool) -> void:
	_evolution_panel.visible = pressed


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


func _on_nutrient_regrow_changed(value: float) -> void:
	_world.nutrient_regrow_rate = value
	_nutrient_regrow_value.text = "%.2f/s" % value


func _on_nutrient_use_changed(value: float) -> void:
	_world.nutrient_use_scale = value
	_nutrient_use_value.text = "%.2f×" % value


func _on_show_nutrient_toggled(enabled: bool) -> void:
	_view.set_show_nutrient(enabled)


func _on_show_medium_toggled(enabled: bool) -> void:
	_view.set_show_medium(enabled)


func _on_show_signal_toggled(enabled: bool) -> void:
	_view.set_show_signal(enabled)


func _on_medium_drag_changed(value: float) -> void:
	_world.medium_drag = value
	_medium_drag_value.text = "%.2f" % value


func _on_medium_stiffness_changed(value: float) -> void:
	_world.medium_stiffness = value
	_medium_stiffness_value.text = "%.0f" % value


func _on_nutrient_diffusion_changed(value: float) -> void:
	_world.nutrient_diffusion = value
	_nutrient_diffusion_value.text = "%.2f" % value


func _on_membrane_permeability_changed(value: float) -> void:
	_world.membrane_permeability = clampf(value, ProtoConfig.MEMBRANE_PERMEABILITY_MIN, ProtoConfig.MEMBRANE_PERMEABILITY_MAX)
	_membrane_permeability_value.text = "%.2f" % value
	_view.refresh()


func _on_taxis_strength_changed(value: float) -> void:
	_world.taxis_strength = clampf(value, ProtoConfig.TAXIS_STRENGTH_MIN, ProtoConfig.TAXIS_STRENGTH_MAX)
	_taxis_strength_value.text = "%.2f" % value


func _on_signal_diffusion_changed(value: float) -> void:
	_world.signal_diffusion = clampf(value, ProtoConfig.SIGNAL_DIFFUSION_MIN, ProtoConfig.SIGNAL_DIFFUSION_MAX)
	_signal_diffusion_value.text = "%.2f" % value


func _on_signal_decay_changed(value: float) -> void:
	_world.signal_decay = clampf(value, ProtoConfig.SIGNAL_DECAY_MIN, ProtoConfig.SIGNAL_DECAY_MAX)
	_signal_decay_value.text = "%.2f/s" % value


func _on_signal_sensitivity_changed(value: float) -> void:
	_world.signal_sensitivity = clampf(value, ProtoConfig.SIGNAL_SENSITIVITY_MIN, ProtoConfig.SIGNAL_SENSITIVITY_MAX)
	_signal_sensitivity_value.text = "%.2f" % value


func _on_goal_mode_selected(index: int) -> void:
	_select_goal_mode(index)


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
		KEY_4, KEY_KP_4:
			_select_kind(ProtoConfig.Kind.SPORE)
		KEY_5, KEY_KP_5:
			_select_kind(ProtoConfig.Kind.CRYSTAL)
		KEY_6, KEY_KP_6:
			_select_kind(ProtoConfig.Kind.LIPID)
		KEY_Q:
			_select_tool(ProtoConfig.Tool.FERTILIZE)
		KEY_E:
			_select_tool(ProtoConfig.Tool.DEPLETE)
		KEY_F:
			_select_tool(ProtoConfig.Tool.FEED)
		_:
			return
	get_viewport().set_input_as_handled()
