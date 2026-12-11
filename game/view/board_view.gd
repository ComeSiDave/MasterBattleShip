extends Control
## Draws a 2D board plus a one-cell margin. Tap a cell to fire, tap the margin to aim the radar.

signal cell_pressed(cell: PackedInt32Array)
signal edge_pressed(start: PackedInt32Array, dir: PackedInt32Array)

const CELL := 36
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"

var board
var show_ships := false
var rays: Array = []  # {"in": Vector2i, "out": Vector2i, "n": int}, positions in the margin


func setup(p_board, p_rays: Array, p_show_ships: bool) -> void:
	board = p_board
	rays = p_rays
	show_ships = p_show_ships
	custom_minimum_size = Vector2(board.dims[0] + 2, board.dims[1] + 2) * CELL
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var p := Vector2i((event.position / CELL).floor()) - Vector2i.ONE
	var w: int = board.dims[0]
	var h: int = board.dims[1]
	var in_x := p.x >= 0 and p.x < w
	var in_y := p.y >= 0 and p.y < h
	if in_x and in_y:
		cell_pressed.emit(PackedInt32Array([p.x, p.y]))
	elif in_y and p.x == -1:
		edge_pressed.emit(PackedInt32Array([0, p.y]), PackedInt32Array([1, 0]))
	elif in_y and p.x == w:
		edge_pressed.emit(PackedInt32Array([w - 1, p.y]), PackedInt32Array([-1, 0]))
	elif in_x and p.y == -1:
		edge_pressed.emit(PackedInt32Array([p.x, 0]), PackedInt32Array([0, 1]))
	elif in_x and p.y == h:
		edge_pressed.emit(PackedInt32Array([p.x, h - 1]), PackedInt32Array([0, -1]))


func _draw() -> void:
	var w: int = board.dims[0]
	var h: int = board.dims[1]
	# Edge labels: letters above/below, numbers left/right. They are also the radar targets.
	for x in w:
		_label(Vector2i(x, -1), LETTERS[x], Color(1, 1, 1, 0.5))
		_label(Vector2i(x, h), LETTERS[x], Color(1, 1, 1, 0.5))
	for y in h:
		_label(Vector2i(-1, y), str(y + 1), Color(1, 1, 1, 0.5))
		_label(Vector2i(w, y), str(y + 1), Color(1, 1, 1, 0.5))
	for x in w:
		for y in h:
			var r := _rect(Vector2i(x, y))
			draw_rect(r, Color("1d4e89"))
			draw_rect(r, Color("2f6fb3"), false)
	if show_ships:
		for ship in board.ships:
			for cell in ship.cells:
				var r := _rect(Vector2i(cell[0], cell[1])).grow(-4)
				draw_rect(r, Color("8a96a3"))
				if ship.mirror == -1:  # "/"
					draw_line(r.position + Vector2(0, r.size.y), r.position + Vector2(r.size.x, 0), Color.WHITE, 2)
				elif ship.mirror == 1:  # "\"
					draw_line(r.position, r.end, Color.WHITE, 2)
	for cell in board.shots:
		var c := _rect(Vector2i(cell[0], cell[1])).get_center()
		if board.shots[cell] == "hit":
			draw_circle(c, CELL * 0.3, Color("e5484d"))
		else:
			draw_circle(c, CELL * 0.12, Color(1, 1, 1, 0.7))
	for ray in rays:
		var text := str(ray.n)
		if ray["in"] == ray.out:
			_label(ray["in"], "«%s»" % text, Color("ffd60a"), true)
		else:
			_label(ray["in"], text, Color("ffd60a"), true)
			_label(ray.out, text, Color("ffd60a"), true)


func _rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell + Vector2i.ONE) * CELL, Vector2.ONE * CELL)


func _label(cell: Vector2i, text: String, color: Color, boxed := false) -> void:
	var r := _rect(cell)
	if boxed:
		draw_rect(r.grow(-2), Color(0, 0, 0, 0.6))
	var font := ThemeDB.fallback_font
	var size := 16
	var pos := Vector2(r.position.x, r.get_center().y + font.get_ascent(size) * 0.35)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, CELL, size, color)
