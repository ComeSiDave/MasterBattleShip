extends Control
## Draws a 2D board plus a one-cell margin. Tap a cell to fire, tap the margin to aim the radar.

signal cell_pressed(cell: PackedInt32Array)
signal edge_pressed(start: PackedInt32Array, dir: PackedInt32Array)

const CELL := 36  # full size; line widths and fonts are drawn for this size
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const INK := Color("0e2c34")
const CREAM := Color("f6ead0")
const SKY := preload("res://assets/sky.png")
const SKY_CELLS := 14.0  # the sky sheet covers this many full-size cells; each board shows its own piece
const LAND := preload("res://view/land.gdshader")
const CLOUDS := preload("res://view/clouds.gdshader")
const FRAME := preload("res://view/frame.gdshader")
const FONT := preload("res://assets/STIXGeneralBol.ttf")
const LAND_PX := 128  # side of the random height map
const TEAR_PX := 8  # resolution of the cloud holes, per cell
const SPRITE := 1.2  # ships are drawn 1.2 cells wide
const FALL_TIME := 2.4  # seconds from the last hit until the explosions on the ground are over
const PIERCE := 0.3  # moments of the fall, 0..1: through the clouds, then on the ground
const IMPACT := 0.5
## Flip-books: [sheet, frames across, frames, frames per second, cells wide].
const BOOM := [preload("res://assets/boom.png"), 4, 16, 18.0, 2.4]
const FIRE := [preload("res://assets/fire.png"), 6, 24, 12.0, 1.6]
const SCORCH := preload("res://assets/scorch.png")
## Brass fittings. Rows: pointer, echo hook, corner plate. Columns: turned right, down, left, up.
const MARKS := preload("res://assets/marks.png")
const TURNS: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
const BEAM_SPEED := 10.0  # cells per second
const WAKE_TIME := 1.1  # seconds a billow takes to swell, roll over and sink back
## Billows of cloud: 16 frames across, one kind per row.
const BILLOW := preload("res://assets/billow.png")
## Every ship is drawn once per direction, so the light always comes from the top left.
const POSES: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, -1)]
## Ship art by length, one texture per pose. A second ship of the same length takes the next look.
const SHIPS := {
	2: [[preload("res://assets/ship_bal_0.png"), preload("res://assets/ship_bal_1.png"), preload("res://assets/ship_bal_2.png"), preload("res://assets/ship_bal_3.png")]],
	3: [[preload("res://assets/ship_man_0.png"), preload("res://assets/ship_man_1.png"), preload("res://assets/ship_man_2.png"), preload("res://assets/ship_man_3.png")],
		[preload("res://assets/ship_wha_0.png"), preload("res://assets/ship_wha_1.png"), preload("res://assets/ship_wha_2.png"), preload("res://assets/ship_wha_3.png")]],
	4: [[preload("res://assets/ship_ves_0.png"), preload("res://assets/ship_ves_1.png"), preload("res://assets/ship_ves_2.png"), preload("res://assets/ship_ves_3.png")]],
	5: [[preload("res://assets/ship_zep_0.png"), preload("res://assets/ship_zep_1.png"), preload("res://assets/ship_zep_2.png"), preload("res://assets/ship_zep_3.png")]],
}
const RAY_COLORS := [Color("c8452f"), Color("3a78b5"), Color("4f9a5b"), Color("8a559c"), Color("d9822b"), Color("2f9c9c"), Color("b8486f"), Color("8c6a3c")]  # hand-tinted map inks

var board
var cell_size := CELL
var show_ships := false
var falls := {}  # sunk ship -> progress of its fall, 0..1
var booms := {}  # [board, hit cell] -> clock when this view first showed it
var beams := {}  # [board, ray number] -> clock when this view first showed it
var clock := 0.0
var torn_key := []
var frame := _layer(FRAME)
var land := _layer(LAND)
var wrecks := _layer(null)
var clouds := _layer(CLOUDS)
var wind := _layer(null)
var rays: Array = []  # {in, out: Vector2i in the margin, n: number, echo: steps, path: cells}


func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	wrecks.draw.connect(_draw_wrecks)
	wrecks.clip_contents = true
	wind.draw.connect(func(): rays.map(_draw_wake))
	wind.clip_contents = true


