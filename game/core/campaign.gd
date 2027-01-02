extends RefCounted
## The campaign and its local save. It goes: choose an expedition -> play a level -> repair and capture -> pick who flies,
## when the ships at home are more than a battle can hold -> play the next one -> home again, or won.
## A defeat ends the expedition: it starts again from its first level, with the fleet it had when it left.
## The fleet at home has no limit. Ships lost in a level stay lost, unless repaired; after the first they all come back.
## A ship is {length, weapon}. On the web, user:// lives in the browser storage and Godot writes it there when the file closes.

const Clock := preload("res://core/clock.gd")
const Rules := preload("res://core/match_rules.gd")
const LEVELS := [preload("res://data/level_1.tres"), preload("res://data/level_2.tres"), preload("res://data/level_3.tres"), preload("res://data/level_4.tres"), preload("res://data/level_5.tres")]
## The expeditions, in order, and the hour of each level: they leave in the morning and end in the dark.
const EXPEDITIONS := [["Europa", ["alba", "giorno", "sera"]], ["Africa", ["alba", "notte"]]]
const STAGES := ["choose", "pick", "play", "repair", "won"]
const START := [{"length": 3, "weapon": "radar"}, {"length": 2, "weapon": "missile"}, {"length": 2, "weapon": "missile"}]
const REPAIRS := [1, 4, 5, 6]  # ships to repair or capture after each level: a win costs three or four, and the fleet must still grow
const MEND := 600.0  # seconds of true time to repair a ship, for each of its cells
const FORMAT := 3

var path: String
var stage := "play"
var level := 0
var ships: Array = START.duplicate()  # the whole fleet at home
var flying: Array = range(START.size())  # who fights this level, as indexes of `ships`
var lost: Array = []  # sunk in the level just won
var spoils: Array = []  # the enemy ships of the level just won
var departures: Array = [START.duplicate()]  # for each expedition open so far, the fleet it leaves with
var taught: Array = []  # lessons already given, see view/main.gd; a new campaign does not repeat them
var clock := Clock.new()
var port := Vector2.INF  # longitude and latitude of the harbour; INF until it is chosen
var yard: Array = []  # ships under repair: {length, weapon, ready: the hour it flies again}
var duel := {}  # the match in progress, as Match.to_dict gives it; empty between matches


func _init(p_path := "user://campaign.json") -> void:
	path = p_path
	_load()


func restart() -> void:
	departures = [START.duplicate()]
	set_out(0)


## The expedition a level belongs to.
static func trip_of(l: int) -> int:
	var trip := 0
	while l >= first_level(trip + 1):
		trip += 1
	return trip


static func first_level(trip: int) -> int:
	var first := 0
	for i in trip:
		first += EXPEDITIONS[i][1].size()
	return first


## Leaves for an expedition, from its first level.
func set_out(trip: int) -> void:
	level = first_level(trip)
	ships = departures[trip].duplicate()
	_line_up()


## Back from the last victory, or from a defeat: choose where to go.
func go_home() -> void:
	_go("choose")


## The current level as a match setup, with the ships of the player that fly.
func rules() -> Resource:
	var r: Resource = LEVELS[level].duplicate()
	r.fleet = PackedInt32Array(flying.map(func(i): return ships[i].length))
	r.weapons = PackedStringArray(flying.map(func(i): return ships[i].weapon))
	return r


## Sends these ships, given as indexes of the fleet, into the level.
func pick(picks: Array) -> void:
	flying = picks
	_go("play")


## Level won; `sunk` says, for each ship that flew, whether it went down.
func win(sunk: Array) -> void:
	var down := range(flying.size()).filter(func(i): return sunk[i]).map(func(i): return flying[i])
	lost = []
	if level > 0:  # the first level is for learning: nobody is left behind
		lost = down.map(func(i): return ships[i])
		ships = range(ships.size()).filter(func(i): return not down.has(i)).map(func(i): return ships[i])
	flying = []
	var l: Resource = LEVELS[level]
	spoils = range(l.enemy_fleet.size()).map(func(i): return {"length": l.enemy_fleet[i], "weapon": l.enemy_weapons[i]})
	_go("won" if level == LEVELS.size() - 1 else "repair")


## Level lost: the expedition is over.
func lose() -> void:
	go_home()


