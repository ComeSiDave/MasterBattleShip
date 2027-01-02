extends Control
## Draws a 2D board plus a narrow margin, where the clouds dissolve into the paper. Tap a cell to fire, tap the margin to aim the radar.
## A finger that slides fires nothing: it only strokes the clouds, the same way whatever lies below. While the fleet is
## being placed (`movable`) it carries a ship instead, and a tap turns one.

signal cell_pressed(cell: PackedInt32Array)
signal edge_pressed(start: PackedInt32Array, dir: PackedInt32Array)
signal arrow_pressed(dir: PackedInt32Array)  # one of the arrows around `aim`
signal ship_tapped(i: int)
signal ship_dropped(i: int, by: Vector2i)  # how many cells it was carried
signal watched  # a tap on a board that is only to be watched
signal stroked  # the finger slides on the clouds

const CELL := 36  # full size of a 10 x 10 board; line widths and fonts are drawn for this size
const SPAN := 12.0  # sides of the clouds' own cells in a board and its frame, whatever the grid: clouds never change size
const FRAME := 0.65  # width of the margin, in cells
const SPILL := 0.6  # how far the clouds go on past the grid, in cells
const NO_AIM := Vector2i(-9, -9)
const Style := preload("res://view/style.gd")
const INK := Style.INK
const CREAM := Style.CREAM
const FONT := Style.TYPE
const PAPER := Color("d8bd88")  # the chart, where it is most worn
const Armory := preload("res://view/armory.gd")
const InkBox := preload("res://view/ink_box.gd")
const CloudDeck := preload("res://view/cloud_deck.gd")
const Haze := preload("res://view/haze.gd")
const Peaks := preload("res://view/peaks.gd")
const LAND := preload("res://view/land.gdshader")
const LAND_TINT := preload("res://assets/land_tint.webp")  # the lakes of Lombardy, real heights
const LAND_FORM := preload("res://assets/land_form.webp")
const LAND_SPAN := Vector2(24.0, 18.0)  # cells of the clouds it covers
const CLOUDS := preload("res://view/clouds.gdshader")
const HOLE := 0.62  # radius of a hole, in cells
const WOUND := 0.75  # of the one that shows a ship
const LONE := 0.5  # and of the one of a lone hit
const OPEN_TIME := 3.0  # seconds before the vapour starts to close a hole, and to finish
const HEAL_TIME := 10.0
const TORN := 0.85  # what a missile tears stays torn, over a ship, a wreck or nothing: this much of the hole never closes
const LIVE_FPS := 20.0  # the clouds move slowly: no need to redraw them at full speed
const SPRITE := 1.2  # ships are drawn 1.2 cells wide
const FALL_TIME := 2.4  # seconds from the last hit until the explosions on the ground are over
const PIERCE := 0.3  # moments of the fall, 0..1: through the clouds, then on the ground
const IMPACT := 0.5
## Flip-books: [sheet, frames across, frames, frames per second, cells wide].
const BOOM := [preload("res://assets/boom.png"), 4, 16, 18.0, 2.4]
const FIRE := [preload("res://assets/fire.png"), 6, 24, 12.0, 1.6]
const SMOKE := [preload("res://assets/smoke.png"), 6, 24, 7.0, 2.4]
const STROKES := preload("res://assets/strokes.png")  # one per row
const HALO := Color(16.0, 6.0, 4.5, 0.4)  # turns their ink to cream
const SCORCH := preload("res://assets/scorch.png")
const TURNS: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]
const ROMAN := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
const ECHO_TIME := 1.0  # seconds from the mark where a ray goes in to the one where it comes out, however long its path
const GUST_SPEED := 8.0  # cells per second
const GUST_REACH := 3  # cells where the radar is seen ploughing through the clouds, going in and coming out
const SLIP := 14.0  # pixels a finger can slide and still tap
const STROKE := 0.45  # cells of the clouds between the gusts under a finger that slides
const MAX_STROKES := 32
const SHOW_TIME := 1.6  # seconds the marks of where a weapon can strike beat; then they stay, faint, as long as it is in hand
const FAINT := 0.4
const TOUCH_TIME := 0.3  # seconds the brackets take to close on a tap
const LOOK_TIME := 1.6  # seconds to take in a shot, or where a radar came out
const WAKE_TIME := 2.2  # seconds the clouds take to settle after a gust or a blast
## Every ship is drawn once per direction, so the light always comes from the top left.
const POSES: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, -1)]
## Ship art by length, one texture per pose. The second look is for ships that carry no missiles.
const SHIPS := {
	1: [[preload("res://assets/ship_moo.png")]],  # round: one pose
	2: [[preload("res://assets/ship_bal_0.png"), preload("res://assets/ship_bal_1.png"), preload("res://assets/ship_bal_2.png"), preload("res://assets/ship_bal_3.png")]],
	3: [[preload("res://assets/ship_man_0.png"), preload("res://assets/ship_man_1.png"), preload("res://assets/ship_man_2.png"), preload("res://assets/ship_man_3.png")],
		[preload("res://assets/ship_wha_0.png"), preload("res://assets/ship_wha_1.png"), preload("res://assets/ship_wha_2.png"), preload("res://assets/ship_wha_3.png")]],
	4: [[preload("res://assets/ship_ves_0.png"), preload("res://assets/ship_ves_1.png"), preload("res://assets/ship_ves_2.png"), preload("res://assets/ship_ves_3.png")]],
	5: [[preload("res://assets/ship_zep_0.png"), preload("res://assets/ship_zep_1.png"), preload("res://assets/ship_zep_2.png"), preload("res://assets/ship_zep_3.png")]],
}

