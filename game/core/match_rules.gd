extends Resource
## Match setup as data: board size, fleets, the weapon of each ship and its ammo. Campaign levels are .tres files of this.

@export var size := PackedInt32Array([10, 10])
@export var fleet := PackedInt32Array([5, 4, 3, 3, 2])
@export var weapons := PackedStringArray(["missile", "radar", "missile", "radar", "missile"])  # one per ship of the fleet
@export var enemy_fleet := PackedInt32Array()  # side 1; empty: the same as side 0
@export var enemy_weapons := PackedStringArray()
@export var missiles := 15  # for each missile ship
@export var radars := 4  # for each radar ship
@export var lookouts := 4  # for each lookout ship

@export_group("Campaign level")
@export var title := ""
@export_multiline var intro := ""
@export var ai_level := 2
@export var reward_length := 0  # the ship that joins after the first win; 0: none
@export var reward_weapon := ""
