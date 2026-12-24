extends Control
## Renders the Proto-Life dish and turns mouse input into seeding, nutrient
## painting and erasing.
##
## The logical world is 1280x800 and is scaled uniformly to fit this control,
## centred with letterboxing. Left click / drag depends on the selected tool:
## SEED plants units of the selected kind, FERTILIZE / DEPLETE add / remove
## nutrient, FEED adds complex molecules (all throttled to a minimum spacing).
## Right click / drag erases units. A brush preview follows the pointer.

const ProtoConfig := preload("res://scripts/proto/proto_config.gd")
const ProtoWorld := preload("res://scripts/proto/proto_world.gd")

signal edited
signal limit_reached
signal cell_picked(cell_id: int)

var world: ProtoWorld = null
var brush_kind: int = ProtoConfig.Kind.MOTE
var tool: int = ProtoConfig.Tool.SEED
var show_nutrient: bool = true
var show_medium: bool = true
var show_signal: bool = true
var inspect_mode: bool = false
var selected_cell_id: int = 0

var _scale: float = 1.0
var _origin := Vector2.ZERO
var _hover_world := Vector2.ZERO
var _hover_valid: bool = false
var _painting_left: bool = false
var _painting_right: bool = false
var _last_paint_pos := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	mouse_exited.connect(_on_mouse_exited)
	resized.connect(_on_resized)


func set_world(new_world: ProtoWorld) -> void:
	world = new_world
	_hover_valid = false
	_update_layout()
	queue_redraw()


func set_brush_kind(kind: int) -> void:
	brush_kind = clampi(kind, 0, ProtoConfig.KIND_COUNT - 1)
	queue_redraw()


func set_tool(new_tool: int) -> void:
	tool = clampi(new_tool, ProtoConfig.Tool.SEED, ProtoConfig.Tool.FEED)
	queue_redraw()


func set_show_nutrient(enabled: bool) -> void:
	show_nutrient = enabled
	queue_redraw()


func set_show_medium(enabled: bool) -> void:
	show_medium = enabled
	queue_redraw()


func set_show_signal(enabled: bool) -> void:
	show_signal = enabled
	queue_redraw()


func set_inspect_mode(enabled: bool) -> void:
	inspect_mode = enabled
	_painting_left = false
	_painting_right = false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_CROSS
	queue_redraw()


func set_selected_cell(cell_id: int) -> void:
	selected_cell_id = cell_id
	queue_redraw()


func refresh() -> void:
	queue_redraw()


## Screen-space rectangle occupied by the logical world.
func world_rect() -> Rect2:
	if world == null:
		return Rect2()
	return Rect2(_origin, Vector2(world.width, world.height) * _scale)


func world_to_screen(point: Vector2) -> Vector2:
	return _origin + point * _scale


func screen_to_world(point: Vector2) -> Vector2:
	if _scale <= 0.0:
		return Vector2.ZERO
	return (point - _origin) / _scale


func _on_resized() -> void:
	_update_layout()
	queue_redraw()


func _on_mouse_exited() -> void:
	_hover_valid = false
	_painting_left = false
	_painting_right = false
	queue_redraw()


func _update_layout() -> void:
	if world == null or size.x < 1.0 or size.y < 1.0:
		return
	var fit := minf(size.x / world.width, size.y / world.height)
	_scale = maxf(0.05, fit)
	var body := Vector2(world.width, world.height) * _scale
	# Guard against a tiny negative slack rounding down to -1 and pushing the
	# dish one pixel past the top-left edge when it fits the view exactly.
	_origin = Vector2(
		maxf(0.0, floorf((size.x - body.x) * 0.5 + 0.0001)),
		maxf(0.0, floorf((size.y - body.y) * 0.5 + 0.0001))
	)


