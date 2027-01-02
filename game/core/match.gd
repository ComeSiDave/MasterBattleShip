extends RefCounted
## Match arbiter: the whole truth of a duel between side 0 and side 1.
## Every ship carries its own ammo: when it sinks, what it had left is lost.
## Players (human view or AI) change the match only through commands. Every accepted command is
## logged, and the log plus the seed rebuild the same match exactly: see `replay`.

const Board := preload("res://core/board.gd")
const Rules := preload("res://core/match_rules.gd")
const FORMAT := 7

var rules: Resource  # match_rules.gd
var rng_seed: int
var rng := RandomNumberGenerator.new()
var sides: Array = []  # {board, fleet: ship lengths, weapons, ammo: for each ship, in fleet order, its shots left by weapon, rays: [{start, dir, exit, exit_dir, echo, path, dropped, rocket}],
## parried: cells where the flak stopped a shot, so a ship is there; lines: [{axis, at, ship}] rows and columns where it heard an enemy ship}
var turn := 0
var winner := -1  # -1 while the match is on
var commands: Array = []  # accepted commands, JSON-friendly (plain int arrays)


func _init(p_rules: Resource, p_seed: int) -> void:
	rules = p_rules
	rng_seed = p_seed
	rng.seed = p_seed
	for i in 2:
		var own: bool = i == 1 and not rules.enemy_fleet.is_empty()
		var weapons := Array(rules.enemy_weapons if own else rules.weapons)
		var lengths := Array(rules.enemy_fleet if own else rules.fleet)
		sides.append({
			"board": Board.new(rules.size),
			"fleet": lengths,
			"weapons": weapons,
			"ammo": range(lengths.size()).map(func(k): return rules.loadout(lengths[k], weapons[k])),
			"rays": [],
			"parried": {},
			"lines": [],
		})
		sides[i].board.luck = rng
		if rules.peaks > 0:
			sides[i].board.raise_peaks(rules.peaks, rng)


static func replay(p_rules: Resource, p_seed: int, p_commands: Array):
	var m = new(p_rules, p_seed)
	for c in p_commands:
		m.apply(c)
	return m


func is_over() -> bool:
	return winner != -1


func fleet_ready(side: int) -> bool:
	return sides[side].board.ships.size() == sides[side].fleet.size()


## Shots a side has left, by weapon. Sunk ships do not count.
func arsenal(side: int) -> Dictionary:
	var out := {}
	for weapon in rules.shots():
		out[weapon] = 0
	var ships: Array = sides[side].board.ships
	for i in ships.size():
		if not ships[i].is_sunk():
			for weapon in sides[side].ammo[i]:
				out[weapon] += sides[side].ammo[i][weapon]
	return out


## Shots that can still damage a ship (a lookout comes down in a missile).
func strikes(side: int) -> int:
	var left := arsenal(side)
	return Rules.STRIKERS.reduce(func(sum, weapon): return sum + left[weapon], 0)


## Missiles that went down with the ships of a side.
func wasted(side: int) -> int:
	var out := 0
	for i in sides[side].fleet.size():
		if sides[side].board.ships[i].is_sunk():
			for weapon in Rules.STRIKERS:
				out += sides[side].ammo[i].get(weapon, 0)
	return out


## Why the loser lost: "resigned", "sunk" (whole fleet) or "dry" (ships afloat with no shots that strike). "" while the match is on.
func defeat() -> String:
	if not is_over():
		return ""
	if commands[-1].type == "resign":
		return "resigned"
	return "sunk" if sides[1 - winner].board.all_sunk() else "dry"


## Applies a command dictionary. Returns the event it produced, or {} if it was refused.
func apply(c: Dictionary) -> Dictionary:
	var side := int(c.get("side", 0))  # JSON gives floats back
	match c.get("type"):
		"place_random":
			sides[side].board.place_random_fleet(sides[side].fleet, rng)
			return _log(c, {})
		"place":
			var board = sides[side].board
			if fleet_ready(side) or not board.place_ship(_v(c.start), _v(c.step), sides[side].fleet[board.ships.size()]):
				return {}
			return _log(c, {})
		"clear":
			sides[side].board.clear()
			return _log(c, {})
		"missile", "lookout":
			return _missile(c)
		"radar":
			return _radar(c)
		"rocket":
			return _rocket(c)
		"salvo":
			return _salvo(c)
		"resign":
			if is_over():
				return {}
			winner = 1 - side
			return _log(c, {})
	push_error("Unknown command %s" % c)
	return {}


# --- Command helpers for callers: they build the dictionary and apply it ---

func place_random(side: int) -> void:
	apply({"type": "place_random", "side": side})


func place_ship(side: int, start: PackedInt32Array, step: PackedInt32Array) -> bool:
	return not apply({"type": "place", "side": side, "start": Array(start), "step": Array(step)}).is_empty()


func clear_fleet(side: int) -> void:
	apply({"type": "clear", "side": side})


func resign(side: int) -> void:
	apply({"type": "resign", "side": side})


func fire_missile(cell: PackedInt32Array) -> Dictionary:
	return apply({"type": "missile", "cell": Array(cell)})


