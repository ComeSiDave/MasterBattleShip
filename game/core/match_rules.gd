extends Resource
## Match setup as data: board size, fleets, the weapon of each ship and its ammo. Campaign levels are .tres files of this.

## Weapons that can still damage a ship: a side without any has lost. The others look (radar) or defend by themselves (flak, listener).
const STRIKERS := ["missile", "lookout", "rocket", "salvo"]

@export var size := PackedInt32Array([10, 10])
@export var fleet := PackedInt32Array([5, 4, 3, 3, 2])
@export var weapons := PackedStringArray(["missile", "radar", "missile", "radar", "missile"])  # one per ship of the fleet
@export var enemy_fleet := PackedInt32Array()  # side 1; empty: the same as side 0
@export var enemy_weapons := PackedStringArray()
## Shots for each cell of a ship: the bigger, the more it carries, and the easier it is to find.
@export var missiles := 6
@export var radars := 2
@export var lookouts := 2
@export var rockets := 4
@export var salvos := 2
@export var flaks := 1
@export var listeners := 1

@export_group("Campaign level")
@export var title := ""
@export var ai_level := 2


func shots() -> Dictionary:
	return {"missile": missiles, "radar": radars, "lookout": lookouts, "rocket": rockets, "salvo": salvos, "flak": flaks, "listener": listeners}
