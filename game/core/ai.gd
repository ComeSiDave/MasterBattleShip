extends RefCounted
## Opponent AI. It knows only what a player knows: missile results, sunk events, radar exits.
## Level 0: random missiles. 2: weighs the fleets that explain every clue at once.
## Level 1 does that half of the time; otherwise it just shoots around its hits.

const Board := preload("res://core/board.gd")
## The walk through possible fleets (Metropolis): steps per turn, one fleet kept every KEEP steps.
## The rounds go on, up to ROUNDS, while fewer than ENOUGH fleets explain the clues.
const CHAINS := 6
const STEPS := 800
const ROUNDS := 5
const ENOUGH := 300
const CHASE := 1.5  # how much a cell beside an open hit is worth, against its odds alone
const KEEP := 4
const BALLOON := -1  # the direction of a ship of one cell: it throws a ray left or right by chance
const TRAPPED := -1  # the answer of a ray that never leaves
const OUT := -1  # what lies past the last cell, and on a mountain
const PEAK := -2
const LOOKS := 12  # cells weighed for a lookout
const STRICT := 2.5  # how unlikely a fleet becomes for each clue it fails to explain

## Fire a radar when its answer is worth this many bits, plus two for a sure hit given up.
var radar_bits := 1.2
var level: int
var rng := RandomNumberGenerator.new()
var dims: PackedInt32Array
var fleet: Array  # lengths of ships not sunk yet
var cells: Array
var offsets: Array
var steps: Array
var shot := {}  # cells already targeted by a missile
var open_hits := {}  # hit cells of ships not sunk yet
var sure := {}  # cells where the flak stopped a shot: a ship is there, still whole
var lines := []  # {axis, at}: rows and columns where an enemy ship was heard
var empty := {}  # cells known to hold no ship
var peaks: Dictionary  # cells with a mountain, in plain sight
var rays := []  # every radar observation: {start, dir, exit, exit_dir, echo, fallen: wrecks already down by then}
var sunk_ships := []  # {start, step, length}: wrecks fall and stop deflecting, but older rays did meet them
# Tables for the deduction. Cells are numbers here; a heading is axis * 2, plus 1 when it goes backwards.
var hints := {}  # cell numbers where one hull alone would explain a ray
var id := {}  # cell -> number
var hop := PackedInt32Array()  # [cell * headings + heading] -> next cell, OUT or PEAK
var turned := []  # [ship direction][heading] -> heading after the hull
var placements := {}  # length -> [{cells, halo: cells plus neighbours, step}]
var met := 0  # balloons on the way of the last ray traced
var fleets := []  # the walkers: {ships: placement per fleet slot, at: cell -> slot + 1 or 0}


func _init(p_dims: PackedInt32Array, p_fleet: Array, p_level: int, p_peaks := {}) -> void:
	dims = p_dims
	fleet = p_fleet.duplicate()
	level = p_level
	peaks = p_peaks
	empty = peaks.duplicate()
	cells = Board.all_cells(dims)
	offsets = Board.neighbour_offsets(dims.size())
	steps = Board.directions(dims.size())
	rng.randomize()
	if level >= 1:
		_build_tables()


## Returns {"weapon": "missile", "cell": c}, {"weapon": "radar" or "rocket", "start": s, "dir": d} {"weapon": "lookout", "cell": c, "dir": d}
## or {"weapon": "salvo", "cell": c, "other": c}.
func choose(ammo: Dictionary) -> Dictionary:
	var move := _choose(ammo) if sure.is_empty() else {"weapon": "missile", "cell": sure.keys()[0]}
	if move.weapon != "missile" or ammo.get("missile", 1) > 0:
		return move
	var others := cells.filter(func(c): return _is_unknown(c) and c != move.cell)
	if ammo.get("salvo", 0) > 0 and not others.is_empty():
		move.weapon = "salvo"
		move.other = _pick(others)
		return move
	if ammo.get("lookout", 0) > 0:  # it strikes like a missile
		for h in dims.size() * 2:
			if _open(_add(move.cell, _heading_dir(h))):
				return {"weapon": "lookout", "cell": move.cell, "dir": _heading_dir(h)}
	return _rocket_to(move.cell)


## Only rockets left: a line that reaches the cell, or else any one that can be flown.
func _rocket_to(cell: PackedInt32Array) -> Dictionary:
	for c in [cell] + cells:
		for h in dims.size() * 2:
			var start: PackedInt32Array = c
			while _open(start):
				var back := _add(start, _heading_dir(h ^ 1))
				if not _in_bounds(back):
					return {"weapon": "rocket", "start": start, "dir": _heading_dir(h)}
				start = back
	return {}


