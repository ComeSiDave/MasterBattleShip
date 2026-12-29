extends Control
## The head of the chart: an old engraving, the name of the place in its cartouche with the skies of the journey, a compass rose.

const Style := preload("res://view/style.gd")
const CARTOUCHE := preload("res://assets/etch_cartouche.png")
const ROSES := [preload("res://assets/rose_0.png"), preload("res://assets/rose_1.png"), preload("res://assets/rose_2.png"), preload("res://assets/rose_3.png")]
const ART := {
	"warship": preload("res://assets/etch_warship.png"), "monster": preload("res://assets/etch_monster.png"), "caravel": preload("res://assets/etch_caravel.png"),
	"ship": preload("res://assets/etch_ship.png"), "beluga": preload("res://assets/etch_beluga.png"), "mountains": preload("res://assets/etch_mountains.png"),
}
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
const WIDTH := 440.0
const HEIGHT := 112.0
const HUB := Vector2(376, 56)  # the middle of the rose: the rays of the paper start here

var place := ""
var now := 0  # the sky being played, from 1
var skies := 0  # how many the journey has; 0 for a free match
var art: Texture2D = ART.warship
var rose: Texture2D = ROSES[0]


func _init() -> void:
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material = Style.worn()


## `salt` picks the rose and the engraving, so that every sky has its own.
func show_sky(p_place: String, p_now: int, p_skies: int, salt: int) -> void:
	place = p_place
	now = p_now
	skies = p_skies
	art = ART.values()[salt % ART.size()]
	rose = ROSES[salt % ROSES.size()]
	queue_redraw()


func _draw() -> void:
	_fit(art, Rect2(8, 4, 104, 106))
	_fit(CARTOUCHE, Rect2(111, -2, 212, 116))
	_fit(rose, Rect2(HUB - Vector2.ONE * 59, Vector2.ONE * 118))
	var middle := Vector2(217, 67 if skies > 0 else 76)
	var size := 20
	while Style.TYPE.get_string_size(place.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > 104:
		size -= 1
	_write(middle, place.to_upper(), size, Style.INK)
	if skies > 0:
		_draw_skies(Vector2(217, 84))


func _fit(picture: Texture2D, area: Rect2) -> void:
	var size := picture.get_size()
	size *= minf(area.size.x / size.x, area.size.y / size.y)
	draw_texture_rect(picture, Rect2(area.get_center() - size / 2, size), false)


func _write(c: Vector2, text: String, size: int, color: Color) -> void:
	var words := Style.TYPE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(Style.TYPE, c + Vector2(-words / 2, size * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## The skies already won are struck out, the one being played is ringed in red.
func _draw_skies(c: Vector2) -> void:
	var step := minf(27.0, 108.0 / skies)
	for i in skies:
		var at := c + Vector2((i - (skies - 1) / 2.0) * step, 0)
		var here := i + 1 == now
		_write(at, ROMAN[i], 13, Style.RED if here else Color(Style.INK, 0.85 if i + 1 < now else 0.7))
		var half: float = 4.0 + 2.0 * ROMAN[i].length()
		if here:
			var ring := PackedVector2Array()
			for k in 27:  # drawn in one go: the ends do not quite meet
				var turn := -0.9 - k * TAU / 25.0
				ring.append(at + Vector2(cos(turn) * (half + 4.5), sin(turn) * 9.0) * (1.0 + 0.004 * k + 0.03 * sin(k * 1.7)))
			draw_polyline(ring, Style.RED, 1.5, true)
		elif i + 1 < now:
			draw_polyline(PackedVector2Array([at + Vector2(-half - 2, 5), at + Vector2(0, -0.6), at + Vector2(half + 3, -6)]), Style.INK, 1.3, true)