func _draw() -> void:
	if world == null:
		return
	_update_layout()
	var rect := world_rect()

	# Dish plate with a thin bezel.
	draw_rect(Rect2(rect.position - Vector2(3, 3), rect.size + Vector2(6, 6)), ProtoConfig.COLOR_WORLD_EDGE)
	draw_rect(rect, ProtoConfig.COLOR_WORLD_BG)

	# Nutrient field overlay: one rectangle per coarse environment cell.
	if show_nutrient:
		_draw_nutrient_field(rect)

	# Medium overlay: density tint and flow streaks, drawn under the units so
	# unit state colours remain readable. Nutrient and medium layers toggle
	# independently.
	if show_medium:
		_draw_medium_field(rect)

	# Chemical signal overlay: translucent purple cells scaled by concentration.
	if show_signal:
		_draw_signal_field(rect)

	# Mobile cell membranes assembled by lipid chains and closed lipid rings.
	_draw_vesicles(rect)

	# Faint reference grid every 160 logical pixels, so motion is readable.
	var grid_step := 160.0
	var gx := grid_step
	while gx < world.width:
		var px := rect.position.x + gx * _scale
		draw_line(Vector2(px, rect.position.y), Vector2(px, rect.position.y + rect.size.y), ProtoConfig.COLOR_PLATE_GRID, 1.0)
		gx += grid_step
	var gy := grid_step
	while gy < world.height:
		var py := rect.position.y + gy * _scale
		draw_line(Vector2(rect.position.x, py), Vector2(rect.position.x + rect.size.x, py), ProtoConfig.COLOR_PLATE_GRID, 1.0)
		gy += grid_step

	# Units.
	for unit in world.units:
		var p := world_to_screen(unit.pos)
		var ratio := clampf(unit.energy / unit.capacity, 0.0, 1.0)
		var base: Color = ProtoConfig.STATE_COLORS[unit.state]
		# Energy glow: stronger and larger the fuller the unit is.
		if ratio > 0.02 and rect.has_point(p):
			var glow_radius: float = (unit.radius + 3.0 + 5.0 * ratio) * _scale
			draw_circle(p, glow_radius, Color(base.r, base.g, base.b, 0.03 + 0.15 * ratio))
		# Brightness encodes energy: low energy is dull, full energy is vivid.
		var brightness := 0.04 + 0.30 * ratio
		var body := base.lightened(brightness) if unit.state != ProtoConfig.State.SPENT else base.darkened(0.25 * (1.0 - ratio))
		_draw_shape(p, unit.kind, unit.heading, body, 1.0)
		# Bright core for readability at larger scales.
		if _scale >= 0.55:
			var core := body.lightened(0.35)
			match unit.kind:
				ProtoConfig.Kind.MOTE:
					draw_circle(p + Vector2(-2.0, -2.0).rotated(unit.heading) * _scale, 2.4 * _scale, Color(core.r, core.g, core.b, 0.75))
				ProtoConfig.Kind.ROD:
					var dir := Vector2.from_angle(unit.heading)
					draw_line(p - dir * 6.0 * _scale, p + dir * 6.0 * _scale, Color(core.r, core.g, core.b, 0.75), maxf(1.0, 2.4 * _scale), true)
				ProtoConfig.Kind.PLATE:
					draw_colored_polygon(_shape_points(p, 4.5 * sqrt(2.0) * _scale, 4, unit.heading + PI / 4.0), Color(core.r, core.g, core.b, 0.55))
				ProtoConfig.Kind.SPORE:
					var s_r := ProtoConfig.SPORE_DRAW_RADIUS * 0.5 * _scale
					draw_colored_polygon(_shape_points(p, s_r, 4, unit.heading - PI / 2.0), Color(core.r, core.g, core.b, 0.8))
				ProtoConfig.Kind.CRYSTAL:
					draw_colored_polygon(_shape_points(p, ProtoConfig.CRYSTAL_DRAW_RADIUS * 0.5 * _scale, 6, PI / 6.0 + unit.heading), Color(core.r, core.g, core.b, 0.5))
				ProtoConfig.Kind.LIPID:
					draw_circle(p, 2.8 * _scale, Color(core.r, core.g, core.b, 0.65))

	# Brush preview at the pointer, matching the active tool (hidden while
	# inspecting cells).
	if not inspect_mode and _hover_valid and rect.has_point(world_to_screen(_hover_world)):
		_draw_brush_preview(world_to_screen(_hover_world))