func setup(p_board, p_rays: Array, p_show_ships: bool) -> void:
	board = p_board
	rays = p_rays
	show_ships = p_show_ships
	custom_minimum_size = Vector2(board.dims[0] + 2, board.dims[1] + 2) * cell_size
	for ship in board.ships:
		if ship.is_sunk() and not falls.has(ship):
			falls[ship] = 0.0
	for cell in board.shots:
		if board.shots[cell] == "hit" and not booms.has([board, cell]):
			booms[[board, cell]] = clock
	for ray in rays:
		if not beams.has([board, ray.n]):
			beams[[board, ray.n]] = clock
	_dress_board()
	_tear_clouds()
	queue_redraw()
	wrecks.queue_redraw()
	wind.queue_redraw()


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
	for i in 4:
		_fitting(2, i, [Vector2i(-1, -1), Vector2i(w, -1), Vector2i(w, h), Vector2i(-1, h)][i])
	# Edge labels: letters above/below, numbers left/right. They are also the radar targets.
	var marked := {}
	for ray in rays:
		marked[ray["in"]] = true
		if _beam_age(ray) >= 0.0:
			marked[ray.out] = true
	for x in w:
		_label(Vector2i(x, -1), LETTERS[x], marked)
		_label(Vector2i(x, h), LETTERS[x], marked)
	for y in h:
		_label(Vector2i(-1, y), str(y + 1), marked)
		_label(Vector2i(w, y), str(y + 1), marked)
	var sky := Rect2(Vector2.ONE * cell_size, Vector2(w, h) * cell_size)
	for x in w + 1:
		draw_line(sky.position + Vector2(x * cell_size, 0), sky.position + Vector2(x * cell_size, sky.size.y), Color(INK, 0.22))
	for y in h + 1:
		draw_line(sky.position + Vector2(0, y * cell_size), sky.position + Vector2(sky.size.x, y * cell_size), Color(INK, 0.22))
	draw_rect(sky.grow(1), INK, false, 3)
	var fallen := {}  # cells of ships already below the clouds
	for ship in board.ships:
		if falls.get(ship, 0.0) >= PIERCE:
			for cell in ship.cells:
				fallen[cell] = true
		elif show_ships:
			_draw_ship(self, ship, falls.get(ship, 0.0) / PIERCE)
	var hits: Array = board.shots.keys().filter(func(c): return board.shots[c] == "hit" and not fallen.has(c))
	for cell in hits:
		if clock - booms[[board, cell]] > 0.3:
			_draw_fire(self, _center(cell) + Vector2(0.1, -0.12) * cell_size, cell[0] + cell[1], 0.9)
	for cell in hits:
		var frame := int((clock - booms[[board, cell]]) * BOOM[3])
		if frame < BOOM[2]:
			_draw_book(self, BOOM, frame, _center(cell))
	if not board.shots.is_empty():
		_draw_last(board.shots.keys().back())
	for ray in rays:
		_draw_mark(ray)


## Layers under the grid: frame, random land, what is below the clouds, clouds with holes, wind.
func _layer(shader: Shader) -> ColorRect:
	var layer := ColorRect.new()
	layer.show_behind_parent = true
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	if shader:
		layer.material = ShaderMaterial.new()
		layer.material.shader = shader
	else:
		layer.color = Color.TRANSPARENT
	add_child(layer)
	return layer


## Land and cloud piece are drawn once per board and stay with it.
func _dress_board() -> void:
	if not board.has_meta("land"):
		board.set_meta("land", _random_land())
		board.set_meta("sky_offset", Vector2(randf(), randf()))
	var cells := Vector2(board.dims[0], board.dims[1])
	frame.size = custom_minimum_size
	frame.material.set_shader_parameter("cells", cells + Vector2.ONE * 2)
	for layer in [land, wrecks, clouds, wind]:
		layer.position = Vector2.ONE * cell_size
		layer.size = cells * cell_size
	var sheet := Vector2.ONE * SKY_CELLS * CELL
	var piece := (cells * cell_size / sheet).min(Vector2.ONE)
	land.material.set_shader_parameter("land", board.get_meta("land"))
	land.material.set_shader_parameter("area", cells * cell_size)
	clouds.material.set_shader_parameter("sheet", SKY)
	clouds.material.set_shader_parameter("piece", piece)
	clouds.material.set_shader_parameter("offset", (Vector2.ONE - piece) * board.get_meta("sky_offset"))
	clouds.material.set_shader_parameter("cells", cells)


