extends SubViewport
## The sea of clouds: cotton puffs heaped into mountains, drawn in one call. The mountains are only numbers
## (where, how wide, how high): they grow, travel with the wind and melt. Each puff belongs to one altitude and
## swells where a mountain reaches it (puffs.gdshader), so the clouds keep changing shape.
## The picture is redrawn only when blow() is called.

const PUFFS := preload("res://assets/puffs.png")
const SHADER := preload("res://view/puffs.gdshader")
const LIGHT := preload("res://view/light.gdshader")
## Colours from the lit tops to the bottom of the valleys, the edge that burns, the light thrown back; where the sun is, how high, and how much the edges burn.
## Ink must stay readable on `deep`: the night is moonlight, not black.
const HOURS := {
	"alba": {"c_light": Color("fff0d6"), "c_half": Color("f0c6ae"), "c_shade": Color("a3a2ba"), "deep": Color("5f8a9c"), "c_rim": Color("fff6df"), "c_bounce": Color("dba9a0"), "sun": Vector2(-0.9, -0.44), "climb": 0.55, "slant": 0.42, "rim": 0.6},
	"giorno": {"c_light": Color("fdf8e8"), "c_half": Color("cfdcd6"), "c_shade": Color("86aaae"), "deep": Color("4f8389"), "c_rim": Color("fffdf2"), "c_bounce": Color("c4cdb8"), "sun": Vector2(-0.62, -0.78), "climb": 0.75, "slant": 0.62, "rim": 0.5},
	"sera": {"c_light": Color("ffd68f"), "c_half": Color("d8a57e"), "c_shade": Color("7f8598"), "deep": Color("4c6379"), "c_rim": Color("fff0bd"), "c_bounce": Color("b98a78"), "sun": Vector2(-0.35, -0.94), "climb": 0.5, "slant": 0.38, "rim": 0.8},
	"notte": {"c_light": Color("e3e9ee"), "c_half": Color("a3b4cc"), "c_shade": Color("6b7f9f"), "deep": Color("465b7c"), "c_rim": Color("fbf8e6"), "c_bounce": Color("8a93ab"), "sun": Vector2(-0.62, -0.78), "climb": 0.5, "slant": 0.4, "rim": 0.8},
}
const WIND := Vector2(0.021, -0.025)  # cells per second, the way the smoke leans
const MARGIN := 2.0  # cells around the board where clouds come from and go to
const PLOT := 3.0  # one mountain at a time for each plot of this side
const LIFE := 260.0  # seconds from the first tuft to the last
const DOMES := 4  # heaped in a mountain, the first is the tallest
const MAX_PEAKS := 100
const MAX_HOLES := 64  # ponytail: in a longer match the oldest ones close
const MAX_SOURCES := 64
const PLUME := 26  # puffs of smoke for each source
const MAX_GUSTS := 64  # ponytail: a longer path only stirs its first 64 cells

var relief := SubViewport.new()  # the puffs without colours; this viewport is the same sky, lit
var sky := ColorRect.new()
var puffs := MultiMeshInstance2D.new()
var dressed := []
var plots := Vector2i.ZERO
var rng := RandomNumberGenerator.new()


func _init() -> void:
	for viewport in [self, relief]:
		viewport.disable_3d = true
		viewport.transparent_bg = true
		viewport.render_target_update_mode = UPDATE_DISABLED
	puffs.texture = PUFFS
	puffs.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	puffs.material = ShaderMaterial.new()
	puffs.material.shader = SHADER
	add_child(relief)
	relief.add_child(puffs)
	sky.material = ShaderMaterial.new()
	sky.material.shader = LIGHT
	sky.material.set_shader_parameter("relief", relief.get_texture())
	add_child(sky)
	light("giorno")


## Sets the hour of the day, one of HOURS.
func light(hour: String) -> void:
	for key in HOURS[hour]:
		sky.material.set_shader_parameter(key, HOURS[hour][key])
	for key in ["sun", "climb"]:
		puffs.material.set_shader_parameter(key, HOURS[hour][key])


## `cells` is the sky in cells of the clouds, `px` the side of one on the screen; the same `salt` always gives the same sky.
func dress(cells: Vector2, px: float, salt: int) -> void:
	if dressed == [cells, px, salt]:
		return
	dressed = [cells, px, salt]
	size = Vector2i((cells * px).round())
	relief.size = size
	sky.size = size
	sky.material.set_shader_parameter("cells", cells)
	plots = Vector2i((cells + Vector2.ONE * MARGIN * 2) / PLOT).max(Vector2i.ONE)
	puffs.scale = Vector2.ONE * px
	puffs.material.set_shader_parameter("px", px)
	puffs.material.set_shader_parameter("field", cells + Vector2.ONE * MARGIN * 2)
	puffs.multimesh = _scatter(cells, salt)