## Adds the repaired and captured ships to the fleet and moves on to the next level. After the last one of an expedition the next opens.
func repair(picks: Array) -> void:
	ships = ships + picks
	level += 1
	var trip := trip_of(level)
	if level > first_level(trip):
		_line_up()
		return
	if trip == departures.size():
		departures.append(ships)
	elif ships.size() > departures[trip].size():  # played again and better: it leaves with the larger fleet
		departures[trip] = ships
	go_home()


func settle_in(lon_lat: Vector2) -> void:
	port = lon_lat
	_save()


## Puts a broken ship in the yard. False without the true hour: a repair must not start from an invented one.
func mend(ship: Dictionary) -> bool:
	if clock.now() == 0.0:
		return false
	yard.append({"length": ship.length, "weapon": ship.weapon, "ready": clock.now() + MEND * ship.length})
	_save()
	return true


## Takes out of the yard the ships that are ready, and returns them.
func collect() -> Array:
	var done := yard.filter(func(s): return s.ready <= clock.now())
	if not done.is_empty():
		yard = yard.filter(func(s): return not done.has(s))
		_save()
	return done.map(func(s): return {"length": s.length, "weapon": s.weapon})


func teach(lesson: String) -> void:
	if not taught.has(lesson):
		taught.append(lesson)
		_save()


## Keeps the match in progress: closing the game costs no more than reopening it.
func keep(match_log: Dictionary) -> void:
	duel = match_log
	_save()


## Everybody flies, if there is room; otherwise the player chooses.
func _line_up() -> void:
	flying = range(mini(ships.size(), Rules.MAX_FLYING))
	_go("play" if ships.size() <= Rules.MAX_FLYING else "pick")


func _go(to: String) -> void:
	stage = to
	duel = {}
	if to in ["pick", "play"]:
		lost = []
		spoils = []
	_save()


func _save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:  # private browsing may refuse: the campaign goes on, unsaved
		f.store_string(JSON.stringify({"format": FORMAT, "stage": stage, "level": level, "ships": ships, "flying": flying, "lost": lost, "spoils": spoils, "departures": departures, "duel": duel, "hour": clock.now(), "port": [port.x, port.y] if port.is_finite() else [], "yard": yard, "taught": taught}))
		f.close()


## Without a save, or with one that cannot be trusted, the campaign starts from the first level.
func _load() -> void:
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return
	var d: Dictionary = json.data
	if not d.get("format") is float or d.format != FORMAT or not STAGES.has(d.get("stage")) or not d.get("level") is float or d.level < 0 or d.level >= LEVELS.size():
		return
	var fleets := []
	var trip := trip_of(int(d.level))
	if not d.has("departures"):  # saved before a defeat ended the expedition
		d.departures = [START] + range(trip).map(func(_i): return d.get("ships"))
	if not d.departures is Array or d.departures.size() <= trip or d.departures.size() > EXPEDITIONS.size():
		return
	for list in [d.get("ships"), d.get("lost"), d.get("spoils")] + d.departures:
		if not list is Array:
			return
		for s in list:
			if not s is Dictionary or not (s.get("length") is float or s.get("length") is int) or not LEVELS[0].shots().has(s.get("weapon")):
				return
		fleets.append(list.map(func(s): return {"length": int(s.length), "weapon": s.weapon}))
	if fleets.slice(3).any(func(f): return f.is_empty()):
		return
	var sent = d.get("flying")
	if fleets[0].is_empty() or not sent is Array or sent.size() > Rules.MAX_FLYING or d.stage == "play" and sent.is_empty():
		return
	if sent.any(func(i): return not i is float or i < 0 or i >= fleets[0].size()):
		return
	stage = d.stage
	level = int(d.level)
	ships = fleets[0]
	flying = sent.map(func(i): return int(i))
	lost = fleets[1]
	spoils = fleets[2]
	departures = fleets.slice(3)
	if stage == "won" and level < LEVELS.size() - 1:  # won when the campaign was shorter: it goes on
		stage = "repair"
	if d.get("duel") is Dictionary:
		duel = d.duel
	if d.get("taught") is Array:
		taught = d.taught.filter(func(l): return l is String)
	if d.get("hour") is float:
		clock.set_to(d.hour)
	if d.get("port") is Array and d.port.size() == 2 and d.port.all(func(v): return v is float):
		port = Vector2(d.port[0], d.port[1])
	for s in d.yard if d.get("yard") is Array else []:
		if s is Dictionary and s.get("length") is float and LEVELS[0].shots().has(s.get("weapon")) and s.get("ready") is float:
			yard.append({"length": int(s.length), "weapon": s.weapon, "ready": s.ready})
