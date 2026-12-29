extends StyleBox
## A box ruled by hand on the paper: a thin second line inside, or a single stroke that bulges a little.

var ink: Color
var ruled: bool


func _init(p_ink := Color.BLACK, p_ruled := true) -> void:
	ink = p_ink
	ruled = p_ruled
	content_margin_left = 9
	content_margin_right = 9
	content_margin_top = 7
	content_margin_bottom = 7


func _draw(item: RID, rect: Rect2) -> void:
	RenderingServer.canvas_item_add_rect(item, rect.grow(-2), Color(0.95, 0.89, 0.71, 0.4 if ruled else 0.65))
	_stroke(item, rect.grow(-1.5), 1.5, 0.0 if ruled else 2.0)
	if ruled:
		_stroke(item, rect.grow(-4.5), 0.7, 0.0)


func _stroke(item: RID, rect: Rect2, width: float, bulge: float) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side + 1) % 4]
		var out := (b - a).normalized().orthogonal()
		for i in 8:
			var shiver := 0.45 * sin(i * 2.7 + side * 1.9 + rect.size.x) if i > 0 else 0.0
			points.append(a.lerp(b, i / 8.0) + out * (shiver + bulge * sin(PI * i / 8.0) - bulge))
			colors.append(ink)
	points.append(points[0])
	colors.append(ink)
	RenderingServer.canvas_item_add_polyline(item, points, colors, width, true)
