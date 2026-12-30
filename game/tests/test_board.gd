extends "res://tests/base_test.gd"
## Axis 0 = column (A..J), axis 1 = row (1..10, growing downward).

const Board := preload("res://core/board.gd")

var UP := PackedInt32Array([0, -1])


func _board() -> Board:
	return Board.new(PackedInt32Array([10, 10]))


func test_missile_miss_hit_sunk() -> void:
	var b := _board()
	b.place_ship(PackedInt32Array([2, 2]), PackedInt32Array([1, 0]), 2)
	expect(b.fire_missile(PackedInt32Array([0, 0])) == "miss", "empty cell is a miss")
	expect(b.fire_missile(PackedInt32Array([2, 2])) == "hit", "first ship cell is a hit")
	expect(not b.all_sunk(), "fleet not sunk yet")
	expect(b.fire_missile(PackedInt32Array([3, 2])) == "sunk", "last ship cell sinks it")
	expect(b.all_sunk(), "fleet sunk")


func test_sunk_ship_stops_deflecting() -> void:
	var b := _board()
	b.place_ship(PackedInt32Array([1, 4]), PackedInt32Array([1, -1]), 2)
	b.fire_missile(PackedInt32Array([1, 4]))
	expect(b.trace_ray(PackedInt32Array([1, 9]), UP).exit == PackedInt32Array([9, 4]), "a damaged ship still mirrors")
	b.fire_missile(PackedInt32Array([2, 3]))
	expect(b.trace_ray(PackedInt32Array([1, 9]), UP).exit == PackedInt32Array([1, 0]), "a fallen ship lets the ray through")


func test_ships_cannot_touch() -> void:
	var b := _board()
	b.place_ship(PackedInt32Array([2, 2]), PackedInt32Array([1, 0]), 3)
	expect(not b.place_ship(PackedInt32Array([5, 3]), PackedInt32Array([0, 1]), 2), "diagonal contact refused")
	expect(not b.place_ship(PackedInt32Array([9, 9]), PackedInt32Array([1, 0]), 2), "out of bounds refused")
	expect(b.place_ship(PackedInt32Array([6, 3]), PackedInt32Array([0, 1]), 2), "one free cell apart is fine")


func test_ray_crosses_empty_board() -> void:
	var t := _board().trace_ray(PackedInt32Array([1, 9]), UP)
	expect(t.exit == PackedInt32Array([1, 0]), "exits at the top of column B")
	expect(t.exit_dir == UP, "keeps its direction")


func test_ray_reflects_on_diagonal_ship() -> void:
	# The user's example: radar from the bottom of column B, one-cell "/" ship at B5.
	var b := _board()
	b.place_ship(PackedInt32Array([1, 4]), PackedInt32Array([1, -1]), 1)
	var t := b.trace_ray(PackedInt32Array([1, 9]), UP)
	expect(t.exit == PackedInt32Array([9, 4]), "exits on row 5, right side")
	expect(t.exit_dir == PackedInt32Array([1, 0]), "leaves moving right")


func test_ray_bounces_back_on_straight_ship() -> void:
	var b := _board()
	b.place_ship(PackedInt32Array([0, 4]), PackedInt32Array([1, 0]), 3)
	var t := b.trace_ray(PackedInt32Array([1, 9]), UP)
	expect(t.exit == PackedInt32Array([1, 9]), "comes back to the bottom of column B")
	expect(t.exit_dir == PackedInt32Array([0, 1]), "leaves moving down")
	expect(t.echo == 12, "6 steps to the ship and 6 back")


func test_ray_multiple_reflections() -> void:
	# "\" at B5 sends the upward ray left... use "/" at B5 then "\" at F5: up -> right -> down.
	var b := _board()
	b.place_ship(PackedInt32Array([1, 4]), PackedInt32Array([1, -1]), 1)
	b.place_ship(PackedInt32Array([5, 4]), PackedInt32Array([1, 1]), 1)
	var t := b.trace_ray(PackedInt32Array([1, 9]), UP)
	expect(t.exit == PackedInt32Array([5, 9]), "exits at the bottom of column F")
	expect(t.echo == 0, "no echo if it does not come home")


func test_ray_in_3d() -> void:
	# Same rule in 3D: a mirror in plane (x, z) turns a ray moving along x into z.
	var b := Board.new(PackedInt32Array([6, 6, 6]))
	b.place_ship(PackedInt32Array([3, 2, 2]), PackedInt32Array([1, 0, 1]), 1)
	var t := b.trace_ray(PackedInt32Array([0, 2, 2]), PackedInt32Array([1, 0, 0]))
	expect(t.exit == PackedInt32Array([3, 2, 5]), "turned from x to +z")
	var back := b.trace_ray(PackedInt32Array([3, 0, 2]), PackedInt32Array([0, 1, 0]))
	expect(back.exit == PackedInt32Array([3, 0, 2]), "a ray along y bounces back off an (x, z) mirror")


func test_random_fleet_fits_rules() -> void:
	var rng := RandomNumberGenerator.new()
	for seed in 20:
		rng.seed = seed
		var b := _board()
		b.place_random_fleet([5, 4, 3, 3, 2], rng)
		expect(b.ships.size() == 5, "five ships placed (seed %d)" % seed)
		expect(b.occupied.size() == 17, "17 occupied cells (seed %d)" % seed)
		# Every edge entry must leave the board.
		for i in 10:
			var t := b.trace_ray(PackedInt32Array([i, 9]), UP)
			expect(t.path.size() < 1000, "ray terminates (seed %d)" % seed)


func test_ray_from_inside_can_be_trapped() -> void:
	var board := Board.new(PackedInt32Array([10, 10]))
	board.place_ship(PackedInt32Array([2, 3]), PackedInt32Array([0, 1]), 3)
	board.place_ship(PackedInt32Array([6, 3]), PackedInt32Array([0, 1]), 3)
	expect(board.trace_ray(PackedInt32Array([4, 4]), PackedInt32Array([1, 0])).echo == -1, "bounces between two walls for ever")
	var ai := preload("res://core/ai.gd").new(PackedInt32Array([10, 10]), [3, 3], 2)
	ai.rng.seed = 1
	ai.observe({"cell": PackedInt32Array([4, 4]), "result": "miss", "start": PackedInt32Array([4, 4]), "dir": PackedInt32Array([1, 0]), "exit": PackedInt32Array([3, 4]), "exit_dir": PackedInt32Array([1, 0]), "echo": -1})
	var c: PackedInt32Array = ai.choose({}).cell
	expect(c[1] == 4 or c[0] == 4, "the AI looks for the ships that trapped it, not elsewhere: %s" % [c])


func test_a_balloon_is_a_mirror_from_every_side() -> void:
	for lean in [1, -1]:
		var b := Board.new(PackedInt32Array([5, 5]))
		expect(not b.place_ship(PackedInt32Array([2, 2]), PackedInt32Array([1, 0]), 1), "it has to lean")
		expect(b.place_ship(PackedInt32Array([2, 2]), PackedInt32Array([1, lean]), 1), "one cell, leaning %d" % lean)
		for way in [[0, 1], [0, -1], [1, 0], [-1, 0]]:
			var dir := PackedInt32Array(way)
			var start := PackedInt32Array([2 - 2 * way[0], 2 - 2 * way[1]])
			var out: Dictionary = b.trace_ray(start, dir)
			expect(out.exit_dir == PackedInt32Array([way[1] * lean, way[0] * lean]) and out.echo == 0, "from %s it turns aside, got %s" % [way, out.exit_dir])
		expect(b.fire_missile(PackedInt32Array([2, 2])) == "sunk", "one hit is enough")
