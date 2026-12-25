extends RefCounted
## Opponent AI. It knows only what a player knows: missile results, sunk events, radar exits.
## Level 0: random missiles. 1: hunt and target. 2: probability density plus radar deduction.

const Board := preload("res://core/board.gd")
const MIRROR_WEIGHT := 1000
## Fleets sampled per turn once radar data exists, and the weight kept per ray a sample fails to explain.
const SAMPLES := 120
const MISMATCH := 0.1

## Fire a radar when an unscanned line holds this many times the best single cell's score.
var radar_ratio := 5.0
var level: int
var rng := RandomNumberGenerator.new()
var dims: PackedInt32Array
var fleet: Array  # lengths of ships not sunk yet
var cells: Array
var offsets: Array
var steps: Array
var shot := {}  # cells already targeted by a missile
var open_hits := {}  # hit cells of ships not sunk yet
var empty := {}  # cells known to hold no ship
var mirror_guesses := {}  # cell -> number of turned or returned rays pointing at it
var scanned := {}  # radar lines already fired
var rays := []  # every radar observation: {start, dir, exit, exit_dir, echo, fallen: wrecks already down by then}
var sunk_ships := []  # {start, step, length}: wrecks fall and stop deflecting, but older rays did meet them


func _init(p_dims: PackedInt32Array, p_fleet: Array, p_level: int) -> void:
	dims = p_dims
	fleet = p_fleet.duplicate()
	level = p_level
	cells = Board.all_cells(dims)
	offsets = Board.neighbour_offsets(dims.size())
	steps = Board.directions(dims.size())
	rng.randomize()


## Returns {"weapon": "missile", "cell": c} or {"weapon": "radar", "start": s, "dir": d}.
func choose(ammo: Dictionary) -> Dictionary:
	if level >= 1 and not open_hits.is_empty():
		return {"weapon": "missile", "cell": _target()}
	if level < 2:
		return {"weapon": "missile", "cell": _pick(cells.filter(_is_unknown))}
	var scores := _density() if rays.is_empty() else _sampled()
	for cell in mirror_guesses:
		if _is_unknown(cell):
			scores[cell] = scores.get(cell, 0) + mirror_guesses[cell] * MIRROR_WEIGHT
	if ammo.get("radar", 0) > 0:
		var line := _best_line(scores)
		if not line.is_empty():
			return line
	return {"weapon": "missile", "cell": _pick_best(scores)}


func observe_missile(cell: PackedInt32Array, result: String) -> void:
	shot[cell] = true
	if result == "miss":
		empty[cell] = true
		return
	open_hits[cell] = true
	if result != "sunk":
		return
	# Ships never touch, so the hits connected to this one are exactly the sunk ship.
	var ship := {cell: true}
	var frontier := [cell]
	while not frontier.is_empty():
		var c: PackedInt32Array = frontier.pop_back()
		for o in offsets:
			var n := _add(c, o)
			if open_hits.has(n) and not ship.has(n):
				ship[n] = true
				frontier.append(n)
	for c in ship:
		open_hits.erase(c)
		for o in offsets:
			var n := _add(c, o)
			if _in_bounds(n) and not ship.has(n):
				empty[n] = true
	fleet.erase(ship.size())
	var wreck := ship.keys()
	wreck.sort_custom(func(a, b):
		for i in a.size():
			if a[i] != b[i]:
				return a[i] < b[i]
		return false)
	var step: PackedInt32Array = _add(wreck[1], _scale(wreck[0], -1)) if wreck.size() > 1 else steps[0]
	sunk_ships.append({"start": wreck[0], "step": step, "length": wreck.size()})


func observe_ray(start: PackedInt32Array, dir: PackedInt32Array, exit: PackedInt32Array, exit_dir: PackedInt32Array, echo := 0) -> void:
	scanned[_line_key(start, dir)] = true
	rays.append({"start": start, "dir": dir, "exit": exit, "exit_dir": exit_dir, "echo": echo, "fallen": sunk_ships.size()})
	if exit_dir == dir and _on_line(start, dir, exit):
		# ponytail: assumes a straight ray met nothing; a 4-mirror detour back onto the line is ignored.
		var c := start
		while _in_bounds(c):
			if not open_hits.has(c):
				empty[c] = true
			c = _add(c, dir)
	elif exit_dir != _scale(dir, -1):
		# Turned: guess a single mirror where the entry line meets the exit line.
		var axis := _axis(exit_dir)
		var c := start
		while _in_bounds(c):
			if _matches_except(c, exit, axis):
				mirror_guesses[c] = mirror_guesses.get(c, 0) + 1
				break
			c = _add(c, dir)
	elif echo > 0:
		# Came home: with no mirrors on the way, the wall is half the steps down the line.
		var wall := _add(start, _scale(dir, echo / 2 - 1))
		if _in_bounds(wall):
			mirror_guesses[wall] = mirror_guesses.get(wall, 0) + 1


func _target() -> PackedInt32Array:
	var scores := {}
	for hit in open_hits:
		for o in offsets:
			var n := _add(hit, o)
			if _in_bounds(n) and _is_unknown(n):
				var aligned: bool = open_hits.has(_add(hit, _scale(o, -1)))
				scores[n] = scores.get(n, 0) + (10 if aligned else 1)
	return _pick_best(scores)