## Height map in three channels: coast level (sea below 0), mountains, river (0 along its bed).
func _random_land() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = randi()
	noise.frequency = 1.0
	noise.fractal_octaves = 4
	var data := PackedFloat32Array()
	for y in LAND_PX:
		for x in LAND_PX:
			var p := Vector2(x, y) / LAND_PX
			var coast := noise.get_noise_3d(p.x * 1.9, p.y * 1.9, 0) * 1.6 + 0.16
			var ridge := 1.0 - absf(noise.get_noise_3d(p.x * 2.6, p.y * 2.6, 20)) * 2.6
			var hill := maxf(0, ridge) * smoothstep(0.05, 0.4, coast) * (0.75 + noise.get_noise_3d(p.x * 7, p.y * 7, 40))
			data.append_array([coast, hill, noise.get_noise_3d(p.x * 1.5, p.y * 1.5, 60)])
	var image := Image.create_from_data(LAND_PX, LAND_PX, false, Image.FORMAT_RGBF, data.to_byte_array())
	image.convert(Image.FORMAT_RGBH)  # half floats can be filtered on every phone
	return ImageTexture.create_from_image(image)


## Distance (in cells, 0..1) from the nearest torn cell. Touching holes are joined by a segment,
## so they merge into one opening; diagonal ones get a narrower neck.
func _tear_clouds() -> void:
	var torn := {}  # cell -> "miss" or "hit"
	for cell in board.shots:
		torn[Vector2i(cell[0], cell[1])] = board.shots[cell]
	var key := [board, torn.keys()]
	if key == torn_key:
		return
	torn_key = key
	var size := Vector2i(board.dims[0], board.dims[1]) * TEAR_PX
	var field := PackedByteArray()
	field.resize(size.x * size.y)
	field.fill(255)
	for cell: Vector2i in torn:
		for step in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
			var other: Vector2i = cell + step
			if not torn.has(other):
				continue
			var same_ship: bool = torn[cell] == "hit" and torn[other] == "hit"  # ships never touch
			var neck := 0.17 if step.x * step.y != 0 and not same_ship else 0.0
			var a := (Vector2(cell) + Vector2.ONE * 0.5) * TEAR_PX
			var b := (Vector2(other) + Vector2.ONE * 0.5) * TEAR_PX
			var from := Vector2i(a.min(b) - Vector2.ONE * TEAR_PX).clampi(0, 9999)
			var to := Vector2i(a.max(b) + Vector2.ONE * TEAR_PX).min(size)
			for y in range(from.y, to.y):
				for x in range(from.x, to.x):
					var p := Vector2(x + 0.5, y + 0.5)
					var near := Geometry2D.get_closest_point_to_segment(p, a, b)
					var d := int((p.distance_to(near) / TEAR_PX + neck) * 255)
					if d < field[y * size.x + x]:
						field[y * size.x + x] = d
	var image := Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, field)
	clouds.material.set_shader_parameter("tear", ImageTexture.create_from_image(image))


func _process(delta: float) -> void:
	var before := int(clock * BOOM[3])
	clock += delta
	var falling := false
	for ship in falls:
		if falls[ship] < 1.0:
			falls[ship] = minf(1.0, falls[ship] + delta / FALL_TIME)
			falling = true
	var flying := rays.any(func(ray): return _beam_age(ray) < WAKE_TIME + delta)
	if falling or flying or (not booms.is_empty() and int(clock * BOOM[3]) != before):
		queue_redraw()
		wrecks.queue_redraw()
		wind.queue_redraw()


## Where and how to draw a ship: {texture, size, middle, angle}.
func _pose(ship) -> Dictionary:
	var n: int = ship.cells.size()
	var step := Vector2(ship.cells[1][0] - ship.cells[0][0], ship.cells[1][1] - ship.cells[0][1]) if n > 1 else Vector2.RIGHT
	var look := 0  # ships of the same length before this one
	for other in board.ships:
		if other == ship:
			break
		if other.cells.size() == n:
			look += 1
	var looks: Array = SHIPS[clampi(n, 2, 5)]  # ponytail: other lengths stretch the closest art
	return {
		"texture": looks[look % looks.size()][maxi(0, POSES.find(step))],
		"size": Vector2(n * step.length(), SPRITE) * cell_size,
		"middle": (_center(ship.cells[0]) + _center(ship.cells[n - 1])) / 2,
		"angle": step.angle(),
	}


## A flying ship with its shadow on the clouds. While it falls (t from 0 to PIERCE) it shrinks and rolls.
func _draw_ship(on: CanvasItem, ship, t := 0.0) -> void:
	var pose := _pose(ship)
	var middle: Vector2 = pose.middle - (Vector2.ZERO if on == self else wrecks.position)
	var box := Rect2(-pose.size / 2, pose.size)
	var zoom := Vector2.ONE * (1.0 - 0.25 * t)
	on.draw_set_transform(middle + Vector2(0.05, 0.11) * cell_size * (1.0 - t), pose.angle, zoom)
	on.draw_texture_rect(pose.texture, box, false, Color(0.05, 0.17, 0.2, 0.4))
	on.draw_set_transform(middle, pose.angle + 0.12 * sin(t * 12), zoom)
	on.draw_texture_rect(pose.texture, box, false)
	on.draw_set_transform(Vector2.ZERO)


