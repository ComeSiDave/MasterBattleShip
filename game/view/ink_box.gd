extends StyleBox
## What a button stands on. The one rule of the whole interface: what is raised can be touched, what is flat is only to be read.
## The relief is drawn, like everything on the chart: a pen outline, heavier away from the light, and hatching for the shade.
## No smooth shadows, no thickness: they look glued on.

enum { RAISED, MAIN, SUNK, HELD, OFF, FLAT }
## [weight of the outline, length of the hatching, how much paler than the chart, how far what is written on it moves]
const LOOK := {
	RAISED: [1.0, 4.5, 0.10, 0.0],
	MAIN: [1.45, 6.5, 0.17, 0.0],
	SUNK: [1.0, 0.0, 0.0, 1.5],
	HELD: [1.7, 6.0, 0.24, -0.5],
}
const SHINE := Color("fff3cf")
const INK := Color("33231a")
const CHOSEN := Color("2b6560")  # verdigris: what is in hand, what is picked
const SKIN := preload("res://assets/parchment.webp")
const LIGHT := Vector2(-0.62, -0.78)

var kind: int


func _init(p_kind := RAISED) -> void:
	kind = p_kind
	var fall: float = LOOK[kind][3] if LOOK.has(kind) else 0.0
	content_margin_left = 10
	content_margin_right = 10
	content_margin_top = 7 + fall
	content_margin_bottom = 7 - fall


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(12)


func _draw(item: RID, rect: Rect2) -> void:
	if kind == FLAT:
		RenderingServer.canvas_item_add_line(item, Vector2(rect.position.x + 6, rect.end.y), rect.end - Vector2(6, 0), Color(INK, 0.35), 1.0, true)
		return
	patch(item, _cut(rect.grow(-3)), kind)
	if kind == OFF:
		return
	var ink := CHOSEN if kind == HELD else INK
	for i in 4:  # the four strokes cross a little at the corners
		var out := Vector2(-1 if i in [0, 3] else 1, -1 if i < 2 else 1)
		var p := rect.get_center() + out * (rect.size / 2 - Vector2(3, 3))
		var past := 2.5 + 1.5 * sin(rect.size.x + i * 2.3)
		RenderingServer.canvas_item_add_line(item, p, p + Vector2(out.x * past, 0.4), Color(ink, 0.8), 0.9, true)
		RenderingServer.canvas_item_add_line(item, p, p + Vector2(-0.4, out.y * past * 0.8), Color(ink, 0.8), 0.9, true)


## A box drawn by hand.
static func _cut(rect: Rect2) -> PackedVector2Array:
	var points := PackedVector2Array()
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side + 1) % 4]
		var out := (b - a).normalized().orthogonal()
		for i in 14:
			points.append(a.lerp(b, i / 14.0) + out * (0.7 * sin(i * 0.9 + side * 1.9 + rect.size.x) + 0.35 * sin(i * 2.7 + rect.size.y + side) if i > 0 else 0.0))
	return points


## Any clockwise shape, drawn. `covers`: it hides what is below, with a piece of the same skin.
static func patch(item: RID, shape: PackedVector2Array, look: int, covers := false) -> void:
	if look == OFF:
		_outline(item, shape, Color(INK, 0.35), 0.0, 0.8)
		return
	var weight: float = LOOK[look][0]
	var hatch: float = LOOK[look][1]
	var ink := CHOSEN if look == HELD else INK
	if covers:
		var uvs := PackedVector2Array()
		for p in shape:
			uvs.append((p + Vector2(140, 300)) / Vector2(440, 1000))
		RenderingServer.canvas_item_add_polygon(item, shape, PackedColorArray([Color.WHITE]), uvs, SKIN.get_rid())
	RenderingServer.canvas_item_add_polygon(item, shape, PackedColorArray([Color(SHINE, LOOK[look][2]) if look != SUNK else Color(INK, 0.07)]))
	_hatch(item, shape, ink, hatch if look != SUNK else -5.0)
	_outline(item, shape, ink, weight, 0.75)
	_outline(item, _inside(shape, 3.6), Color(ink, 0.5), 0.0, 0.7)


## A pen line that swells on the sides away from the light.
static func _outline(item: RID, points: PackedVector2Array, color: Color, swell: float, thin: float) -> void:
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var shade := maxf(0.0, -(b - a).normalized().orthogonal().dot(LIGHT))
		RenderingServer.canvas_item_add_line(item, a, b, color, thin + swell * (0.35 + shade) * (1.0 + 0.25 * sin(i * 1.7)), true)


## Short strokes, all leaning the same way: outside the sides in shade, or inside the lit ones (`length` below 0) when it is pressed in.
static func _hatch(item: RID, points: PackedVector2Array, color: Color, length: float) -> void:
	var lean := Vector2(0.55, 0.83)
	var walked := 0.0
	var n := 0
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var side := a.distance_to(b)
		var shade := -(b - a).normalized().orthogonal().dot(LIGHT) * signf(length)
		while walked < side:
			n += 1
			if shade > 0.2:
				var from := a.lerp(b, walked / side)
				var reach := absf(length) * minf(1.0, shade * 1.3) * (0.8 + 0.3 * sin(n * 2.4))
				RenderingServer.canvas_item_add_line(item, from, from + lean * reach, Color(color, 0.6 + 0.2 * sin(n * 1.3)), 0.8, true)
			walked += 3.1 + 0.6 * sin(n * 3.7)
		walked -= side


static func _inside(points: PackedVector2Array, depth: float) -> PackedVector2Array:
	var inner := PackedVector2Array()
	for i in points.size():
		var before := (points[i] - points[i - 1]).normalized().orthogonal()
		var after := (points[(i + 1) % points.size()] - points[i]).normalized().orthogonal()
		var out := before + after
		inner.append(points[i] - out / maxf(0.5, out.length_squared() / 2.0) * (depth + 0.4 * sin(i * 1.9)))
	return inner
