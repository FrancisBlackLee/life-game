extends Control
## Interactive board renderer.
##
## Draws the grid centred inside this control with square cells, and lets the
## player paint cells with the mouse: left click/drag toggles the cell under
## the cursor (and keeps painting that state while dragging), right click/drag
## erases. All simulation state lives in the injected LifeGrid.

const LifeGrid := preload("res://scripts/life_grid.gd")

signal edited

const COLOR_BOARD_BG := Color("0f1c26")
const COLOR_BOARD_EDGE := Color("2b4c5f")
const COLOR_GRID_LINE := Color("1b303d")
const COLOR_ALIVE := Color("5fe0b0")
const COLOR_ALIVE_CORE := Color("9ff5d6")
const COLOR_HOVER := Color(1.0, 1.0, 1.0, 0.10)
const COLOR_HOVER_ERASE := Color(1.0, 0.45, 0.45, 0.16)
const MAX_CELL_SIZE := 56

var grid: LifeGrid = null

var _cell_size: int = 1
var _origin := Vector2.ZERO
var _painting: bool = false
var _paint_alive: bool = true
var _hover_cell := Vector2i(-1, -1)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	mouse_exited.connect(_on_mouse_exited)
	resized.connect(_on_resized)


func set_grid(new_grid: LifeGrid) -> void:
	grid = new_grid
	_hover_cell = Vector2i(-1, -1)
	_update_layout()
	queue_redraw()


## Convenience for callers after the simulation state changed.
func refresh() -> void:
	queue_redraw()


## Screen-space rectangle currently occupied by the board.
func board_rect() -> Rect2:
	if grid == null:
		return Rect2()
	return Rect2(_origin, Vector2(grid.width, grid.height) * _cell_size)


func _on_resized() -> void:
	_update_layout()
	queue_redraw()


func _on_mouse_exited() -> void:
	if _hover_cell != Vector2i(-1, -1):
		_hover_cell = Vector2i(-1, -1)
		queue_redraw()


func _update_layout() -> void:
	if grid == null or size.x < 1.0 or size.y < 1.0:
		return
	var fit_w := int(floor(size.x / grid.width))
	var fit_h := int(floor(size.y / grid.height))
	_cell_size = clampi(mini(fit_w, fit_h), 1, MAX_CELL_SIZE)
	var body := Vector2(grid.width, grid.height) * _cell_size
	_origin = ((size - body) * 0.5).floor()


func cell_at(point: Vector2) -> Vector2i:
	if grid == null:
		return Vector2i(-1, -1)
	var local := point - _origin
	var x := int(floor(local.x / _cell_size))
	var y := int(floor(local.y / _cell_size))
	if grid.is_inside(x, y):
		return Vector2i(x, y)
	return Vector2i(-1, -1)


func _draw() -> void:
	if grid == null:
		return
	_update_layout()
	var body := board_rect()

	# Board plate with a thin frame, slightly grown so it reads as a bezel.
	draw_rect(Rect2(body.position - Vector2(3, 3), body.size + Vector2(6, 6)), COLOR_BOARD_EDGE)
	draw_rect(body, COLOR_BOARD_BG)

	# Grid lines, only when the cells are large enough for them to help.
	if _cell_size >= 7:
		for x in range(1, grid.width):
			var px := body.position.x + x * _cell_size
			draw_rect(Rect2(px, body.position.y, 1.0, body.size.y), COLOR_GRID_LINE)
		for y in range(1, grid.height):
			var py := body.position.y + y * _cell_size
			draw_rect(Rect2(body.position.x, py, body.size.x, 1.0), COLOR_GRID_LINE)

	# Living cells.
	var inset := 1.0 if _cell_size >= 8 else (0.5 if _cell_size >= 5 else 0.0)
	var inner := float(_cell_size) - inset * 2.0
	for y in grid.height:
		var row := y * grid.width
		var py := body.position.y + y * _cell_size + inset
		for x in grid.width:
			if grid.cells[row + x] == 0:
				continue
			var px := body.position.x + x * _cell_size + inset
			draw_rect(Rect2(px, py, inner, inner), COLOR_ALIVE)
			# A lighter core gives larger cells a little depth.
			if _cell_size >= 14:
				draw_rect(Rect2(px + 2.0, py + 2.0, inner - 4.0, inner - 4.0), COLOR_ALIVE_CORE)

	# Hover highlight so the player can see which cell they will hit.
	if _hover_cell.x >= 0 and _hover_cell.y >= 0:
		var hp := body.position + Vector2(_hover_cell) * _cell_size
		var tint := COLOR_HOVER
		if _painting and not _paint_alive:
			tint = COLOR_HOVER_ERASE
		elif not _painting and grid.get_cell(_hover_cell.x, _hover_cell.y):
			tint = COLOR_HOVER_ERASE
		draw_rect(Rect2(hp, Vector2(_cell_size, _cell_size)), tint)


func _gui_input(event: InputEvent) -> void:
	if grid == null:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var cell := cell_at(motion.position)
		if cell != _hover_cell:
			_hover_cell = cell
			queue_redraw()
		if _painting and (motion.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)) != 0:
			_paint_cell(cell)
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT and button.button_index != MOUSE_BUTTON_RIGHT:
			return
		var cell := cell_at(button.position)
		if button.pressed:
			if cell.x < 0:
				return
			_painting = true
			if button.button_index == MOUSE_BUTTON_RIGHT:
				_paint_alive = false
			else:
				_paint_alive = not grid.get_cell(cell.x, cell.y)
			_paint_cell(cell)
			queue_redraw()
		else:
			_painting = false
			_paint_alive = true
			queue_redraw()
		accept_event()


func _paint_cell(cell: Vector2i) -> void:
	if cell.x < 0:
		return
	if grid.set_cell(cell.x, cell.y, _paint_alive):
		edited.emit()