## How many still-possible ship placements cover each unknown cell.
func _density() -> Dictionary:
	var counts := {}
	for length in fleet:
		for start in cells:
			for step in steps:
				var placement := []
				for k in length:
					var c := _add(start, _scale(step, k))
					if not _in_bounds(c) or empty.has(c) or (shot.has(c) and not open_hits.has(c)):
						placement.clear()
						break
					placement.append(c)
				for c in placement:
					if _is_unknown(c):
						counts[c] = counts.get(c, 0) + 1
	return counts


## Samples random fleets that fit what is known, replays every observed ray on each one,
## and weights cells by how well their fleets explain the exits (returned and multi-bounce rays included).
## ponytail: plain Monte Carlo with soft weights; switch to MCMC if accuracy on big boards falls short.
func _sampled() -> Dictionary:
	var scores := {}
	for s in SAMPLES:
		var board := Board.new(dims)
		for w in sunk_ships:
			board.place_ship(w.start, w.step, w.length)
		var placed := true
		for length in fleet:
			placed = false
			for attempt in 60:
				var start: PackedInt32Array = cells[rng.randi_range(0, cells.size() - 1)]
				var step: PackedInt32Array = steps[rng.randi_range(0, steps.size() - 1)]
				if _free_run(start, step, length) and board.place_ship(start, step, length):
					placed = true
					break
			if not placed:
				break
		if not placed:
			continue
		var weight := 1.0
		var fallen := 0
		for r in rays:
			while fallen < r.fallen:  # rays are in time order: drop each wreck when it fell
				for c in board.ships[fallen].cells:
					board.occupied.erase(c)
				fallen += 1
			var t: Dictionary = board.trace_ray(r.start, r.dir)
			if t.exit != r.exit or t.exit_dir != r.exit_dir or t.echo != r.echo:
				weight *= MISMATCH
		for ship in board.ships.slice(sunk_ships.size()):
			for c in ship.cells:
				scores[c] = scores.get(c, 0.0) + weight
	return scores


## True if a ship could lie here: no cell known empty or already shot.
func _free_run(start: PackedInt32Array, step: PackedInt32Array, length: int) -> bool:
	for k in length:
		var c := _add(start, _scale(step, k))
		if not _in_bounds(c) or not _is_unknown(c):
			return false
	return true


## Plays alone against `board` until its fleet is sunk. Used by tests and the balancing tool.
static func play_solo(ai, board, radars: int, max_turns := 400) -> Dictionary:
	var ammo := {"radar": radars}
	for turn in max_turns:
		if board.all_sunk():
			return {"turns": turn, "radars": radars - ammo.radar}
		var move: Dictionary = ai.choose(ammo)
		if move.weapon == "radar":
			ammo.radar -= 1
			var t: Dictionary = board.trace_ray(move.start, move.dir)
			ai.observe_ray(move.start, move.dir, t.exit, t.exit_dir, t.echo)
		else:
			ai.observe_missile(move.cell, board.fire_missile(move.cell))
	return {"turns": max_turns, "radars": radars - ammo.radar}


## Best unscanned edge-to-edge line to probe, or {} if no line beats radar_ratio times the best cell.
func _best_line(scores: Dictionary) -> Dictionary:
	var best_cell := 0.0
	for v in scores.values():
		best_cell = max(best_cell, v)
	var best_total := radar_ratio * best_cell
	var best := {}
	for axis in dims.size():
		for start in cells:
			if start[axis] != 0:
				continue
			var dir := _scale(steps[0], 0)
			dir[axis] = 1
			if scanned.has(_line_key(start, dir)):
				continue
			var total := 0.0
			var c: PackedInt32Array = start
			while _in_bounds(c):
				total += scores.get(c, 0)
				c = _add(c, dir)
			if total > best_total:
				best_total = total
				best = {"weapon": "radar", "start": start, "dir": dir}
	return best


func _pick_best(scores: Dictionary) -> PackedInt32Array:
	if scores.is_empty():
		return _pick(cells.filter(_is_unknown))
	var top: float = scores.values().max()
	return _pick(scores.keys().filter(func(c): return scores[c] == top))


func _pick(options: Array) -> PackedInt32Array:
	return options[rng.randi_range(0, options.size() - 1)]


func _is_unknown(c: PackedInt32Array) -> bool:
	return not shot.has(c) and not empty.has(c)


func _in_bounds(c: PackedInt32Array) -> bool:
	for i in dims.size():
		if c[i] < 0 or c[i] >= dims[i]:
			return false
	return true


func _add(a: PackedInt32Array, b: PackedInt32Array) -> PackedInt32Array:
	var out := a.duplicate()
	for i in out.size():
		out[i] += b[i]
	return out


func _scale(v: PackedInt32Array, k: int) -> PackedInt32Array:
	var out := v.duplicate()
	for i in out.size():
		out[i] *= k
	return out


func _axis(v: PackedInt32Array) -> int:
	for i in v.size():
		if v[i] != 0:
			return i
	return -1


## A line is the same whichever end the ray enters from.
func _line_key(start: PackedInt32Array, dir: PackedInt32Array) -> PackedInt32Array:
	var key := start.duplicate()
	key[_axis(dir)] = -1
	return key


func _on_line(start: PackedInt32Array, dir: PackedInt32Array, c: PackedInt32Array) -> bool:
	return _matches_except(c, start, _axis(dir))


func _matches_except(a: PackedInt32Array, b: PackedInt32Array, axis: int) -> bool:
	for i in a.size():
		if i != axis and a[i] != b[i]:
			return false
	return true
