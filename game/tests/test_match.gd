extends "res://tests/base_test.gd"

const Match := preload("res://core/match.gd")
const AI := preload("res://core/ai.gd")
const RULES := preload("res://data/default_rules.tres")


## Two deductive AIs play a whole match through commands only.
func _ai_match(match_seed: int, rules: Resource = RULES) -> Match:
	var m := Match.new(rules, match_seed)
	m.place_random(0)
	m.place_random(1)
	var ais := [AI.new(rules.size, m.sides[1].fleet, 2, m.sides[1].board.peaks), AI.new(rules.size, m.sides[0].fleet, 2, m.sides[0].board.peaks)]
	for i in 2:
		ais[i].rng.seed = match_seed + i
	for step in 1000:
		if m.is_over():
			break
		var side := m.turn
		var move: Dictionary = ais[side].choose(m.arsenal(side))
		var e := m.play(move)
		ais[side].observe(e)
		ais[1 - side].overhear(e)
	return m


## A comparable picture of the whole state: fleets, shots, ammo, rays, turn, winner.
func _snapshot(m: Match) -> String:
	var parts := []
	for s in m.sides:
		var fleet := []
		for ship in s.board.ships:
			fleet.append([Array(ship.cells), ship.hits.keys()])
		parts.append([fleet, s.board.shots, s.ammo, s.rays, s.parried, s.lines])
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


## Leaves each ship of side 0 with just these shots.
func _leave(m: Match, ammo: Array) -> void:
	m.sides[0].ammo = ammo


func test_running_out_of_missiles_loses() -> void:
	var rules: Resource = RULES.duplicate()
	var m := Match.new(rules, 3)
	m.place_random(0)
	m.place_random(1)
	_leave(m, [{"missile": 1}, {}, {"missile": 1}, {}, {"missile": 1}])
	var e := {}
	for x in 3:  # one missile on each of three ships
		e = m.fire_missile(PackedInt32Array([x, 9]))
		if not m.is_over():
			m.turn = 0
	expect(e.winner == 1, "side 0 used its last missile without sinking the fleet: side 1 wins")
	expect(m.defeat() == "dry", "its ships still fly, empty")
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
			m.turn = 0  # side 1 passes
	return e


func test_every_ship_can_sink_two_and_has_radars() -> void:
	for length in range(2, 6):
		var plain: Dictionary = RULES.loadout(length, "missile")
		var radar: Dictionary = RULES.loadout(length, "radar")
		expect(plain.missile >= 2 * length and plain.radar > 0, "a ship of %d sinks two and listens" % length)
		expect(radar.missile == plain.missile and radar.radar == 2 * plain.radar and radar.radar > radar.missile, "a radar ship has more radars than missiles")


func test_a_wreck_takes_its_shots_down() -> void:
	var m := _lined_up(RULES)
	var before := m.arsenal(1)
	var e := _sink(m, 1)
	expect(e.result == "sunk" and e.lost == "radar", "the wreck shows its speciality")
	var gone: Dictionary = RULES.loadout(4, "radar")
	expect(m.arsenal(1).radar == before.radar - gone.radar, "its radars are gone")
	expect(m.arsenal(1).radar > 0 and m.strikes(1) > 0, "the others still look and strike")


func test_only_the_last_ship_ends_the_match() -> void:
	var m := _lined_up(RULES)
	for ship in [4, 2, 1, 3]:
		_sink(m, ship)
	expect(not m.is_over() and m.defeat() == "", "one ship is enough to fight on")
	expect(_sink(m, 0).winner == 0 and m.defeat() == "sunk", "then it is over")


func test_a_free_match_fits_every_sky() -> void:
	for w in range(RULES.MIN_SIDE, RULES.MAX_SIDE + 1):
		for h in range(RULES.MIN_SIDE, RULES.MAX_SIDE + 1):
			var r: Resource = RULES.sized(w, h)
			expect(r.fleet.size() >= 2 and r.fleet.size() <= RULES.MAX_FLYING and r.fleet.size() == r.weapons.size(), "a fleet for %d x %d" % [w, h])
			var m := Match.new(r, w * 100 + h)
			m.place_random(0)
			expect(m.fleet_ready(0), "it fits %d x %d" % [w, h])
	expect(RULES.sized(10, 10).fleet == PackedInt32Array([5, 4, 3, 2, 1]), "one of each on 10 x 10")


