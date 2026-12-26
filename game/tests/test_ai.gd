extends "res://tests/base_test.gd"

const AI := preload("res://core/ai.gd")
const Board := preload("res://core/board.gd")

var SIZE := PackedInt32Array([10, 10])
var FLEET := [5, 4, 3, 3, 2]


func _cell(x: int, y: int) -> PackedInt32Array:
	return PackedInt32Array([x, y])


func test_hunt_targets_neighbours_of_a_hit() -> void:
	var ai := AI.new(SIZE, FLEET, 1)
	ai.rng.seed = 1
	ai.observe_missile(_cell(5, 5), "hit")
	var near := 0
	for i in 20:
		var c: PackedInt32Array = ai.choose({}).cell
		near += int(abs(c[0] - 5) <= 1 and abs(c[1] - 5) <= 1)
	expect(near >= 15, "nearly always fires next to the hit (%d of 20)" % near)


func test_target_extends_a_line() -> void:
	var ai := AI.new(SIZE, FLEET, 1)
	ai.rng.seed = 1
	ai.observe_missile(_cell(5, 5), "hit")
	ai.observe_missile(_cell(6, 6), "hit")
	var c: PackedInt32Array = ai.choose({}).cell
	expect(c == _cell(4, 4) or c == _cell(7, 7), "follows the diagonal")


func test_never_fires_next_to_a_sunk_ship() -> void:
	var ai := AI.new(SIZE, FLEET, 2)
	ai.rng.seed = 1
	ai.observe_missile(_cell(0, 0), "hit")
	ai.observe_missile(_cell(1, 0), "sunk")
	expect(not ai.fleet.has(2), "the 2-cell ship leaves the remaining fleet")
	for i in 30:
		var c: PackedInt32Array = ai.choose({}).cell
		expect(not (c[0] <= 2 and c[1] <= 1), "avoids the cells around the wreck")


func test_straight_ray_clears_its_line() -> void:
	var ai := AI.new(SIZE, FLEET, 2)
	ai.rng.seed = 1
	ai.observe_ray(_cell(0, 3), _cell(1, 0), _cell(9, 3), _cell(1, 0))
	for i in 5:
		expect(ai.choose({}).cell[1] != 3, "does not waste a missile on the crossed row")


func test_turned_ray_points_at_the_mirror() -> void:
	# The user's example: from the bottom of column B, out on row 5 right side.
	var ai := AI.new(SIZE, FLEET, 2)
	ai.rng.seed = 1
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
			turns[level] += AI.play_solo(ai, board, 8).turns
	expect(turns[2] < turns[0], "deductive AI needs fewer turns (%d vs %d)" % [turns[2], turns[0]])
	expect(turns[2] / 5.0 < 60, "deductive AI averages under 60 turns (%.1f)" % (turns[2] / 5.0))


func test_wrecks_are_remembered_for_ray_replay() -> void:
	var ai := AI.new(SIZE, FLEET, 2)
	ai.rng.seed = 1
	ai.observe_missile(_cell(3, 4), "hit")
	ai.observe_missile(_cell(2, 5), "sunk")
	expect(ai.sunk_ships.size() == 1, "one wreck recorded")
	var w: Dictionary = ai.sunk_ships[0]
	var board := Board.new(SIZE)
	expect(board.place_ship(w.start, w.step, w.length), "the wreck can be rebuilt")
	expect(board.occupied.has(_cell(3, 4)) and board.occupied.has(_cell(2, 5)), "on the right cells")


func test_echo_points_at_the_wall() -> void:
	var ai := AI.new(SIZE, FLEET, 2)
	ai.rng.seed = 1
	ai.observe_ray(_cell(0, 3), _cell(1, 0), _cell(0, 3), _cell(-1, 0), 8)
	expect(ai.choose({"radar": 0}).cell == _cell(3, 3), "8 steps there and back: the ship is on the 4th cell")


func test_deduction_joins_hits_and_echo() -> void:
	# A hit at D4 and a ray that came home from it: the ship lies across the ray's way or along it, never diagonal.
	var ai := AI.new(SIZE, FLEET, 2)
	ai.rng.seed = 1
	ai.observe_ray(_cell(0, 3), _cell(1, 0), _cell(0, 3), _cell(-1, 0), 8)
	ai.observe_missile(_cell(3, 3), "hit")
	for i in 5:
		var c: PackedInt32Array = ai.choose({}).cell
		expect((c[0] == 3) != (c[1] == 3) and c[0] >= 3, "follows the hull, not a diagonal")


func test_ray_thrown_back_past_a_lookout_points_nowhere() -> void:
	var ai := AI.new(SIZE, FLEET, 2)
	ai.observe({"cell": _cell(4, 4), "result": "miss", "start": _cell(4, 4), "dir": _cell(1, 0), "exit": _cell(0, 4), "exit_dir": _cell(-1, 0), "echo": 0})
	expect(ai.rays.size() == 1 and ai.hints.is_empty(), "the exit cell is not where the ship is")
