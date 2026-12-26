extends Control
## Campaign, free match against the AI, or two players on one device. Tap a cell: missile. Tap the edge: radar.
## The lookout has its own button: then tap a cell, and one of the arrows around it. So has the rocket: then tap the edge.
## The rules live in core/match.gd: this script only shows the match and turns taps into commands.

const Match := preload("res://core/match.gd")
const AI := preload("res://core/ai.gd")
const Campaign := preload("res://core/campaign.gd")
const FleetScreen := preload("res://view/fleet_screen.gd")
const BoardView := preload("res://view/board_view.gd")
const RULES := preload("res://data/default_rules.tres")
const ORIENTATIONS := [[1, 0], [0, 1], [1, 1], [1, -1]]
const ORIENTATION_NAMES := ["orizzontale", "verticale", "diagonale \\", "diagonale /"]

const WEAPON_NAMES := {"missile": "missile", "radar": "radar", "lookout": "vedetta", "rocket": "razzo"}
const WEAPON_LETTERS := {"missile": "M", "radar": "R", "lookout": "V", "rocket": "Z"}
const DIR_NAMES := {Vector2i(1, 0): "destra", Vector2i(-1, 0): "sinistra", Vector2i(0, 1): "il basso", Vector2i(0, -1): "l'alto"}

const LANDSCAPE := Vector2i(1152, 648)
const PORTRAIT := Vector2i(440, 790)  # one full board across; the height left over goes to the own board
const PORTRAIT_USED := 560  # height of everything but the own board, in portrait
const OWN_MAX := 26  # leaves room for the texts beside the own board

const WARNING := Color("a8301c")
const LOW := 5  # missiles left when the warning starts
const LAST_LOOK := 2.5  # seconds to watch the last shot before the final screen

enum Phase { PLACE, PLAY, LAST, OVER }  # LAST: the match is over, the last shot is still on show

var campaign := Campaign.new()
var level := -1  # campaign level being played, -1 in a free match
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
var lookout_button := Button.new()
var rocket_button := Button.new()
var status := Label.new()
var ammo_label := Label.new()
var boards := BoxContainer.new()
var place_bar: Control
var rotate_button := Button.new()
var ready_button := Button.new()
var ai_level := OptionButton.new()
var overlay := Button.new()
var fleet_screen := FleetScreen.new()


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
	_button(bar, "Campagna", _continue)
	_button(bar, "Nuova campagna", _show_hangar)
	_button(bar, "Contro IA", _new_game.bind(true))
	for level in ["IA facile", "IA media", "IA difficile"]:
		ai_level.add_item(level)
	ai_level.select(2)
	bar.add_child(ai_level)
	_button(bar, "2 giocatori", _new_game.bind(false))
	bar.add_child(ammo_label)

	status.autowrap_mode = TextServer.AUTOWRAP_WORD
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	var special := ButtonGroup.new()  # one weapon in hand at a time
	special.allow_unpress = true
	for button in [lookout_button, rocket_button]:
		button.toggle_mode = true
		button.button_group = special
		button.toggled.connect(func(_on): target_view.aim = BoardView.NO_AIM; _refresh())
		own_side.add_child(button)
	restart_button.pressed.connect(_on_restart)
	own_side.add_child(restart_button)

	target_view.cell_pressed.connect(_on_target)
	target_view.edge_pressed.connect(func(start, dir):
		if not lookout_button.button_pressed:  # half way through a lookout, the edge would be a slip of the finger
			_human_move({"weapon": "rocket" if rocket_button.button_pressed else "radar", "start": start, "dir": dir}))
	target_view.arrow_pressed.connect(func(dir):
		_human_move({"weapon": "lookout", "cell": PackedInt32Array([target_view.aim.x, target_view.aim.y]), "dir": dir}))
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
	add_child(fleet_screen)

	_new_game(true)  # what lies behind the campaign screens
	_continue()
	get_window().size_changed.connect(_layout)
	_layout()


## Picks the campaign up from where the save left it.
func _continue() -> void:
	level = campaign.level
	overlay.hide()
	match campaign.stage:
		"choose":
			_show_hangar()
		"play":
			_start(campaign.rules(), true, Campaign.LEVELS[level].ai_level)
			_resume(campaign.duel)
		"repair":
			_show_repairs()
		"won":
			_show_victory()