func fire_radar(start: PackedInt32Array, dir: PackedInt32Array) -> Dictionary:
	return apply({"type": "radar", "start": Array(start), "dir": Array(dir)})


func fire_lookout(cell: PackedInt32Array, dir: PackedInt32Array) -> Dictionary:
	return apply({"type": "lookout", "cell": Array(cell), "dir": Array(dir)})


func fire_rocket(start: PackedInt32Array, dir: PackedInt32Array) -> Dictionary:
	return apply({"type": "rocket", "start": Array(start), "dir": Array(dir)})


func fire_salvo(cell: PackedInt32Array, other: PackedInt32Array) -> Dictionary:
	return apply({"type": "salvo", "cell": Array(cell), "other": Array(other)})


## Fires what a player or the AI chose: {weapon, cell} for a missile, {weapon, cell, other} for a salvo, {weapon, start, dir} for a radar or a rocket, {weapon, cell, dir} for a lookout.
func play(move: Dictionary) -> Dictionary:
	match move.weapon:
		"radar":
			return fire_radar(move.start, move.dir)
		"lookout":
			return fire_lookout(move.cell, move.dir)
		"rocket":
			return fire_rocket(move.start, move.dir)
		"salvo":
			return fire_salvo(move.cell, move.other)
	return fire_missile(move.cell)


## Everything needed to rebuild the match, ready for JSON.
func to_dict() -> Dictionary:
	return {
		"format": FORMAT,
		"seed": rng_seed,
		"rules": {"size": Array(rules.size), "fleet": Array(rules.fleet), "weapons": Array(rules.weapons), "enemy_fleet": Array(rules.enemy_fleet), "enemy_weapons": Array(rules.enemy_weapons), "peaks": rules.peaks, "shots": rules.shots()},
		"commands": commands,
		"winner": winner,
	}


static func from_dict(d: Dictionary):
	var r: Resource = load("res://core/match_rules.gd").new()
	r.size = PackedInt32Array(d.rules.size)
	r.fleet = PackedInt32Array(d.rules.fleet)
	r.weapons = PackedStringArray(d.rules.weapons)
	r.enemy_fleet = PackedInt32Array(d.rules.enemy_fleet)
	r.enemy_weapons = PackedStringArray(d.rules.enemy_weapons)
	r.peaks = int(d.rules.get("peaks", 0))
	for weapon in d.rules.shots:
		r.set(weapon + "s", int(d.rules.shots[weapon]))
	return replay(r, int(d.seed), d.commands)


## Saves the match log under user://matches/ and returns the file path.
func save() -> String:
	DirAccess.make_dir_recursive_absolute("user://matches")
	var path := "user://matches/%s_%d.json" % [Time.get_datetime_string_from_system().replace(":", "-"), rng_seed]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(to_dict()))
	return path


# --- Turns ---

## A missile, or a lookout: a missile that on a miss sends a radar ray from the cell where it fell.
func _missile(c: Dictionary) -> Dictionary:
	var me: Dictionary = sides[turn]
	var opp: Dictionary = sides[1 - turn]
	var cell := _v(c.cell)
	var shooter := _shooter(c.type)
	if is_over() or shooter < 0 or not _open(opp.board, cell) or opp.board.shots.has(cell):
		return {}
	if c.type == "lookout" and not _open(opp.board, opp.board._offset(cell, _v(c.dir), 1)):
		return {}  # it would look straight off the board, or into a mountain
	me.ammo[shooter][c.type] -= 1
	var event := _strike(cell, shooter)
	event.merge({"weapon": c.type, "side": turn})
	if event.result == "miss" and c.type == "lookout":
		event.merge(_cast(cell, _v(c.dir), true))
	return _log(c, _end_turn(event))


## A cell of the sky, with no mountain in it.
func _open(board, cell: PackedInt32Array) -> bool:
	return board.in_bounds(cell) and not board.peaks.has(cell)


## A rocket skims straight in from the edge, past the cells already hit, and strikes the first hull it meets, or ends on a mountain.
## No `cell` in the event: it met no ship, the whole path is empty.
func _rocket(c: Dictionary) -> Dictionary:
	var me: Dictionary = sides[turn]
	var board = sides[1 - turn].board
	var start := _v(c.start)
	var dir := _v(c.dir)
	var shooter := _shooter("rocket")
	if is_over() or shooter < 0 or not _open(board, start) or board.in_bounds(board._offset(start, dir, -1)):
		return {}
	me.ammo[shooter]["rocket"] -= 1
	var path: Array[PackedInt32Array] = []
	var pos := start
	var struck := false
	while _open(board, pos):
		path.append(pos)
		if board.occupied.has(pos) and not board.shots.has(pos):
			struck = true
			break
		pos = board._offset(pos, dir, 1)
	# For the chart it is a ray that goes straight through, or one that never comes out.
	me.rays.append({"start": start, "dir": dir, "exit": path[-1], "exit_dir": dir, "echo": -1 if board.in_bounds(pos) else 0, "path": path, "dropped": false, "rocket": true})
	var event := _strike(pos, shooter) if struck else {"result": "miss"}
	event.merge({"weapon": "rocket", "side": turn, "start": start, "dir": dir, "path": path})
	return _log(c, _end_turn(event))


