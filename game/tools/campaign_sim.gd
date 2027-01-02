extends SceneTree
## AI against AI on a campaign level: godot --headless --path game -s res://tools/campaign_sim.gd -- 2 radar5,missile4,missile2 4 0
## Arguments: level, fleet of the player (weapon and length), matches, first seed, and mountains if not those of the level. A match takes ~15 s: run several at once,
## each from its own seed, and add up the lines.
## Side 0 is the player, played by the hard AI; side 1 plays at the level's own strength. Side 0 starts, as in the game.

const AI := preload("res://core/ai.gd")
const Match := preload("res://core/match.gd")
const Campaign := preload("res://core/campaign.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var rules: Resource = Campaign.LEVELS[int(a[0]) - 1].duplicate()
	var fleet := Array(a[1].split(","))
	rules.fleet = PackedInt32Array(fleet.map(func(s): return int(s.right(1))))
	rules.weapons = PackedStringArray(fleet.map(func(s): return s.left(-1)))
	if a.size() > 4:
		rules.peaks = int(a[4])
	var games := int(a[2])
	var first := int(a[3])
	var lost := 0  # ships of the player down in the matches won: what the repairs are for
	var wins := 0
	var turns := 0
	var used := {"missile": 0, "radar": 0, "lookout": 0, "rocket": 0, "salvo": 0}
	var ends := {"sunk": 0, "dry": 0}
	for game in range(first, first + games):
		var m := Match.new(rules, 1000 + game)
		m.place_random(1)  # the enemy first: same enemy fleets whatever the player carries
		m.place_random(0)
		var ais := [AI.new(rules.size, m.sides[1].fleet, 2, m.sides[1].board.peaks), AI.new(rules.size, m.sides[0].fleet, rules.ai_level, m.sides[0].board.peaks)]
		for i in 2:
			ais[i].rng.seed = 7 * game + i
		while not m.is_over():
			var side := m.turn
			var move: Dictionary = ais[side].choose(m.arsenal(side))
			if side == 0:
				used[move.weapon] += 1
			var e := m.play(move)
			ais[side].observe(e)
			ais[1 - side].overhear(e)
			turns += 1
		if m.winner == 0:
			wins += 1
			lost += m.sides[0].board.ships.filter(func(s): return s.is_sunk()).size()
		ends[m.defeat()] += 1
	print("%s | %d matches | player wins %d%% | %.1f turns | player fires %.1f missiles, %.1f radars, %.1f lookouts, %.1f rockets, %.1f salvos | ends %s | ships lost when winning %.1f" % [
		" ".join(a), games, 100 * wins / games, float(turns) / games, used.missile / float(games), used.radar / float(games), used.lookout / float(games), used.rocket / float(games), used.salvo / float(games), ends, float(lost) / maxi(wins, 1)])
	quit()