func _show_hangar() -> void:
	var items := Campaign.HANGAR.map(func(s): return {"ship": s, "text": _card(s), "free": true})
	fleet_screen.open("Scegli %d navi" % Campaign.START, "Ogni nave è un'arma con i suoi colpi: se cade, li perdi. Chi resta senza missili perde.\n\n" + _briefing(0), items, Campaign.START, true, "Parti", campaign.stage != "choose")
	_then(func(picked):
		if not picked.is_empty():  # else back to the campaign in progress
			campaign.choose(picked.map(func(i): return Campaign.HANGAR[i])))


## Who came home, who did not, and what the enemy left behind.
func _show_repairs() -> void:
	var items := campaign.ships.map(func(s): return {"ship": s, "text": _card(s) + "\nTua, ancora in volo", "free": false})
	items += campaign.lost.map(func(s): return {"ship": s, "text": _card(s) + "\nTua, abbattuta: ripara", "free": true})
	items += campaign.spoils.map(func(s): return {"ship": s, "text": _card(s) + "\nNemica: cattura", "free": true})
	fleet_screen.open("Livello %d vinto!" % (level + 1), "Hai %d riparazioni: usale sulle tue navi o su quelle nemiche. Le navi che lasci qui non tornano.\n\n%s" % [Campaign.REPAIRS[level], _briefing(level + 1)], items, Campaign.REPAIRS[level], false, "Livello %d" % (level + 2))
	_then(func(picked): campaign.repair(picked.map(func(i): return items[i].ship)))


func _show_victory() -> void:
	var items := campaign.ships.map(func(s): return {"ship": s, "text": _card(s) + "\nTornata a casa", "free": false})
	fleet_screen.open("Hai vinto, bravo!", "Tutti i livelli sono tuoi. Queste navi hanno finito la campagna con te.", items, 0, false, "Nuova campagna")
	_then(_show_hangar.unbind(1), false)


## What to do when the screen closes; then, usually, the campaign goes on.
func _then(action: Callable, go_on := true) -> void:
	var picked: Array = await fleet_screen.closed
	action.call(picked)
	if go_on:
		_continue()


func _card(ship: Dictionary) -> String:
	var shots: int = ship.length * RULES.shots()[ship.weapon]
	return "Nave %s da %d · %d colpi" % [WEAPON_NAMES[ship.weapon], ship.length, shots]


func _briefing(i: int) -> String:
	var l: Resource = Campaign.LEVELS[i]
	var enemy := range(l.enemy_fleet.size()).map(func(k): return "%s da %d" % [WEAPON_NAMES[l.enemy_weapons[k]], l.enemy_fleet[k]])
	return "Livello %d, %s. Nemico: %s." % [i + 1, l.title, ", ".join(enemy)]


func _new_game(vs_ai: bool) -> void:
	level = -1
	_start(RULES, vs_ai, ai_level.selected)


## After a win the campaign goes on, after a loss the same level starts again at once, with the same fleet.
func _on_restart() -> void:
	if level < 0:
		_new_game(players[1].ai != null)
	else:
		campaign.keep({})
		_continue()


## Plays a saved match again up to where it was, telling the AI what it had seen.
func _resume(d: Dictionary) -> void:
	if d.get("format") != Match.FORMAT or Match.from_dict(d).to_dict().rules != m.to_dict().rules:
		return  # none, or saved before the level changed: it starts over
	m = Match.new(m.rules, int(d.seed))
	for c in d.commands:
		var e := m.apply(c)
		if e.get("side") == 1:
			players[1].ai.observe(e)
	phase = Phase.PLAY
	status.text = "Partita ripresa: tocca a te."
	_refresh()
	target_view.settle()
	own_view.settle()


## Saves the match in progress, whenever the turn comes back to the player.
func _keep() -> void:
	if level >= 0:
		campaign.keep(m.to_dict())


func _start(rules: Resource, vs_ai: bool, ai: int) -> void:
	m = Match.new(rules, randi())
	_put_away()
	players = [{"name": "Giocatore 1", "ai": null}, {"name": "Giocatore 2", "ai": null}]
	if vs_ai:
		players = [{"name": "Tu", "ai": null}, {"name": "IA", "ai": AI.new(rules.size, m.sides[0].fleet, ai)}]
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
		_keep()
		status.text = "Tocca a te: una cella per il missile, il bordo per il radar."
		_refresh()


# --- Turns ---

## Back to the plain missile.
func _put_away() -> void:
	lookout_button.set_pressed_no_signal(false)
	rocket_button.set_pressed_no_signal(false)
	target_view.aim = BoardView.NO_AIM


func _on_target(cell: PackedInt32Array) -> void:
	if rocket_button.button_pressed:  # it starts from the edge: a cell would be a slip of the finger
		return
	if not lookout_button.button_pressed:
		_human_move({"weapon": "missile", "cell": cell})
	elif not m.sides[1 - m.turn].board.shots.has(cell):
		target_view.aim = _v(cell)
		_refresh()


