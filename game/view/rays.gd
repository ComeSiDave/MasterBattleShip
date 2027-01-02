extends Control
## What the radar does, in three small drawings: no ship, a ship in the way, a ship that lies diagonally. The ray runs through each in turn.

const Style := preload("res://view/style.gd")
const BoardView := preload("res://view/board_view.gd")
const HAND := preload("res://assets/hand.png")
const WIDE := 124.0  # pixels of a drawing
const CELL := 23.0
const SIDE := 4  # cells
const CORNER := Vector2(16, 24)
const RUN := 1.3  # seconds of a ray
const ROUND := 6.5  # seconds before they all start again
## [caption, pose of the ship or -1, its middle cell, cells of the ray from the edge where it goes in to the one where it comes out]
const CASES := [
	["Nessuna nave: esce dritto", -1, Vector2.ZERO, [Vector2(-1, 1), Vector2(4, 1)]],
	["Una nave: torna indietro", 1, Vector2(2, 1), [Vector2(-1, 1), Vector2(2, 1), Vector2(-1, 1)]],
	["Nave in diagonale: esce di lato", 2, Vector2(2, 1), [Vector2(-1, 1), Vector2(2, 1), Vector2(2, 4)]],
]

var clock := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(WIDE * CASES.size(), 196)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		clock += delta
		queue_redraw()


func _draw() -> void:
	for i in CASES.size():
		var case: Array = CASES[i]
		var corner := CORNER + Vector2(WIDE * i, 0)
		var at := func(c: Vector2) -> Vector2: return corner + (c + Vector2.ONE * 0.5) * CELL
		for k in SIDE + 1:
			draw_line(corner + Vector2(-2, k * CELL), corner + Vector2(SIDE * CELL + 2, k * CELL), Color(Style.INK, 0.4), 1.0, true)
			draw_line(corner + Vector2(k * CELL, -2), corner + Vector2(k * CELL, SIDE * CELL + 2), Color(Style.INK, 0.4), 1.0, true)
		if case[1] >= 0:
			var art: Texture2D = BoardView.SHIPS[3][1][case[1]]
			var size := art.get_size() * BoardView.SPRITE * CELL / art.get_height()
			draw_set_transform(at.call(case[2]), BoardView.POSES[case[1]].angle())
			draw_texture_rect(art, Rect2(-size / 2, size), false)
			draw_set_transform(Vector2.ZERO)
		var t := fmod(clock, ROUND) - i * (RUN + 0.4) - 0.4
		var way: PackedVector2Array = PackedVector2Array(case[3].map(at))
		if t > 0.0:
			trail(self, way, t / RUN, 3.2)
		if t < RUN * 0.3:  # the finger that starts it
			var hand := Vector2(44.0 * HAND.get_width() / HAND.get_height(), 44.0)
			draw_texture_rect(HAND, Rect2(way[0] + Vector2(-hand.x * 0.26, 2.0 if t > -0.15 else 7.0), hand), false)
		draw_multiline_string(Style.PEN, Vector2(WIDE * i + 3, CORNER.y + SIDE * CELL + 40), case[0], HORIZONTAL_ALIGNMENT_CENTER, WIDE - 6, 17, 3, Style.INK)


## The way of a ray in ink, as far as `t` (0..1), with an arrow at its head. Going and coming back keep to their own side.
static func trail(on: CanvasItem, way: PackedVector2Array, t: float, wide: float) -> void:
	var line := PackedVector2Array()
	for i in way.size():
		var before := (way[i] - way[i - 1]).normalized() if i > 0 else Vector2.ZERO
		var after := (way[i + 1] - way[i]).normalized() if i < way.size() - 1 else Vector2.ZERO
		if before.dot(after) < -0.5:
			line.append_array([way[i] + before.orthogonal() * wide * 1.3, way[i] + after.orthogonal() * wide * 1.3])
		else:
			line.append(way[i] + (before if before == after or after == Vector2.ZERO else after if before == Vector2.ZERO else before + after).orthogonal() * wide * 1.3)
	var far := 0.0
	for i in line.size() - 1:
		far += line[i].distance_to(line[i + 1])
	var left := far * clampf(t, 0.02, 1.0)
	var run := PackedVector2Array([line[0]])
	for i in line.size() - 1:
		var step := line[i].distance_to(line[i + 1])
		run.append(line[i].lerp(line[i + 1], minf(1.0, left / maxf(step, 0.01))))
		left -= step
		if left <= 0.0:
			break
	var tip := run[-1]
	var dir := (tip - run[-2]).normalized()
	var barbs := PackedVector2Array([tip - dir.rotated(0.5) * wide * 4.0, tip, tip - dir.rotated(-0.5) * wide * 4.0])
	for ink in [[Color(Style.CREAM, 0.85), wide * 1.9], [Style.INK, wide]]:
		on.draw_polyline(run, ink[0], ink[1], true)
		on.draw_polyline(barbs, ink[0], ink[1], true)