func _draw_nutrient_field(rect: Rect2) -> void:
	if world.nutrient.is_empty():
		return
	var col_w: float = world.width / float(ProtoConfig.ENV_COLS)
	var row_h: float = world.height / float(ProtoConfig.ENV_ROWS)
	var cell_size := Vector2(col_w, row_h) * _scale
	for row in ProtoConfig.ENV_ROWS:
		for col in ProtoConfig.ENV_COLS:
			var q: float = world.nutrient[row * ProtoConfig.ENV_COLS + col]
			var color := ProtoConfig.COLOR_NUTRIENT_LOW.lerp(ProtoConfig.COLOR_NUTRIENT_HIGH, clampf(q, 0.0, 1.0))
			var pos := rect.position + Vector2(col * col_w, row * row_h) * _scale
			draw_rect(Rect2(pos, cell_size), color)
	# Dissolved complex molecules: one dot coloured by the dominant monomer
	# channel, sized by the complex nutrient amount in that cell.
	if world.complex_nutrient.is_empty() or _scale < 0.3:
		return
	for row in ProtoConfig.ENV_ROWS:
		for col in ProtoConfig.ENV_COLS:
			var idx := row * ProtoConfig.ENV_COLS + col
			var q: float = world.complex_nutrient[idx]
			if q <= 0.005:
				continue
			var base := idx * ProtoConfig.MOLECULE_COUNT
			var best_k := 0
			var best_part := -1.0
			for k in ProtoConfig.MOLECULE_COUNT:
				var part: float = world.complex_parts[base + k]
				if part > best_part:
					best_part = part
					best_k = k
			var mc: Color = ProtoConfig.MONOMER_COLORS[best_k]
			var dot := rect.position + Vector2((col + 0.5) * col_w, (row + 0.5) * row_h) * _scale
			var radius := (1.4 + 2.2 * sqrt(clampf(q / ProtoConfig.COMPLEX_NUTRIENT_MAX, 0.0, 1.0))) * _scale
			draw_circle(dot, radius, Color(mc.r, mc.g, mc.b, 0.9))


func _draw_medium_field(rect: Rect2) -> void:
	if world.medium_density.is_empty():
		return
	var col_w: float = world.width / float(ProtoConfig.ENV_COLS)
	var row_h: float = world.height / float(ProtoConfig.ENV_ROWS)
	var cell_size := Vector2(col_w, row_h) * _scale
	var tint_alpha := 0.34 if show_nutrient else 0.62
	var rest: float = ProtoConfig.MEDIUM_REST_DENSITY
	for row in ProtoConfig.ENV_ROWS:
		for col in ProtoConfig.ENV_COLS:
			var idx := row * ProtoConfig.ENV_COLS + col
			var ratio: float = world.medium_density[idx] / rest
			var t := clampf((ratio - 0.45) / 1.55, 0.0, 1.0)
			var color: Color = ProtoConfig.COLOR_MEDIUM_LOW.lerp(ProtoConfig.COLOR_MEDIUM_HIGH, t)
			color.a = tint_alpha
			var pos := rect.position + Vector2(col * col_w, row * row_h) * _scale
			draw_rect(Rect2(pos, cell_size), color)
	# Flow streaks, brighter and longer as speed rises.
	var flow_color: Color = ProtoConfig.COLOR_MEDIUM_FLOW
	for row in ProtoConfig.ENV_ROWS:
		for col in ProtoConfig.ENV_COLS:
			var idx := row * ProtoConfig.ENV_COLS + col
			var v: Vector2 = world.medium_velocity[idx]
			var speed := v.length()
			if speed < 0.005:
				continue
			var norm := clampf(speed / ProtoConfig.MEDIUM_MAX_SPEED, 0.0, 1.0)
			var dir := v / speed
			var center := rect.position + Vector2((col + 0.5) * col_w, (row + 0.5) * row_h) * _scale
			var length_px := (3.0 + 13.0 * sqrt(norm)) * _scale
			var half := dir * length_px * 0.5
			draw_line(center - half, center + half, Color(flow_color.r, flow_color.g, flow_color.b, 0.35 + 0.45 * norm), maxf(1.0, 1.3 * _scale), true)


