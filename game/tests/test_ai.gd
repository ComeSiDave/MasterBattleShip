extends "res://tests/base_test.gd"

const AI := preload("res://core/ai.gd")
const Board := preload("res://core/board.gd")

var SIZE := PackedInt32Array([10, 10])
var FLEET := [5, 4, 3, 3, 2]


func _cell(x: int, y: int) -> PackedInt32Array:
	return PackedInt32Array([x, y])


func test_hunt_targets_neighbours_of_a_hit() -> void:
	var ai := AI.new(SIZE, FLEET, 1)
	ai.observe_missile(_cell(5, 5), "hit")
	var c: PackedInt32Array = ai.choose({}).cell
	expect(abs(c[0] - 5) <= 1 and abs(c[1] - 5) <= 1, "fires next to the hit")


func test_target_extends_a_line() -> void:
	var ai := AI.new(SIZE, FLEET, 1)
	ai.observe_missile(_cell(5, 5), "hit")
	ai.observe_missile(_cell(6, 6), "hit")
	var c: PackedInt32Array = ai.choose({}).cell
	expect(c == _cell(4, 4) or c == _cell(7, 7), "follows the diagonal")


func test_never_fires_next_to_a_sunk_ship() -> void:
	var ai := AI.new(SIZE, FLEET, 2)
	ai.observe_missile(_cell(0, 0), "hit")
	ai.observe_missile(_cell(1, 0), "sunk")
	expect(not ai.fleet.has(2), "the 2-cell ship leaves the remaining fleet")
	for i in 30:
		var c: PackedInt32Array = ai.choose({}).cell
		expect(not (c[0] <= 2 and c[1] <= 1), "avoids the cells around the wreck")


func test_straight_ray_clears_its_line() -> void:
	var ai := AI.new(SIZE, FLEET, 2)
	ai.observe_ray(_cell(0, 3), _cell(1, 0), _cell(9, 3), _cell(1, 0))
	expect(ai.empty.has(_cell(5, 3)), "the whole row is known empty")


func test_turned_ray_points_at_the_mirror() -> void:
	# The user's example: from the bottom of column B, out on row 5 right side.
	var ai := AI.new(SIZE, FLEET, 2)
	ai.observe_ray(_cell(1, 9), _cell(0, -1), _cell(9, 4), _cell(1, 0))
	expect(ai.choose({"radar": 0}).cell == _cell(1, 4), "fires at B5")


func test_deductive_ai_beats_random() -> void:
	var rng := RandomNumberGenerator.new()
	var turns := [0, 0, 0]
	for game in 5:
		for level in [0, 2]:
			rng.seed = game
			var board := Board.new(SIZE)
			board.place_random_fleet(FLEET, rng)
			var ai := AI.new(SIZE, FLEET, level)
			ai.rng.seed = game
			turns[level] += _play(ai, board, 8)
	expect(turns[2] < turns[0], "deductive AI needs fewer turns (%d vs %d)" % [turns[2], turns[0]])
	expect(turns[2] / 5.0 < 60, "deductive AI averages under 60 turns (%.1f)" % (turns[2] / 5.0))


## Plays until the fleet is sunk and returns the number of turns used.
func _play(ai, board, radars: int) -> int:
	var ammo := {"radar": radars}
	for turn in 300:
		if board.all_sunk():
			return turn
		var move: Dictionary = ai.choose(ammo)
		if move.weapon == "radar":
			ammo.radar -= 1
			var t: Dictionary = board.trace_ray(move.start, move.dir)
			ai.observe_ray(move.start, move.dir, t.exit, t.exit_dir)
		else:
			ai.observe_missile(move.cell, board.fire_missile(move.cell))
	return 300
