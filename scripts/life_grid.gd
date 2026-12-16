extends RefCounted
## Pure simulation logic for Conway's Game of Life on a finite grid.
##
## The grid is stored as a flat PackedByteArray (0 = dead, 1 = alive) in
## row-major order: index = y * width + x. This class performs no rendering
## and has no scene dependencies, so it can be unit-tested headlessly.

const MIN_SIZE := 5
const MAX_SIZE := 200

var width: int
var height: int
## When true the grid is toroidal: cells leaving one edge re-enter the other.
var wrap: bool = false
var cells: PackedByteArray
var generation: int = 0
var population: int = 0


func _init(w: int = 48, h: int = 32, wrap_edges: bool = false) -> void:
	width = clampi(w, MIN_SIZE, MAX_SIZE)
	height = clampi(h, MIN_SIZE, MAX_SIZE)
	wrap = wrap_edges
	cells = PackedByteArray()
	cells.resize(width * height)
	cells.fill(0)


func is_inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < width and y < height


func get_cell(x: int, y: int) -> bool:
	if not is_inside(x, y):
		return false
	return cells[y * width + x] != 0


## Sets a cell and keeps [member population] in sync.
## Returns true when the cell actually changed.
func set_cell(x: int, y: int, alive: bool) -> bool:
	if not is_inside(x, y):
		return false
	var i := y * width + x
	var value := 1 if alive else 0
	if cells[i] == value:
		return false
	cells[i] = value
	population += 1 if alive else -1
	return true


func toggle_cell(x: int, y: int) -> bool:
	if not is_inside(x, y):
		return false
	return set_cell(x, y, cells[y * width + x] == 0)


func clear() -> void:
	cells.fill(0)
	population = 0
	generation = 0


## Copies an ASCII pattern into the grid: "#" is a living cell, anything else
## is dead. Cells that fall outside the grid are ignored. Returns the number
## of cells that actually changed from dead to alive.
func place_pattern(pattern: Array, origin_x: int, origin_y: int) -> int:
	var placed := 0
	for row in pattern.size():
		var line: String = pattern[row]
		for col in line.length():
			if line[col] == "#" and set_cell(origin_x + col, origin_y + row, true):
				placed += 1
	return placed


## Replaces the board with random noise. Pass a seeded [param rng] for
## deterministic results (useful for tests).
func randomize(rng: RandomNumberGenerator = null, density: float = 0.28) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var live := 0
	for i in cells.size():
		var value := 1 if rng.randf() < density else 0
		cells[i] = value
		live += value
	population = live
	generation = 0


## Changes the grid dimensions. Existing living cells inside the overlapping
## region are kept unless [param preserve] is false. The generation counter is
## reset because the topology of the board changed.
func resize(new_width: int, new_height: int, preserve: bool = true) -> void:
	new_width = clampi(new_width, MIN_SIZE, MAX_SIZE)
	new_height = clampi(new_height, MIN_SIZE, MAX_SIZE)
	if new_width == width and new_height == height:
		return
	var old_width := width
	var old_height := height
	var old_cells := cells
	var next := PackedByteArray()
	next.resize(new_width * new_height)
	next.fill(0)
	var live := 0
	if preserve:
		var copy_w := mini(old_width, new_width)
		var copy_h := mini(old_height, new_height)
		for y in copy_h:
			for x in copy_w:
				var value := old_cells[y * old_width + x]
				if value != 0:
					next[y * new_width + x] = 1
					live += 1
	width = new_width
	height = new_height
	cells = next
	population = live
	generation = 0


## Enabling or disabling wrapping changes the topology, so the generation
## counter is reset while the living cells are kept.
func set_wrap(enabled: bool) -> void:
	if enabled == wrap:
		return
	wrap = enabled
	generation = 0


## Advances the board by one generation (B3/S23 rules).
func step() -> void:
	var next := PackedByteArray()
	next.resize(cells.size())
	var live := 0
	for y in height:
		var row := y * width
		for x in width:
			var neighbours := _count_neighbours(x, y)
			var alive := cells[row + x] != 0
			if neighbours == 3 or (alive and neighbours == 2):
				next[row + x] = 1
				live += 1
			else:
				next[row + x] = 0
	cells = next
	population = live
	generation += 1


func _count_neighbours(x: int, y: int) -> int:
	var count := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var nx := x + dx
			var ny := y + dy
			if wrap:
				nx = posmod(nx, width)
				ny = posmod(ny, height)
			elif nx < 0 or ny < 0 or nx >= width or ny >= height:
				continue
			count += cells[ny * width + nx]
	return count