## Gusts: [where, in cells; when; direction; whether it bursts there]. Holes: x, y, radius, how open.
## Smoke: [where; size of the plume, negative for a tuft that stays there; 0 black .. 1 grey].
func blow(gusts: Array, holes: PackedVector4Array, smoke: Array, now: float) -> void:
	puffs.material.set_shader_parameter("hole_count", mini(holes.size(), MAX_HOLES))
	puffs.material.set_shader_parameter("holes", holes)
	var sources := PackedVector4Array()
	for s in smoke.slice(0, MAX_SOURCES):
		sources.append(Vector4(s[0].x, s[0].y, s[1], s[2]))
	puffs.material.set_shader_parameter("source_count", sources.size())
	sources.resize(MAX_SOURCES)
	puffs.material.set_shader_parameter("sources", sources)
	puffs.material.set_shader_parameter("now", now)
	puffs.material.set_shader_parameter("wind", WIND.normalized())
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
	var peaks := _peaks(now)
	puffs.material.set_shader_parameter("peak_count", mini(peaks.size(), MAX_PEAKS))
	peaks.resize(MAX_PEAKS)
	puffs.material.set_shader_parameter("peaks", peaks)
	puffs.material.set_shader_parameter("drift", WIND * now)
	relief.render_target_update_mode = UPDATE_ONCE
	render_target_update_mode = UPDATE_ONCE


## The mountains at this moment: x, y, radius, height. Nothing is stored: each one follows from its plot and the clock.
func _peaks(now: float) -> PackedVector4Array:
	var peaks := PackedVector4Array()
	for i in plots.x * plots.y:
		rng.seed = hash([dressed[2], i])
		var age := now / (LIFE * rng.randf_range(0.8, 1.25)) + rng.randf()
		rng.seed = hash([dressed[2], i, int(age)])
		age -= int(age)
		var at := Vector2(i % plots.x + rng.randf(), i / plots.x + rng.randf()) * PLOT - Vector2.ONE * MARGIN
		var wide := rng.randf_range(1.15, 1.55)
		var high := rng.randf_range(0.8, 1.0) * smoothstep(0.0, 0.3, age) * smoothstep(1.0, 0.65, age)
		at += WIND * LIFE * (age - 0.5)
		for k in DOMES:
			var turn := rng.randf() * TAU
			var size := 1.0 if k == 0 else rng.randf_range(0.45, 0.75)
			var off := Vector2.ZERO if k == 0 else Vector2(cos(turn), sin(turn)) * wide * rng.randf_range(0.7, 1.05)
			if high > 0.02:
				peaks.append(Vector4(at.x + off.x, at.y + off.y, wide * size * (0.75 + 0.25 * high), high * minf(1.0, size + 0.1)))
	return peaks


func _scatter(cells: Vector2, salt: int) -> MultiMesh:
	rng.seed = salt
	var spots := []  # [transform, custom data], from the bottom up
	var field := cells + Vector2.ONE * MARGIN * 2
	# [altitude, spacing, size]
	for layer in [[-1.0, 0.9, 1.9], [0.0, 0.62, 1.35], [0.16, 0.54, 1.15], [0.32, 0.5, 1.05], [0.48, 0.48, 0.98], [0.64, 0.46, 0.92], [0.8, 0.44, 0.86]]:
		var gap: float = layer[1]
		for y in int(field.y / gap):
			for x in int(field.x / gap):
				var at := Vector2(x + rng.randf(), y + rng.randf()) * gap
				var side: float = layer[2] * rng.randf_range(0.75, 1.2)
				spots.append([Transform2D(0.0, Vector2(side, side), 0.0, at), Color(rng.randi() % 8, layer[0] + (rng.randf() * 0.1 if layer[0] > 0.0 else 0.0), rng.randf(), rng.randf())])
	for n in MAX_SOURCES:
		for i in PLUME:
			spots.append([Transform2D(0.0, Vector2.ONE * rng.randf_range(0.42, 0.66), 0.0, Vector2.ZERO), Color(rng.randi() % 8, 2.0 + n, (i + rng.randf()) / PLUME, rng.randf())])
	var mesh := MultiMesh.new()
	mesh.mesh = QuadMesh.new()
	mesh.use_custom_data = true
	mesh.instance_count = spots.size()
	for i in spots.size():
		mesh.set_instance_transform_2d(i, spots[i][0])
		mesh.set_instance_custom_data(i, spots[i][1])
	return mesh
