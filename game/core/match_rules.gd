extends Resource
## Match setup as data: board size, fleet and ammo budget. Levels (M3) will be .tres files of this.

@export var size := PackedInt32Array([10, 10])
@export var fleet := PackedInt32Array([5, 4, 3, 3, 2])
@export var missiles := 45
@export var radars := 8