var board
var box := int(SPAN) * CELL  # the longest side of the board with its frame, on the screen; the cells fill it
var cell_size := CELL
var scope := 1.0  # a cell of the grid, in cells of the clouds
var show_ships := false
var foe := false  # the board to strike
var armed := false  # whether it can be struck now
var quiet := false  # it is only to be watched: a tap leaves no mark
var movable := false  # its ships can be carried around
var carried := -1  # the ship under the finger, and how far it went
var carry := Vector2.ZERO
var fits := Callable()  # (ship, cells it moved) -> whether it can stay there
var cross := NO_AIM  # a cell tapped with a weapon that starts from the edge: its row and its column are the ways in
var shown := ""  # what to point out, the cells or the edges, and since when
var shown_at := -INF
var falls := {}  # sunk ship -> progress of its fall, 0..1
var booms := {}  # [board, shot cell] -> clock when this view first showed it
var beams := {}  # [board, ray number] -> clock when this view first showed it
var clock := 0.0
var land := _layer(LAND)
var wrecks := _layer(null)
var clouds := _layer(CLOUDS)
var mountains := TextureRect.new()
var deck := CloudDeck.new()
var peaks := Peaks.new()
var haze := Haze.new()
var weapons: Array = []  # of each ship of the board, for its look
var slip_box := InkBox.new(InkBox.TAG)
var tags := {}  # ship -> [weapon, short text] on a paper slip
var rays: Array = []  # {in, out: Vector2i in the margin, dir, away: Vector2 it starts and leaves with, n: number, echo: steps or -1 if trapped, path: cells, rocket: whether it is a rocket}; a lookout ray has `in` on the board
var parried := {}  # cells where the flak stopped a shot: a ship is there, still whole
var lines: Array = []  # {axis, at}: columns and rows where a ship of this board was heard
var touched := NO_AIM  # the last cell or edge tapped, and when: it answers the finger at once
var touched_at := -INF
var down := Vector2.INF  # where the finger came down; INF: it is up, or it slid
var stroke := Vector2.INF  # the last gust under a finger that slides
var strokes := []  # gusts left by the finger, the latest first, see _gusts
var first := NO_AIM  # the first cell of a salvo, waiting for the second
var aim := NO_AIM  # the cell a lookout is aimed at: arrows around it choose where it looks


func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	wrecks.draw.connect(_draw_wrecks)
	wrecks.clip_contents = true
	add_child(deck)
	add_child(peaks)
	mountains.show_behind_parent = true
	mountains.mouse_filter = MOUSE_FILTER_IGNORE
	mountains.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mountains.texture = peaks.get_texture()
	add_child(mountains)
	haze.show_behind_parent = true
	haze.over(deck.get_texture(), 14.0)
	add_child(haze)
	clouds.material.set_shader_parameter("sheet", deck.get_texture())
	land.material.set_shader_parameter("tint", LAND_TINT)
	land.material.set_shader_parameter("form", LAND_FORM)
	land.material.set_shader_parameter("across", LAND_SPAN)


func setup(p_board, p_rays: Array, p_show_ships: bool) -> void:
	board = p_board
	rays = p_rays
	show_ships = p_show_ships
	var longest := maxi(board.dims[0], board.dims[1]) + 2 * FRAME
	cell_size = int(box / longest)
	scope = SPAN / longest
	custom_minimum_size = (Vector2(board.dims[0], board.dims[1]) + Vector2.ONE * 2 * FRAME) * cell_size
	for ship in board.ships:
		if ship.is_sunk() and not falls.has(ship):
			falls[ship] = 0.0
	for cell in board.shots:
		if not booms.has([board, cell]):
			booms[[board, cell]] = clock
	for ray in rays:
		if not beams.has([board, ray.n]):
			beams[[board, ray.n]] = clock
	_dress_board()
	_stir()
	queue_redraw()
	wrecks.queue_redraw()


## Points out where a weapon can strike: "cells", "edges" or "" for nothing.
func show_where(what: String) -> void:
	shown = what
	shown_at = clock
	cross = NO_AIM
	queue_redraw()


## The hour of the day, one of CloudDeck.HOURS.
func light(hour: String) -> void:
	deck.light(hour)
	peaks.light(hour)
	haze.light(hour)
	for key in ["deep", "sun"]:
		clouds.material.set_shader_parameter(key, CloudDeck.HOURS[hour][key])
	for key in ["c_light", "c_shade", "deep", "sun"]:
		land.material.set_shader_parameter(key, CloudDeck.HOURS[hour][key])


## Takes what the board shows as long past: a match picked up again must not explode all at once.
func settle() -> void:
	clock += OPEN_TIME + HEAL_TIME
	for ship in falls:
		falls[ship] = 1.0


## Shows the same moment as another view of the same board: what is past there is past here.
func follow(other) -> void:
	clock = other.clock
	booms = other.booms
	beams = other.beams
	falls = other.falls.duplicate()
	set_process(true)