func _draw_signal_field(rect: Rect2) -> void:
	if world.signal_field.is_empty() or _scale < 0.2:
		return
	var col_w: float = world.width / float(ProtoConfig.ENV_COLS)
	var row_h: float = world.height / float(ProtoConfig.ENV_ROWS)
	var cell_size := Vector2(col_w, row_h) * _scale
	var low: Color = ProtoConfig.COLOR_SIGNAL_LOW
	var high: Color = ProtoConfig.COLOR_SIGNAL_HIGH
	for row in ProtoConfig.ENV_ROWS:
		for col in ProtoConfig.ENV_COLS:
			var idx := row * ProtoConfig.ENV_COLS + col
			var ratio := clampf(world.signal_field[idx] / ProtoConfig.SIGNAL_MAX, 0.0, 1.0)
			if ratio <= 0.01:
				continue
			var tint := low.lerp(high, sqrt(ratio))
			var pos := rect.position + Vector2(col * col_w, row * row_h) * _scale
			draw_rect(Rect2(pos, cell_size), Color(tint.r, tint.g, tint.b, 0.10 + 0.28 * ratio))
			if _scale >= 0.45 and ratio > 0.12:
				var center := pos + cell_size * 0.5
				draw_circle(center, (0.8 + 1.6 * sqrt(ratio)) * _scale, Color(high.r, high.g, high.b, 0.25 + 0.4 * ratio))


