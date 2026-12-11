extends Control
## M2 match: against the AI or two players on one device. Tap a cell: missile. Tap the edge: radar.

const Board := preload("res://core/board.gd")
const AI := preload("res://core/ai.gd")
const BoardView := preload("res://view/board_view.gd")
const RULES := preload("res://data/default_rules.tres")
const ORIENTATIONS := [[1, 0], [0, 1], [1, 1], [1, -1]]
const ORIENTATION_NAMES := ["orizzontale", "verticale", "diagonale \\", "diagonale /"]

enum Phase { PLACE, PLAY, OVER }

var rng := RandomNumberGenerator.new()
var sides: Array = []  # {name, board, ammo, rays, ai}; rays are the ones this side fired
var turn := 0
var placing := 0
var phase := Phase.PLACE
var orientation := 0

var target_view := BoardView.new()
var own_view := BoardView.new()
var target_box: Control
var target_title := Label.new()
var own_title := Label.new()
var status := Label.new()
var ammo_label := Label.new()
var place_bar := HBoxContainer.new()
var rotate_button := Button.new()
var ready_button := Button.new()
var ai_level := OptionButton.new()
var overlay := Button.new()


func _ready() -> void:
	rng.randomize()
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root)

	var bar := _row(root)
	_button(bar, "Contro IA", _new_game.bind(true))
	for level in ["IA facile", "IA media", "IA difficile"]:
		ai_level.add_item(level)
	ai_level.select(2)
	bar.add_child(ai_level)
	_button(bar, "2 giocatori", _new_game.bind(false))
	bar.add_child(ammo_label)

	status.autowrap_mode = TextServer.AUTOWRAP_WORD
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.custom_minimum_size.x = 900
	_row(root).add_child(status)

	place_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(place_bar)
	rotate_button.pressed.connect(func(): orientation = (orientation + 1) % ORIENTATIONS.size(); _refresh())
	place_bar.add_child(rotate_button)
	_button(place_bar, "Casuale", func(): _placer().board.place_random_fleet(Array(RULES.fleet), rng); _refresh())
	_button(place_bar, "Svuota", func(): _placer().board.clear(); _refresh())
	ready_button.text = "Pronto"
	ready_button.pressed.connect(_on_ready)
	place_bar.add_child(ready_button)

	var boards := _row(root)
	boards.add_theme_constant_override("separation", 40)
	target_box = _titled(boards, target_title, target_view)
	_titled(boards, own_title, own_view)

	target_view.cell_pressed.connect(func(cell): _human_move(func(me, opp): return _fire_missile(me, opp, cell), cell))
	target_view.edge_pressed.connect(func(start, dir): _human_move(func(me, opp): return _fire_radar(me, opp, start, dir)))
	own_view.cell_pressed.connect(_on_place)

	var style := StyleBoxFlat.new()
	style.bg_color = Color("16202a")
	for state in ["normal", "hover", "pressed", "focus"]:
		overlay.add_theme_stylebox_override(state, style)
	overlay.add_theme_font_size_override("font_size", 28)
	overlay.autowrap_mode = TextServer.AUTOWRAP_WORD
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.pressed.connect(func(): overlay.hide(); _refresh())
	overlay.hide()
	add_child(overlay)

	_new_game(true)


func _new_game(vs_ai: bool) -> void:
	sides.clear()
	for i in 2:
		sides.append({
			"name": "Giocatore %d" % (i + 1),
			"board": Board.new(RULES.size),
			"ammo": {"missile": RULES.missiles, "radar": RULES.radars},
			"rays": [],
			"ai": null,
		})
	if vs_ai:
		sides[0].name = "Tu"
		sides[1].name = "IA"
		sides[1].ai = AI.new(RULES.size, Array(RULES.fleet), ai_level.selected)
		sides[1].board.place_random_fleet(Array(RULES.fleet), rng)
	turn = 0
	placing = 0
	phase = Phase.PLACE
	status.text = ""
	overlay.hide()
	_refresh()


# --- Placement ---

func _placer() -> Dictionary:
	return sides[placing]


func _on_place(cell: PackedInt32Array) -> void:
	var board = _placer().board
	if phase != Phase.PLACE or board.ships.size() == RULES.fleet.size():
		return
	var length: int = RULES.fleet[board.ships.size()]
	if not board.place_ship(cell, PackedInt32Array(ORIENTATIONS[orientation]), length):
		status.text = "Non c'entra o tocca un'altra nave."
		return
	_refresh()


func _on_ready() -> void:
	if placing == 0 and sides[1].ai == null:
		placing = 1
		_pass_to(sides[1], "posiziona la tua flotta.")
		return
	phase = Phase.PLAY
	if sides[1].ai == null:
		_pass_to(sides[0], "inizia la partita.")
	else:
		status.text = "Tocca a te."
		_refresh()


# --- Turns ---

func _human_move(action: Callable, cell = null) -> void:
	var me: Dictionary = sides[turn]
	var opp: Dictionary = sides[1 - turn]
	if phase != Phase.PLAY or me.ai != null:
		return
	if cell != null and opp.board.shots.has(cell):
		return
	var message: String = action.call(me, opp)
	if message != "":
		_after_move(message)