## Seconds until everything that just happened here has been seen.
func left_to_watch() -> float:
	var t := 0.0
	for ray in rays:
		t = maxf(t, LOOK_TIME - _beam_age(ray))
	for cell in board.shots:
		t = maxf(t, LOOK_TIME - clock + booms[[board, cell]])
	for ship in falls:
		t = maxf(t, (1.0 - falls[ship]) * FALL_TIME)
	return t


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_slide(event.position)
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.pressed:
		down = event.position
		stroke = event.position
		touched = Vector2i((down / cell_size - Vector2.ONE * FRAME).floor())
		carried = _ship_at(touched) if movable else -1
		if quiet or movable:
			touched = NO_AIM
		touched_at = clock
		queue_redraw()
	elif carried >= 0:
		if down != Vector2.INF:
			ship_tapped.emit(carried)
		else:
			ship_dropped.emit(carried, _carried_by())
		carried = -1
		carry = Vector2.ZERO
		down = Vector2.INF
		queue_redraw()
	elif down != Vector2.INF:
		down = Vector2.INF
		if quiet:
			watched.emit()
		else:
			_tap(touched)


func _ship_at(cell: Vector2i) -> int:
	for reach in [0, 1]:  # a finger is wide: near a ship is on it
		for i in board.ships.size():
			for c in board.ships[i].cells:
				if maxi(absi(c[0] - cell.x), absi(c[1] - cell.y)) <= reach:
					return i
	return -1


func _carried_by() -> Vector2i:
	return Vector2i((carry / cell_size).round())


## The clouds follow the finger and close behind it.
func _slide(at: Vector2) -> void:
	if down != Vector2.INF and at.distance_to(down) > SLIP:
		down = Vector2.INF
		touched = NO_AIM
		queue_redraw()
	if carried >= 0:
		if down == Vector2.INF:
			carry += at - stroke
			stroke = at
			queue_redraw()
		return
	var way := (at - stroke) / cell_size * scope
	var big := minf(1.0, scope * 6 / SPAN)  # as on the 6 x 6 sky, where it feels right: a smaller grid gets a smaller, slower gust
	if down == Vector2.INF and way.length() > STROKE * big:
		stroke = at
		stroked.emit()
		strokes.push_front([(at / cell_size - Vector2.ONE * FRAME) * scope, clock, way.normalized() * big, false])
		strokes.resize(mini(strokes.size(), MAX_STROKES))


func _tap(p: Vector2i) -> void:
	var w: int = board.dims[0]
	var h: int = board.dims[1]
	var in_x := p.x >= 0 and p.x < w
	var in_y := p.y >= 0 and p.y < h
	if in_x and in_y and TURNS.has(Vector2(p - aim)):
		arrow_pressed.emit(PackedInt32Array([p.x - aim.x, p.y - aim.y]))
	elif in_x and in_y:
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
	var sky := Rect2(Vector2.ONE * FRAME * cell_size, Vector2(w, h) * cell_size)
	for i in w + 1:
		_rule(Vector2(sky.position.x + i * cell_size, sky.position.y), Vector2(0, sky.size.y), i, i % w == 0)
	for i in h + 1:
		_rule(Vector2(sky.position.x, sky.position.y + i * cell_size), Vector2(sky.size.x, 0), i + 40, i % h == 0)
	var fallen := {}  # cells of ships already below the clouds
	for ship in board.ships:
		if falls.get(ship, 0.0) >= PIERCE:
			for cell in ship.cells:
				fallen[cell] = true
		elif show_ships and board.ships.find(ship) != carried:
			_draw_ship(self, ship, falls.get(ship, 0.0) / PIERCE)
	var hits: Array = board.shots.keys().filter(func(c): return board.shots[c] == "hit" and not fallen.has(c))
	if show_ships:  # hidden ships burn below the clouds, see _draw_wrecks
		for cell in hits:
			if clock - booms.get([board, cell], clock) > 0.3:
				_draw_fire(self, _center(cell) + Vector2(0.1, -0.12) * cell_size, cell[0] + cell[1], 0.9)
	for cell in board.shots:  # what is left of a shot: a cross in ink, or black smoke
		var age: float = clock - booms.get([board, cell], clock)
		if board.shots[cell] == "miss":
			_draw_cross(cell, age - OPEN_TIME)
		elif age > 0.3 and show_ships and not fallen.has(cell):
			_draw_smoke(cell, 0.65, Color(0.34, 0.33, 0.34))
	for cell in hits:
		var frame := int((clock - booms.get([board, cell], clock)) * BOOM[3])
		if frame < BOOM[2]:
			_draw_book(self, BOOM, frame, _center(cell))
	for cell in parried:
		_draw_known(cell)
	for line in lines:
		_draw_line(line)
	for ship in tags if carried < 0 else {}:
		_draw_tag(ship, tags[ship][0], tags[ship][1])
	if not board.shots.is_empty():
		_draw_last(board.shots.keys().back())
	if armed and cross != NO_AIM:
		_draw_ways()
	elif armed and shown != "":
		_draw_reach()
	for ray in rays:
		_draw_mark(ray)
	if aim != NO_AIM:
		_draw_aim()
	if first != NO_AIM:
		draw_rect(_rect(first), Color(CREAM, 0.55))
		draw_texture_rect(Armory.ICONS.missile, _rect(first).grow(-cell_size * 0.06), false)
	_draw_touch()
	if carried >= 0 and carry != Vector2.ZERO:
		_draw_carried()