func _draw_vesicles(rect: Rect2) -> void:
	# Open chains and cell membrane bonds: draw every lipid link.
	var by_id := {}
	if not world.membrane_links.is_empty():
		for unit in world.units:
			by_id[unit.id] = unit
		var chain_col: Color = ProtoConfig.COLOR_MEMBRANE_CHAIN
		for link in world.membrane_links:
			var a = by_id.get(link.x)
			var b = by_id.get(link.y)
			if a == null or b == null:
				continue
			draw_line(world_to_screen(a.pos), world_to_screen(b.pos), Color(chain_col.r, chain_col.g, chain_col.b, 0.30), maxf(2.0, 10.0 * _scale), true)
			draw_line(world_to_screen(a.pos), world_to_screen(b.pos), chain_col, maxf(1.5, 3.0 * _scale), true)
	if world.vesicles.is_empty():
		return
	if by_id.is_empty():
		for unit in world.units:
			by_id[unit.id] = unit
	# v0.26: draw clonal colony links between member cell centres.
	for i in world.vesicles.size():
		var ca = world.vesicles[i]
		if ca.cell_colony_id <= 0:
			continue
		for j in range(i + 1, world.vesicles.size()):
			var cb = world.vesicles[j]
			if cb.cell_colony_id != ca.cell_colony_id:
				continue
			var off: Vector2 = world._delta(ca.center, cb.center) if world.wrap else (cb.center - ca.center)
			if off.length() > ProtoConfig.CELL_COLONY_RANGE:
				continue
			var lc: Color = ProtoConfig.COLOR_CELL_MARKERS[posmod(ca.marker, ProtoConfig.COLOR_CELL_MARKERS.size())] if not ProtoConfig.COLOR_CELL_MARKERS.is_empty() else ProtoConfig.COLOR_VESICLE
			draw_line(world_to_screen(ca.center), world_to_screen(cb.center), Color(lc.r, lc.g, lc.b, 0.38), maxf(1.5, 2.5 * _scale), true)
	for v in world.vesicles:
		var wall: Color = ProtoConfig.COLOR_VESICLE
		if not ProtoConfig.COLOR_CELL_MARKERS.is_empty():
			wall = ProtoConfig.COLOR_CELL_MARKERS[posmod(v.marker, ProtoConfig.COLOR_CELL_MARKERS.size())]
		var fill := Color(wall.r, wall.g, wall.b, 0.14)
		# v0.18: fill the actual flexible membrane polygon formed by its lipid
		# shell particles, never a fixed circle around the cell.
		var pts := PackedVector2Array()
		var center_screen: Vector2 = world_to_screen(v.center)
		for id in v.shell_ids:
			var u = by_id.get(id)
			if u == null:
				continue
			pts.append(center_screen + world._delta(v.center, u.pos) * _scale)
		if pts.size() >= 3:
			var tris: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
			if tris.size() >= 3:
				for i in range(0, tris.size(), 3):
					draw_colored_polygon(PackedVector2Array([pts[tris[i]], pts[tris[i + 1]], pts[tris[i + 2]]]), fill)
			else:
				draw_colored_polygon(pts, fill)
			if v.id == selected_cell_id:
				var hi: Color = ProtoConfig.COLOR_CELL_SELECTED
				draw_colored_polygon(pts, Color(hi.r, hi.g, hi.b, 0.10))
			var outline := PackedVector2Array(pts)
			outline.append(pts[0])
			draw_polyline(outline, ProtoConfig.COLOR_CELL_SELECTED if v.id == selected_cell_id else wall, 3.5 if v.id == selected_cell_id else 2.0, true)
		if not ProtoConfig.COLOR_CELL_ROLES.is_empty():
			var rc: Color = ProtoConfig.COLOR_CELL_ROLES[posmod(v.role, ProtoConfig.COLOR_CELL_ROLES.size())]
			draw_circle(center_screen, maxf(3.0, 6.0 * _scale), Color(rc.r, rc.g, rc.b, 0.92))
			draw_arc(center_screen, maxf(4.5, 9.0 * _scale), 0.0, TAU, 16, Color(rc.r, rc.g, rc.b, 0.45), maxf(1.0, 1.5 * _scale), true)
		# v0.27: health ring around the cell centre (arc length = health fraction).
		if v.health < 0.999 or v.health <= 0.0:
			var health_ratio: float = clampf(v.health, 0.0, 1.0)
			var health_col := Color(0.75, 0.95, 0.85, 0.15)
			if health_ratio < 0.35:
				health_col = Color(1.0, 0.42, 0.36, 0.88)
			elif health_ratio < 0.65:
				health_col = Color(0.95, 0.78, 0.35, 0.80)
			else:
				health_col = Color(0.75, 0.95, 0.85, 0.55)
			var health_radius: float = maxf(8.0, 12.0 * _scale)
			draw_arc(center_screen, health_radius, -PI * 0.5, -PI * 0.5 + TAU * health_ratio, 24, health_col, maxf(1.2, 2.0 * _scale), true)