## The pieces of a hidden ship that the holes uncover: only the cells already hit.
func _draw_pieces(ship) -> void:
	var pose := _pose(ship)
	var n: int = ship.cells.size()
	var piece := Vector2(pose.size.x / n, pose.size.y)
	var sheet: Vector2 = pose.texture.get_size() / Vector2(n, 1)
	wrecks.draw_set_transform(pose.middle - wrecks.position, pose.angle)
	for i in n:
		if ship.hits.has(ship.cells[i]):
			wrecks.draw_texture_rect_region(pose.texture, Rect2(Vector2(i * piece.x, 0) - pose.size / 2, piece), Rect2(Vector2(i * sheet.x, 0), sheet))
	wrecks.draw_set_transform(Vector2.ZERO)


## Under the clouds: pieces of hidden ships, and sunk ones: each goes on falling, hits the ground, breaks in two and smokes.
func _draw_wrecks() -> void:
	for ship in board.ships:
		var t: float = falls.get(ship, 0.0)
		if t < PIERCE:
			if not show_ships:
				if ship.is_sunk():
					_draw_ship(wrecks, ship, t / PIERCE)
				else:
					_draw_pieces(ship)
			continue
		var pose := _pose(ship)
		var middle: Vector2 = pose.middle - wrecks.position
		var down := t >= IMPACT
		var zoom := 0.7 if down else lerpf(0.75, 0.7, (t - PIERCE) / (IMPACT - PIERCE))
		var size: Vector2 = pose.size * zoom
		var sheet: Vector2 = pose.texture.get_size()
		if down:
			wrecks.draw_set_transform(middle, pose.angle)
			wrecks.draw_texture_rect(SCORCH, Rect2(-size * Vector2(0.65, 0.85), size * Vector2(1.3, 1.7)), false)
		for half in 2:  # stern, bow
			var bend := (0.16 if half == 0 else -0.13) if down else 0.0
			wrecks.draw_set_transform(middle, pose.angle + bend)
			wrecks.draw_texture_rect_region(pose.texture, Rect2((half - 1) * size.x / 2, -size.y / 2, size.x / 2, size.y),
				Rect2(half * sheet.x / 2, 0, sheet.x / 2, sheet.y), Color(0.86, 0.82, 0.78) if down else Color(0.85, 0.88, 0.88))
		wrecks.draw_set_transform(Vector2.ZERO)
		if not down:
			continue
		var n: int = ship.cells.size()
		var along: Vector2 = Vector2.from_angle(pose.angle) * size.x / n
		_draw_fire(wrecks, middle, n, 0.8)
		for i in n:  # the hull blows up piece by piece
			var frame := int((t - IMPACT) * FALL_TIME * BOOM[3]) - i
			if frame >= 0 and frame < BOOM[2]:
				_draw_book(wrecks, BOOM, frame, middle + along * (i - (n - 1) / 2.0), 0.8)


## One frame of a flip-book centred on a point.
func _draw_book(on: CanvasItem, book: Array, frame: int, c: Vector2, zoom := 1.0) -> void:
	var side: float = book[0].get_width() / book[1]
	var size: float = book[4] * cell_size * zoom
	on.draw_texture_rect_region(book[0], Rect2(c - Vector2.ONE * size / 2, Vector2.ONE * size),
		Rect2(Vector2(frame % book[1], frame / book[1]) * side, Vector2.ONE * side))


## Endless fire and smoke; `salt` keeps neighbouring fires out of step.
func _draw_fire(on: CanvasItem, c: Vector2, salt: int, zoom := 1.0) -> void:
	_draw_book(on, FIRE, (int(clock * FIRE[3]) + salt * 7) % FIRE[2], c, zoom)


## White corners around the last missile.
func _draw_last(cell: PackedInt32Array) -> void:
	var c := _center(cell)
	for corner in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		var p: Vector2 = c + corner * cell_size * 0.5
		var arm := cell_size * 0.28
		draw_polyline(PackedVector2Array([p - Vector2(corner.x * arm, 0), p, p - Vector2(0, corner.y * arm)]), Color.WHITE, maxf(1.5, cell_size * 0.08))