func _choose(ammo: Dictionary) -> Dictionary:
	if level >= 2 or (level == 1 and rng.randf() < 0.5):
		var move := _deduce(ammo.get("radar", 0) > 0, ammo.get("lookout", 0) > 0, ammo.get("rocket", 0) > 0, ammo.get("salvo", 0) > 0)
		if not move.is_empty():
			return move
	if level >= 1 and not open_hits.is_empty():
		return {"weapon": "missile", "cell": _target()}
	return {"weapon": "missile", "cell": _pick(cells.filter(_is_unknown))}


## Learns from the event of its own shot, as the match returns it.
func observe(e: Dictionary) -> void:
	for c in e.path if e.get("weapon") == "rocket" else []:
		if c != e.get("cell") and _is_unknown(c):
			empty[c] = true
	if e.has("cell"):
		observe_missile(e.cell, e.result)
	if e.has("more"):
		observe_missile(e.more.cell, e.more.result)
	if e.has("exit"):
		observe_ray(e.start, e.dir, e.exit, e.exit_dir, e.echo)


## Learns from the event of an enemy shot: the lines it gave away.
func overhear(e: Dictionary) -> void:
	lines.append_array(e.get("lines", []))


func observe_missile(cell: PackedInt32Array, result: String) -> void:
	if result == "parried":
		sure[cell] = true
		return
	sure.erase(cell)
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
	lines = lines.filter(func(l): return not ship.keys().any(func(c): return c[l.axis] == l.at))  # most likely it was this one
	fleets.clear()
	var wreck := ship.keys()
	wreck.sort_custom(func(a, b):
		for i in a.size():
			if a[i] != b[i]:
				return a[i] < b[i]
		return false)
	var step: PackedInt32Array = _add(wreck[1], _scale(wreck[0], -1)) if wreck.size() > 1 else _scale(cell, 0)
	sunk_ships.append({"start": wreck[0], "step": step, "length": wreck.size()})


func observe_ray(start: PackedInt32Array, dir: PackedInt32Array, exit: PackedInt32Array, exit_dir: PackedInt32Array, echo := 0) -> void:
	rays.append({"start": start, "dir": dir, "exit": exit, "exit_dir": exit_dir, "echo": echo, "fallen": sunk_ships.size()})
	if level == 0:
		return
	# The wall is half the steps down the line; a single mirror is where the lines in and out cross.
	var c := _add(start, _scale(dir, echo / 2 - 1)) if echo > 0 else start.duplicate()
	if echo == 0:
		for i in c.size():
			if dir[i] != 0:
				c[i] = exit[i]
	# A lookout ray thrown back past its own cell says "somewhere ahead": no single cell to point at.
	if id.has(c) and exit_dir != dir and (echo > 0 or exit_dir != _scale(dir, -1)):
		hints[id[c]] = true
		rays[-1].hint = id[c]


func _target() -> PackedInt32Array:
	var scores := {}
	for hit in open_hits:
		for o in offsets:
			var n := _add(hit, o)
			if _in_bounds(n) and _is_unknown(n):
				var aligned: bool = open_hits.has(_add(hit, _scale(o, -1)))
				scores[n] = scores.get(n, 0) + (10 if aligned else 1)
	return _pick_best(scores)


func _build_tables() -> void:
	for i in cells.size():
		id[cells[i]] = i
	for c in cells:
		for h in dims.size() * 2:
			var next := _add(c, _heading_dir(h))
			hop.append(PEAK if peaks.has(next) else id.get(next, OUT))
	for step in steps:
		var ship := Board.Ship.new()
		var axes := range(dims.size()).filter(func(i): return step[i] != 0)
		if axes.size() == 2:
			ship.axis_a = axes[0]
			ship.axis_b = axes[1]
			ship.mirror = step[axes[0]] * step[axes[1]]
		turned.append(range(dims.size() * 2).map(func(h): return _heading(ship.deflect(_heading_dir(h)))))
	for length in fleet:
		if not placements.has(length):
			placements[length] = []
			for start in cells:
				for s in steps.size() if length > 1 else 1:
					if _in_bounds(_add(start, _scale(steps[s], length - 1))):
						placements[length].append(_placement(start, s, length))


