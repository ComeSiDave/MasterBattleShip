extends Resource
## Match setup as data: board size, fleet, the weapon of each ship and its ammo. Levels (M3) will be .tres files of this.

@export var size := PackedInt32Array([10, 10])
@export var fleet := PackedInt32Array([5, 4, 3, 3, 2])
@export var weapons := PackedStringArray(["missile", "radar", "missile", "radar", "missile"])  # one per ship of the fleet
@export var missiles := 15  # for each missile ship
@export var radars := 4  # for each radar ship
