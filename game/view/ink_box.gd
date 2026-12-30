extends StyleBox
## What a button stands on. The one rule of the whole interface: what is raised can be touched, what is flat is only to be read.
## Raised: a patch of thick skin cut by hand and laid on the chart, lit from the top left like everything else.

enum { RAISED, MAIN, SUNK, HELD, OFF, FLAT }
## [thickness, how far it sits above its place, shadow, face]
const LOOK := {
	RAISED: [2.5, 0.0, 1.0, Color("ebd7a6")],
	MAIN: [4.0, 0.0, 1.3, Color("f0ddac")],
	SUNK: [0.5, -2.0, 0.2, Color("dcc48e")],
	HELD: [3.5, 2.0, 1.6, Color("f3e4ba")],
}
const EDGE := Color("a67c45")
const SHINE := Color("fff3cf")
const INK := Color("33231a")
const CHOSEN := Color("2b6560")  # verdigris: what is in hand, what is picked
const SKIN := preload("res://assets/parchment.webp")

var kind: int


func _init(p_kind := RAISED) -> void:
	kind = p_kind
	var fall: float = -LOOK[kind][1] if LOOK.has(kind) else 0.0  # what is written on it moves with it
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
	patch(item, _cut(rect.grow(-2)), kind, _cut(rect.grow(-6.5)))


## A box cut by hand.
static func _cut(rect: Rect2) -> PackedVector2Array:
	var points := PackedVector2Array()
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side + 1) % 4]
		var out := (b - a).normalized().orthogonal()
		for i in 8:
			points.append(a.lerp(b, i / 8.0) + out * (0.8 * sin(i * 2.7 + side * 1.9 + rect.size.x) if i > 0 else -1.0))
	return points


## Any clockwise shape as a patch, with an ink line along `line`, if there is one.
static func patch(item: RID, shape: PackedVector2Array, look: int, line := PackedVector2Array()) -> void:
	var rs := RenderingServer
	if look == OFF:
		_ink(item, line, Color(INK, 0.4), 1.0)
		return
	var thick: float = LOOK[look][0]
	var lift: float = LOOK[look][1]
	for k in [1.0, 2.0, 3.0]:
		_fill(item, _moved(shape, Vector2(0.9, 1.7) * k * LOOK[look][2] + Vector2(0, thick)), Color(INK, 0.11))
	var up := Vector2(-0.5, -1.0) * lift
	_fill(item, _moved(shape, Vector2(thick * 0.6, thick)), EDGE)
	var face := _moved(shape, up)
	_fill(item, face, LOOK[look][3])
	var uvs := PackedVector2Array()
	for p in face:
		uvs.append(p / Vector2(440, 1000) + Vector2(0.1, 0.1))
	rs.canvas_item_add_polygon(item, face, PackedColorArray([Color(1, 1, 1, 0.3)]), uvs, SKIN.get_rid())
	for i in face.size():
		var a := face[i]
		var b := face[(i + 1) % face.size()]
		var out := (b - a).normalized().orthogonal()
		var light := out.dot(Vector2(-0.62, -0.78))
		rs.canvas_item_add_line(item, a, b, Color(SHINE, 0.95) if light > 0.2 else Color(INK, 0.5), 1.3 if light > 0.2 else 0.8, true)
	_ink(item, _moved(line, up), CHOSEN if look == HELD else INK, 2.5 if look == HELD else 1.0)


static func _moved(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * points


static func _fill(item: RID, points: PackedVector2Array, color: Color) -> void:
	RenderingServer.canvas_item_add_polygon(item, points, PackedColorArray([color]))


static func _ink(item: RID, points: PackedVector2Array, color: Color, width: float) -> void:
	if points.is_empty():
		return
	points.append(points[0])
	RenderingServer.canvas_item_add_polyline(item, points, PackedColorArray([color]), width, true)