func _placement(start: PackedInt32Array, s: int, length: int) -> Dictionary:
	var body := PackedInt32Array()
	var halo := {}
	for k in length:
		var c := _add(start, _scale(steps[s], k))
		body.append(id[c])
		halo[id[c]] = true
		for o in offsets:
			if id.has(_add(c, o)):
				halo[id[_add(c, o)]] = true
	return {"cells": body, "halo": PackedInt32Array(halo.keys()), "step": s if length > 1 else BALLOON}


## Walks through whole fleets, preferring those that explain every hit, miss and ray, and fires at the
## cell most of them share, or sends the radar or the lookout whose answer would tell them apart best.
## Returns {} if no fleet fits what is known.
func _deduce(has_radar: bool, has_lookout := false, has_rocket := false, has_salvo := false) -> Dictionary:
	var hits := {}
	for c in open_hits:
		hits[id[c]] = true
	var hot := hits.duplicate()  # where to look first: it speeds the walk up without changing its odds
	hot.merge(hints)
	var clues := rays.map(_clue)
	var options := []  # per fleet slot: every placement still possible, and those through a hot cell
	for length in fleet:
		var free: Array = placements[length].filter(func(p):
			var struck := 0
			for c in p.cells:
				if hits.has(c):
					struck += 1
				elif not _is_unknown(cells[c]):
					return false
			return struck < length)  # all hit would be sunk
		if free.is_empty():
			return {}
		var through: Array = free.filter(func(p): return Array(p.cells).any(func(c): return hot.has(c)))
		options.append([free, through])
	while fleets.size() < CHAINS:
		var fresh := _random_fleet(options)
		if fresh.is_empty():
			return {}
		fleets.append(fresh)
	var best := 1 << 30  # fewest unexplained clues seen
	var seen := []
	for turn in ROUNDS * CHAINS:
		if turn >= CHAINS and seen.size() >= ENOUGH:
			break
		var f: Dictionary = fleets[turn % CHAINS]
		var cost := _unexplained(f, hits, clues)
		for i in STEPS:
			var slot := rng.randi_range(0, fleet.size() - 1)
			var free: Array = options[slot][0]
			var through: Array = options[slot][1]
			var guided := not through.is_empty() and rng.randf() < 0.5
			var next: Dictionary = through[rng.randi_range(0, through.size() - 1)] if guided else free[rng.randi_range(0, free.size() - 1)]
			var old: Dictionary = f.ships[slot]
			if next != old and _clear(f.at, next, slot + 1):
				_put(f, slot, next)
				var now := _unexplained(f, hits, clues)
				var odds := exp((cost - now) * STRICT)
				if not through.is_empty():  # undo the bias of the guided picks
					odds *= _pick_odds(old, hot, free, through) / _pick_odds(next, hot, free, through)
				if odds >= 1.0 or rng.randf() < odds:
					cost = now
				else:
					_put(f, slot, old)
			if i % KEEP == 0 and cost <= best and (turn >= CHAINS or i > STEPS / 4):
				if cost < best:
					best = cost
					seen.clear()
				seen.append([f.at.duplicate(), f.ships.duplicate()])
	if seen.is_empty():
		return {}
	var counts := PackedInt32Array()
	counts.resize(cells.size())
	for s in seen:
		for p in s[1]:
			for c in p.cells:
				counts[c] += 1
	for c in open_hits:  # finishing a ship tells more than its bare odds
		for o in offsets:
			var n := _add(c, o)
			if id.has(n):
				counts[id[n]] = int(counts[id[n]] * CHASE)
	var target := -1
	for c in cells.size():
		var ties := int(hints.has(c))  # a tie goes to the cell a ray points at
		if _is_unknown(cells[c]) and (target < 0 or counts[c] * 2 + ties > counts[target] * 2 + int(hints.has(target))):
			target = c
	if has_rocket and hits.is_empty():  # the surest way to find a ship; the hits after that are for the missiles
		var line := _best_rocket(seen)
		return {"weapon": "rocket", "start": line.start, "dir": line.dir}
	if has_lookout and hits.is_empty():  # a missile that also looks around: worth its hit plus its answer
		var look := _best_look(seen, counts)
		if not look.is_empty() and (not has_radar or look.worth >= _best_line(seen).bits):
			return {"weapon": "lookout", "cell": look.cell, "dir": look.dir}
	if has_radar and hits.is_empty():
		var line := _best_line(seen)
		if line.bits >= radar_bits + 2.0 * minf(1.0, float(counts[target]) / seen.size()):
			return {"weapon": "radar", "start": line.start, "dir": line.dir}
	if has_salvo:
		var other := -1
		for c in cells.size():
			if c != target and _is_unknown(cells[c]) and (other < 0 or counts[c] > counts[other]):
				other = c
		if other >= 0:
			return {"weapon": "salvo", "cell": cells[target], "other": cells[other]}
	return {"weapon": "missile", "cell": cells[target]}


