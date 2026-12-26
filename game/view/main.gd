extends Control
## M2 match: against the AI or two players on one device. Tap a cell: missile. Tap the edge: radar.
## The rules live in core/match.gd: this script only shows the match and turns taps into commands.

const Match := preload("res://core/match.gd")
const AI := preload("res://core/ai.gd")
const BoardView := preload("res://view/board_view.gd")
const RULES := preload("res://data/default_rules.tres")
const ORIENTATIONS := [[1, 0], [0, 1], [1, 1], [1, -1]]
const ORIENTATION_NAMES := ["orizzontale", "verticale", "diagonale \\", "diagonale /"]

const LANDSCAPE := Vector2i(1152, 648)
const PORTRAIT := Vector2i(440, 790)  # one full board across; the height left over goes to the own board
const PORTRAIT_USED := 534  # height of everything but the own board, in portrait
const OWN_MAX := 26  # leaves room for the texts beside the own board

const WARNING := Color("a8301c")
const LOW := 5  # missiles left when the warning starts
const LAST_LOOK := 2.5  # seconds to watch the last shot before the final screen

enum Phase { PLACE, PLAY, LAST, OVER }  # LAST: the match is over, the last shot is still on show

var m: Match
var players: Array = []  # {name, ai}: who plays side 0 and side 1
var placing := 0
var phase := Phase.PLACE
var orientation := 0

var target_view := BoardView.new()
var own_view := BoardView.new()
var target_box: Control
var target_title := Label.new()
var own_title := Label.new()
var own_box: BoxContainer
var own_side: BoxContainer
var bar: Control
var restart_button := Button.new()
var status := Label.new()
var ammo_label := Label.new()
var boards := BoxContainer.new()
var place_bar: Control
var rotate_button := Button.new()
var ready_button := Button.new()
var ai_level := OptionButton.new()
var overlay := Button.new()


func _ready() -> void:
	theme = _theme()
	var paper := ColorRect.new()
	paper.material = ShaderMaterial.new()
	paper.material.shader = preload("res://view/paper.gdshader")
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.resized.connect(func(): paper.material.set_shader_parameter("area", paper.size))
	add_child(paper)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root)

	bar = _row(root)
	_button(bar, "Contro IA", _new_game.bind(true))
	for level in ["IA facile", "IA media", "IA difficile"]:
		ai_level.add_item(level)
	ai_level.select(2)
	bar.add_child(ai_level)
	_button(bar, "2 giocatori", _new_game.bind(false))
	bar.add_child(ammo_label)

	status.autowrap_mode = TextServer.AUTOWRAP_WORD
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.custom_minimum_size.y = 52  # two lines, so the boards do not jump
	root.add_child(status)

	place_bar = _row(root)
	rotate_button.pressed.connect(func(): orientation = (orientation + 1) % ORIENTATIONS.size(); _refresh())
	place_bar.add_child(rotate_button)
	_button(place_bar, "Casuale", func(): m.place_random(placing); _refresh())
	_button(place_bar, "Svuota", func(): m.clear_fleet(placing); _refresh())
	ready_button.text = "Pronto"
	ready_button.pressed.connect(_on_ready)
	place_bar.add_child(ready_button)

	boards.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(boards)
	target_box = _titled(boards, target_title, target_view)
	own_box = _titled(boards, own_title, own_view)
	own_box.alignment = BoxContainer.ALIGNMENT_CENTER
	own_side = VBoxContainer.new()
	own_side.alignment = BoxContainer.ALIGNMENT_CENTER
	own_box.add_child(own_side)
	own_box.move_child(own_side, 0)
	own_title.reparent(own_side)
	restart_button.text = "Nuova partita"
	restart_button.pressed.connect(func(): _new_game(players[1].ai != null))
	own_side.add_child(restart_button)

	target_view.cell_pressed.connect(func(cell): _human_move(_fire_missile.bind(cell)))
	target_view.edge_pressed.connect(func(start, dir): _human_move(_fire_radar.bind(start, dir)))
	own_view.cell_pressed.connect(_on_place)

	var style := StyleBoxFlat.new()
	style.bg_color = BoardView.INK
	for state in ["normal", "hover", "pressed", "focus"]:
		overlay.add_theme_stylebox_override(state, style)
	overlay.add_theme_font_size_override("font_size", 28)
	overlay.autowrap_mode = TextServer.AUTOWRAP_WORD
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.pressed.connect(func(): overlay.hide(); _refresh())
	overlay.hide()
	add_child(overlay)

	_new_game(true)
	get_window().size_changed.connect(_layout)
	_layout()