func _draw_brush_preview(hp: Vector2) -> void:
	match tool:
		ProtoConfig.Tool.SEED:
			var seed_ring := ProtoConfig.BRUSH_RADIUS * _scale
			draw_arc(hp, seed_ring, 0.0, TAU, 40, Color(0.90, 0.96, 1.0, 0.45), 1.5, true)
			_draw_shape(hp, brush_kind, 0.0, Color(0.90, 0.96, 1.0, 0.50), 0.75)
		ProtoConfig.Tool.FERTILIZE:
			var fertilize_ring := ProtoConfig.NUTRIENT_BRUSH_RADIUS * _scale
			var fc: Color = ProtoConfig.COLOR_BRUSH_FERTILIZE
			draw_circle(hp, fertilize_ring, Color(fc.r, fc.g, fc.b, 0.07))
			draw_arc(hp, fertilize_ring, 0.0, TAU, 48, Color(fc.r, fc.g, fc.b, 0.85), 1.5, true)
		ProtoConfig.Tool.DEPLETE:
			var deplete_ring := ProtoConfig.NUTRIENT_BRUSH_RADIUS * _scale
			var dc: Color = ProtoConfig.COLOR_BRUSH_DEPLETE
			draw_circle(hp, deplete_ring, Color(dc.r, dc.g, dc.b, 0.07))
			draw_arc(hp, deplete_ring, 0.0, TAU, 48, Color(dc.r, dc.g, dc.b, 0.85), 1.5, true)
		ProtoConfig.Tool.FEED:
			var feed_ring := ProtoConfig.COMPLEX_BRUSH_RADIUS * _scale
			var cc: Color = ProtoConfig.COLOR_COMPLEX
			draw_circle(hp, feed_ring, Color(cc.r, cc.g, cc.b, 0.08))
			draw_arc(hp, feed_ring, 0.0, TAU, 56, Color(cc.r, cc.g, cc.b, 0.9), 1.5, true)
			var mc: Color = ProtoConfig.MONOMER_COLORS[mini(brush_kind, ProtoConfig.MOLECULE_COUNT - 1)]
			_draw_shape(hp, brush_kind, 0.0, mc, 0.85)


func _draw_shape(center: Vector2, kind: int, heading: float, color: Color, alpha: float) -> void:
	var col := Color(color.r, color.g, color.b, color.a * alpha)
	match kind:
		ProtoConfig.Kind.MOTE:
			var r := ProtoConfig.MOTE_DRAW_RADIUS * _scale
			draw_circle(center, r, col)
			# Dark radial mark makes the mote's rotation readable.
			var mark := Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, col.a)
			draw_line(center, center + Vector2.from_angle(heading) * r * 0.85, mark, maxf(1.0, 1.6 * _scale), true)
		ProtoConfig.Kind.ROD:
			var dir := Vector2.from_angle(heading)
			var half := (ProtoConfig.ROD_LENGTH - ProtoConfig.ROD_THICKNESS) * 0.5 * _scale
			draw_line(center - dir * half, center + dir * half, col, maxf(1.0, ProtoConfig.ROD_THICKNESS * _scale), true)
		ProtoConfig.Kind.PLATE:
			var half := ProtoConfig.PLATE_SIZE * 0.5 * sqrt(2.0) * _scale
			draw_colored_polygon(_shape_points(center, half, 4, heading + PI / 4.0), col)
		ProtoConfig.Kind.SPORE:
			var r := ProtoConfig.SPORE_DRAW_RADIUS * _scale
			draw_colored_polygon(_shape_points(center, r, 4, heading - PI / 2.0), col)
		ProtoConfig.Kind.CRYSTAL:
			draw_colored_polygon(_shape_points(center, ProtoConfig.CRYSTAL_DRAW_RADIUS * _scale, 6, PI / 6.0 + heading), col)
		ProtoConfig.Kind.LIPID:
			var r := ProtoConfig.LIPID_DRAW_RADIUS * _scale
			draw_circle(center, r, col)
			var dark := Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, col.a)
			draw_arc(center, r * 0.52, 0.0, TAU, 20, dark, maxf(1.0, 1.8 * _scale), true)