func _fire_missile(me: Dictionary, opp: Dictionary, cell: PackedInt32Array) -> String:
	me.ammo.missile -= 1
	var result: String = opp.board.fire_missile(cell)
	if me.ai:
		me.ai.observe_missile(cell, result)
	var text: String = {"miss": "acqua", "hit": "colpito", "sunk": "colpito e affondato"}[result]
	return "%s: missile su %s, %s." % [me.name, _name(cell), text]


func _fire_radar(me: Dictionary, opp: Dictionary, start: PackedInt32Array, dir: PackedInt32Array) -> String:
	if me.ammo.radar == 0:
		status.text = "Radar esauriti: usa i missili."
		return ""
	me.ammo.radar -= 1
	var t: Dictionary = opp.board.trace_ray(start, dir)
	if me.ai:
		me.ai.observe_ray(start, dir, t.exit, t.exit_dir)
	var entry := _v(start) - _v(dir)
	var exit := _v(t.exit) + _v(t.exit_dir)
	me.rays.append({"in": entry, "out": exit, "n": me.rays.size() + 1})
	var where := "è tornato indietro" if entry == exit else "è uscito da " + _edge_name(exit)
	return "%s: radar %d da %s, %s." % [me.name, me.rays.size(), _edge_name(entry), where]


func _after_move(message: String) -> void:
	var me: Dictionary = sides[turn]
	var opp: Dictionary = sides[1 - turn]
	if opp.board.all_sunk():
		_finish("%s %s vince!" % [message, me.name])
		return
	if me.ammo.missile == 0:
		_finish("%s %s ha finito i missili: vince %s." % [message, me.name, opp.name])
		return
	turn = 1 - turn
	var next: Dictionary = sides[turn]
	if next.ai:
		var move: Dictionary = next.ai.choose(next.ammo)
		var reply := ""
		if move.weapon == "radar":
			reply = _fire_radar(next, me, move.start, move.dir)
		else:
			reply = _fire_missile(next, me, move.cell)
		_after_move(message + "  " + reply)
	elif sides[1].ai == null:
		_pass_to(next, "tocca a te.", message)
	else:
		status.text = message
		_refresh()


func _finish(message: String) -> void:
	phase = Phase.OVER
	status.text = message
	_refresh()


func _pass_to(side: Dictionary, what: String, before := "") -> void:
	status.text = before
	overlay.text = "%s\n\n%s, %s\n\nPassa il dispositivo e tocca lo schermo." % [before, side.name, what]
	overlay.show()


# --- View ---

## The side whose screen we are showing: always the human against the AI.
func _viewer() -> int:
	return turn if sides[1].ai == null else 0


func _refresh() -> void:
	var placing_phase := phase == Phase.PLACE
	place_bar.visible = placing_phase
	target_box.visible = not placing_phase
	if placing_phase:
		var board = _placer().board
		own_view.setup(board, [], true)
		own_title.text = "%s: posiziona la flotta" % _placer().name
		var placed: int = board.ships.size()
		rotate_button.text = "Direzione: " + ORIENTATION_NAMES[orientation]
		ready_button.disabled = placed < RULES.fleet.size()
		ammo_label.text = ""
		status.text = "Nave da %d caselle: tocca la cella di partenza." % RULES.fleet[placed] if placed < RULES.fleet.size() else "Flotta pronta: premi Pronto."
		own_view.queue_redraw()
		return
	var me: Dictionary = sides[_viewer()]
	var opp: Dictionary = sides[1 - _viewer()]
	target_view.setup(opp.board, me.rays, phase == Phase.OVER)
	own_view.setup(me.board, opp.rays, true)
	target_title.text = "Flotta di %s — cella: missile · bordo: radar" % opp.name
	own_title.text = "La tua flotta" if me.name == "Tu" else "Flotta di %s" % me.name
	ammo_label.text = "  Missili: %d · Radar: %d" % [me.ammo.missile, me.ammo.radar]
	target_view.queue_redraw()
	own_view.queue_redraw()


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(row)
	return row


func _button(parent: Control, text: String, on_press: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_press)
	parent.add_child(b)


func _titled(parent: Control, label: Label, view: Control) -> Control:
	var box := VBoxContainer.new()
	label.custom_minimum_size.x = 12 * BoardView.CELL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(label)
	box.add_child(view)
	parent.add_child(box)
	return box


func _name(cell: PackedInt32Array) -> String:
	return BoardView.LETTERS[cell[0]] + str(cell[1] + 1)


func _edge_name(p: Vector2i) -> String:
	if p.x < 0:
		return "riga %d, lato sinistro" % (p.y + 1)
	if p.x >= RULES.size[0]:
		return "riga %d, lato destro" % (p.y + 1)
	if p.y < 0:
		return "colonna %s, in alto" % BoardView.LETTERS[p.x]
	return "colonna %s, in basso" % BoardView.LETTERS[p.x]


func _v(cell: PackedInt32Array) -> Vector2i:
	return Vector2i(cell[0], cell[1])
