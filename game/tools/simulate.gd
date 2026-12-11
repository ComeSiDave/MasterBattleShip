extends SceneTree
## Balancing simulation: godot --headless --path game -s res://tools/simulate.gd
## The deductive AI plays alone against random fleets. For each setup it prints turns to sink the
## fleet without radar (baseline) and with radar at several firing thresholds, and the radar value:
## turns saved per radar fired (1.0 = a radar is worth exactly the turn it costs).

const AI := preload("res://core/ai.gd")
const Board := preload("res://core/board.gd")

const GAMES := 20
const RADARS := 8
const RATIOS := [3.0, 5.0, 8.0]
const SETUPS := [
	{"name": "classica 10x10", "size": [10, 10], "fleet": [5, 4, 3, 3, 2]},
	{"name": "12x12, 7 navi", "size": [12, 12], "fleet": [5, 4, 4, 3, 3, 2, 2]},
	{"name": "3D 6x6x6", "size": [6, 6, 6], "fleet": [4, 3, 3, 2]},
]


func _init() -> void:
	for setup in SETUPS:
		var base := _run(setup, 0, 0.0)
		print("%s | senza radar: %.1f turni" % [setup.name, base.turns])
		for ratio in RATIOS:
			var r := _run(setup, RADARS, ratio)
			var value: float = (base.turns - r.turns) / r.radars if r.radars > 0 else 0.0
			print("  soglia %.0f: %.1f turni, %.1f radar usati, valore %.2f turni/radar" % [ratio, r.turns, r.radars, value])
	quit()


func _run(setup: Dictionary, radars: int, ratio: float) -> Dictionary:
	var turns := 0.0
	var used := 0.0
	for game in GAMES:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + game  # same fleets for every configuration
		var size := PackedInt32Array(setup.size)
		var board := Board.new(size)
		board.place_random_fleet(setup.fleet, rng)
		var ai := AI.new(size, setup.fleet, 2)
		ai.rng.seed = game
		ai.radar_ratio = ratio
		var result: Dictionary = AI.play_solo(ai, board, radars)
		turns += result.turns
		used += result.radars
	return {"turns": turns / GAMES, "radars": used / GAMES}