func _new_game(vs_ai: bool) -> void:
	m = Match.new(RULES, randi())
	players = [{"name": "Giocatore 1", "ai": null}, {"name": "Giocatore 2", "ai": null}]
	if vs_ai:
		players = [{"name": "Tu", "ai": null}, {"name": "IA", "ai": AI.new(RULES.size, Array(RULES.fleet), ai_level.selected)}]
		m.place_random(1)
	placing = 0
	phase = Phase.PLACE
	status.text = ""
	overlay.hide()
	_refresh()


# --- Placement ---

func _on_place(cell: PackedInt32Array) -> void:
	if phase != Phase.PLACE or m.fleet_ready(placing):
		return
	if not m.place_ship(placing, cell, PackedInt32Array(ORIENTATIONS[orientation])):
		status.text = "Non c'entra o tocca un'altra nave."
		return
	_refresh()


func _on_ready() -> void:
	if placing == 0 and players[1].ai == null:
		placing = 1
		_pass_to(players[1], "posiziona la tua flotta.")
		return
	phase = Phase.PLAY
	if players[1].ai == null:
		_pass_to(players[0], "inizia la partita.")
	else:
		status.text = "Tocca a te: una cella per il missile, il bordo per il radar."
		_refresh()


# --- Turns ---

func _human_move(action: Callable) -> void:
	if phase != Phase.PLAY or players[m.turn].ai != null:
		return
	var message: String = action.call()
	if message != "":
		_after_move(message)


## Each fire helper applies one command for the side whose turn it is, tells that side's AI what
## it saw, and returns the line for the status bar ("" if the match refused the move).
func _fire_missile(cell: PackedInt32Array) -> String:
	var side := m.turn
	var e := m.fire_missile(cell)
	if e.is_empty():
		return ""
	if players[side].ai:
		players[side].ai.observe_missile(cell, e.result)
	var text: String = {"miss": "a vuoto", "hit": "colpito", "sunk": "colpito e abbattuto"}[e.result]
	if e.has("lost"):
		text += ": era una nave " + e.lost
	return "%s: missile su %s, %s." % [players[side].name, _name(cell), text]


func _fire_radar(start: PackedInt32Array, dir: PackedInt32Array) -> String:
	var side := m.turn
	if m.arsenal(side).radar == 0:
		status.text = "Nessun radar: navi abbattute o scariche. Usa i missili."
		return ""
	var e := m.fire_radar(start, dir)
	if e.is_empty():
		return ""
	if players[side].ai:
		players[side].ai.observe_ray(start, dir, e.exit, e.exit_dir, e.echo)
	var mark := _mark(e, e.n)
	var where := "è tornato in %d passi" % e.echo if e.echo > 0 else "è uscito da " + _edge_name(mark.out)
	return "%s: radar %d da %s, %s." % [players[side].name, e.n, _edge_name(mark["in"]), where]


func _after_move(message: String) -> void:
	if m.is_over():
		_finish(message)
		return
	var next: Dictionary = players[m.turn]
	if next.ai:
		var move: Dictionary = next.ai.choose(m.arsenal(m.turn))
		var reply := ""
		if move.weapon == "radar":
			reply = _fire_radar(move.start, move.dir)
		else:
			reply = _fire_missile(move.cell)
		_after_move(message + "  " + reply)
	elif players[1].ai == null:
		_pass_to(next, "tocca a te.", message)
	else:
		status.text = message
		_refresh()


