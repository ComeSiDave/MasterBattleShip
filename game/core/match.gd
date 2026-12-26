extends RefCounted
## Match arbiter: the whole truth of a duel between side 0 and side 1.
## Every ship is a weapon with its own ammo: when it sinks, both are lost.
## Players (human view or AI) change the match only through commands. Every accepted command is
## logged, and the log plus the seed rebuild the same match exactly: see `replay`.

const Board := preload("res://core/board.gd")
const FORMAT := 5

var rules: Resource  # match_rules.gd
var rng_seed: int
var rng := RandomNumberGenerator.new()
var sides: Array = []  # {board, fleet: ship lengths, weapons, ammo: shots left to each ship, in fleet order, rays: [{start, dir, exit, exit_dir, echo, path, dropped, rocket}]}
var turn := 0
var winner := -1  # -1 while the match is on
var commands: Array = []  # accepted commands, JSON-friendly (plain int arrays)


func _init(p_rules: Resource, p_seed: int) -> void:
	rules = p_rules
	rng_seed = p_seed
	rng.seed = p_seed
	var shots: Dictionary = rules.shots()
	for i in 2:
		var own: bool = i == 1 and not rules.enemy_fleet.is_empty()
		var weapons := Array(rules.enemy_weapons if own else rules.weapons)
		var lengths := Array(rules.enemy_fleet if own else rules.fleet)
		sides.append({
			"board": Board.new(rules.size),
			"fleet": lengths,
			"weapons": weapons,
			"ammo": range(lengths.size()).map(func(k): return shots[weapons[k]] * lengths[k]),
			"rays": [],
		})


static func replay(p_rules: Resource, p_seed: int, p_commands: Array):
	var m = new(p_rules, p_seed)
	for c in p_commands:
		m.apply(c)
	return m


func is_over() -> bool:
	return winner != -1


func fleet_ready(side: int) -> bool:
	return sides[side].board.ships.size() == sides[side].fleet.size()


## Shots a side can still fire: {missile, radar, lookout, rocket}. Sunk ships do not count.
func arsenal(side: int) -> Dictionary:
	var out := {"missile": 0, "radar": 0, "lookout": 0, "rocket": 0}
	var ships: Array = sides[side].board.ships
	for i in ships.size():
		if not ships[i].is_sunk():
			out[sides[side].weapons[i]] += sides[side].ammo[i]
	return out


## Shots that can still damage a ship: all but the radars (a lookout comes down in a missile).
func strikes(side: int) -> int:
	var left := arsenal(side)
	return left.missile + left.lookout + left.rocket


## Missiles that went down with the ships of a side.
func wasted(side: int) -> int:
	var out := 0
	for i in sides[side].fleet.size():
		if sides[side].weapons[i] != "radar" and sides[side].board.ships[i].is_sunk():
			out += sides[side].ammo[i]
	return out


## Why the loser lost: "sunk" (whole fleet), "disarmed" (no missile ship afloat) or "dry" (missile ships with no shots). "" while the match is on.
func defeat() -> String:
	if not is_over():
		return ""
	var board = sides[1 - winner].board
	if board.all_sunk():
		return "sunk"
	for i in board.ships.size():
		if sides[1 - winner].weapons[i] != "radar" and not board.ships[i].is_sunk():
			return "dry"
	return "disarmed"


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
	push_error("Unknown command %s" % c)
	return {}


# --- Command helpers for callers: they build the dictionary and apply it ---

func place_random(side: int) -> void:
	apply({"type": "place_random", "side": side})


func place_ship(side: int, start: PackedInt32Array, step: PackedInt32Array) -> bool:
	return not apply({"type": "place", "side": side, "start": Array(start), "step": Array(step)}).is_empty()


func clear_fleet(side: int) -> void:
	apply({"type": "clear", "side": side})


func fire_missile(cell: PackedInt32Array) -> Dictionary:
	return apply({"type": "missile", "cell": Array(cell)})


func fire_radar(start: PackedInt32Array, dir: PackedInt32Array) -> Dictionary:
	return apply({"type": "radar", "start": Array(start), "dir": Array(dir)})


func fire_lookout(cell: PackedInt32Array, dir: PackedInt32Array) -> Dictionary:
	return apply({"type": "lookout", "cell": Array(cell), "dir": Array(dir)})


func fire_rocket(start: PackedInt32Array, dir: PackedInt32Array) -> Dictionary:
	return apply({"type": "rocket", "start": Array(start), "dir": Array(dir)})


