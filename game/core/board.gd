extends RefCounted
## N-dimensional board. A cell is a PackedInt32Array with one coordinate per axis.

const Ship := preload("res://core/ship.gd")
const MAX_RAY_STEPS := 100000

var dims: PackedInt32Array
var ships: Array = []
var occupied := {}  # cell -> ship
var luck := RandomNumberGenerator.new()  # which way balloons throw a ray; a match lends its own, to replay the same
var shots := {}  # cell -> "miss" | "hit"
var peaks := {}  # cells where a mountain comes through the clouds: both sides see them; no ship, no missile, and a ray never comes back


func _init(p_dims: PackedInt32Array) -> void:
	dims = p_dims


func in_bounds(cell: PackedInt32Array) -> bool:
	for i in dims.size():
		if cell[i] < 0 or cell[i] >= dims[i]:
			return false
	return true


## Places a ship of `length` cells from `start`, moving by `step` (±1 on one axis,
## or on two axes for a diagonal ship). Fails if it leaves the board or touches a ship.
func place_ship(start: PackedInt32Array, step: PackedInt32Array, length: int) -> bool:
	var cells: Array[PackedInt32Array] = []
	for k in length:
		var cell := _offset(start, step, k)
		if not in_bounds(cell) or peaks.has(cell) or _touches(cell):
			return false
		cells.append(cell)
	var ship := Ship.new()
	ship.cells = cells
	var axes := []
	for i in step.size():
		if step[i] != 0:
			axes.append(i)
	if axes.size() == 2 and length > 1:
		ship.axis_a = axes[0]
		ship.axis_b = axes[1]
		ship.mirror = step[axes[0]] * step[axes[1]]
	ships.append(ship)
	for cell in cells:
		occupied[cell] = ship
	return true


## Raises a range of `count` mountains, each beside the one before.
func raise_peaks(count: int, rng: RandomNumberGenerator) -> void:
	var at := PackedInt32Array()
	for size in dims:
		at.append(rng.randi_range(0, size - 1))
	while peaks.size() < count:
		peaks[at] = true
		var near := neighbour_offsets(dims.size()).map(func(o): return _offset(at, o, 1)).filter(func(c): return in_bounds(c) and not peaks.has(c))
		if near.is_empty():
			return
		at = near[rng.randi_range(0, near.size() - 1)]


func clear() -> void:
	ships.clear()
	occupied.clear()


## Places the whole fleet at random (orthogonal or diagonal), retrying until it fits.
func place_random_fleet(lengths: Array, rng: RandomNumberGenerator) -> void:
	while true:
		clear()
		var placed := 0
		for length in lengths:
			for attempt in 500:
				var start := PackedInt32Array()
				for size in dims:
					start.append(rng.randi_range(0, size - 1))
				var steps := directions(dims.size())
				if place_ship(start, steps[rng.randi_range(0, steps.size() - 1)], length):
					placed += 1
					break
		if placed == lengths.size():
			return


## Returns "miss", "hit" or "sunk". A sunk ship falls off the sky: it no longer deflects rays.
func fire_missile(cell: PackedInt32Array) -> String:
	var ship = occupied.get(cell)
	if ship == null:
		shots[cell] = "miss"
		return "miss"
	shots[cell] = "hit"
	ship.hits[cell] = true
	if not ship.is_sunk():
		return "hit"
	for c in ship.cells:
		occupied.erase(c)
	return "sunk"


func all_sunk() -> bool:
	return ships.all(func(s): return s.is_sunk())


## Follows a radar ray entering the board at `start` with direction `dir`.
## Returns {exit: last cell inside, exit_dir: direction it leaves with, path: cells visited,
## echo: steps from the edge and back if it came home, -1 if it never leaves, else 0}.
## A ray that meets a mountain is lost. One that starts inside the board can be trapped too: it bounces between hulls
## back to where it began. From outside the two look the same.
func trace_ray(start: PackedInt32Array, dir: PackedInt32Array) -> Dictionary:
	var pos := start
	var d := dir
	var path: Array[PackedInt32Array] = []
	for i in MAX_RAY_STEPS:
		path.append(pos)
		var ship = occupied.get(pos)
		if ship != null:
			d = ship.deflect(d, luck.randi() % 2 if ship.cells.size() == 1 else 0)
		var next := _offset(pos, d, 1)
		if not in_bounds(next):
			var home := pos == start and d == _offset(dir, dir, -2)
			return {"exit": pos, "exit_dir": d, "path": path, "echo": path.size() + 1 if home else 0}
		if (next == start and d == dir) or peaks.has(next):
			return {"exit": start, "exit_dir": dir, "path": path, "echo": -1}
		pos = next
	push_error("Ray did not leave the board")
	return {"exit": pos, "exit_dir": d, "path": path, "echo": 0}


func _offset(cell: PackedInt32Array, step: PackedInt32Array, k: int) -> PackedInt32Array:
	var out := cell.duplicate()
	for i in out.size():
		out[i] += step[i] * k
	return out


## True if `cell` or any cell around it (all axes, diagonals included) is occupied.
func _touches(cell: PackedInt32Array) -> bool:
	if occupied.has(cell):
		return true
	for o in neighbour_offsets(dims.size()):
		if occupied.has(_offset(cell, o, 1)):
			return true
	return false


## Offsets to every neighbouring cell in n dimensions (3^n - 1 of them, diagonals included).
static func neighbour_offsets(n: int) -> Array:
	var offsets := [PackedInt32Array()]
	for i in n:
		var grown := []
		for o in offsets:
			for delta in [-1, 0, 1]:
				var next: PackedInt32Array = o.duplicate()
				next.append(delta)
				grown.append(next)
		offsets = grown
	return offsets.filter(func(o): return Array(o).any(func(v): return v != 0))


## Ship directions in n dimensions: one axis (straight) or two axes (diagonal), one sign per line.
static func directions(n: int) -> Array:
	var out := []
	for a in n:
		var straight := PackedInt32Array()
		straight.resize(n)
		straight.fill(0)
		straight[a] = 1
		out.append(straight)
		for b in range(a + 1, n):
			for s in [1, -1]:
				var diagonal := straight.duplicate()
				diagonal[b] = s
				out.append(diagonal)
	return out


static func all_cells(p_dims: PackedInt32Array) -> Array:
	var cells := [PackedInt32Array()]
	for size in p_dims:
		var grown := []
		for c in cells:
			for v in size:
				var next: PackedInt32Array = c.duplicate()
				next.append(v)
				grown.append(next)
		cells = grown
	return cells