func _shape_points(center: Vector2, radius: float, sides: int, rotation: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in sides:
		var angle := rotation + TAU * float(i) / float(sides)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points


func _gui_input(event: InputEvent) -> void:
	if world == null:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_update_hover(motion.position)
		if _painting_left and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_apply_left_at(motion.position, false)
		elif _painting_right and (motion.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
			_erase_at(motion.position, false)
		queue_redraw()
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT and button.button_index != MOUSE_BUTTON_RIGHT:
			return
		if inspect_mode:
			if button.pressed and button.button_index == MOUSE_BUTTON_LEFT and world_rect().has_point(button.position):
				var picked := world.cell_id_at(screen_to_world(button.position))
				selected_cell_id = picked
				cell_picked.emit(picked)
				queue_redraw()
			accept_event()
			return
		if button.pressed:
			if not world_rect().has_point(button.position):
				return
			if button.button_index == MOUSE_BUTTON_LEFT:
				_painting_left = true
				_painting_right = false
				_apply_left_at(button.position, true)
			else:
				_painting_right = true
				_painting_left = false
				_erase_at(button.position, true)
		else:
			if button.button_index == MOUSE_BUTTON_LEFT:
				_painting_left = false
			else:
				_painting_right = false
		_update_hover(button.position)
		queue_redraw()
		accept_event()


func _update_hover(point: Vector2) -> void:
	if world_rect().has_point(point):
		_hover_valid = true
		_hover_world = screen_to_world(point)
	else:
		_hover_valid = false


func _apply_left_at(point: Vector2, first: bool) -> void:
	if not world_rect().has_point(point):
		return
	match tool:
		ProtoConfig.Tool.FERTILIZE:
			_paint_nutrient_at(point, ProtoConfig.NUTRIENT_BRUSH_AMOUNT, first)
		ProtoConfig.Tool.DEPLETE:
			_paint_nutrient_at(point, -ProtoConfig.NUTRIENT_BRUSH_AMOUNT, first)
		ProtoConfig.Tool.FEED:
			_paint_complex_at(point, first)
		_:
			_plant_at(point, first)


func _plant_at(point: Vector2, first: bool) -> void:
	if not world_rect().has_point(point):
		return
	var wp := screen_to_world(point)
	if not first and wp.distance_to(_last_paint_pos) < ProtoConfig.MIN_PLANT_SPACING:
		return
	_last_paint_pos = wp
	if world.is_full():
		limit_reached.emit()
		return
	var heading := world.rng.randf_range(-PI, PI)
	var spin: float = world.rng.randf_range(-ProtoConfig.SPIN_SEED_MAX, ProtoConfig.SPIN_SEED_MAX) * ProtoConfig.KIND_SPIN_SCALE[brush_kind]
	var unit = world.spawn_unit(brush_kind, wp, ProtoConfig.PLANT_ENERGY, ProtoConfig.State.REST, heading, PackedFloat32Array(), spin)
	if unit == null:
		limit_reached.emit()
		return
	edited.emit()


func _paint_nutrient_at(point: Vector2, delta: float, first: bool) -> void:
	if not world_rect().has_point(point):
		return
	var wp := screen_to_world(point)
	if not first and wp.distance_to(_last_paint_pos) < ProtoConfig.NUTRIENT_PAINT_SPACING:
		return
	_last_paint_pos = wp
	if world.paint_nutrient(wp, ProtoConfig.NUTRIENT_BRUSH_RADIUS, delta) > 0:
		edited.emit()
		queue_redraw()


func _paint_complex_at(point: Vector2, first: bool) -> void:
	if not world_rect().has_point(point):
		return
	var wp := screen_to_world(point)
	if not first and wp.distance_to(_last_paint_pos) < ProtoConfig.COMPLEX_PAINT_SPACING:
		return
	_last_paint_pos = wp
	if world.paint_complex(wp, ProtoConfig.COMPLEX_BRUSH_RADIUS, ProtoConfig.COMPLEX_BRUSH_AMOUNT, brush_kind) > 0:
		edited.emit()
		queue_redraw()


func _erase_at(point: Vector2, first: bool = false) -> void:
	if not world_rect().has_point(point):
		return
	var wp := screen_to_world(point)
	if world.remove_units_within(wp, ProtoConfig.BRUSH_RADIUS) > 0:
		edited.emit()
		queue_redraw()
