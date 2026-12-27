extends RefCounted
## The campaign and its local save. It goes: choose a fleet -> play a level -> repair -> play the next one -> won.
## Ships lost in a level stay lost, unless repaired; a repair can also bring home an enemy ship with its weapon.
## A ship is {length, weapon}. On the web, user:// lives in the browser storage and Godot writes it there when the file closes.

const LEVELS := [preload("res://data/level_1.tres"), preload("res://data/level_2.tres"), preload("res://data/level_3.tres"), preload("res://data/level_4.tres"), preload("res://data/level_5.tres")]
const STAGES := ["choose", "play", "repair", "won"]
## The ships to choose from at the start, and how many.
const HANGAR := [
	{"length": 5, "weapon": "radar"},
	{"length": 4, "weapon": "missile"},
	{"length": 3, "weapon": "missile"},
	{"length": 3, "weapon": "lookout"},
	{"length": 2, "weapon": "missile"},
	{"length": 2, "weapon": "rocket"},
	{"length": 2, "weapon": "salvo"},
	{"length": 3, "weapon": "flak"},
	{"length": 4, "weapon": "listener"},
]
const START := 3
const REPAIRS := [2, 3, 3, 3]  # after each level: the first costs fewer ships
const ROOM := 8  # ships that fit in a 10 x 10 sky without touching; with more, placing them may never end

var path: String
var stage := "choose"
var level := 0
var ships: Array = []  # the fleet, for the level being played or after the losses of the last one
var lost: Array = []  # sunk in the level just won
var spoils: Array = []  # the enemy ships of the level just won
var duel := {}  # the match in progress, as Match.to_dict gives it; empty between matches


func _init(p_path := "user://campaign.json") -> void:
	path = p_path
	_load()


## Starts a new campaign. The old save stays until now: looking at the hangar costs nothing.
func choose(picks: Array) -> void:
	level = 0
	ships = picks
	_go("play")


## The current level as a match setup, with the fleet of the player.
func rules() -> Resource:
	var r: Resource = LEVELS[level].duplicate()
	r.fleet = PackedInt32Array(ships.map(func(s): return s.length))
	r.weapons = PackedStringArray(ships.map(func(s): return s.weapon))
	return r


## Level won; `sunk` says, for each ship of the fleet, whether it went down.
func win(sunk: Array) -> void:
	var fleet := ships
	ships = range(fleet.size()).filter(func(i): return not sunk[i]).map(func(i): return fleet[i])
	lost = range(fleet.size()).filter(func(i): return sunk[i]).map(func(i): return fleet[i])
	var l: Resource = LEVELS[level]
	spoils = range(l.enemy_fleet.size()).map(func(i): return {"length": l.enemy_fleet[i], "weapon": l.enemy_weapons[i]})
	_go("won" if level == LEVELS.size() - 1 else "repair")


## How many ships can be repaired or captured now.
func repairs() -> int:
	return clampi(ROOM - ships.size(), 0, REPAIRS[level])


## Adds the repaired and captured ships to the fleet and moves on to the next level.
func repair(picks: Array) -> void:
	ships = ships + picks
	level += 1
	_go("play")


## Keeps the match in progress: closing the game costs no more than reopening it.
func keep(match_log: Dictionary) -> void:
	duel = match_log
	_save()


func _go(to: String) -> void:
	stage = to
	duel = {}
	if to == "play":
		lost = []
		spoils = []
	_save()


func _save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:  # private browsing may refuse: the campaign goes on, unsaved
		f.store_string(JSON.stringify({"format": 2, "stage": stage, "level": level, "ships": ships, "lost": lost, "spoils": spoils, "duel": duel}))
		f.close()


## Without a save, or with one that cannot be trusted, the campaign starts from the hangar.
func _load() -> void:
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return
	var d: Dictionary = json.data
	if not STAGES.has(d.get("stage")) or not d.get("level") is float or d.level < 0 or d.level >= LEVELS.size():
		return
	var fleets := []
	for key in ["ships", "lost", "spoils"]:
		if not d.get(key) is Array:
			return
		for s in d[key]:
			if not s is Dictionary or not s.get("length") is float or not LEVELS[0].shots().has(s.get("weapon")):
				return
		fleets.append(d[key].map(func(s): return {"length": int(s.length), "weapon": s.weapon}))
	if fleets[0].is_empty() and d.stage != "choose":
		return
	stage = d.stage
	level = int(d.level)
	ships = fleets[0]
	lost = fleets[1]
	spoils = fleets[2]
	if stage == "won" and level < LEVELS.size() - 1:  # won when the campaign was shorter: it goes on
		stage = "repair"
	if d.get("duel") is Dictionary:
		duel = d.duel