func _finish(message: String) -> void:
	phase = Phase.LAST
	status.text = message
	print("Match saved: ", ProjectSettings.globalize_path(m.save()))
	_refresh()
	var ended := m
	await get_tree().create_timer(LAST_LOOK).timeout
	if m == ended:  # no new match in the meantime
		phase = Phase.OVER
		_refresh()


func _pass_to(side: Dictionary, what: String, before := "") -> void:
	status.text = before
	overlay.text = "%s\n\n%s, %s\n\nPassa il dispositivo e tocca lo schermo." % [before, side.name, what]
	overlay.show()


# --- View ---

## Portrait screens stack the boards, landscape ones put them side by side.
func _layout() -> void:
	var window := get_window()
	var portrait := window.size.y > window.size.x
	window.content_scale_size = PORTRAIT if portrait else LANDSCAPE
	boards.vertical = portrait
	boards.add_theme_constant_override("separation", 4 if portrait else 40)
	_refresh()


## Playing in portrait, the own board is just for watching: it shrinks to the height left over,
## and title, ammo and restart move beside it to leave it as much height as possible.
func _arrange_own() -> void:
	var over := phase == Phase.OVER  # the final verdict takes the place of the own board
	var beside := over or (boards.vertical and phase != Phase.PLACE)
	own_view.cell_size = clampi(int(get_viewport_rect().size.y - PORTRAIT_USED) / 12, 11, OWN_MAX) if boards.vertical and phase != Phase.PLACE else BoardView.CELL
	own_view.visible = not over
	own_box.custom_minimum_size.y = 12 * own_view.cell_size if over else 0  # the boards do not jump
	own_title.add_theme_font_size_override("font_size", 34 if over else 16)
	ammo_label.autowrap_mode = TextServer.AUTOWRAP_WORD if over else TextServer.AUTOWRAP_OFF
	own_box.vertical = not beside
	bar.visible = not beside
	restart_button.visible = beside
	own_title.custom_minimum_size.x = PORTRAIT.x - 12 * own_view.cell_size - 12 if beside and not over else 12 * BoardView.CELL
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ammo_label.reparent(own_side if beside else bar)
	if beside:
		own_side.move_child(ammo_label, 1)


## The side whose screen we are showing: always the human against the AI. With two players, at the
## end it is the loser: the winner's fleet is the one still to discover.
func _viewer() -> int:
	if phase == Phase.OVER and players[1].ai == null:
		return 1 - m.winner
	return m.turn if players[1].ai == null else 0


func _refresh() -> void:
	var placing_phase := phase == Phase.PLACE
	place_bar.visible = placing_phase
	_arrange_own()
	target_box.visible = not placing_phase
	if placing_phase:
		var board = m.sides[placing].board
		own_view.setup(board, [], true)
		own_view.tags = _tags(placing)
		own_title.text = "%s: posiziona la flotta" % players[placing].name
		var placed: int = board.ships.size()
		rotate_button.text = "Direzione: " + ORIENTATION_NAMES[orientation]
		ready_button.disabled = placed < RULES.fleet.size()
		ammo_label.text = ""
		status.text = "Nave %s da %d caselle: tocca la cella di partenza." % [RULES.weapons[placed], RULES.fleet[placed]] if placed < RULES.fleet.size() else "Flotta pronta: premi Pronto."
		own_view.queue_redraw()
		return
	var v := _viewer()
	var me: Dictionary = m.sides[v]
	target_view.setup(m.sides[1 - v].board, _marks(v), phase == Phase.OVER)
	own_view.setup(me.board, _marks(1 - v), true)
	own_view.tags = _tags(v)
	target_view.tags = _tags(1 - v) if phase == Phase.OVER else {}
	var left := m.arsenal(v)
	var theirs: int = m.arsenal(1 - v).missile
	target_title.text = "Flotta di %s — cella: missile · bordo: radar" % players[1 - v].name
	own_title.text = "La tua flotta" if players[v].name == "Tu" else "Flotta di %s" % players[v].name
	ammo_label.text = ("Missili: %d\nRadar: %d\n\n%s\nMissili: %d" if not own_box.vertical else "  Missili: %d · Radar: %d · %s, missili: %d") % [left.missile, left.radar, players[1 - v].name, theirs]
	target_title.remove_theme_color_override("font_color")
	if phase == Phase.OVER:
		target_title.text = "Flotta di %s svelata — M: missili · R: radar" % players[1 - v].name
		own_title.text = "Vince %s" % players[m.winner].name if players[1].ai == null else "Hai vinto!" if m.winner == 0 else "Hai perso"
		ammo_label.text = "%s\n\nMissili rimasti — %s: %d · %s: %d\n" % [_why(), players[v].name, left.missile, players[1 - v].name, theirs]
	elif phase == Phase.PLAY and mini(left.missile, theirs) <= LOW:
		target_title.text = "Missili quasi finiti — %s: %d · %s: %d" % [players[v].name, left.missile, players[1 - v].name, theirs]
		target_title.add_theme_color_override("font_color", WARNING)
	target_view.queue_redraw()
	own_view.queue_redraw()


