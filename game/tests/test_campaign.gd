extends "res://tests/base_test.gd"

const Campaign := preload("res://core/campaign.gd")
const PATH := "user://test_campaign.json"


## A campaign with the first three ships of the hangar chosen.
func _started() -> Campaign:
	_forget()
	var c := Campaign.new(PATH)
	expect(c.stage == "choose", "it starts from the hangar")
	c.choose(Campaign.HANGAR.slice(0, 3))
	return c


func _forget() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


func test_losses_and_repairs_carry_over() -> void:
	var c := _started()
	expect(c.rules().fleet == PackedInt32Array([5, 4, 3]) and c.rules().weapons[0] == "radar", "the ships chosen fly level 1")
	c.win([true, false, true])
	expect(c.stage == "repair" and c.ships.size() == 1 and c.lost.size() == 2, "one ship came home")
	expect(c.spoils.size() == Campaign.LEVELS[0].enemy_fleet.size(), "every enemy ship can be captured")
	c.repair([c.lost[0], c.spoils[0]])
	expect(c.level == 1 and c.stage == "play", "on to level 2")
	expect(c.rules().fleet == PackedInt32Array([4, 5, Campaign.LEVELS[0].enemy_fleet[0]]), "survivor, repaired and captured")
	expect(c.rules().enemy_fleet == Campaign.LEVELS[1].enemy_fleet, "against the fleet of level 2")
	c.win([false, false, true])
	var prey: Dictionary = c.spoils.filter(func(s): return s.weapon == "rocket")[0]
	c.repair([prey])
	expect(c.level == 2 and c.rules().weapons[-1] == "rocket", "the captured rocket flies level 3")
	c.win([false, true, false])
	c.repair([])
	c.win([false, false])
	c.repair([])
	c.win([false, false])
	expect(c.stage == "won" and c.ships.size() == 2, "the campaign is won")
	_forget()


func test_every_stage_survives_a_restart() -> void:
	var c := _started()
	for step in [func(): pass, func(): c.win([true, false, false]), func(): c.repair([c.lost[0]]), func(): c.keep({"seed": 1.0}), func(): c.win([false, false, false])]:
		step.call()
		var again := Campaign.new(PATH)
		for key in ["stage", "level", "ships", "lost", "spoils", "duel"]:
			expect(again.get(key) == c.get(key), "%s after reopening at stage %s: %s" % [key, c.stage, again.get(key)])
	_forget()


func test_a_broken_save_starts_over() -> void:
	var ship := '{"length": 3, "weapon": "missile"}'
	for text in ["", "{", "[]", '{"format": 1, "won": [0], "ships": [%s]}' % ship,
			'{"stage": "play", "level": 9, "ships": [%s], "lost": [], "spoils": []}' % ship,
			'{"stage": "play", "level": 0, "ships": [], "lost": [], "spoils": []}',
			'{"stage": "play", "level": 0, "ships": [{"length": 3, "weapon": "laser"}], "lost": [], "spoils": []}']:
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var c := Campaign.new(PATH)
		expect(c.stage == "choose" and c.ships.is_empty(), "starts over with: " + text)
	_forget()


func test_a_campaign_won_when_it_was_shorter_goes_on() -> void:
	var c := _started()
	c.level = 2
	c._go("won")
	expect(Campaign.new(PATH).stage == "repair", "on to level 4")
	_forget()


func test_the_fleet_never_outgrows_the_sky() -> void:
	var c := _started()
	c.ships = range(7).map(func(i): return Campaign.HANGAR[1])
	expect(c.repairs() == 1, "one more fits")
	c.ships += c.ships
	expect(c.repairs() == 0, "no more")
	_forget()


func test_level_data_is_sound() -> void:
	for l in Campaign.LEVELS:
		expect(l.enemy_fleet.size() == l.enemy_weapons.size() and l.enemy_weapons.has("missile") and l.title != "", "a fleet that can fight: " + l.title)
	expect(Campaign.REPAIRS.size() == Campaign.LEVELS.size() - 1, "repairs after every level but the last")
	expect(Campaign.HANGAR.filter(func(s): return s.weapon == "radar").all(func(s): return s.length == 5), "the radar flies on the biggest ship")
