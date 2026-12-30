extends StyleBox
## What a button stands on. The one rule of the whole interface: what is raised can be touched, what is flat is only to be read.
## The relief is an engraved plate, printed on the chart like the cartouche: see design/bozze/targhette.py.

enum { RAISED, MAIN, SUNK, HELD, OFF, FLAT, TAG }
const PLAQUES := {
	RAISED: preload("res://assets/plaque_raised.png"),
	MAIN: preload("res://assets/plaque_main.png"),
	SUNK: preload("res://assets/plaque_sunk.png"),
	HELD: preload("res://assets/plaque_held.png"),
	OFF: preload("res://assets/plaque_raised.png"),
	TAG: preload("res://assets/plaque_tag.png"),  # brings its own paper and ink: it lies on the clouds, not on the chart
}
const SCALE := 3.0  # pixels of a plate in a unit
const MARGIN := 8.0  # around the plate, for its shadow
const INK := Color("33231a")
const CHOSEN := Color("2b6560")  # verdigris: what is in hand, what is picked

var kind: int


func _init(p_kind := RAISED) -> void:
	kind = p_kind
	var fall := 1.5 if kind == SUNK else 0.0
	content_margin_left = 13
	content_margin_right = 13
	content_margin_top = 7 + fall
	content_margin_bottom = 7 - fall


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(MARGIN)


## A quarter of the plate from each corner: it is cut to size, never stretched.
func _draw(item: RID, rect: Rect2) -> void:
	if kind == FLAT:
		RenderingServer.canvas_item_add_line(item, Vector2(rect.position.x + 6, rect.end.y), rect.end - Vector2(6, 0), Color(INK, 0.35), 1.0, true)
		return
	var plaque: Texture2D = PLAQUES[kind]
	var ink := Color(CHOSEN if kind == HELD else INK, 0.35 if kind == OFF else 0.92)
	if kind == TAG:
		ink = Color.WHITE
	var box := rect.grow(MARGIN - 2)
	var half := box.size / 2
	for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var from: Vector2 = corner * (plaque.get_size() - half * SCALE)
		plaque.draw_rect_region(item, Rect2(box.position + corner * half, half), Rect2(from, half * SCALE), ink)