## Fires what a player or the AI chose: {weapon, cell} for a missile, {weapon, start, dir} for a radar or a rocket, {weapon, cell, dir} for a lookout.
func play(move: Dictionary) -> Dictionary:
	match move.weapon:
		"radar":
			return fire_radar(move.start, move.dir)
		"lookout":
			return fire_lookout(move.cell, move.dir)
		"rocket":
			return fire_rocket(move.start, move.dir)
	return fire_missile(move.cell)


## Everything needed to rebuild the match, ready for JSON.
func to_dict() -> Dictionary:
	return {
		"format": FORMAT,
		"seed": rng_seed,
		"rules": {"size": Array(rules.size), "fleet": Array(rules.fleet), "weapons": Array(rules.weapons), "enemy_fleet": Array(rules.enemy_fleet), "enemy_weapons": Array(rules.enemy_weapons),
			"missiles": rules.missiles, "radars": rules.radars, "lookouts": rules.lookouts, "rockets": rules.rockets},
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
	r.missiles = int(d.rules.missiles)
	r.radars = int(d.rules.radars)
	r.lookouts = int(d.rules.lookouts)
	r.rockets = int(d.rules.rockets)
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
	if is_over() or shooter < 0 or not opp.board.in_bounds(cell) or opp.board.shots.has(cell):
		return {}
	if c.type == "lookout" and not opp.board.in_bounds(opp.board._offset(cell, _v(c.dir), 1)):
		return {}  # it would look straight off the board
	me.ammo[shooter] -= 1
	var event := _strike(cell)
	event.merge({"weapon": c.type, "side": turn})
	if event.result == "miss" and c.type == "lookout":
		event.merge(_cast(cell, _v(c.dir), true))
	return _log(c, _end_turn(event))


## A rocket skims straight in from the edge, past the cells already hit, and strikes the first hull it meets.
## No `cell` in the event: it met nothing, the whole line is empty.
func _rocket(c: Dictionary) -> Dictionary:
	var me: Dictionary = sides[turn]
	var board = sides[1 - turn].board
	var start := _v(c.start)
	var dir := _v(c.dir)
	var shooter := _shooter("rocket")
	if is_over() or shooter < 0 or not board.in_bounds(start) or board.in_bounds(board._offset(start, dir, -1)):
		return {}
	me.ammo[shooter] -= 1
	var path: Array[PackedInt32Array] = []
	var pos := start
	while board.in_bounds(pos):
		path.append(pos)
		if board.occupied.has(pos) and not board.shots.has(pos):
			break
		pos = board._offset(pos, dir, 1)
	var struck: bool = board.in_bounds(pos)
	# For the chart it is a ray that goes straight through, or one that never comes out.
	me.rays.append({"start": start, "dir": dir, "exit": path[-1], "exit_dir": dir, "echo": -1 if struck else 0, "path": path, "dropped": false, "rocket": true})
	var event := _strike(pos) if struck else {"result": "miss"}
	event.merge({"weapon": "rocket", "side": turn, "start": start, "dir": dir, "path": path})
	return _log(c, _end_turn(event))


## A shot lands on a cell: {cell, result}, and the weapon lost if a ship went down: the wreck shows it.
func _strike(cell: PackedInt32Array) -> Dictionary:
	var opp: Dictionary = sides[1 - turn]
	var out := {"cell": cell, "result": opp.board.fire_missile(cell)}
	if out.result == "sunk":
		for i in opp.board.ships.size():
			if opp.board.ships[i].cells.has(cell):
				out.lost = opp.weapons[i]
	return out


func _radar(c: Dictionary) -> Dictionary:
	var me: Dictionary = sides[turn]
	var opp: Dictionary = sides[1 - turn]
	var start := _v(c.start)
	var shooter := _shooter("radar")
	if is_over() or shooter < 0 or not opp.board.in_bounds(start):
		return {}
	me.ammo[shooter] -= 1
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
func _shooter(weapon: String) -> int:
	var best := -1
	var ships: Array = sides[turn].board.ships
	for i in ships.size():
		if sides[turn].weapons[i] == weapon and sides[turn].ammo[i] > 0 and not ships[i].is_sunk():
			if best < 0 or ships[i].hits.size() > ships[best].hits.size():
				best = i
	return best


## Win checks after a shot: a side with no ships or no missiles left has lost. Then the turn passes. The event gets the winner (-1 if none).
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
