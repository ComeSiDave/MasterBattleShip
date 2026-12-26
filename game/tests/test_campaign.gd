extends "res://tests/base_test.gd"

const Campaign := preload("res://core/campaign.gd")
const PATH := "user://test_campaign.json"


func _fresh() -> Campaign:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	return Campaign.new(PATH)


func test_a_new_campaign_starts_with_the_first_fleet() -> void:
	var c := _fresh()
	expect(c.current() == 0 and c.is_open(0) and not c.is_open(1), "only level 1 is open")
	expect(c.rules(0).fleet == Campaign.LEVELS[0].fleet, "the fleet of level 1")


func test_a_win_survives_a_restart() -> void:
	expect(_fresh().win(0), "first win")
	var c := Campaign.new(PATH)
	expect(c.current() == 1 and c.is_open(1), "level 2 is open after reopening")
	expect(c.rules(1).fleet == Campaign.LEVELS[1].fleet and c.rules(1).weapons == Campaign.LEVELS[1].weapons, "the ship that joined is the one level 2 was balanced for")
	expect(not c.win(0) and c.ships.size() == 4, "winning again gives no second ship")
	expect(c.rules(0).enemy_fleet == Campaign.LEVELS[0].fleet, "back on level 1 the enemy keeps its fleet")


func test_a_broken_save_starts_over() -> void:
	for text in ["", "{", "[]", '{"won": [0]}', '{"won": [0], "ships": [{"length": 3, "weapon": "laser"}]}']:
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var c := Campaign.new(PATH)
		expect(c.current() == 0 and c.ships.size() == 3, "starts over with: " + text)
	DirAccess.remove_absolute(PATH)


func test_level_data_is_sound() -> void:
	for l in Campaign.LEVELS:
		expect(l.fleet.size() == l.weapons.size() and l.enemy_fleet.size() == l.enemy_weapons.size(), "one weapon per ship: " + l.title)
		for w in Array(l.weapons) + Array(l.enemy_weapons):
			expect(Campaign.WEAPONS.has(w), "known weapon " + w)
		expect(l.weapons.has("missile") and l.title != "" and l.intro != "", "playable and presented")