## Two missiles at once, but the flash tells the enemy the row of the ship that fires them.
func _salvo(c: Dictionary) -> Dictionary:
	var board = sides[1 - turn].board
	var cell := _v(c.cell)
	var other := _v(c.other)
	var shooter := _shooter("salvo")
	if is_over() or shooter < 0 or cell == other or [cell, other].any(func(p): return not _open(board, p) or board.shots.has(p)):
		return {}
	sides[turn].ammo[shooter].salvo -= 1
	var event := _strike(cell, shooter)
	event.more = _strike(other, shooter)
	if event.more.has("lines"):
		event.lines = event.more.lines
	event.merge({"weapon": "salvo", "side": turn})
	_betray(event, shooter, 1)
	return _log(c, _end_turn(event))


## A shot lands on a cell: {cell, result}, and the weapon lost if a ship went down: the wreck shows it.
## The defences answer by themselves: the flak stops a shot that would hit ("parried": the cell stays whole, but now
## the enemy knows a ship is there), the listener hears from which column a hit was fired.
func _strike(cell: PackedInt32Array, shooter: int) -> Dictionary:
	var opp: Dictionary = sides[1 - turn]
	var flak := _shooter("flak", 1 - turn)
	if flak >= 0 and opp.board.occupied.has(cell):
		opp.ammo[flak].flak -= 1
		opp.parried[cell] = true
		return {"cell": cell, "result": "parried"}
	opp.parried.erase(cell)
	var out := {"cell": cell, "result": opp.board.fire_missile(cell)}
	var listener := _shooter("listener", 1 - turn)  # of a ship already hit it would say nothing new: the charge is kept
	if out.result == "hit" and listener >= 0 and sides[turn].board.ships[shooter].hits.is_empty() and _betray(out, shooter, 0):
		opp.ammo[listener].listener -= 1
	if out.result == "sunk":
		for i in opp.board.ships.size():
			if opp.board.ships[i].cells.has(cell):
				out.lost = opp.weapons[i]
	return out


## Tells the enemy a line where the middle of a ship lies: its column (axis 0) or its row (axis 1). False if it knew already.
func _betray(event: Dictionary, shooter: int, axis: int) -> bool:
	var cells: Array = sides[turn].board.ships[shooter].cells
	var line := {"axis": axis, "at": cells[cells.size() / 2][axis], "ship": shooter}
	var known: Array = sides[1 - turn].lines
	if known.has(line):
		return false
	known.append(line)
	event.get_or_add("lines", []).append({"axis": line.axis, "at": line.at})  # not which ship: that stays with the match
	return true


func _radar(c: Dictionary) -> Dictionary:
	var me: Dictionary = sides[turn]
	var opp: Dictionary = sides[1 - turn]
	var start := _v(c.start)
	var shooter := _shooter("radar")
	if is_over() or shooter < 0 or not _open(opp.board, start):
		return {}
	me.ammo[shooter]["radar"] -= 1
	var event := _cast(start, _v(c.dir))
	event.merge({"weapon": "radar", "side": turn})
	return _log(c, _end_turn(event))


## Sends a ray through the enemy sky, from the edge or from a dropped lookout, and records it. Returns the ray with its number `n`.
func _cast(start: PackedInt32Array, dir: PackedInt32Array, dropped := false) -> Dictionary:
	var t: Dictionary = sides[1 - turn].board.trace_ray(start, dir)
	var rays: Array = sides[turn].rays
	rays.append({"start": start, "dir": dir, "exit": t.exit, "exit_dir": t.exit_dir, "echo": t.echo, "path": t.path, "dropped": dropped})
	var out: Dictionary = rays[-1].duplicate()
	out.n = rays.size()
	return out


## The ship that fires: among those afloat with ammo, the most damaged one, whose shots are the first at risk.
## ponytail: chosen for the player; they choose the weapon, not which of two equal ships fires it.
func _shooter(weapon: String, side := turn) -> int:
	var best := -1
	var ships: Array = sides[side].board.ships
	for i in ships.size():
		if sides[side].ammo[i].get(weapon, 0) > 0 and not ships[i].is_sunk():
			if best < 0 or ships[i].hits.size() > ships[best].hits.size():
				best = i
	return best


## Win checks after a shot: a side with no ships or no shots that strike left has lost. Then the turn passes. The event gets the winner (-1 if none).
func _end_turn(event: Dictionary) -> Dictionary:
	if strikes(1 - turn) == 0:  # a sunk fleet has none either
		winner = turn
	elif strikes(turn) == 0:
		winner = 1 - turn
	else:
		turn = 1 - turn
	event.winner = winner
	return event


func _log(c: Dictionary, event: Dictionary) -> Dictionary:
	commands.append(c)
	return event if not event.is_empty() else {"ok": true}


static func _v(a) -> PackedInt32Array:
	return PackedInt32Array(a)
