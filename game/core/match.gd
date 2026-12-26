extends RefCounted
## Match arbiter: the whole truth of a duel between side 0 and side 1.
## Every ship is a weapon with its own ammo: when it sinks, both are lost.
## Players (human view or AI) change the match only through commands. Every accepted command is
## logged, and the log plus the seed rebuild the same match exactly: see `replay`.

const Board := preload("res://core/board.gd")
const FORMAT := 2

var rules: Resource  # match_rules.gd
var rng_seed: int
var rng := RandomNumberGenerator.new()
var sides: Array = []  # {board, ammo: shots left to each ship, in fleet order, rays: [{start, dir, exit, exit_dir, echo, path}]}
var turn := 0
var winner := -1  # -1 while the match is on
var commands: Array = []  # accepted commands, JSON-friendly (plain int arrays)


func _init(p_rules: Resource, p_seed: int) -> void:
	rules = p_rules
	rng_seed = p_seed
	rng.seed = p_seed
	for i in 2:
		sides.append({
			"board": Board.new(rules.size),
			"ammo": Array(rules.weapons).map(func(w): return rules.missiles if w == "missile" else rules.radars),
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
	return sides[side].board.ships.size() == rules.fleet.size()


## Shots a side can still fire: {missile, radar}. Sunk ships do not count.
func arsenal(side: int) -> Dictionary:
	var out := {"missile": 0, "radar": 0}
	var ships: Array = sides[side].board.ships
	for i in ships.size():
		if not ships[i].is_sunk():
			out[rules.weapons[i]] += sides[side].ammo[i]
	return out


## Why the loser lost: "sunk" (whole fleet), "disarmed" (no missile ship afloat) or "dry" (missile ships with no shots). "" while the match is on.
func defeat() -> String:
	if not is_over():
		return ""
	var board = sides[1 - winner].board
	if board.all_sunk():
		return "sunk"
	for i in board.ships.size():
		if rules.weapons[i] == "missile" and not board.ships[i].is_sunk():
			return "dry"
	return "disarmed"


## Applies a command dictionary. Returns the event it produced, or {} if it was refused.
func apply(c: Dictionary) -> Dictionary:
	var side := int(c.get("side", 0))  # JSON gives floats back
	match c.get("type"):
		"place_random":
			sides[side].board.place_random_fleet(Array(rules.fleet), rng)
			return _log(c, {})
		"place":
			var board = sides[side].board
			if fleet_ready(side) or not board.place_ship(_v(c.start), _v(c.step), rules.fleet[board.ships.size()]):
				return {}
			return _log(c, {})
		"clear":
			sides[side].board.clear()
			return _log(c, {})
		"missile":
			return _missile(c)
		"radar":
			return _radar(c)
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


## Everything needed to rebuild the match, ready for JSON.
func to_dict() -> Dictionary:
	return {
		"format": FORMAT,
		"seed": rng_seed,
		"rules": {"size": Array(rules.size), "fleet": Array(rules.fleet), "weapons": Array(rules.weapons), "missiles": rules.missiles, "radars": rules.radars},
		"commands": commands,
		"winner": winner,
	}


static func from_dict(d: Dictionary):
	var r: Resource = load("res://core/match_rules.gd").new()
	r.size = PackedInt32Array(d.rules.size)
	r.fleet = PackedInt32Array(d.rules.fleet)
	r.weapons = PackedStringArray(d.rules.weapons)
	r.missiles = int(d.rules.missiles)
	r.radars = int(d.rules.radars)
	return replay(r, int(d.seed), d.commands)


## Saves the match log under user://matches/ and returns the file path.
func save() -> String:
	DirAccess.make_dir_recursive_absolute("user://matches")
	var path := "user://matches/%s_%d.json" % [Time.get_datetime_string_from_system().replace(":", "-"), rng_seed]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(to_dict()))
	return path


# --- Turns ---

func _missile(c: Dictionary) -> Dictionary:
	var me: Dictionary = sides[turn]
	var opp: Dictionary = sides[1 - turn]
	var cell := _v(c.cell)
	var shooter := _shooter("missile")
	if is_over() or shooter < 0 or not opp.board.in_bounds(cell) or opp.board.shots.has(cell):
		return {}
	me.ammo[shooter] -= 1
	var result: String = opp.board.fire_missile(cell)
	var event := {"weapon": "missile", "side": turn, "cell": cell, "result": result}
	if result == "sunk":  # the wreck shows which weapon it carried
		for i in opp.board.ships.size():
			if opp.board.ships[i].cells.has(cell):
				event.lost = rules.weapons[i]
	return _log(c, _end_turn(event))


func _radar(c: Dictionary) -> Dictionary:
	var me: Dictionary = sides[turn]
	var opp: Dictionary = sides[1 - turn]
	var start := _v(c.start)
	var shooter := _shooter("radar")
	if is_over() or shooter < 0 or not opp.board.in_bounds(start):
		return {}
	me.ammo[shooter] -= 1
	var t: Dictionary = opp.board.trace_ray(start, _v(c.dir))
	var ray := {"start": start, "dir": _v(c.dir), "exit": t.exit, "exit_dir": t.exit_dir, "echo": t.echo, "path": t.path}
	me.rays.append(ray)
	var event := ray.duplicate()
	event.merge({"weapon": "radar", "side": turn, "n": me.rays.size()})
	return _log(c, _end_turn(event))


## The ship that fires: among those afloat with ammo, the most damaged one, whose shots are the first at risk.
## ponytail: chosen for the player; they will choose once ships carry weapons that differ.
func _shooter(weapon: String) -> int:
	var best := -1
	var ships: Array = sides[turn].board.ships
	for i in ships.size():
		if rules.weapons[i] == weapon and sides[turn].ammo[i] > 0 and not ships[i].is_sunk():
			if best < 0 or ships[i].hits.size() > ships[best].hits.size():
				best = i
	return best


## Win checks after a shot: a side with no ships or no missiles left has lost. Then the turn passes. The event gets the winner (-1 if none).
func _end_turn(event: Dictionary) -> Dictionary:
	if arsenal(1 - turn).missile == 0:  # a sunk fleet has none either
		winner = turn
	elif arsenal(turn).missile == 0:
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
