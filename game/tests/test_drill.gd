extends "res://tests/base_test.gd"

const Drill := preload("res://view/drill.gd")
const Match := preload("res://core/match.gd")


func test_the_guided_match_goes_as_told() -> void:
	for chance in 20:  # the player lays the fleet as they like
		var m := Match.new(Drill.rules(), chance)
		Drill.hide_foes(m)
		m.place_random(0)
		Drill.skip_to(m, 2)
		var rays: Array = m.sides[0].rays
		expect(rays[0].echo > 0, "the first ray comes back")
		expect(rays[1].echo == 0 and rays[1].exit_dir == PackedInt32Array([0, -1]), "the second leaves from the side")
		m = Match.new(Drill.rules(), chance)
		Drill.hide_foes(m)
		m.place_random(0)
		Drill.skip_to(m, Drill.STEPS.size())
		expect(m.winner == 0, "the player wins")
		var sunk: Array = range(3).filter(func(i): return m.sides[0].board.ships[i].is_sunk())
		expect(sunk == [Drill.VICTIM], "and loses one ship, got %s" % [sunk])
