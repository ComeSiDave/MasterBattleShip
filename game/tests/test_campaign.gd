extends "res://tests/base_test.gd"

const Campaign := preload("res://core/campaign.gd")
const PATH := "user://test_campaign.json"


func _started() -> Campaign:
	_forget()
	var c := Campaign.new(PATH)
	expect(c.stage == "play" and c.level == 0 and c.flying == [0, 1, 2], "it starts straight from level 1")
	return c


func _forget() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func test_losses_and_repairs_carry_over() -> void:
	var c := _started()
	expect(c.rules().fleet == PackedInt32Array([3, 2, 2]) and c.rules().weapons[0] == "radar", "the starting ships fly level 1")
	c.win([true, false, true])
	expect(c.stage == "repair" and c.ships.size() == 3 and c.lost.is_empty(), "after level 1 everybody comes home")
	expect(c.spoils.size() == Campaign.LEVELS[0].enemy_fleet.size(), "every enemy ship can be captured")
	c.repair([c.spoils[0]])
	expect(c.level == 1 and c.stage == "play" and c.rules().fleet == PackedInt32Array([3, 2, 2, 3]), "four fly level 2")
	expect(c.rules().enemy_fleet == Campaign.LEVELS[1].enemy_fleet, "against the fleet of level 2")
	c.win([true, false, false, true])
	expect(c.ships.size() == 2 and c.lost.size() == 2, "from level 2 on the losses count")
	c.repair([c.lost[0]])
	expect(c.rules().weapons == PackedStringArray(["missile", "missile", "radar"]), "survivors, then the repaired one")
	_forget()


func test_a_big_fleet_stays_home_and_five_fly() -> void:
	var c := _started()
	c.ships = range(10).map(func(i): return {"length": 2 + i % 4, "weapon": "missile"})
	c.level = 1
	c.lose()
	expect(c.stage == "pick" and c.ships.size() == 10, "too many to fly: choose")
	c.pick([9, 0, 4])
	expect(c.rules().fleet == PackedInt32Array([3, 2, 2]), "the ones picked, got %s" % [c.rules().fleet])
	c.win([true, false, true])
	expect(c.ships.size() == 8 and c.lost.map(func(s): return s.length) == [3, 2], "only who flew can be lost")
	c.repair(c.spoils)
	expect(c.ships.size() == 11 and c.stage == "pick", "no limit at home")
	_forget()


func test_every_stage_survives_a_restart() -> void:
	var c := _started()
	for step in [func(): pass, func(): c.win([true, false, false]), func(): c.repair(c.spoils), func(): c.keep({"seed": 1.0}), func(): c.win([false, true, false, false, false]), func(): c.repair(c.lost + c.spoils), func(): c.pick([1, 3])]:
		step.call()
		var again := Campaign.new(PATH)
		for key in ["stage", "level", "ships", "flying", "lost", "spoils", "duel"]:
			expect(again.get(key) == c.get(key), "%s after reopening at stage %s: %s" % [key, c.stage, again.get(key)])
	_forget()


func test_a_broken_save_starts_over() -> void:
	var ship := '{"length": 3, "weapon": "missile"}'
	var good := '"format": 3, "lost": [], "spoils": [], "ships": [%s]' % ship
	for text in ["", "{", "[]", '{"format": 2, "stage": "play", "level": 1, "flying": [0], "ships": [%s], "lost": [], "spoils": []}' % ship,
			'{%s, "stage": "play", "level": 9, "flying": [0]}' % good,
			'{%s, "stage": "play", "level": 1, "flying": []}' % good,
			'{%s, "stage": "play", "level": 1, "flying": [1]}' % good,
			'{%s, "stage": "play", "level": 1, "flying": [0]}' % good.replace("missile", "laser")]:
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var c := Campaign.new(PATH)
		expect(c.stage == "play" and c.level == 0 and c.ships == Campaign.START, "starts over with: " + text)
	_forget()


func test_a_campaign_won_when_it_was_shorter_goes_on() -> void:
	var c := _started()
	c.level = 2
	c._go("won")
	expect(Campaign.new(PATH).stage == "repair", "on to level 4")
	_forget()


func test_level_data_is_sound() -> void:
	for l in Campaign.LEVELS:
		expect(l.enemy_fleet.size() == l.enemy_weapons.size() and l.enemy_fleet.size() <= l.MAX_FLYING and l.title != "" and l.story != "", "a fleet that can fight: " + l.title)
	expect(Campaign.REPAIRS.size() == Campaign.LEVELS.size() - 1, "repairs after every level but the last")
