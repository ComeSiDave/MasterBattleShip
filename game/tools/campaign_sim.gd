extends SceneTree
## AI against AI on a campaign level: godot --headless --path game -s res://tools/campaign_sim.gd -- 2 lookout 4 4 0
## Arguments: level, weapon carried by the last ship of the player, lookouts per ship, matches, first seed. A match takes ~15 s: run several at once,
## each from its own seed, and add up the lines.
## Side 0 is the player, played by the hard AI; side 1 plays at the level's own strength. Side 0 starts, as in the game.
## Changing the weapon tells what the lookout is worth: the same ship with a radar or missiles is the yardstick.

const AI := preload("res://core/ai.gd")
const Match := preload("res://core/match.gd")
const Campaign := preload("res://core/campaign.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var rules: Resource = Campaign.LEVELS[int(a[0]) - 1].duplicate()
	var weapons := Array(rules.weapons)
	weapons[-1] = a[1]
	rules.weapons = PackedStringArray(weapons)
	rules.lookouts = int(a[2])
	var games := int(a[3])
	var first := int(a[4])
	var wins := 0
	var turns := 0
	var used := {"missile": 0, "radar": 0, "lookout": 0}
	var ends := {"sunk": 0, "disarmed": 0, "dry": 0}
	for game in range(first, first + games):
		var m := Match.new(rules, 1000 + game)
		m.place_random(1)  # the enemy first: same enemy fleets whatever the player carries
		m.place_random(0)
		var ais := [AI.new(rules.size, m.sides[1].fleet, 2), AI.new(rules.size, m.sides[0].fleet, rules.ai_level)]
		for i in 2:
			ais[i].rng.seed = 7 * game + i
		while not m.is_over():
			var side := m.turn
			var move: Dictionary = ais[side].choose(m.arsenal(side))
			if side == 0:
				used[move.weapon] += 1
			ais[side].observe(m.play(move))
			turns += 1
		wins += int(m.winner == 0)
		ends[m.defeat()] += 1
	print("%s | %d matches | player wins %d%% | %.1f turns | player fires %.1f missiles, %.1f radars, %.1f lookouts | ends %s" % [
		" ".join(a), games, 100 * wins / games, float(turns) / games, used.missile / float(games), used.radar / float(games), used.lookout / float(games), ends])
	quit()