func test_the_damaged_ship_fires_first() -> void:
	var m := _lined_up(RULES)
	m.fire_missile(PackedInt32Array([9, 9]))
	m.fire_missile(PackedInt32Array([0, 4]))  # side 1 hits ship 2 of side 0
	m.fire_missile(PackedInt32Array([9, 8]))
	expect(m.sides[0].ammo[2].missile == RULES.loadout(3, "missile").missile - 1, "the shot at risk goes first")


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
	_leave(m, [{"missile": 1}, {}, {"missile": 1}, {"lookout": 1}])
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


func test_resigning_loses_at_once_and_survives_the_log() -> void:
	var m := Match.new(RULES, 3)
	m.place_random(0)
	m.place_random(1)
	m.resign(0)
	m.resign(1)
	expect(m.winner == 1 and m.defeat() == "resigned", "who gives up loses, and the other cannot give up afterwards")
	var back = Match.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	expect(back.winner == 1 and back.defeat() == "resigned", "the log keeps it")


func test_uneven_fleets_replay_from_json() -> void:
	var m := _ai_match(12, UNEVEN)
	expect(m.is_over() and m.commands.any(func(c): return c.type == "lookout"), "played to the end with lookouts")
	var back = Match.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	expect(_snapshot(back) == _snapshot(m), "different fleets and lookouts survive the log")


func test_a_speciality_comes_on_top() -> void:
	var m := _uneven_match()
	expect(m.sides[0].ammo[3] == {"missile": 8, "radar": 6, "lookout": 6}, "missiles, radars and lookouts, got %s" % [m.sides[0].ammo[3]])
	for x in 2:
		m.turn = 1
		m.fire_missile(_c(x, 4))
	expect(m.wasted(0) == 6, "the 2-cell ship falls with its 6 missiles")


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


# --- Salvo and defences ---

## Side 0 carries missiles, a salvo and a radar; side 1 missiles, flak and a listener.
func _guarded_match() -> Match:
	var r: Resource = RULES.duplicate()
	r.fleet = PackedInt32Array([4, 2, 5])
	r.weapons = PackedStringArray(["missile", "salvo", "radar"])
	r.enemy_fleet = PackedInt32Array([4, 3, 4])
	r.enemy_weapons = PackedStringArray(["missile", "flak", "listener"])
	var m := Match.new(r, 1)
	for side in 2:
		for i in 3:
			m.place_ship(side, _c(0, 2 * i), _c(1, 0))
	return m


func test_a_salvo_strikes_twice_and_gives_its_row_away() -> void:
	var m := _guarded_match()
	m.sides[1].ammo[1].flak = 0
	m.sides[1].ammo[2].listener = 0
	var e := m.fire_salvo(_c(0, 0), _c(9, 9))
	expect(e.result == "hit" and e.more.result == "miss" and m.turn == 1, "two shots, one turn")
	expect(e.lines == [{"axis": 1, "at": 2}] and m.sides[1].lines.size() == 1, "the enemy knows the row, got %s" % [e])
	m.turn = 0
	expect(m.fire_salvo(_c(5, 5), _c(5, 5)).is_empty() and m.fire_salvo(_c(0, 0), _c(5, 5)).is_empty(), "two different cells, both whole")
	expect(not m.fire_salvo(_c(5, 5), _c(6, 6)).has("lines"), "the second time it tells nothing new")


func test_the_flak_stops_hits_until_it_runs_out() -> void:
	var m := _guarded_match()
	expect(m.fire_missile(_c(9, 9)).result == "miss" and m.sides[1].ammo[1].flak == 3, "a miss costs no flak")
	for i in 3:
		m.turn = 0
		expect(m.fire_missile(_c(0, 0)).result == "parried", "stopped")
	expect(m.sides[1].parried.has(_c(0, 0)) and not m.sides[1].board.shots.has(_c(0, 0)), "whole, but found out")
	m.turn = 0
	expect(m.fire_missile(_c(0, 0)).result == "hit" and m.sides[1].parried.is_empty(), "then it goes through")


