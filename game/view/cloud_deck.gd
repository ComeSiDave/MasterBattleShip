extends SubViewport
## The sea of clouds: about a thousand cotton puffs in three layers, drawn in one call. The wind moves the
## puffs themselves (puffs.gdshader). The picture is redrawn only while the wind blows: at rest it costs nothing.

const PUFFS := preload("res://assets/puffs.png")
const SHADER := preload("res://view/puffs.gdshader")
const DEEP := Color("467e86")
## Bottom to top: [size and spacing in cells, tint, how much the wind moves it, bare below this noise level].
const LAYERS := [
	[2.02, 0.95, Color(0.66, 0.8, 0.83), 0.55, -9.0],
	[1.41, 0.66, Color(0.84, 0.92, 0.92), 0.85, -9.0],
	[0.93, 0.5, Color.WHITE, 1.0, -0.17],
]
const MAX_GUSTS := 64  # ponytail: a longer path only stirs its first 64 cells

var puffs := MultiMeshInstance2D.new()
var deep := ColorRect.new()
var dressed := []


func _init() -> void:
	disable_3d = true
	render_target_update_mode = UPDATE_DISABLED
	deep.color = DEEP
	add_child(deep)
	puffs.texture = PUFFS
	puffs.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	puffs.material = ShaderMaterial.new()
	puffs.material.shader = SHADER
	add_child(puffs)


## `px` is the side of a cell on the screen; the same `salt` always gives the same sky.
func dress(cells: Vector2i, px: int, salt: int) -> void:
	if dressed == [cells, px, salt]:
		return
	dressed = [cells, px, salt]
	size = cells * px
	deep.size = size
	puffs.scale = Vector2.ONE * px
	puffs.material.set_shader_parameter("px", float(px))
	puffs.multimesh = _scatter(cells, salt)
	blow([], 0.0)


## Gusts: [where, in cells; when; direction; whether it bursts there].
func blow(gusts: Array, now: float) -> void:
	var points := PackedVector4Array()
	var ways := PackedVector2Array()
	for g in gusts.slice(0, MAX_GUSTS):
		points.append(Vector4(g[0].x, g[0].y, now - g[1], 1.0 if g[3] else 0.0))
		ways.append(g[2])
	puffs.material.set_shader_parameter("count", points.size())
	if not points.is_empty():
		points.resize(MAX_GUSTS)
		ways.resize(MAX_GUSTS)
		puffs.material.set_shader_parameter("gusts", points)
		puffs.material.set_shader_parameter("ways", ways)
	render_target_update_mode = UPDATE_ONCE


func _scatter(cells: Vector2i, salt: int) -> MultiMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var noise := FastNoiseLite.new()
	noise.seed = salt
	noise.frequency = 0.3
	var spots := []  # [transform, tint, custom data]
	for layer in LAYERS:
		var gap: float = layer[1]
		for y in range(0, ceili((cells.y + 0.6) / gap)):
			for x in range(0, ceili((cells.x + 0.6) / gap)):
				var at := Vector2(x + rng.randf_range(-0.5, 0.5), y + rng.randf_range(-0.5, 0.5)) * gap
				var bulk := noise.get_noise_2dv(at)  # clouds gather in heaps, with valleys in between
				if bulk < layer[4]:
					continue
				var side: float = layer[0] * rng.randf_range(0.7, 1.15) * (1.0 + 0.5 * bulk)
				spots.append([Transform2D(0.0, Vector2(side, side), 0.0, at), layer[2], Color(rng.randi() % 8, layer[3], rng.randf(), rng.randf())])
	var mesh := MultiMesh.new()
	mesh.mesh = QuadMesh.new()
	mesh.use_colors = true
	mesh.use_custom_data = true
	mesh.instance_count = spots.size()
	for i in spots.size():
		mesh.set_instance_transform_2d(i, spots[i][0])
		mesh.set_instance_color(i, spots[i][1])
		mesh.set_instance_custom_data(i, spots[i][2])
	return mesh
