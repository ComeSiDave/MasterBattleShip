extends RefCounted
## The campaign: levels in order, and the local save with the levels won and the ships owned.
## The fleet of the player comes from the save, not from the level: a ship won stays theirs.
## On the web, user:// lives in the browser storage and Godot writes it there when the file closes.

const LEVELS := [preload("res://data/level_1.tres"), preload("res://data/level_2.tres")]
const WEAPONS := ["missile", "radar", "lookout"]

var path: String
var won: Array = []  # indexes of the levels won
var ships: Array = []  # {length, weapon}, in the order they joined


func _init(p_path := "user://campaign.json") -> void:
	path = p_path
	if not _load():
		won = []
		ships = []
		for i in LEVELS[0].fleet.size():
			ships.append({"length": LEVELS[0].fleet[i], "weapon": LEVELS[0].weapons[i]})


func is_open(level: int) -> bool:
	return level == 0 or won.has(level - 1)


## The first level still to win, or the last one.
func current() -> int:
	for i in LEVELS.size():
		if not won.has(i):
			return i
	return LEVELS.size() - 1


## The level as a match setup, with the ships the player owns.
func rules(level: int) -> Resource:
	var r: Resource = LEVELS[level].duplicate()
	if r.enemy_fleet.is_empty():
		r.enemy_fleet = r.fleet
		r.enemy_weapons = r.weapons
	r.fleet = PackedInt32Array(ships.map(func(s): return s.length))
	r.weapons = PackedStringArray(ships.map(func(s): return s.weapon))
	return r


## Records a win. Returns true if it is the first one on this level: its ship joins the fleet.
func win(level: int) -> bool:
	if won.has(level):
		return false
	won.append(level)
	if LEVELS[level].reward_length > 0:
		ships.append({"length": LEVELS[level].reward_length, "weapon": LEVELS[level].reward_weapon})
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:  # private browsing may refuse: the campaign goes on, unsaved
		f.store_string(JSON.stringify({"format": 1, "won": won, "ships": ships}))
		f.close()
	return true


## False if there is no save, or it cannot be trusted: the campaign starts over.
func _load() -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return false
	var data: Dictionary = json.data
	if not data.get("won") is Array or not data.get("ships") is Array or data.ships.is_empty():
		return false
	for s in data.ships:
		if not s is Dictionary or not s.get("length") is float or not WEAPONS.has(s.get("weapon")):
			return false
		ships.append({"length": int(s.length), "weapon": s.weapon})
	won = data.won.map(func(i): return int(i))
	return true
