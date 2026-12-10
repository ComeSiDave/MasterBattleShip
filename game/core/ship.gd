extends RefCounted
## A ship: a straight run of cells on an N-dimensional board.
## A diagonal ship lies in the plane (axis_a, axis_b) and acts as a mirror there.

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
func deflect(dir: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(dir.size())
	out.fill(0)
	if mirror != 0 and dir[axis_a] != 0:
		out[axis_b] = mirror * dir[axis_a]
	elif mirror != 0 and dir[axis_b] != 0:
		out[axis_a] = mirror * dir[axis_b]
	else:
		for i in dir.size():
			out[i] = -dir[i]
	return out
