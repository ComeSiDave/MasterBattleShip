extends SubViewport
## The sea of clouds: about a thousand cotton puffs heaped into mountains, drawn in one call.
## Light is worked out once, when they are scattered; the wind and the holes move the puffs themselves
## (puffs.gdshader). The picture is redrawn only when blow() is called.

const PUFFS := preload("res://assets/puffs.png")
const SHADER := preload("res://view/puffs.gdshader")
const TO_LIGHT := Vector2(-0.62, -0.78)  # top left, like everything else
const DEEP := Color(0.45, 0.66, 0.72)  # valley floor, half light, sunlit top
const HALF := Color(0.8, 0.91, 0.93)
const SUNLIT := Color(1.12, 1.08, 1.0)
const RELIEF := 5  # height samples per cell
const MAX_GUSTS := 64  # ponytail: a longer path only stirs its first 64 cells

var puffs := MultiMeshInstance2D.new()
var dressed := []
var relief := PackedFloat32Array()  # height of the clouds, 0..1
var relief_size := Vector2i.ZERO


func _init() -> void:
	disable_3d = true
	transparent_bg = true
	render_target_update_mode = UPDATE_DISABLED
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
	puffs.scale = Vector2.ONE * px
	puffs.material.set_shader_parameter("px", float(px))
	puffs.material.set_shader_parameter("cells", Vector2(cells))
	puffs.multimesh = _scatter(cells, salt)


## `tear`: distance from the nearest hole, see board_view.gd.
func open(tear: Texture2D) -> void:
	puffs.material.set_shader_parameter("tear", tear)


## Gusts: [where, in cells; when; direction; whether it bursts there].
func blow(gusts: Array, now: float) -> void:
	var points := PackedVector4Array()
	var ways := PackedVector2Array()
	for g in gusts.slice(0, MAX_GUSTS):
		points.append(Vector4(g[0].x, g[0].y, now - g[1], 1.0 if g[3] else 0.0))
		ways.append(g[2])
	puffs.material.set_shader_parameter("now", now)
	puffs.material.set_shader_parameter("count", points.size())
	if not points.is_empty():
		points.resize(MAX_GUSTS)
		ways.resize(MAX_GUSTS)
		puffs.material.set_shader_parameter("gusts", points)
		puffs.material.set_shader_parameter("ways", ways)
	render_target_update_mode = UPDATE_ONCE


## Mountains of cloud: domes of different size and height, with low ground in between.
func _raise(cells: Vector2i, rng: RandomNumberGenerator) -> void:
	relief_size = (cells + Vector2i.ONE * 2) * RELIEF
	relief.resize(relief_size.x * relief_size.y)
	relief.fill(0.0)
	for y in range(0, cells.y + 2, 2):
		for x in range(0, cells.x + 2, 2):
			var top := Vector2(x + rng.randf_range(0.0, 2.0), y + rng.randf_range(0.0, 2.0)) * RELIEF
			var wide := rng.randf_range(0.9, 2.1) * RELIEF
			var high := clampf(wide / RELIEF / 2.1 * rng.randf_range(0.7, 1.15), 0.0, 1.0)
			for j in range(maxi(0, int(top.y - wide)), mini(relief_size.y, int(top.y + wide) + 1)):
				for i in range(maxi(0, int(top.x - wide)), mini(relief_size.x, int(top.x + wide) + 1)):
					var d := top.distance_squared_to(Vector2(i, j)) / (wide * wide)
					if d < 1.0:
						relief[j * relief_size.x + i] = maxf(relief[j * relief_size.x + i], high * sqrt(1.0 - d))


func _height(at: Vector2) -> float:
	var p := Vector2i(((at + Vector2.ONE) * RELIEF).round()).clamp(Vector2i.ZERO, relief_size - Vector2i.ONE)
	return relief[p.y * relief_size.x + p.x]


## Colour of a puff: does its slope face the sun, and does a mountain stand in between?
func _light(at: Vector2, h: float) -> Color:
	var facing := _height(at - TO_LIGHT * 0.35) - _height(at + TO_LIGHT * 0.35)
	var shadow := 0.0
	for i in range(1, 7):
		shadow = maxf(shadow, _height(at + TO_LIGHT * i * 0.35) - h - i * 0.1)
	var lit := clampf(0.5 + 0.35 * h - 1.0 * facing - 1.3 * shadow, 0.0, 1.0)
	return DEEP.lerp(HALF, lit * 2.0) if lit < 0.5 else HALF.lerp(SUNLIT, lit * 2.0 - 1.0)


func _scatter(cells: Vector2i, salt: int) -> MultiMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	_raise(cells, rng)
	var spots := []  # [height, transform, tint, custom data]
	# [spacing, size, bare below this height]: floor, slopes, tufts on the mountains.
	for layer in [[0.9, 1.9, -1.0], [0.5, 1.05, 0.0], [0.36, 0.66, 0.38]]:
		var gap: float = layer[0]
		for y in range(0, ceili((cells.y + 0.6) / gap)):
			for x in range(0, ceili((cells.x + 0.6) / gap)):
				var at := Vector2(x + rng.randf_range(-0.5, 0.5), y + rng.randf_range(-0.5, 0.5)) * gap
				var h := _height(at)
				if h < layer[2]:
					continue
				var side: float = layer[1] * rng.randf_range(0.75, 1.15) * (0.85 + 0.35 * h)
				var ground: bool = layer[2] < 0.0
				var tint := DEEP if ground else _light(at, h)
				spots.append([-1.0 if ground else h + layer[2] * 0.1, Transform2D(0.0, Vector2(side, side), 0.0, at), tint,
					Color(rng.randi() % 8, 0.0 if ground else 0.3 + 0.7 * h, rng.randf(), rng.randf())])
	spots.sort_custom(func(a, b): return a[0] < b[0])
	var mesh := MultiMesh.new()
	mesh.mesh = QuadMesh.new()
	mesh.use_colors = true
	mesh.use_custom_data = true
	mesh.instance_count = spots.size()
	for i in spots.size():
		mesh.set_instance_transform_2d(i, spots[i][1])
		mesh.set_instance_color(i, spots[i][2])
		mesh.set_instance_custom_data(i, spots[i][3])
	return mesh
