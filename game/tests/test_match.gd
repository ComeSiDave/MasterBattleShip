extends "res://tests/base_test.gd"

const Match := preload("res://core/match.gd")
const AI := preload("res://core/ai.gd")
const RULES := preload("res://data/default_rules.tres")


## Two deductive AIs play a whole match through commands only.
func _ai_match(match_seed: int, rules: Resource = RULES) -> Match:
	var m := Match.new(rules, match_seed)
	m.place_random(0)
	m.place_random(1)
	var ais := [AI.new(rules.size, m.sides[1].fleet, 2), AI.new(rules.size, m.sides[0].fleet, 2)]
	for i in 2:
		ais[i].rng.seed = match_seed + i
	for step in 1000:
		if m.is_over():
			break
		var side := m.turn
		var move: Dictionary = ais[side].choose(m.arsenal(side))
		ais[side].observe(m.play(move))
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
	var m := Match.new(rules, 3)
	m.place_random(0)
	m.place_random(1)
	m.sides[0].ammo = [1, 0, 1, 0, 1]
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
	expect(m.arsenal(1).radar == RULES.radars * 3, "one radar ship left, with its own ammo")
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
	expect(m.sides[0].ammo[2] == RULES.missiles * 3 - 1, "the shot at risk goes first")


# --- Lookout and fleets that differ ---

var UNEVEN := _uneven()


func _uneven() -> Resource:
	var r: Resource = RULES.duplicate()
	r.fleet = PackedInt32Array([5, 4, 2, 3])
	r.weapons = PackedStringArray(["missile", "radar", "missile", "lookout"])
	r.enemy_fleet = PackedInt32Array([5, 4, 3, 2])
	r.enemy_weapons = PackedStringArray(["missile", "radar", "radar", "missile"])
	return r


func _c(x: int, y: int) -> PackedInt32Array:
	return PackedInt32Array([x, y])


## Side 1 lies on rows 0, 2, 4, 6 from column A; side 0 the same way.
func _uneven_match() -> Match:
	var m := Match.new(UNEVEN, 1)
	for side in 2:
		for i in m.sides[side].fleet.size():
			expect(m.place_ship(side, _c(0, 2 * i), _c(1, 0)), "ship placed")
	return m


func test_a_lookout_that_misses_sends_a_ray_from_its_cell() -> void:
	var m := _uneven_match()
	var e := m.fire_lookout(_c(3, 5), _c(0, -1))  # C4-D4-E4 above is a ship: thrown back down
	expect(e.result == "miss" and e.n == 1, "a miss with a numbered ray")
	expect(e.exit == _c(3, 9) and e.exit_dir == _c(0, 1), "bounced on the row above and left from the bottom, got %s" % [e])
	expect(m.arsenal(0).lookout == UNEVEN.lookouts * 3 - 1 and m.turn == 1, "one shot, one turn")


func test_a_lookout_that_hits_is_a_plain_missile() -> void:
	var m := _uneven_match()
	var e := m.fire_lookout(_c(0, 0), _c(1, 0))
	expect(e.result == "hit" and not e.has("exit") and m.sides[0].rays.is_empty(), "a hit, no ray")


func test_lookout_refusals() -> void:
	var m := _uneven_match()
	expect(m.fire_lookout(_c(9, 9), _c(1, 0)).is_empty(), "cannot look straight off the board")
	m.fire_missile(_c(9, 9))
	expect(m.fire_lookout(_c(5, 5), _c(1, 0)).is_empty(), "side 1 has no lookout ship")
	expect(m.commands.size() == 9, "refusals are not logged")


func test_lookouts_alone_keep_a_side_in_the_match() -> void:
	var m := Match.new(UNEVEN, 1)
	m.place_random(0)
	m.place_random(1)
	m.sides[0].ammo = [1, 0, 1, 1]
	for x in 2:  # the two missile ships are empty now
		m.turn = 0
		m.fire_missile(_c(x, 9))
	expect(not m.is_over() and m.strikes(0) == 1, "a lookout can still strike")
	m.turn = 0
	expect(m.fire_lookout(_c(5, 9), _c(1, 0)).winner == 1, "after the last one it is over")


func test_ai_with_only_lookouts_fires_them() -> void:
	var ai := AI.new(UNEVEN.size, [2], 0)
	var move: Dictionary = ai.choose({"missile": 0, "radar": 0, "lookout": 1})
	expect(move.weapon == "lookout" and ai._in_bounds(ai._add(move.cell, move.dir)), "a legal lookout")


func test_uneven_fleets_replay_from_json() -> void:
	var m := _ai_match(12, UNEVEN)
	expect(m.is_over() and m.commands.any(func(c): return c.type == "lookout"), "played to the end with lookouts")
	var back = Match.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	expect(_snapshot(back) == _snapshot(m), "different fleets and lookouts survive the log")


func test_bigger_ships_carry_more_and_take_it_down_with_them() -> void:
	var m := _uneven_match()
	expect(m.sides[0].ammo == [30, 8, 12, 6], "shots for each cell, got %s" % [m.sides[0].ammo])
	for x in 2:
		m.turn = 1
		m.fire_missile(_c(x, 4))
	expect(m.wasted(0) == 12, "the 2-cell ship falls with its 12 missiles")


# --- Rocket ---

func _rocket_match() -> Match:
	var r: Resource = UNEVEN.duplicate()
	r.weapons = PackedStringArray(["missile", "radar", "missile", "rocket"])
	var m := Match.new(r, 1)
	for side in 2:
		for i in m.sides[side].fleet.size():
			m.place_ship(side, _c(0, 2 * i), _c(1, 0))
	return m


func test_a_rocket_strikes_the_first_whole_cell_on_its_line() -> void:
	var m := _rocket_match()
	var cells := []
	for i in 2:
		m.turn = 0
		cells.append(m.fire_rocket(_c(9, 2), _c(-1, 0)).cell)
	expect(cells == [_c(3, 2), _c(2, 2)], "the bow, then past it, got %s" % [cells])
	expect(m.arsenal(0).rocket == m.rules.rockets * 3 - 2, "one shot each")


func test_a_rocket_that_meets_nothing_clears_the_line() -> void:
	var m := _rocket_match()
	var e := m.fire_rocket(_c(9, 0), _c(0, 1))
	expect(e.result == "miss" and not e.has("cell") and e.path.size() == 10 and m.turn == 1, "the whole column is empty")
	expect(m.sides[1].board.shots.is_empty(), "no missile fell")
	var ai := AI.new(UNEVEN.size, m.sides[1].fleet, 2)
	ai.observe(e)
	expect(ai.empty.size() == 10, "and the AI knows it")


func test_rocket_refusals() -> void:
	var m := _rocket_match()
	expect(m.fire_rocket(_c(5, 5), _c(1, 0)).is_empty(), "only from the edge")
	expect(m.fire_rocket(_c(0, 5), _c(0, 1)).is_empty(), "and only inwards")
	m.fire_missile(_c(9, 9))
	expect(m.fire_rocket(_c(0, 5), _c(1, 0)).is_empty(), "side 1 has no rocket ship")


func test_ai_rockets_are_legal_and_survive_the_log() -> void:
	var move: Dictionary = AI.new(UNEVEN.size, [2], 0).choose({"missile": 0, "rocket": 1})
	expect(move.weapon == "rocket" and move.start[0] == 0, "with only rockets left it fires one")
	var m := _ai_match(12, _rocket_match().rules)
	expect(m.is_over() and m.commands.any(func(c): return c.type == "rocket"), "played to the end with rockets")
	var back = Match.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	expect(_snapshot(back) == _snapshot(m), "rockets survive the log")
