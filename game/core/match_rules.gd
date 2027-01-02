extends Resource
## Match setup as data: board size, fleets, the speciality of each ship and its ammo. Campaign levels are .tres files of this.
## Every ship fires missiles, enough to sink two like itself, and radars. The radar is the heart of the game: a radar ship
## carries twice as many. Any other speciality comes on top.

## Weapons that can still damage a ship: a side without any has lost. The others look (radar) or defend by themselves (flak, listener).
const STRIKERS := ["missile", "lookout", "rocket", "salvo"]
const SPARE := 2  # missiles a ship can waste and still sink two like itself
const MAX_FLYING := 5  # ships of a side in one battle; the fleet at home has no limit
const MIN_SIDE := 5  # smallest and largest side of a sky
const MAX_SIDE := 14
const PEAKS := 0.05  # of the sky taken by mountains in a free match, from 7 x 7 up
const MAX_PEAKS := 5
const DENSITY := 0.17  # of the sky taken by ships in a free match, at most: 5 4 3 2 1 on 10 x 10

@export var size := PackedInt32Array([10, 10])
@export var fleet := PackedInt32Array([5, 4, 3, 3, 2])
@export var weapons := PackedStringArray(["missile", "radar", "missile", "radar", "missile"])  # one per ship of the fleet
@export var enemy_fleet := PackedInt32Array()  # side 1; empty: the same as side 0
@export var enemy_weapons := PackedStringArray()
@export var peaks := 0  # mountains in each sky
## Shots for each cell of a ship: the bigger, the more it carries, and the easier it is to find.
@export var missiles := 2
@export var radars := 2
@export var lookouts := 2
@export var rockets := 4
@export var salvos := 2
@export var flaks := 1
@export var listeners := 1

@export_group("Campaign level")
@export var title := ""
@export var story := ""  # what is going on, in a few words
@export var ai_level := 2


func shots() -> Dictionary:
	return {"missile": missiles, "radar": radars, "lookout": lookouts, "rocket": rockets, "salvo": salvos, "flak": flaks, "listener": listeners}


## The shots a ship leaves with, by weapon.
func loadout(length: int, weapon: String) -> Dictionary:
	var out := {"missile": missiles * length + SPARE, "radar": radars * length * (2 if weapon == "radar" else 1)}
	if not out.has(weapon):
		out[weapon] = shots()[weapon] * length
	return out


## The setup of a free match on a sky of any size: the ships grow with it, the longest first.
static func sized(width: int, height: int) -> Resource:
	var r: Resource = load("res://core/match_rules.gd").new()
	r.size = PackedInt32Array([width, height])
	r.peaks = mini(roundi(width * height * PEAKS), MAX_PEAKS) if width * height >= 49 else 0
	var room := roundi(width * height * DENSITY)
	var longest := clampi(int(sqrt(width * height) / 2), 2, 5)
	var ships := []
	var length := longest
	while ships.size() < MAX_FLYING and room >= 1:
		if length <= room:
			ships.append(length)
			room -= length
		length = length - 1 if length > 1 else longest
	ships.sort()
	ships.reverse()
	r.fleet = PackedInt32Array(ships)
	r.weapons = PackedStringArray(range(ships.size()).map(func(i): return "radar" if i % 3 == 0 else "missile"))
	return r