func _random_fleet(options: Array) -> Dictionary:
	for attempt in 40:
		var f := {"ships": [], "at": PackedInt32Array()}
		f.at.resize(cells.size())
		for slot in fleet.size():
			var free: Array = options[slot][0]
			for i in 60:
				var p: Dictionary = free[rng.randi_range(0, free.size() - 1)]
				if _clear(f.at, p, 0):
					f.ships.append(p)
					for c in p.cells:
						f.at[c] = slot + 1
					break
			if f.ships.size() <= slot:
				break
		if f.ships.size() == fleet.size():
			return f
	return {}


func _pick_odds(p: Dictionary, hot: Dictionary, free: Array, through: Array) -> float:
	for c in p.cells:
		if hot.has(c):
			return 0.5 / free.size() + 0.5 / through.size()
	return 0.5 / free.size()


## True if nothing but ship `me` lies on or around a placement.
func _clear(at: PackedInt32Array, p: Dictionary, me: int) -> bool:
	for c in p.halo:
		if at[c] != 0 and at[c] != me:
			return false
	return true


func _put(f: Dictionary, slot: int, p: Dictionary) -> void:
	for c in f.ships[slot].cells:
		f.at[c] = 0
	for c in p.cells:
		f.at[c] = slot + 1
	f.ships[slot] = p


## How many clues a fleet fails to explain: hits on nothing, ships on empty cells, no ship where one was heard, rays leaving elsewhere.
func _unexplained(f: Dictionary, hits: Dictionary, clues: Array) -> int:
	var wrong := 0
	for c in hits:
		if f.at[c] == 0:
			wrong += 1
	for p in f.ships:
		for c in p.cells:
			if not hits.has(c) and not _is_unknown(cells[c]):
				wrong += 1
	for l in lines:
		if not f.ships.any(func(p): return Array(p.cells).any(func(c): return cells[c][l.axis] == l.at)):
			wrong += 1
	for clue in clues:
		if not _explains(f, clue):
			wrong += 1
			# Half way there if a hull lies where the ray points. Only fleets still wrong are ranked by
			# this, so the ones that explain everything keep their true odds.
			if clue[4] >= 0 and f.at[clue[4]] == 0:
				wrong += 1
	return wrong


## A ray in numbers: [first cell, heading, answer, wrecks still flying: cell -> direction, hint].
func _clue(ray: Dictionary) -> Array:
	var flying := {}
	for w in sunk_ships.slice(ray.fallen):
		for k in w.length:
			flying[id[_add(w.start, _scale(w.step, k))]] = steps.find(w.step)
	return [id[ray.start], _heading(ray.dir), _answer(id[ray.exit], _heading(ray.exit_dir), ray.echo) if ray.echo >= 0 else TRAPPED, flying, ray.get("hint", -1)]


## What a radar tells: where it left, which way, and the steps if it came home.
func _answer(exit: int, heading: int, echo: int) -> int:
	return (exit * 16 + heading) * 1024 + mini(echo, 1023)


## True if the ray of a clue could have done that through this fleet: whichever way the first two balloons threw it.
func _explains(f: Dictionary, clue: Array) -> bool:
	for luck in 4:
		if _trace(f.at, f.ships, clue[0], clue[1], clue[3], luck | rng.randi() << 2) == clue[2]:
			return true
		if met <= luck / 2:
			return false  # no other way it could have gone
	return false


## `luck`: a bit for each balloon met.
func _trace(at: PackedInt32Array, ships: Array, cell: int, heading: int, flying: Dictionary, luck: int) -> int:
	met = 0
	var headings := dims.size() * 2
	var first := cell
	var h := heading
	for i in Board.MAX_RAY_STEPS:
		if at[cell] != 0 or flying.has(cell):
			var step: int = ships[at[cell] - 1].step if at[cell] != 0 else flying[cell]
			if step == BALLOON:
				h = (h / 2 + 1) % dims.size() * 2 + (luck & 1)
				luck >>= 1
				met += 1
			else:
				h = turned[step][h]
		var next := hop[cell * headings + h]
		if next == PEAK:
			return TRAPPED
		if next == OUT:
			return _answer(cell, h, i + 2 if cell == first and h == heading ^ 1 else 0)
		if next == first and h == heading:
			return TRAPPED
		cell = next
	return TRAPPED