## Layers under the grid: the land, what is below the clouds, clouds with holes.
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
		board.set_meta("land", Vector2(randf(), randf()))  # which piece of the map, 0..1
		board.set_meta("sky", randi() % 1000)
	var cells := Vector2(board.dims[0], board.dims[1])
	for layer in [land, wrecks]:
		layer.position = Vector2.ONE * FRAME * cell_size
		layer.size = cells * cell_size
	haze.position = land.position
	haze.size = land.size
	haze.wide = land.size.x * 1.15
	haze.much = 0.5
	clouds.position = Vector2.ONE * cell_size * (FRAME - SPILL)
	clouds.size = (cells + Vector2.ONE * 2 * SPILL) * cell_size
	clouds.material.set_shader_parameter("spill", SPILL * scope)
	var sky := cells * scope
	land.material.set_shader_parameter("cells", sky)
	land.material.set_shader_parameter("origin", board.get_meta("land") * (LAND_SPAN - sky))
	deck.dress(sky, cell_size / scope * get_viewport_transform().get_scale().x, board.get_meta("sky"))
	clouds.material.set_shader_parameter("cells", sky)
	mountains.visible = not board.peaks.is_empty()
	if mountains.visible:
		mountains.position = Vector2.ONE * cell_size * (FRAME - Peaks.SPILL)
		mountains.size = (cells + Vector2.ONE * 2 * Peaks.SPILL) * cell_size
		peaks.dress(board.peaks, cells, cell_size * get_viewport_transform().get_scale().x, board.get_meta("sky"))


## Everything that moves the clouds now: the wind, the radar, the missiles.
func _stir() -> void:
	var holes := _holes()
	for layer in [land, clouds]:
		layer.material.set_shader_parameter("holes", holes)
		layer.material.set_shader_parameter("count", mini(holes.size(), CloudDeck.MAX_HOLES))
	deck.blow(_gusts(), holes, _smoke(), clock)


## Holes still open: x, y, radius in cells of the clouds, and how clear the view is, 0..1. A missile tears the clouds for
## good, and the ship below stays in sight. A lone hit never opens past its own cell: it must not show where the ship
## goes on. The next hit on the same ship opens it wider, all along.
func _holes() -> PackedVector4Array:
	var holes := PackedVector4Array()
	var struck := {}  # hit cell -> [when to count from, how many hits]
	for ship in board.ships:
		var last := -INF
		for cell in ship.hits:
			last = maxf(last, booms.get([board, cell], clock))
		if ship.is_sunk():
			last += FALL_TIME
		for cell in ship.hits:
			struck[cell] = [last, maxi(2, ship.hits.size()) if ship.is_sunk() else ship.hits.size()]
	var shots: Array = board.shots.keys()
	shots.reverse()  # the latest first, in case there are too many
	for cell in shots:
		var info: Array = struck.get(cell, [booms.get([board, cell], clock), 0])
		var age: float = clock - info[0]
		var clear := maxf(TORN, 1.0 - smoothstep(OPEN_TIME, OPEN_TIME + HEAL_TIME, age))
		if info[1] < 2:
			clear *= smoothstep(0.0, 0.2, age)
		if clear > 0.0:
			holes.append(Vector4(cell[0] + 0.5, cell[1] + 0.5, [HOLE, LONE, WOUND][mini(info[1], 2)] * (0.55 + 0.45 * clear), clear))
			for other in struck if info[1] > 1 else {}:  # joins two hits side by side, diagonals too
				if maxi(absi(other[0] - cell[0]), absi(other[1] - cell[1])) == 1 and (other[1] - cell[1]) * 3 + other[0] - cell[0] > 0:
					holes.append(Vector4((cell[0] + other[0] + 1) / 2.0, (cell[1] + other[1] + 1) / 2.0, holes[-1].z, clear))
	for i in holes.size():
		holes[i] *= Vector4(scope, scope, scope, 1.0)
	holes.resize(CloudDeck.MAX_HOLES if not holes.is_empty() else 0)
	return holes


## Smoke rising out of the clouds, see CloudDeck.blow. On ships in full view it is drawn by _draw_smoke instead.
func _smoke() -> Array:
	var smoke := []
	for ship in board.ships:
		if falls.get(ship, 0.0) >= PIERCE:  # a wreck: one plume from its middle, soon just a wisp
			var since: float = clock - ship.hits.keys().map(func(c): return booms.get([board, c], clock)).max() - PIERCE * FALL_TIME
			var middle: PackedInt32Array = ship.cells[ship.cells.size() / 2]
			smoke.append([Vector2(middle[0] + 0.5, middle[1] + 0.5) * scope, smoothstep(0.0, 1.5, since) * lerpf(1.0, 0.45, smoothstep(3.0, 10.0, since)) * scope, 0.6])
		elif not show_ships:
			for cell in ship.hits:
				var since: float = clock - booms.get([board, cell], clock)  # thick at first, then a wisp: the ship must be seen
				smoke.append([Vector2(cell[0] + 0.5, cell[1] + 0.5) * scope, smoothstep(0.2, 2.0, since) * lerpf(0.8, 0.35, smoothstep(2.5, 6.0, since)) * scope, 0.0])
	return smoke


func _process(delta: float) -> void:
	if board == null:
		return
	var before := int(clock * BOOM[3])
	clock += delta
	var falling := false
	for ship in falls:
		if falls[ship] < 1.0:
			falls[ship] = minf(1.0, falls[ship] + delta / FALL_TIME)
			falling = true
	var flying := rays.any(func(ray): return _beam_age(ray) < WAKE_TIME + delta)
	strokes = strokes.filter(func(s): return clock - s[1] < WAKE_TIME)
	if flying or not strokes.is_empty() or int(clock * LIVE_FPS) != int((clock - delta) * LIVE_FPS):
		_stir()
	if falling or flying or clock - touched_at < TOUCH_TIME + delta or shown != "" and clock - shown_at < SHOW_TIME + delta or (not booms.is_empty() and int(clock * BOOM[3]) != before):
		queue_redraw()
		wrecks.queue_redraw()


