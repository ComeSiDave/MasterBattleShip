extends RefCounted
## A ship: a straight run of cells on an N-dimensional board.
## A diagonal ship lies in the plane (axis_a, axis_b) and acts as a mirror there.
## A ship of one cell is a balloon: round, it throws a ray aside to the left or to the right, either way.

var cells: Array[PackedInt32Array] = []
var hits := {}
var axis_a := 0
var axis_b := 1
## 0 = orthogonal ship; ±1 = diagonal ship stepping along e_a + mirror * e_b.
var mirror := 0


func is_sunk() -> bool:
	return hits.size() == cells.size()


## Direction of a ray after it enters one of this ship's cells:
## turned 90 degrees if the ship mirrors that direction, reversed otherwise.
## `luck` (0 or 1) picks the side for a balloon.
func deflect(dir: PackedInt32Array, luck := 0) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(dir.size())
	out.fill(0)
	if cells.size() == 1:
		for i in dir.size():
			if dir[i] != 0:
				out[(i + 1) % dir.size()] = 1 - 2 * luck  # ponytail: in 3D it should choose among all the axes
	elif mirror != 0 and dir[axis_a] != 0:
		out[axis_b] = mirror * dir[axis_a]
	elif mirror != 0 and dir[axis_b] != 0:
		out[axis_a] = mirror * dir[axis_b]
	else:
		for i in dir.size():
			out[i] = -dir[i]
	return out