## The radar whose answer splits the likely fleets best: {start, dir, bits}.
func _best_line(seen: Array) -> Dictionary:
	var best := {"bits": -1.0}
	var sample := _sample(seen)
	var headings := dims.size() * 2
	for c in cells.size():
		for h in headings:
			if hop[c * headings + (h ^ 1)] != OUT or peaks.has(cells[c]):
				continue  # not on the edge this heading enters from
			var answers := {}
			for s in sample:
				var a := _trace(s[0], s[1], c, h, {}, rng.randi())
				answers[a] = answers.get(a, 0) + 1
			var bits := _bits(answers, sample.size())
			if bits > best.bits:
				best = {"start": cells[c], "dir": _heading_dir(h), "bits": bits}
	return best


## The rocket worth most: {start, dir, worth}, weighed like a lookout: its answer plus two bits for a sure hit.
func _best_rocket(seen: Array) -> Dictionary:
	var best := {}
	var sample := _sample(seen)
	var headings := dims.size() * 2
	for c in cells.size():
		for h in headings:
			if hop[c * headings + (h ^ 1)] != OUT or peaks.has(cells[c]):
				continue  # not on the edge this heading enters from
			var answers := {}
			for s in sample:
				var at := c
				while at >= 0 and s[0][at] == 0:
					at = hop[at * headings + h]
				at = maxi(at, -1)
				answers[at] = answers.get(at, 0) + 1  # -1: it met nothing
			var worth: float = _bits(answers, sample.size()) + 2.0 * (1.0 - answers.get(-1, 0) / float(sample.size()))
			if best.is_empty() or worth > best.worth:
				best = {"start": cells[c], "dir": _heading_dir(h), "worth": worth}
	return best


## The best lookout among the likeliest cells: {cell, dir, worth}. A sure hit is worth two bits, as for the radar.
func _best_look(seen: Array, counts: PackedInt32Array) -> Dictionary:
	var best := {}
	var sample := _sample(seen)
	var likely := range(cells.size()).filter(func(c): return _is_unknown(cells[c]))
	likely.sort_custom(func(a, b): return counts[a] > counts[b])
	for c in likely.slice(0, LOOKS):
		for h in dims.size() * 2:
			if hop[c * dims.size() * 2 + h] < 0:
				continue
			var answers := {}
			for s in sample:
				var a := -2 if s[0][c] != 0 else _trace(s[0], s[1], c, h, {}, rng.randi())  # -2: a hit, no ray
				answers[a] = answers.get(a, 0) + 1
			var worth: float = _bits(answers, sample.size()) + 2.0 * answers.get(-2, 0) / sample.size()
			if best.is_empty() or worth > best.worth:
				best = {"cell": cells[c], "dir": _heading_dir(h), "worth": worth}
	return best


func _sample(seen: Array) -> Array:
	return seen if seen.size() <= 40 else range(40).map(func(i): return seen[i * seen.size() / 40])


## Entropy of a count of answers: how much hearing one of them tells.
func _bits(answers: Dictionary, total: int) -> float:
	var bits := 0.0
	for n in answers.values():
		bits -= n / float(total) * log(n / float(total)) / log(2)
	return bits


func _heading(dir: PackedInt32Array) -> int:
	for i in dir.size():
		if dir[i] != 0:
			return i * 2 + (1 if dir[i] < 0 else 0)
	return -1


func _heading_dir(h: int) -> PackedInt32Array:
	var dir := PackedInt32Array()
	dir.resize(dims.size())
	dir[h / 2] = -1 if h % 2 else 1
	return dir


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


func _pick_best(scores: Dictionary) -> PackedInt32Array:
	if scores.is_empty():
		return _pick(cells.filter(_is_unknown))
	var top: float = scores.values().max()
	return _pick(scores.keys().filter(func(c): return scores[c] == top))


func _pick(options: Array) -> PackedInt32Array:
	return options[rng.randi_range(0, options.size() - 1)]


func _is_unknown(c: PackedInt32Array) -> bool:
	return not shot.has(c) and not empty.has(c)


func _open(c: PackedInt32Array) -> bool:
	return _in_bounds(c) and not peaks.has(c)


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
