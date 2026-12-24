extends Control
## Draws a 2D board plus a one-cell margin. Tap a cell to fire, tap the margin to aim the radar.

signal cell_pressed(cell: PackedInt32Array)
signal edge_pressed(start: PackedInt32Array, dir: PackedInt32Array)

const CELL := 36  # full size; line widths and fonts are drawn for this size
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const SEA := preload("res://assets/sea.svg")
const BOW := preload("res://assets/ship_bow.svg")
const MID := preload("res://assets/ship_mid.svg")
const STERN := preload("res://assets/ship_stern.svg")
const RAY_COLORS := [Color("ffd60a"), Color("4cc9f0"), Color("f72585"), Color("80ed99"), Color("ff9f1c"), Color("b388ff"), Color("ff595e"), Color("2ec4b6")]

var board
var cell_size := CELL
var show_ships := false
var rays: Array = []  # {"in": Vector2i, "out": Vector2i, "n": int}, positions in the margin


func _init() -> void:
	texture_repeat = TEXTURE_REPEAT_ENABLED


func setup(p_board, p_rays: Array, p_show_ships: bool) -> void:
	board = p_board
	rays = p_rays
	show_ships = p_show_ships
	custom_minimum_size = Vector2(board.dims[0] + 2, board.dims[1] + 2) * cell_size
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var p := Vector2i((event.position / cell_size).floor()) - Vector2i.ONE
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
	var sea := Rect2(Vector2.ONE * cell_size, Vector2(w, h) * cell_size)
	draw_texture_rect(SEA, sea, true)
	for x in w + 1:
		draw_line(sea.position + Vector2(x * cell_size, 0), sea.position + Vector2(x * cell_size, sea.size.y), Color(1, 1, 1, 0.12))
	for y in h + 1:
		draw_line(sea.position + Vector2(0, y * cell_size), sea.position + Vector2(sea.size.x, y * cell_size), Color(1, 1, 1, 0.12))
	if show_ships:
		for ship in board.ships:
			_draw_ship(ship)
	for cell in board.shots:
		var c := _rect(Vector2i(cell[0], cell[1])).get_center()
		if board.shots[cell] == "hit":
			draw_circle(c, cell_size * 0.22, Color("e5484d"))
		else:
			draw_circle(c, cell_size * 0.1, Color(1, 1, 1, 0.7))
	for ray in rays:
		draw_rect(_rect(ray["in"]).grow(-1), Color("16202a"))
		draw_rect(_rect(ray.out).grow(-1), Color("16202a"))
	for ray in rays:
		var color: Color = RAY_COLORS[(ray.n - 1) % RAY_COLORS.size()]
		_arrow(ray["in"], true, color, ray.n)
		_arrow(ray.out, false, color, ray.n)


## Hull pieces (stern, middle, bow) rotated along the ship; diagonal pieces stretch to touch.
func _draw_ship(ship) -> void:
	var n: int = ship.cells.size()
	var step := Vector2(ship.cells[1][0] - ship.cells[0][0], ship.cells[1][1] - ship.cells[0][1]) if n > 1 else Vector2.RIGHT
	for i in n:
		var texture: Texture2D = STERN if i == 0 else (BOW if i == n - 1 else MID)
		var center := _rect(Vector2i(ship.cells[i][0], ship.cells[i][1])).get_center()
		draw_set_transform(center, step.angle(), Vector2(step.length(), 1))
		draw_texture_rect(texture, Rect2(-Vector2.ONE * cell_size / 2, Vector2.ONE * cell_size), false)
	draw_set_transform(Vector2.ZERO)


## Radar marker on the edge: arrow into the board at the entry, out of it at the exit.
## A ray that came back gets both arrows on the same cell.
func _arrow(margin: Vector2i, inward: bool, color: Color, n: int) -> void:
	var w: int = board.dims[0]
	var h: int = board.dims[1]
	var d := Vector2(1, 0) if margin.x < 0 else Vector2(-1, 0) if margin.x >= w else Vector2(0, 1) if margin.y < 0 else Vector2(0, -1)
	if not inward:
		d = -d
	var c := _rect(margin).get_center()
	var side := Vector2(-d.y, d.x)
	var k := float(cell_size) / CELL
	var tip := c + d * cell_size * 0.45
	draw_line(c - d * cell_size * 0.45, tip, color, 3 * k)
	draw_colored_polygon(PackedVector2Array([tip, tip - (d * 10 - side * 7) * k, tip - (d * 10 + side * 7) * k]), color)
	var font := ThemeDB.fallback_font
	draw_string(font, c + (side * 9 + Vector2(-4, 5)) * k, str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, int(13 * k)), color)


func _rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell + Vector2i.ONE) * cell_size, Vector2.ONE * cell_size)


func _label(cell: Vector2i, text: String, color: Color, boxed := false) -> void:
	var r := _rect(cell)
	if boxed:
		draw_rect(r.grow(-2), Color(0, 0, 0, 0.6))
	var font := ThemeDB.fallback_font
	var size := maxi(8, 16 * cell_size / CELL)
	var pos := Vector2(r.position.x, r.get_center().y + font.get_ascent(size) * 0.35)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, cell_size, size, color)