func _human_move(move: Dictionary) -> void:
	if phase != Phase.PLAY or players[m.turn].ai != null:
		return
	if m.arsenal(m.turn)[move.weapon] == 0:
		status.text = "Nessun colpo per l'arma %s: navi abbattute o scariche." % WEAPON_NAMES[move.weapon]
		return
	var message := _fire(move)
	if message != "":
		_put_away()
		_after_move(message)


## Plays a move for the side whose turn it is, tells that side's AI what it saw, and returns the
## line for the status bar ("" if the match refused the move).
func _fire(move: Dictionary) -> String:
	var who: Dictionary = players[m.turn]
	var e := m.play(move)
	if e.is_empty():
		return ""
	if who.ai:
		who.ai.observe(e)
	var ray := ""
	if e.has("exit"):
		ray = "è rimasto intrappolato tra le navi" if e.echo < 0 else "è tornato in %d passi" % e.echo if e.echo > 0 else "è uscito da " + _edge_name(_v(e.exit) + _v(e.exit_dir))
	if e.weapon == "radar":
		return "%s: radar %d da %s, %s." % [who.name, e.n, _edge_name(_v(e.start) - _v(e.dir)), ray]
	var from := _edge_name(_v(e.start) - _v(e.dir)) if e.weapon == "rocket" else ""
	if from != "" and e.result == "miss":
		return "%s: razzo da %s, nessuna nave su tutta la linea." % [who.name, from]
	var text: String = {"miss": "a vuoto", "hit": "colpito", "sunk": "colpito e abbattuto"}[e.result]
	if e.has("lost"):
		text += ": era una nave " + WEAPON_NAMES[e.lost]
	if ray != "":
		text += ". Il raggio %d verso %s %s" % [e.n, DIR_NAMES[_v(e.dir)], ray]
	return "%s: %s su %s, %s." % [who.name, WEAPON_NAMES[e.weapon] + (" da " + from if from != "" else ""), _name(e.cell), text]


func _after_move(message: String) -> void:
	if m.is_over():
		_finish(message)
		return
	var next: Dictionary = players[m.turn]
	if next.ai:
		var move: Dictionary = next.ai.choose(m.arsenal(m.turn))
		_after_move(message + "  " + _fire(move))
	elif players[1].ai == null:
		_pass_to(next, "tocca a te.", message)
	else:
		_keep()
		status.text = message
		_refresh()