## Seconds since the beam left the board, negative while it is still travelling.
func _beam_age(ray: Dictionary) -> float:
	return clock - beams[[board, ray.n]] - (ray.path.size() + 1) / BEAM_SPEED


func _ray_color(ray: Dictionary) -> Color:
	return RAY_COLORS[(ray.n - 1) % RAY_COLORS.size()]


## The radar is never drawn: it is a gust that throws up billows of cloud along its path, and they roll
## away with the wind. Where a hull turns it the burst is bigger. There is nothing to stir over a hole.
func _draw_wake(ray: Dictionary) -> void:
	if _beam_age(ray) >= WAKE_TIME:
		return
	var side := BILLOW.get_width() / 16.0
	for i in ray.path.size():
		if board.shots.has(ray.path[i]):
			continue
		var at := _center(ray.path[i])
		var into: Vector2 = _inward(ray["in"]) if i == 0 else (at - _center(ray.path[i - 1])) / cell_size
		var away: Vector2 = -_inward(ray.out) if i == ray.path.size() - 1 else (_center(ray.path[i + 1]) - at) / cell_size
		for k in (4 if into != away else 1):
			var t: float = (clock - beams[[board, ray.n]] - (i + 0.5 + k * (0.15 if into != away else 0.5)) / BEAM_SPEED) / WAKE_TIME
			if t < 0.0 or t >= 1.0:
				continue
			var salt: int = i * 5 + k * 3
			var drift := away * (0.8 * sqrt(t) - 0.3)
			var zoom := 1.15
			if into != away:  # thrown back from the hull, all around
				drift = (away - into).normalized().rotated((k - 1.5) * 1.1) * (0.15 + 0.75 * sqrt(t))
				zoom = 1.3
			else:
				drift += away.orthogonal() * (0.16 if salt % 2 else -0.16) * (1.0 + t)
			var size := Vector2.ONE * 1.6 * cell_size * zoom
			wind.draw_texture_rect_region(BILLOW, Rect2(at - wind.position + drift * cell_size - size / 2, size), Rect2(Vector2(int(t * 16), salt % 4) * side, Vector2.ONE * side))


## What a ray leaves on the frame. It came home: a brass hook with the steps there and back.
## It left elsewhere: two pointers of the same colour and roman number, inwards and outwards.
func _draw_mark(ray: Dictionary) -> void:
	var inward := _inward(ray["in"])
	var out := _beam_age(ray) >= 0.0
	if ray.echo > 0 and out:
		_fitting(1, TURNS.find(inward), ray["in"])
		# The hook is open outwards, so its number sits a little out of the centre.
		_write(_rect(ray["in"]).get_center() - inward * cell_size * 0.06, str(ray.echo), 20, INK)
		return
	_fitting(0, TURNS.find(inward), ray["in"], _ray_color(ray))
	_write(_rect(ray["in"]).get_center(), ROMAN[(ray.n - 1) % ROMAN.size()], 12, CREAM)
	if out:
		_fitting(0, TURNS.find(-_inward(ray.out)), ray.out, _ray_color(ray))
		_write(_rect(ray.out).get_center(), ROMAN[(ray.n - 1) % ROMAN.size()], 12, CREAM)


## Direction from a margin cell into the board.
func _inward(margin: Vector2i) -> Vector2:
	return Vector2(1, 0) if margin.x < 0 else Vector2(-1, 0) if margin.x >= board.dims[0] else Vector2(0, 1) if margin.y < 0 else Vector2(0, -1)


func _fitting(row: int, turn: int, cell: Vector2i, tint := Color.WHITE) -> void:
	var side := MARKS.get_width() / 4.0
	draw_texture_rect_region(MARKS, _rect(cell), Rect2(Vector2(turn, row) * side, Vector2.ONE * side), tint)


func _center(cell: PackedInt32Array) -> Vector2:
	return _rect(Vector2i(cell[0], cell[1])).get_center()


func _rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell + Vector2i.ONE) * cell_size, Vector2.ONE * cell_size)


func _label(cell: Vector2i, text: String, marked: Dictionary) -> void:
	if not marked.has(cell):
		_write(_rect(cell).get_center() - _inward(cell) * cell_size * 0.01, text, 19, INK)


## Text centred on a point; `size` is for full-size cells.
func _write(c: Vector2, text: String, size: int, color: Color) -> void:
	size = maxi(7, size * cell_size / CELL)
	draw_string(FONT, c + Vector2(-cell_size, FONT.get_ascent(size) * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, cell_size * 2, size, color)