func test_the_listener_hears_a_whole_ship_that_hits() -> void:
	var m := _guarded_match()
	m.sides[1].ammo[1].flak = 0
	var e := m.fire_missile(_c(0, 0))
	expect(e.lines == [{"axis": 0, "at": 2}] and m.sides[1].ammo[2].listener == 3, "the column of the middle of the ship, got %s" % [e])
	m.fire_missile(_c(0, 0))  # side 1 hits that ship
	expect(not m.fire_missile(_c(1, 0)).has("lines") and m.sides[1].ammo[2].listener == 3, "of a ship already hit it tells nothing")


func test_the_ai_uses_what_the_defences_tell() -> void:
	var ai := AI.new(RULES.size, [3], 2)
	ai.observe({"weapon": "missile", "cell": _c(4, 4), "result": "parried"})
	expect(ai.choose({"missile": 5}).cell == _c(4, 4), "it fires again where the flak stopped it")
	ai = AI.new(RULES.size, [3], 2)
	ai.rng.seed = 3
	ai.overhear({"lines": [{"axis": 1, "at": 7}]})
	expect(ai.choose({"missile": 5}).cell[1] in [5, 6, 7, 8, 9], "it looks around the row it heard")
	var move: Dictionary = AI.new(RULES.size, [2], 0).choose({"missile": 0, "salvo": 1})
	expect(move.weapon == "salvo" and move.cell != move.other, "with only salvos left it fires one")


func test_every_weapon_survives_the_log() -> void:
	var r: Resource = RULES.duplicate()
	r.fleet = PackedInt32Array([4, 2, 3, 4, 2])
	r.weapons = PackedStringArray(["missile", "salvo", "flak", "listener", "rocket"])
	var m := _ai_match(5, r)
	expect(m.is_over() and m.commands.any(func(c): return c.type == "salvo"), "played to the end with salvos")
	expect(m.sides.any(func(s): return not s.lines.is_empty()), "someone was heard")
	var back = Match.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	expect(_snapshot(back) == _snapshot(m), "salvos and defences survive the log")


func test_a_match_with_balloons_replays_the_same() -> void:
	var r: Resource = RULES.sized(6, 6)
	var m := Match.new(r, 5)
	m.place_random(0)
	m.place_random(1)
	for i in 12:
		m.fire_radar(PackedInt32Array([i % 6, 0]), PackedInt32Array([0, 1]))
	expect(Match.replay(r, 5, m.commands).sides[0].rays == m.sides[0].rays, "the balloons throw the rays the same way")


func _mountains(count: int) -> Resource:
	var r: Resource = RULES.duplicate()
	r.peaks = count
	return r


func test_nothing_is_fired_at_a_mountain() -> void:
	var m := Match.new(_mountains(0), 1)
	m.place_random(0)
	m.place_random(1)
	var b = m.sides[1].board
	var free: PackedInt32Array = Match.Board.all_cells(m.rules.size).filter(func(c): return not b.occupied.has(c) and c[0] == 0)[0]
	b.peaks[free] = true
	expect(m.fire_missile(free).is_empty(), "no missile")
	expect(m.fire_radar(free, PackedInt32Array([1, 0])).is_empty(), "no radar right into it")
	expect(m.fire_rocket(free, PackedInt32Array([1, 0])).is_empty(), "no rocket")
	expect(m.turn == 0 and m.commands.size() == 2, "and the turn is not lost")


func test_a_rocket_ends_on_a_mountain() -> void:
	var m := Match.new(_mountains(0), 1)
	m.sides[0].ammo[0].rocket = 1
	m.place_random(0)
	for k in m.sides[1].fleet.size():
		m.place_ship(1, PackedInt32Array([5, k * 2]), PackedInt32Array([1, 0]))
	m.sides[1].board.peaks[PackedInt32Array([3, 0])] = true
	var e := m.fire_rocket(PackedInt32Array([0, 0]), PackedInt32Array([1, 0]))
	expect(e.result == "miss" and not e.has("cell") and e.path.size() == 3, "it strikes nobody behind it")


func test_a_match_among_mountains_ends_and_replays() -> void:
	var m := _ai_match(11, _mountains(5))
	expect(m.is_over(), "somebody wins")
	for s in m.sides:
		expect(s.board.peaks.size() == 5, "five mountains a side")
		expect(not s.board.shots.keys().any(func(c): return s.board.peaks.has(c)), "the AI never wastes a shot on them")
	var copy = Match.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	expect(_snapshot(copy) == _snapshot(m), "the same match again, mountains too")
