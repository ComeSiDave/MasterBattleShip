extends SubViewport
## The mountains of a sky, drawn once: they do not move. See peaks.gdshader.

const CloudDeck := preload("res://view/cloud_deck.gd")
const SHADER := preload("res://view/peaks.gdshader")
## The same massif drawn by five hands: every sky has one of them.
const TINTS := [preload("res://assets/peaks_rilievo.webp"), preload("res://assets/peaks_penna.webp"), preload("res://assets/peaks_granito.webp"), preload("res://assets/peaks_dolomia.webp"), preload("res://assets/peaks_ghiaccio.webp")]
const FORM := preload("res://assets/peaks_form.webp")
const ACROSS := 6.5  # cells the massif covers, see the shader
const MOST := 16
const SPILL := 0.4  # cells past the grid, see the shader
const TRIES := 300

static var heights: Image  # of the massif, small

var rect := ColorRect.new()


func _init() -> void:
	disable_3d = true
	transparent_bg = true
	render_target_update_mode = UPDATE_DISABLED
	rect.material = ShaderMaterial.new()
	rect.material.shader = SHADER
	rect.material.set_shader_parameter("form", FORM)
	add_child(rect)


func light(hour: String) -> void:
	for key in ["c_light", "c_half", "c_shade", "deep", "sun"]:
		rect.material.set_shader_parameter(key, CloudDeck.HOURS[hour][key])
	render_target_update_mode = UPDATE_ONCE


## `px` is the side of a cell on the screen; the same `salt` always cuts the same piece of the massif.
func dress(peaks: Dictionary, cells: Vector2, px: float, salt: int) -> void:
	rect.material.set_shader_parameter("tint", TINTS[posmod(salt, TINTS.size())])
	var spots := PackedVector2Array()
	for cell in peaks.keys().slice(0, MOST):
		spots.append(Vector2(cell[0] + 0.5, cell[1] + 0.5))
	var low := spots[0]
	var top := spots[0]
	for spot in spots:
		low = low.min(spot)
		top = top.max(spot)
	rect.material.set_shader_parameter("origin", _cut(spots, Vector2.ONE - low, (Vector2.ONE * (ACROSS - 2.0) - (top - low)).max(Vector2.ZERO), salt))
	rect.material.set_shader_parameter("count", spots.size())
	spots.resize(MOST)
	rect.material.set_shader_parameter("peaks", spots)
	rect.material.set_shader_parameter("cells", cells)
	size = Vector2i(((cells + Vector2.ONE * 2 * SPILL) * px).round().max(Vector2.ONE))
	rect.size = size
	render_target_update_mode = UPDATE_ONCE


## Where to cut: among many places, the one whose ridges pass best under every cell.
static func _cut(spots: PackedVector2Array, from: Vector2, room: Vector2, salt: int) -> Vector2:
	if heights == null:
		heights = FORM.get_image()
		if heights.is_compressed():
			heights.decompress()
		heights.resize(128, 128, Image.INTERPOLATE_BILINEAR)
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	var best := from
	var most := -1.0
	for i in TRIES:
		var at := from + Vector2(rng.randf(), rng.randf()) * room
		var least := 1.0
		for spot in spots:
			var p := Vector2i((spot + at) / ACROSS * 128.0).clampi(0, 127)
			least = minf(least, heights.get_pixelv(p).a)
		if least > most:
			most = least
			best = at
	return best