func _finish(message: String) -> void:
	phase = Phase.LAST
	status.text = message
	if level >= 0 and m.winner == 0:  # saved now: the app may close on the last shot
		campaign.win(m.sides[0].board.ships.map(func(s): return s.is_sunk()))
	elif level >= 0:
		campaign.keep({})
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
	status.custom_minimum_size.y = 78 if portrait else 52  # three lines or two, so the boards do not jump under the finger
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
	lookout_button.visible = phase == Phase.PLAY and m.sides[_viewer()].weapons.has("lookout")
	rocket_button.visible = phase == Phase.PLAY and m.sides[_viewer()].weapons.has("rocket")
	_arrange_own()
	target_box.visible = not placing_phase
	if placing_phase:
		var board = m.sides[placing].board
		own_view.weapons = m.sides[placing].weapons
		own_view.setup(board, [], true)
		own_view.tags = _tags(placing)
		own_title.text = "%s: posiziona la flotta" % ("Livello %d" % (level + 1) if level >= 0 else players[placing].name)
		var fleet: Array = m.sides[placing].fleet
		var placed: int = board.ships.size()
		rotate_button.text = "Direzione: " + ORIENTATION_NAMES[orientation]
		ready_button.disabled = placed < fleet.size()
		ammo_label.text = ""
		status.text = "Nave %s da %d caselle: tocca la cella di partenza." % [WEAPON_NAMES[m.sides[placing].weapons[placed]], fleet[placed]] if placed < fleet.size() else "Flotta pronta: premi Pronto."
		own_view.queue_redraw()
		return
	var v := _viewer()
	var me: Dictionary = m.sides[v]
	target_view.weapons = m.sides[1 - v].weapons
	own_view.weapons = m.sides[v].weapons
	target_view.setup(m.sides[1 - v].board, _marks(v), phase == Phase.OVER)
	own_view.setup(me.board, _marks(1 - v), true)
	own_view.tags = _tags(v)
	target_view.tags = _tags(1 - v) if phase == Phase.OVER else {}
	var left := m.arsenal(v)
	var theirs := m.strikes(1 - v)
	var mine := m.strikes(v)
	target_title.text = ("Flotta di %s — cella: missile" % players[1 - v].name) + (" · bordo: radar" if m.sides[v].weapons.has("radar") else "")
	own_title.text = "La tua flotta" if players[v].name == "Tu" else "Flotta di %s" % players[v].name
	lookout_button.disabled = left.lookout == 0
	lookout_button.text = "Annulla" if lookout_button.button_pressed else "Vedetta: %d" % left.lookout
	rocket_button.disabled = left.rocket == 0
	rocket_button.text = "Annulla" if rocket_button.button_pressed else "Razzo: %d" % left.rocket
	restart_button.text = _restart_text()
	ammo_label.text = ("Missili: %d\nRadar: %d\n\n%s\nMissili: %d" if not own_box.vertical else "  Missili: %d · Radar: %d · %s, missili: %d") % [left.missile, left.radar, players[1 - v].name, theirs]
	target_title.remove_theme_color_override("font_color")
	if phase == Phase.OVER:
		target_title.text = "Flotta di %s svelata — M: missili · R: radar" % players[1 - v].name + (" · V: vedette" if m.sides[1 - v].weapons.has("lookout") else "") + (" · Z: razzi" if m.sides[1 - v].weapons.has("rocket") else "")
		own_title.text = "Vince %s" % players[m.winner].name if players[1].ai == null else "Hai vinto!" if m.winner == 0 else "Hai perso"
		ammo_label.text = "%s\n\nMissili rimasti — %s: %d · %s: %d\n" % [_why(), players[v].name, mine, players[1 - v].name, theirs]
	elif phase == Phase.PLAY and lookout_button.button_pressed:
		target_title.text = "Vedetta: tocca la cella dove cade" if target_view.aim == BoardView.NO_AIM else "Vedetta: tocca una freccia, è lì che guarda"
	elif phase == Phase.PLAY and rocket_button.button_pressed:
		target_title.text = "Razzo: tocca il bordo, colpisce la prima nave sulla linea"
	elif phase == Phase.PLAY and mini(mine, theirs) <= LOW:
		target_title.text = "Missili quasi finiti — %s: %d · %s: %d" % [players[v].name, mine, players[1 - v].name, theirs]
		target_title.add_theme_color_override("font_color", WARNING)
	target_view.queue_redraw()
	own_view.queue_redraw()


func _restart_text() -> String:
	if level < 0:
		return "Nuova partita"
	return ["Ricomincia", "Avanti", "Riprova"][m.winner + 1]


## Why the match ended, in the loser's name.
func _why() -> String:
	var you: bool = players[1 - m.winner].name == "Tu"
	var who: String = "L'IA" if players[1 - m.winner].ai else players[1 - m.winner].name
	match m.defeat():
		"sunk":
			return "La tua flotta è stata abbattuta." if you else "%s ha perso tutta la flotta." % who
		"disarmed":
			return ("Hai perso tutte le navi missile" if you else "%s ha perso tutte le navi missile" % who) + ": senza missili la partita finisce."
	var down := m.wasted(1 - m.winner)
	return ("Hai finito i missili" if you else "%s ha finito i missili" % who) + (": altri %d sono caduti con le navi abbattute." % down if down > 0 else ": senza missili la partita finisce.")


## What each ship of `side` carries, and how many shots it has left: M missiles, R radars.
## Wrecks are left out until the final screen, which shows their weapon alone.
func _tags(side: int) -> Dictionary:
	var out := {}
	var ships: Array = m.sides[side].board.ships
	for i in ships.size():
		var letter: String = WEAPON_LETTERS[m.sides[side].weapons[i]]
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
	var dir := _v(ray.dir)
	return {"in": _v(ray.start) - (Vector2i.ZERO if ray.dropped else dir), "dir": Vector2(dir), "out": _v(ray.exit) + _v(ray.exit_dir), "away": Vector2(_v(ray.exit_dir)), "n": n, "echo": ray.echo, "path": ray.path, "rocket": ray.has("rocket")}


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


func _button(parent: Control, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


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
	if p.x >= m.rules.size[0]:
		return "riga %d, lato destro" % (p.y + 1)
	if p.y < 0:
		return "colonna %s, in alto" % BoardView.LETTERS[p.x]
	return "colonna %s, in basso" % BoardView.LETTERS[p.x]


func _v(cell: PackedInt32Array) -> Vector2i:
	return Vector2i(cell[0], cell[1])