## The textures of a ship, one per pose.
static func art(length: int, weapon: String) -> Array:
	var looks: Array = SHIPS[clampi(length, 1, 5)]  # ponytail: other lengths stretch the closest art
	return looks[0 if weapon == "missile" else looks.size() - 1]


## Where and how to draw a ship: {texture, size, middle, angle}.
func _pose(ship) -> Dictionary:
	var n: int = ship.cells.size()
	var step := Vector2(ship.cells[1][0] - ship.cells[0][0], ship.cells[1][1] - ship.cells[0][1]) if n > 1 else Vector2.RIGHT
	return {
		"texture": art(n, weapons[board.ships.find(ship)])[maxi(0, POSES.find(step))],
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
					for cell in ship.hits:
						_draw_fire(wrecks, _center(cell) - wrecks.position + Vector2(0.1, -0.12) * cell_size, cell[0] + cell[1], 0.6)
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
func _draw_book(on: CanvasItem, book: Array, frame: int, c: Vector2, zoom := 1.0, tint := Color.WHITE) -> void:
	var side: float = book[0].get_width() / book[1]
	var size: float = book[4] * cell_size * zoom
	on.draw_texture_rect_region(book[0], Rect2(c - Vector2.ONE * size / 2, Vector2.ONE * size),
		Rect2(Vector2(frame % book[1], frame / book[1]) * side, Vector2.ONE * side), tint)


## Endless fire and smoke; `salt` keeps neighbouring fires out of step.
func _draw_fire(on: CanvasItem, c: Vector2, salt: int, zoom := 1.0) -> void:
	_draw_book(on, FIRE, (int(clock * FIRE[3]) + salt * 7) % FIRE[2], c, zoom)


## A miss, noted on the chart by hand: two strokes out of eight, never the same pair of angles. `age` is in seconds.
func _draw_cross(cell: PackedInt32Array, age: float) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([cell, board.get_meta("land")])
	var c := _center(cell) + Vector2(dice.randf_range(-0.05, 0.05), dice.randf_range(-0.05, 0.05)) * cell_size
	var first := dice.randi() % 8
	for i in 2:
		var drawn := smoothstep(0.0, 0.22, age - i * 0.3)  # the pen draws one, then the other
		var kind := (first + i * dice.randi_range(1, 7)) % 8
		var side := Vector2(1.0, 0.25) * dice.randf_range(0.72, 0.88) * cell_size
		draw_set_transform(c, (0.25 + 0.5 * i) * PI + dice.randf_range(-0.2, 0.2), Vector2(1, [-1, 1][dice.randi() % 2]))
		var ink := Rect2(0, kind * 64, 256 * drawn, 64)
		for way in TURNS:  # a pale edge, or the ink is lost among the ridges
			draw_texture_rect_region(STROKES, Rect2(-side / 2 + way * cell_size * 0.03, side * Vector2(drawn, 1)), ink, HALO)
		draw_texture_rect_region(STROKES, Rect2(-side / 2, side * Vector2(drawn, 1)), ink)
	draw_set_transform(Vector2.ZERO)


## A plume rising from a cell, with its shadow on the clouds.
func _draw_smoke(cell: PackedInt32Array, zoom: float, tint: Color) -> void:
	var frame := (int(clock * SMOKE[3]) + cell[0] * 7 + cell[1] * 11) % int(SMOKE[2])
	var c := _center(cell) + (Vector2(0.72, -0.8) * zoom + Vector2(-0.22, 0.25)) * cell_size  # mostly inside its own cell
	_draw_book(self, SMOKE, frame, c + Vector2(0.1, 0.2) * cell_size * zoom, zoom, Color(0.0, 0.12, 0.16, 0.22))
	_draw_book(self, SMOKE, frame, c, zoom, tint)


## A small engraved plate, like the buttons, with the symbol of the weapon and the shots left.
func _draw_tag(ship, weapon: String, text: String) -> void:
	var size := maxi(15, int(cell_size * 0.62))  # legible on the small board too
	var side := size * 1.24
	var words := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var area := Vector2(side * 1.24 + words, side)
	var c := (_center(ship.cells[0]) + _center(ship.cells[-1])) / 2
	if ship.cells.size() == 1:
		c.y += cell_size * 0.75  # it would hide a balloon altogether
	var slip := Rect2(c - area / 2, area)
	var k := side / 44.0  # the plate is cut for a tag this high
	draw_set_transform(slip.position, 0.0, Vector2.ONE * k)
	draw_style_box(slip_box, Rect2(Vector2.ZERO, slip.size / k))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(Armory.ICONS[weapon], Rect2(slip.position + Vector2(side * 0.17, side * 0.11), Vector2.ONE * side * 0.78), false)
	draw_string(FONT, slip.position + Vector2(side * 1.02, side / 2 + FONT.get_ascent(size) * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, INK)


## A ship is here, but the flak stopped the shot.
func _draw_known(cell: PackedInt32Array) -> void:
	var slip := _rect(Vector2i(cell[0], cell[1])).grow(-cell_size * 0.08)
	draw_rect(slip, Color(CREAM, 0.85))
	draw_rect(slip, INK, false, 1.5)
	draw_texture_rect(Armory.ICONS.flak, slip.grow(-cell_size * 0.02), false)


## A ship was heard in this column or row: it is hatched with the pen, in red if it is the enemy who knows, and the horn
## that heard it stands at both ends.
func _draw_line(line: Dictionary) -> void:
	var along := Vector2.DOWN if line.axis == 0 else Vector2.RIGHT
	var across := Vector2.RIGHT if line.axis == 0 else Vector2.DOWN
	var last: int = board.dims[1 - line.axis]
	var start := _rect(Vector2i(line.at, 0) if line.axis == 0 else Vector2i(0, line.at)).position
	var ink := Color(INK if foe else Style.RED, 0.62)
	var step := cell_size * 0.2
	var count := int(last * cell_size / step)
	for i in count:
		var shiver := sin(i * 2.7 + line.at) * 0.5 + sin(i * 1.3) * 0.5
		if fposmod(i * 7.0 + line.at * 3.0, 11.0) < 1.0:
			continue  # the pen skips
		var foot := start + along * (i + 0.2 + 0.25 * shiver) * step + across * cell_size * (0.90 + 0.05 * shiver)
		var head := foot + along * step * 1.7 - across * cell_size * (0.76 + 0.09 * sin(i * 4.1))
		var limit := last * cell_size - (head - start).dot(along)
		if limit < 0.0:
			head = head.lerp(foot, -limit / (step * 1.7))
		var belly := (foot + head) / 2 + along * (0.6 + shiver)
		var thin := maxf(0.7, cell_size * 0.026)
		draw_polyline_colors(PackedVector2Array([foot, belly, head]), PackedColorArray([Color(ink, 0.25), ink, Color(ink, 0.35)]), thin * (1.2 + 0.3 * shiver), true)
	for end in [-1, last]:
		var cell := Vector2i(line.at, end) if line.axis == 0 else Vector2i(end, line.at)
		draw_texture_rect(Armory.ICONS.listener, _rect(cell).grow(-cell_size * 0.08), false, Color.WHITE if foe else Color(1.0, 0.55, 0.45))


## Brackets that close on the cell under the finger and stay until it lifts: only then the shot goes, and sliding away calls it off.
func _draw_touch() -> void:
	var t := (clock - touched_at) / TOUCH_TIME
	var holding := down != Vector2.INF
	if touched != NO_AIM and (t < 1.0 or holding):
		_brackets(_rect(touched).get_center(), lerpf(1.1, 0.5, ease(minf(t, 1.0), 0.3)), Color(INK, 1.0 if holding else 1.0 - t * t))


## Where the weapon in hand can strike: ink corners on the cells still whole, or small arrows on the free edges.
func _draw_reach() -> void:
	var t := clock - shown_at
	var seen := lerpf(1.0, FAINT, smoothstep(SHOW_TIME - 0.7, SHOW_TIME, t))
	var beat := pow(sin(minf(t, 1.0) * TAU), 2.0)
	if shown == "cells":
		for x in board.dims[0]:
			for y in board.dims[1]:
				if not board.shots.has(PackedInt32Array([x, y])) and not board.peaks.has(PackedInt32Array([x, y])):
					_corners(_rect(Vector2i(x, y)), Color(INK, seen * (0.6 + 0.4 * beat)), 0.36 + 0.05 * beat)
		return
	var taken := _taken()
	for axis in 2:
		for i in board.dims[1 - axis]:
			for side in 2:
				var cell := Vector2i(-1 if side == 0 else board.dims[0], i) if axis == 0 else Vector2i(i, -1 if side == 0 else board.dims[1])
				if taken.has(cell) or _blocked(cell):
					continue
				var out := (Vector2.LEFT if axis == 0 else Vector2.UP) * (1 - 2 * side)
				_draw_way(cell, -out, seen * (0.65 + 0.35 * beat), 1.0 + 0.3 * beat)


## True if a mountain stands right behind this cell of the margin: nothing goes in from there.
func _blocked(cell: Vector2i) -> bool:
	var inside := cell.clamp(Vector2i.ZERO, Vector2i(board.dims[0] - 1, board.dims[1] - 1))
	return board.peaks.has(PackedInt32Array([inside.x, inside.y]))


## Cells of the margin that already have a mark.
func _taken() -> Dictionary:
	var taken := {}
	for ray in rays:
		taken[ray["in"]] = true
		if ray.echo == 0:
			taken[ray.out] = true
	for line in lines:
		for end in [-1, board.dims[1 - line.axis]]:
			taken[Vector2i(line.at, end) if line.axis == 0 else Vector2i(end, line.at)] = true
	return taken


## A small arrow of the pen in the margin, no two alike.
func _draw_way(cell: Vector2i, way: Vector2, strength: float, zoom := 1.0) -> void:
	var tip := _mark_at(cell) + way * cell_size * 0.1 * zoom
	var arm := cell_size * 0.17 * zoom
	var bend := 0.8 * sin(cell.x * 2.3 + cell.y * 1.7)
	draw_polyline(PackedVector2Array([tip - (way + way.orthogonal()) * arm - way * bend, tip, tip - (way - way.orthogonal()) * arm]), Color(INK, strength), maxf(1.4, cell_size * 0.05 * zoom), true)


## The row and the column of the cell just tapped, between two strokes of the pen, and the four ends where the shot can go in.
func _draw_ways() -> void:
	var last := Vector2i(board.dims[0], board.dims[1])
	var taken := _taken()
	for axis in 2:
		var along := Vector2.RIGHT if axis == 0 else Vector2.DOWN
		var start := _rect(Vector2i(0, cross.y) if axis == 0 else Vector2i(cross.x, 0)).position
		var length := last[axis] * cell_size
		draw_rect(Rect2(start, along * length + (Vector2.ONE - along) * cell_size), Color(CREAM, 0.22))
		for side in 2:
			_rule(start + (Vector2.ONE - along) * cell_size * side, along * length, axis * 7 + side + cross.x, true)
		for end in [-1, last[axis]]:
			var way := along * (1 if end < 0 else -1)
			var cell := Vector2i(end, cross.y) if axis == 0 else Vector2i(cross.x, end)
			if _blocked(cell):
				continue
			_draw_way(cell + Vector2i(way) if taken.has(cell) else cell, way, 1.0, 1.7)


## The ship under the finger, and the cells it would take: in red where it cannot stay.
func _draw_carried() -> void:
	var ship = board.ships[carried]
	var by := _carried_by()
	var ok: bool = fits.call(carried, by)
	for c in ship.cells:
		_corners(_rect(Vector2i(c[0], c[1]) + by), INK if ok else Style.RED, 0.42)
	var pose := _pose(ship)
	var hull := Rect2(-pose.size / 2, pose.size)
	draw_set_transform(pose.middle + carry + Vector2(0.18, 0.3) * cell_size, pose.angle, Vector2.ONE * 1.08)
	draw_texture_rect(pose.texture, hull, false, Color(0.05, 0.17, 0.2, 0.3))
	draw_set_transform(pose.middle + carry, pose.angle, Vector2.ONE * 1.08)
	draw_texture_rect(pose.texture, hull, false, Color.WHITE if ok else Color(1.0, 0.72, 0.66))
	draw_set_transform(Vector2.ZERO)


## Four corners drawn with the pen, no two alike.
func _corners(cell: Rect2, color: Color, reach: float) -> void:
	for i in 4:
		var way := Vector2(1 - 2 * (i % 2), 1 - 2 * (i / 2))
		var shiver := sin(cell.position.x * 0.7 + cell.position.y * 1.3 + i * 2.1)
		var p := cell.get_center() + way * cell_size * (reach + 0.02 * shiver)
		var arm := cell_size * (0.13 + 0.03 * shiver)
		draw_polyline(PackedVector2Array([p - Vector2(way.x * arm, -0.6 * shiver), p, p - Vector2(0.6 * shiver, way.y * arm)]), color, maxf(1.2, cell_size * 0.04), true)


## White corners around the last missile.
func _draw_last(cell: PackedInt32Array) -> void:
	_brackets(_center(cell), 0.5, Color.WHITE)


func _brackets(c: Vector2, reach: float, color: Color) -> void:
	for corner in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		var p: Vector2 = c + corner * cell_size * reach
		var arm := cell_size * 0.28
		draw_polyline(PackedVector2Array([p - Vector2(corner.x * arm, 0), p, p - Vector2(0, corner.y * arm)]), color, maxf(1.5, cell_size * 0.08))


## Seconds since the beam left the board, negative while it is still travelling.
func _beam_age(ray: Dictionary) -> float:
	return clock - beams[[board, ray.n]] - ECHO_TIME


## What tears the clouds: [where, in cells of the clouds; when; direction; whether it bursts].
## The radar is a gust, seen only as it goes in and as it comes out: what it met in between is for the player to work out.
func _gusts() -> Array:
	var gusts := []
	for ray in rays:
		if _beam_age(ray) >= WAKE_TIME:
			continue
		var size: int = ray.path.size()
		for i in size:
			var left := size - i  # cells before it is out
			if i >= GUST_REACH and (left > GUST_REACH or ray.echo < 0):  # -1: it never came out
				continue
			var at := _center(ray.path[i])
			var way: Vector2 = ray.away if left == 1 else (_center(ray.path[i + 1]) - at) / cell_size
			var when: float = (i + 0.5) / GUST_SPEED if i < GUST_REACH else ECHO_TIME - (left - 0.5) / GUST_SPEED
			gusts.append([(at / cell_size - Vector2.ONE * FRAME) * scope, beams[[board, ray.n]] + when, way, false])
	for cell in board.shots:
		var when: float = booms.get([board, cell], clock)
		if clock - when < WAKE_TIME:
			gusts.push_front([Vector2(cell[0] + 0.5, cell[1] + 0.5) * scope, when, Vector2.ZERO, true])
	return gusts + strokes


## What a ray leaves on the frame, drawn with the pen. It came home: an arrow that turns back.
## It left elsewhere: two arrows with the same roman number, inwards and outwards.
func _draw_mark(ray: Dictionary) -> void:
	var inward: Vector2 = ray.dir
	var out := _beam_age(ray) >= 0.0
	if Rect2i(0, 0, board.dims[0], board.dims[1]).has_point(ray["in"]):  # a lookout on the clouds: a slip to read it on
		draw_rect(_rect(ray["in"]), Color(CREAM, 0.85))
	if ray.echo > 0 and out:
		_draw_echo(ray["in"], inward)
		return
	_draw_pointer(ray["in"], inward)
	_name_mark(ray, ray["in"])
	if out and ray.echo >= 0:
		_draw_pointer(ray.out, ray.away)
		_name_mark(ray, ray.out)


func _name_mark(ray: Dictionary, cell: Vector2i) -> void:
	if ray.rocket:
		draw_texture_rect(Armory.ICONS.rocket, Rect2(_mark_at(cell) - Vector2.ONE * cell_size * 0.24, Vector2.ONE * cell_size * 0.48), false)
	else:
		_write(_mark_at(cell), ROMAN[(ray.n - 1) % ROMAN.size()], 13, INK)


## The lookout about to drop: its cell, and an arrow for each way it can look.
func _draw_aim() -> void:
	draw_rect(_rect(aim), Color(CREAM, 0.55))
	draw_rect(_rect(aim), INK, false, 3)
	for i in 4:
		var cell := aim + Vector2i(TURNS[i])
		if Rect2i(0, 0, board.dims[0], board.dims[1]).has_point(cell) and not _blocked(cell):
			draw_rect(_rect(cell), Color(CREAM, 0.8))
			_draw_way(cell, TURNS[i], 1.0, 1.7)


## A line of the grid, ruled by hand: it runs a little past the sky, never by the same length.
func _rule(from: Vector2, along: Vector2, salt: int, edge: bool) -> void:
	var way := along.normalized()
	var points := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		var over := cell_size * (0.14 + 0.1 * sin(salt * 2.3 + t * 4.0)) * (2.0 * t - 1.0) if i % 8 == 0 else 0.0
		points.append(from + along * t + way * over + way.orthogonal() * 0.5 * sin(i * 2.1 + salt * 1.7))
	draw_polyline(points, Color(INK, 0.8 if edge else 0.42), 1.2 if edge else 0.8, true)


## An arrow outlined with the pen, room inside for its number: the soiled paper of the chart, no colours.
func _draw_pointer(cell: Vector2i, way: Vector2) -> void:
	var shape := PackedVector2Array()
	for p in [Vector2(-10, -11), Vector2(5, -11.5), Vector2(14, 0), Vector2(5, 11.5), Vector2(-10, 11), Vector2(-7, 0)]:
		shape.append(p)
	var turn := Transform2D(way.angle(), Vector2.ONE * cell_size / 36.0, 0.0, _mark_at(cell))
	draw_colored_polygon(turn * shape, Color(PAPER, 0.6))
	for i in shape.size():
		_pen(turn * shape[i], turn * shape[(i + 1) % shape.size()], i + cell.x * 3 + cell.y)


## Two strokes of the pen, one that goes in and one that comes back; `way` points into the board.
func _draw_echo(cell: Vector2i, way: Vector2) -> void:
	var turn := Transform2D(way.angle(), Vector2.ONE * cell_size / 36.0, 0.0, _mark_at(cell))
	var salt := cell.x * 3 + cell.y
	var path := PackedVector2Array()
	for i in 9:
		path.append(turn * (Vector2(5, 0) + Vector2.from_angle(-PI / 2 + PI * i / 8.0) * Vector2(6.5, 6.5)))
	draw_polyline(path, INK, _nib(), true)
	_pen(turn * Vector2(-11, -7.5), turn * Vector2(5, -6.5), salt)
	_pen(turn * Vector2(5, 6.5), turn * Vector2(-11, 7), salt + 1)
	_pen(turn * Vector2(-4.5, 1.5), turn * Vector2(-11.5, 7), salt + 2)
	_pen(turn * Vector2(-11.5, 7), turn * Vector2(-4, 12), salt + 3)


func _nib() -> float:
	return maxf(1.1, cell_size * 0.045)


## One stroke of the pen: it bends a little, runs past its end and presses harder where it starts.
func _pen(from: Vector2, to: Vector2, salt: int) -> void:
	var way := (to - from).normalized()
	var bow := way.orthogonal() * cell_size * 0.022 * sin(salt * 2.7 + 0.6)
	var over := way * cell_size * 0.03
	draw_polyline(PackedVector2Array([from - over, (from + to) / 2 + bow, to + over]), INK, _nib(), true)
	draw_line(from - over, from.lerp(to, 0.4) + bow * 0.8, Color(INK, 0.5), _nib() * 1.6, true)


func _center(cell: PackedInt32Array) -> Vector2:
	return _rect(Vector2i(cell[0], cell[1])).get_center()


func _rect(cell: Vector2i) -> Rect2:
	return Rect2((Vector2(cell) + Vector2.ONE * FRAME) * cell_size, Vector2.ONE * cell_size)


## The middle of a mark: in the margin, which is narrower than a cell, it moves in towards the grid.
func _mark_at(cell: Vector2i) -> Vector2:
	var inside := cell.clamp(Vector2i.ZERO, Vector2i(board.dims[0] - 1, board.dims[1] - 1))
	return _rect(cell).get_center() + Vector2(inside - cell) * cell_size * (0.5 - FRAME * 0.5)


## Where a cell, or a mark of the margin, is on the screen.
func spot(cell: Vector2i) -> Vector2:
	return get_global_transform() * _mark_at(cell)


## Text centred on a point; `size` is for full-size cells.
func _write(c: Vector2, text: String, size: int, color: Color) -> void:
	size = maxi(7, size * cell_size / CELL)
	draw_string(FONT, c + Vector2(-cell_size, FONT.get_ascent(size) * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, cell_size * 2, size, color)