## Why the match ended, in the loser's name.
func _why() -> String:
	var you: bool = players[1 - m.winner].name == "Tu"
	var who: String = "L'IA" if players[1 - m.winner].ai else players[1 - m.winner].name
	match m.defeat():
		"sunk":
			return "La tua flotta è stata abbattuta." if you else "%s ha perso tutta la flotta." % who
		"disarmed":
			return ("Hai perso tutte le navi missile" if you else "%s ha perso tutte le navi missile" % who) + ": senza missili la partita finisce."
	return ("Hai finito i missili" if you else "%s ha finito i missili" % who) + ": senza missili la partita finisce."


## What each ship of `side` carries, and how many shots it has left: M missiles, R radars.
## Wrecks are left out until the final screen, which shows their weapon alone.
func _tags(side: int) -> Dictionary:
	var out := {}
	var ships: Array = m.sides[side].board.ships
	for i in ships.size():
		var letter := "M" if RULES.weapons[i] == "missile" else "R"
		if not ships[i].is_sunk():
			out[ships[i]] = "%s %d" % [letter, m.sides[side].ammo[i]]
		elif phase == Phase.OVER:
			out[ships[i]] = letter
	return out


## Edge markers for the rays `side` fired: the margin cell where each one entered and left.
func _marks(side: int) -> Array:
	var out := []
	for i in m.sides[side].rays.size():
		out.append(_mark(m.sides[side].rays[i], i + 1))
	return out


func _mark(ray: Dictionary, n: int) -> Dictionary:
	return {"in": _v(ray.start) - _v(ray.dir), "out": _v(ray.exit) + _v(ray.exit_dir), "n": n, "echo": ray.echo, "path": ray.path}


## Ink text and dark ink buttons on map paper.
func _theme() -> Theme:
	var t := Theme.new()
	t.set_color("font_color", "Label", BoardView.INK)
	for type in ["Button", "OptionButton"]:
		for state in ["normal", "hover", "pressed", "disabled"]:
			var box := StyleBoxFlat.new()
			box.bg_color = BoardView.INK.lightened(0.12) if state == "hover" else BoardView.INK
			box.set_corner_radius_all(6)
			box.set_content_margin_all(7)
			t.set_stylebox(state, type, box)
		t.set_color("font_color", type, BoardView.CREAM)
		t.set_color("font_disabled_color", type, Color(BoardView.CREAM, 0.4))
	return t


func _row(parent: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	parent.add_child(row)
	return row


func _button(parent: Control, text: String, on_press: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_press)
	parent.add_child(b)


func _titled(parent: Control, label: Label, view: Control) -> BoxContainer:
	var box := BoxContainer.new()
	box.vertical = true
	label.custom_minimum_size.x = 12 * BoardView.CELL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	view.size_flags_horizontal = SIZE_SHRINK_CENTER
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
