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
	c.departures = [c.ships]
	c.set_out(0)
	expect(c.stage == "pick" and c.ships.size() == 10, "too many to fly: choose")
	c.pick([9, 0, 4])
	expect(c.rules().fleet == PackedInt32Array([3, 2, 2]), "the ones picked, got %s" % [c.rules().fleet])
	c.win([true, false, true])
	expect(c.lost.is_empty(), "nobody is lost in the first level")
	c.repair([])
	c.pick([9, 0, 4])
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
		for key in ["stage", "level", "ships", "flying", "lost", "spoils", "departures", "duel"]:
			expect(again.get(key) == c.get(key), "%s after reopening at stage %s: %s" % [key, c.stage, again.get(key)])
	_forget()


func test_a_defeat_ends_the_expedition() -> void:
	var c := _started()
	c.win([false, false, false])
	c.repair([c.spoils[0]])
	c.lose()
	expect(c.stage == "choose" and c.departures.size() == 1, "home, with only the first expedition open")
	c.set_out(0)
	expect(c.level == 0 and c.stage == "play" and c.ships == Campaign.START, "from its first level, with the fleet it left with")
	for i in 3:
		c.win(c.flying.map(func(_s): return false))
		c.repair([c.spoils[0]])
	expect(c.stage == "choose" and c.level == 3 and c.departures.size() == 2 and c.departures[1].size() == 6, "home after the last level, and the next one opens")
	c.set_out(1)
	c.pick([0])
	c.win([true])
	c.repair([])
	expect(c.ships.size() == 5 and c.departures[1].size() == 6, "what is lost on the way does not touch the fleet at departure")
	c.lose()
	var again := Campaign.new(PATH)
	again.set_out(1)
	expect(again.level == 3 and again.ships.size() == 6, "the second expedition again, not the first")
	_forget()


func test_an_older_save_goes_on() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string('{"format": 3, "stage": "play", "level": 4, "flying": [0], "lost": [], "spoils": [], "ships": [{"length": 3, "weapon": "missile"}]}')
	f.close()
	var c := Campaign.new(PATH)
	expect(c.level == 4 and c.departures == [Campaign.START, [{"length": 3, "weapon": "missile"}]], "it leaves again with the fleet it has now, got %s" % [c.departures])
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


func test_repairs_wait_for_the_true_hour() -> void:
	var c := _started()
	var ship := {"length": 3, "weapon": "radar"}
	expect(not c.mend(ship) and c.yard.is_empty(), "no repair before the site tells the hour")
	var hour := Campaign.Clock.read("Fri, 01 Jan 2027 10:42:25 GMT")
	expect(hour == 1798800145.0 and Campaign.Clock.read("yesterday") == 0.0, "the hour of the site, got %s" % hour)
	c.clock.set_to(hour)
	expect(c.mend(ship) and c.collect().is_empty(), "it takes time")
	c.settle_in(Vector2(12.5, 45.25))
	var again := Campaign.new(PATH)
	expect(again.port == c.port and again.yard.size() == 1 and again.collect().is_empty(), "shut and opened again, with no answer from the site: still waiting")
	again.clock.set_to(hour + 29 * 60)
	expect(again.collect().is_empty(), "three cells take half an hour")
	again.clock.set_to(hour + 31 * 60)
	expect(again.collect() == [ship] and Campaign.new(PATH).yard.is_empty(), "then it flies, once")
	_forget()


func test_level_data_is_sound() -> void:
	for l in Campaign.LEVELS:
		expect(l.enemy_fleet.size() == l.enemy_weapons.size() and l.enemy_fleet.size() <= l.MAX_FLYING and l.title != "" and l.story != "", "a fleet that can fight: " + l.title)
	expect(Campaign.REPAIRS.size() == Campaign.LEVELS.size() - 1, "repairs after every level but the last")
	expect(Campaign.first_level(Campaign.EXPEDITIONS.size()) == Campaign.LEVELS.size(), "every level belongs to an expedition")


func test_a_lesson_is_given_once() -> void:
	var c := _started()
	c.teach("radar")
	c.restart()
	expect(Campaign.new(PATH).taught == ["radar"], "remembered, even in a new campaign")
	_forget()
