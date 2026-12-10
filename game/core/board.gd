extends RefCounted
## N-dimensional board. A cell is a PackedInt32Array with one coordinate per axis.

const Ship := preload("res://core/ship.gd")
const MAX_RAY_STEPS := 100000

var dims: PackedInt32Array
var ships: Array = []
var occupied := {}  # cell -> ship
var shots := {}  # cell -> "miss" | "hit"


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
		if not in_bounds(cell) or _touches(cell):
			return false
		cells.append(cell)
	var ship := Ship.new()
	ship.cells = cells
	var axes := []
	for i in step.size():
		if step[i] != 0:
			axes.append(i)
	if axes.size() == 2:
		ship.axis_a = axes[0]
		ship.axis_b = axes[1]
		ship.mirror = step[axes[0]] * step[axes[1]]
	ships.append(ship)
	for cell in cells:
		occupied[cell] = ship
	return true


## Places the whole fleet at random (orthogonal or diagonal), retrying until it fits.
func place_random_fleet(lengths: Array, rng: RandomNumberGenerator) -> void:
	while true:
		ships.clear()
		occupied.clear()
		var placed := 0
		for length in lengths:
			for attempt in 500:
				var start := PackedInt32Array()
				for size in dims:
					start.append(rng.randi_range(0, size - 1))
				if place_ship(start, _random_step(rng), length):
					placed += 1
					break
		if placed == lengths.size():
			return


## Returns "miss", "hit" or "sunk".
func fire_missile(cell: PackedInt32Array) -> String:
	var ship = occupied.get(cell)
	if ship == null:
		shots[cell] = "miss"
		return "miss"
	shots[cell] = "hit"
	ship.hits[cell] = true
	return "sunk" if ship.is_sunk() else "hit"


func all_sunk() -> bool:
	return ships.all(func(s): return s.is_sunk())


## Follows a radar ray entering the board at `start` with direction `dir`.
## Returns {exit: last cell inside, exit_dir: direction it leaves with, path: cells visited}.
func trace_ray(start: PackedInt32Array, dir: PackedInt32Array) -> Dictionary:
	var pos := start
	var d := dir
	var path: Array[PackedInt32Array] = []
	for i in MAX_RAY_STEPS:
		path.append(pos)
		var ship = occupied.get(pos)
		if ship != null:
			d = ship.deflect(d)
		var next := _offset(pos, d, 1)
		if not in_bounds(next):
			return {"exit": pos, "exit_dir": d, "path": path}
		pos = next
	push_error("Ray did not leave the board")
	return {"exit": pos, "exit_dir": d, "path": path}


func _offset(cell: PackedInt32Array, step: PackedInt32Array, k: int) -> PackedInt32Array:
	var out := cell.duplicate()
	for i in out.size():
		out[i] += step[i] * k
	return out


## True if `cell` or any cell around it (all axes, diagonals included) is occupied.
func _touches(cell: PackedInt32Array) -> bool:
	var offsets := [PackedInt32Array()]
	for i in dims.size():
		var grown := []
		for o in offsets:
			for delta in [-1, 0, 1]:
				var n: PackedInt32Array = o.duplicate()
				n.append(delta)
				grown.append(n)
		offsets = grown
	for o in offsets:
		if occupied.has(_offset(cell, o, 1)):
			return true
	return false


func _random_step(rng: RandomNumberGenerator) -> PackedInt32Array:
	var step := PackedInt32Array()
	step.resize(dims.size())
	step.fill(0)
	var a := rng.randi_range(0, dims.size() - 1)
	step[a] = 1
	if dims.size() > 1 and rng.randf() < 0.5:
		var b := (a + rng.randi_range(1, dims.size() - 1)) % dims.size()
		step[b] = 1 if rng.randf() < 0.5 else -1
	return step
