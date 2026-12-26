extends "res://tests/base_test.gd"

const Match := preload("res://core/match.gd")
const AI := preload("res://core/ai.gd")
const RULES := preload("res://data/default_rules.tres")


## Two deductive AIs play a whole match through commands only.
func _ai_match(match_seed: int) -> Match:
	var m := Match.new(RULES, match_seed)
	m.place_random(0)
	m.place_random(1)
	var ais := [AI.new(RULES.size, Array(RULES.fleet), 2), AI.new(RULES.size, Array(RULES.fleet), 2)]
	for i in 2:
		ais[i].rng.seed = match_seed + i
	for step in 1000:
		if m.is_over():
			break
		var side := m.turn
		var move: Dictionary = ais[side].choose(m.arsenal(side))
		if move.weapon == "radar":
			var e := m.fire_radar(move.start, move.dir)
			ais[side].observe_ray(move.start, move.dir, e.exit, e.exit_dir, e.echo)
		else:
			ais[side].observe_missile(move.cell, m.fire_missile(move.cell).result)
	return m


## A comparable picture of the whole state: fleets, shots, ammo, rays, turn, winner.
func _snapshot(m: Match) -> String:
	var parts := []
	for s in m.sides:
		var fleet := []
		for ship in s.board.ships:
			fleet.append([Array(ship.cells), ship.hits.keys()])
		parts.append([fleet, s.board.shots, s.ammo, s.rays])
	parts.append([m.turn, m.winner])
	return var_to_str(parts)


func test_ai_match_ends_with_a_winner() -> void:
	var m := _ai_match(7)
	expect(m.is_over(), "the match ends")
	expect(m.winner == 0 or m.winner == 1, "someone wins")


func test_replay_rebuilds_the_same_match() -> void:
	var m := _ai_match(42)
	var again = Match.replay(RULES, 42, m.commands)
	expect(_snapshot(again) == _snapshot(m), "seed + commands give the same state")


func test_json_round_trip_rebuilds_the_same_match() -> void:
	var m := _ai_match(99)
	var back = Match.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	expect(_snapshot(back) == _snapshot(m), "the saved log replays to the same state")


func test_same_seed_places_the_same_fleets() -> void:
	var a := Match.new(RULES, 5)
	var b := Match.new(RULES, 5)
	for m in [a, b]:
		m.place_random(0)
		m.place_random(1)
	expect(_snapshot(a) == _snapshot(b), "random placement depends only on the seed")


func test_refused_moves_are_not_logged() -> void:
	var m := Match.new(RULES, 1)
	m.place_random(0)
	m.place_random(1)
	m.fire_missile(PackedInt32Array([0, 0]))  # side 0
	m.fire_missile(PackedInt32Array([0, 0]))  # side 1
	var logged := m.commands.size()
	expect(m.fire_missile(PackedInt32Array([0, 0])).is_empty(), "same cell twice is refused")
	expect(m.fire_missile(PackedInt32Array([10, 0])).is_empty(), "cell off the board is refused")
	expect(m.place_ship(0, PackedInt32Array([0, 0]), PackedInt32Array([1, 0])) == false, "a full fleet takes no more ships")
	expect(m.commands.size() == logged, "refused commands leave no trace")
	expect(m.turn == 0, "a refused move keeps the turn")


func test_running_out_of_missiles_loses() -> void:
	var rules: Resource = RULES.duplicate()
	rules.missiles = 1
	var m := Match.new(rules, 3)
	m.place_random(0)
	m.place_random(1)
	var e := {}
	for x in 3:  # one missile on each of the three missile ships
		e = m.fire_missile(PackedInt32Array([x, 9]))
		if not m.is_over():
			m.turn = 0
	expect(e.winner == 1, "side 0 used its last missile without sinking the fleet: side 1 wins")
	expect(m.defeat() == "dry", "its missile ships still fly, empty")
	expect(m.fire_missile(PackedInt32Array([0, 0])).is_empty(), "no moves after the end")


func test_radar_needs_ammo() -> void:
	var rules: Resource = RULES.duplicate()
	rules.radars = 0
	var m := Match.new(rules, 3)
	expect(m.fire_radar(PackedInt32Array([0, 0]), PackedInt32Array([0, 1])).is_empty(), "no radar left: refused")


## Both fleets at the same known place: ship i lies along row 2 * i, from column A.
func _lined_up(rules: Resource) -> Match:
	var m := Match.new(rules, 1)
	for side in 2:
		for i in rules.fleet.size():
			expect(m.place_ship(side, PackedInt32Array([0, 2 * i]), PackedInt32Array([1, 0])), "ship placed")
	return m


func _sink(m: Match, ship: int) -> Dictionary:
	var e := {}
	for x in RULES.fleet[ship]:
		e = m.fire_missile(PackedInt32Array([x, 2 * ship]))
		if not m.is_over():
			m.fire_missile(PackedInt32Array([9, m.sides[0].board.shots.size()]))  # side 1 misses
	return e


func test_sinking_a_radar_ship_takes_its_radars() -> void:
	var m := _lined_up(RULES)
	var e := _sink(m, 1)
	expect(e.result == "sunk" and e.lost == "radar", "the wreck shows its weapon")
	expect(m.arsenal(1).radar == RULES.radars, "one radar ship left, with its own ammo")
	_sink(m, 3)
	expect(m.arsenal(1).radar == 0, "no radar ship, no radar")
	m.turn = 1
	expect(m.fire_radar(PackedInt32Array([0, 9]), PackedInt32Array([1, 0])).is_empty(), "blind: refused")


func test_losing_every_missile_ship_loses() -> void:
	var m := _lined_up(RULES)
	_sink(m, 4)
	_sink(m, 2)
	expect(not m.is_over() and m.defeat() == "", "one missile ship still fires")
	var e := _sink(m, 0)
	expect(e.winner == 0 and not m.sides[1].board.all_sunk(), "disarmed with radar ships still flying")
	expect(m.defeat() == "disarmed", "and the match says why")


func test_the_damaged_ship_fires_first() -> void:
	var m := _lined_up(RULES)
	m.fire_missile(PackedInt32Array([9, 9]))
	m.fire_missile(PackedInt32Array([0, 4]))  # side 1 hits ship 2 of side 0
	m.fire_missile(PackedInt32Array([9, 8]))
	expect(m.sides[0].ammo[2] == RULES.missiles - 1, "the shot at risk goes first")
