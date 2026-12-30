extends Control
## Campaign, or a free match on a sky of any size, against the AI or between two players on one device. Tap a cell: missile. Tap the edge: radar.
## The other weapons are taken in hand first, from the row of chips: lookout (a cell, then one of the arrows around it),
## rocket (the edge), salvo (two cells). The defences work by themselves.
## The rules live in core/match.gd: this script only shows the match and turns taps into commands.

const Match := preload("res://core/match.gd")
const AI := preload("res://core/ai.gd")
const Campaign := preload("res://core/campaign.gd")
const FleetScreen := preload("res://view/fleet_screen.gd")
const BoardView := preload("res://view/board_view.gd")
const Armory := preload("res://view/armory.gd")
const Feel := preload("res://view/feel.gd")
const FreeScreen := preload("res://view/free_screen.gd")
const Header := preload("res://view/header.gd")
const Ledger := preload("res://view/ledger.gd")
const Menu := preload("res://view/menu.gd")
const Style := preload("res://view/style.gd")
const EXPEDITIONS := [["Europa", 3], ["Africa", 2]]  # the places of the campaign, in order, and how many levels each one has
const RULES := preload("res://data/default_rules.tres")  # the shots of every ship, for the cards
const BOARD := 12 * BoardView.CELL  # the longest side of a full-size board, frame included
const ORIENTATIONS := [[1, 0], [0, 1], [1, 1], [1, -1]]
const ORIENTATION_NAMES := ["orizzontale", "verticale", "diagonale verso il basso", "diagonale verso l'alto"]

const LANDSCAPE := Vector2i(1152, 648)
const PORTRAIT := Vector2i(440, 790)  # one full board across; the height left over goes to the own board
const PORTRAIT_USED := 592  # height of everything but the own board, in portrait
const PLACE_USED := 338  # the same while placing the fleet
const OWN_MAX := 264  # longest side of the own board: leaves room for the texts beside the own board

const WARNING := Style.RED
const LOW := 5  # missiles left when the warning starts
const REPLY := 1.1  # seconds to watch your own shot before the AI answers
const ZOOM_TIME := 0.25  # seconds the own board takes to grow, and to go back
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
var zoom_view := BoardView.new()  # the own board at full size, on show while the AI attacks a small one
var zoom_tap := Control.new()  # covers the screen meanwhile: a tap sends the zoom away
var zoom_tween: Tween
var target_box: Control
var target_title := Label.new()
var own_title := Label.new()
var own_box: BoxContainer
var own_side: BoxContainer
var bar: Control
var restart_button := Button.new()
var hand := ""  # the weapon picked from the chips; none: missile on a cell, radar on the edge
var chips := {}  # weapon -> its button, with the shots left
var chip_row := HFlowContainer.new()
var feel := Feel.new()
var root := VBoxContainer.new()
var paper := ColorRect.new()
var header := Header.new()
var ledger := Ledger.new()
var foot := HFlowContainer.new()
var menu := Menu.new()
var status := RichTextLabel.new()  # two inks: red for what the enemy does
var ammo_label := Label.new()
var boards := BoxContainer.new()
var place_bar: Control
var rotate_button := Button.new()
var ready_button := Button.new()
var overlay := Button.new()
var fleet_screen := FleetScreen.new()
var free_screen := FreeScreen.new()
var free := {"rules": RULES, "vs_ai": true, "ai": 2}  # the last free match asked for


func _ready() -> void:
	theme = Style.theme()
	add_child(feel)  # before the buttons it wires
	paper.material = Style.paper()
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(paper)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root)
	root.add_theme_constant_override("separation", 3)
	header.item_rect_changed.connect(func():
		paper.material.set_shader_parameter("top", header.global_position.y)
		_place_rose())
	root.add_child(header)

	bar = _row(root)
	bar.add_child(ammo_label)

	status.bbcode_enabled = true
	status.fit_content = true
	status.scroll_active = false
	status.mouse_filter = MOUSE_FILTER_IGNORE
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(status)

	place_bar = _row(root)
	rotate_button.pressed.connect(func(): orientation = (orientation + 1) % ORIENTATIONS.size(); _refresh())
	place_bar.add_child(rotate_button)
	_button(place_bar, "Casuale", func(): m.place_random(placing); feel.play("miss"); _refresh())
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
	own_side.add_theme_constant_override("separation", 3)
	own_title.reparent(own_side)
	own_side.add_child(ledger)
	chip_row.alignment = FlowContainer.ALIGNMENT_CENTER
	chip_row.add_theme_constant_override("h_separation", 0)
	own_side.add_child(chip_row)
	var bare := StyleBoxEmpty.new()
	bare.set_content_margin_all(3)
	for weapon in Armory.NAMES:
		var chip := _button(chip_row, "", _on_chip.bind(weapon))
		chip.toggle_mode = true
		chip.icon = Armory.ICONS[weapon]
		chip.expand_icon = true
		chip.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		chip.add_theme_constant_override("h_separation", 0)
		chip.custom_minimum_size = Vector2(50, 66)
		for state in ["normal", "hover", "disabled"]:
			chip.add_theme_stylebox_override(state, bare)
		chips[weapon] = chip
	restart_button.pressed.connect(_on_restart)
	restart_button.custom_minimum_size = Vector2(200, 50)
	restart_button.add_theme_font_size_override("font_size", 23)
	foot.alignment = FlowContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("h_separation", 10)
	own_side.add_child(foot)
	foot.add_child(restart_button)

	target_view.cell_pressed.connect(_on_target)
	target_view.edge_pressed.connect(func(start, dir):
		if hand in ["", "rocket"]:  # half way through another weapon, the edge would be a slip of the finger
			_human_move({"weapon": "rocket" if hand == "rocket" else "radar", "start": start, "dir": dir})
		else:
			feel.play("no"))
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
	zoom_tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	zoom_tap.gui_input.connect(func(event): if event is InputEventMouseButton and event.pressed: _zoom_away())
	zoom_view.mouse_filter = MOUSE_FILTER_IGNORE
	zoom_view.follow(own_view)
	zoom_tap.add_child(zoom_view)
	add_child(zoom_tap)
	zoom_tap.hide()
	zoom_view.set_process(false)
	_fill_menu()
	add_child(menu)
	overlay.visibility_changed.connect(func(): menu.visible = not overlay.visible)
	add_child(fleet_screen)
	free_screen.chosen.connect(func(rules, vs_ai, ai): free = {"rules": rules, "vs_ai": vs_ai, "ai": ai}; _new_game())
	add_child(free_screen)

	_new_game()  # what lies behind the campaign screens
	_continue()
	get_window().size_changed.connect(_layout)
	_layout()


func _fill_menu() -> void:
	var leave := func(action: Callable): return func(): menu.turn(false); action.call()
	menu.add("resume", "Riprendi", menu.turn.bind(false))
	menu.add("campaign", "Torna alla campagna", leave.call(_continue))
	menu.add("restart", "", leave.call(_start_over))
	menu.add("new", "Nuova campagna", leave.call(_new_campaign))
	menu.add("free", "Partita libera", leave.call(free_screen.show))
	menu.add("help", "Come si gioca", menu.read.bind(true))
	menu.add("sound", "", func(): feel.toggle_sound(); _refresh())
	menu.add("back", "Indietro", menu.read.bind(false))
	menu.read(false)


## The rose lies in the header; in landscape, where there is none, in the corner.
func _place_rose() -> void:
	menu.place(header.global_position + Header.HUB if header.visible else Vector2(get_viewport_rect().size.x - 64, 64))


## Writes under the header, or beside the own board, what just happened.
func _say(text: String) -> void:
	status.text = "\n".join(Array(text.split("\n")).map(func(line): return "[color=#%s]%s[/color]" % [Style.RED.to_html(false), line] if line.begins_with("IA:") else line))


## Picks the campaign up from where the save left it.
func _continue() -> void:
	level = campaign.level
	overlay.hide()
	match campaign.stage:
		"pick":
			_show_pick()
		"play":
			_start(campaign.rules(), true, Campaign.LEVELS[level].ai_level)
			_resume(campaign.duel)
		"repair":
			_show_repairs()
		"won":
			_show_victory()


## Asks first: it throws the old campaign away.
func _new_campaign() -> void:
	var items := Campaign.START.map(func(s): return {"ship": s, "text": _card(s), "free": false})
	fleet_screen.open("Nuova campagna", "Ricominci dal livello 1 con queste navi. Quella in corso va persa.\n\n" + _briefing(0), items, 0, 0, "Parti", true)
	if await fleet_screen.closed != null:
		campaign.restart()
	_continue()


## More ships at home than a battle can hold: choose who flies.
func _show_pick() -> void:
	var items := campaign.ships.map(func(s): return {"ship": s, "text": _card(s), "free": true})
	fleet_screen.open("Chi parte?", "Hai %d navi: in volo ne vanno al massimo %d. Le altre restano al sicuro.\n\n%s" % [items.size(), RULES.MAX_FLYING, _briefing(campaign.level)], items, RULES.MAX_FLYING, 1, "Livello %d" % (campaign.level + 1))
	_then(campaign.pick)


## Who came home, who did not, and what the enemy left behind.
func _show_repairs() -> void:
	var items := campaign.ships.map(func(s): return {"ship": s, "text": _card(s) + "\nTua, ancora in volo", "free": false})
	items += campaign.lost.map(func(s): return {"ship": s, "text": _card(s) + "\nTua, abbattuta: ripara", "free": true})
	items += campaign.spoils.map(func(s): return {"ship": s, "text": _card(s) + "\nNemica: cattura", "free": true})
	var n: int = Campaign.REPAIRS[level]
	var text := "Sono tornate tutte. In premio, una nave nemica entra nella tua flotta: quale?" if level == 0 else "Puoi recuperare %d navi, tue o nemiche. Quelle che lasci qui non tornano." % n
	fleet_screen.open("Livello %d vinto!" % (level + 1), text + "\n\n" + _briefing(level + 1), items, n, 0, "Livello %d" % (level + 2))
	_then(func(picked): campaign.repair(picked.map(func(i): return items[i].ship)))


func _show_victory() -> void:
	var items := campaign.ships.map(func(s): return {"ship": s, "text": _card(s) + "\nTornata a casa", "free": false})
	fleet_screen.open("Hai vinto, bravo!", "Tutti i livelli sono tuoi. Queste navi hanno finito la campagna con te.", items, 0, 0, "Nuova campagna")
	_then(campaign.restart.unbind(1))


## What to do when the screen closes; then the campaign goes on.
func _then(action: Callable) -> void:
	action.call(await fleet_screen.closed)
	_continue()


func _card(ship: Dictionary) -> String:
	var shots: Dictionary = RULES.loadout(ship.length, ship.weapon)
	return "Nave %s da %d\n%s" % [Armory.NAMES[ship.weapon], ship.length, " · ".join(shots.keys().map(func(w): return "%d %s" % [shots[w], "missili" if w == "missile" else Armory.NAMES[w]]))]


func _briefing(i: int) -> String:
	var l: Resource = Campaign.LEVELS[i]
	return "Livello %d, %s: cielo %d per %d, %d navi nemiche.\n%s" % [i + 1, l.title, l.size[0], l.size[1], l.enemy_fleet.size(), l.story]


func _new_game() -> void:
	level = -1
	_start(free.rules, free.vs_ai, free.ai)


## After a win the campaign goes on, after a loss the same level starts again at once, with the same fleet.
func _on_restart() -> void:
	if level < 0:
		_new_game()
	else:
		_continue()


## Throws away the match in progress and starts it again.
func _start_over() -> void:
	if level >= 0 and phase in [Phase.PLACE, Phase.PLAY]:
		campaign.keep({})
	_on_restart()


## Plays a saved match again up to where it was, telling the AI what it had seen.
func _resume(d: Dictionary) -> void:
	if d.get("format") != Match.FORMAT or Match.from_dict(d).to_dict().rules != m.to_dict().rules:
		return  # none, or saved before the level changed: it starts over
	m = Match.new(m.rules, int(d.seed))
	for c in d.commands:
		var e := m.apply(c)
		if e.get("side") == 1:
			players[1].ai.observe(e)
		else:
			players[1].ai.overhear(e)
	phase = Phase.PLAY
	_say("Partita ripresa: tocca a te.")
	_refresh()
	target_view.settle()
	own_view.settle()
	if m.turn == 1:  # closed while the AI was about to answer
		_after_move("Partita ripresa.")


## Saves the match in progress, after every shot.
func _keep() -> void:
	if level >= 0:
		campaign.keep(m.to_dict())


func _start(rules: Resource, vs_ai: bool, ai: int) -> void:
	m = Match.new(rules, randi())
	_put_away()
	_zoom_away()
	players = [{"name": "Giocatore 1", "ai": null}, {"name": "Giocatore 2", "ai": null}]
	if vs_ai:
		players = [{"name": "Tu", "ai": null}, {"name": "IA", "ai": AI.new(rules.size, m.sides[0].fleet, ai)}]
		m.place_random(1)
	placing = 0
	phase = Phase.PLACE
	_say("")
	overlay.hide()
	_refresh()


# --- Placement ---

func _on_place(cell: PackedInt32Array) -> void:
	if phase != Phase.PLACE or m.fleet_ready(placing):
		return
	if not m.place_ship(placing, cell, PackedInt32Array(ORIENTATIONS[orientation])):
		_say("Non c'entra o tocca un'altra nave.")
		feel.play("no")
		return
	feel.play("miss")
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
		_say("Tocca a te: una casella per il missile, il bordo per il radar.")
		_refresh()


# --- Turns ---

## Back to the plain missile.
func _put_away() -> void:
	hand = ""
	target_view.aim = BoardView.NO_AIM
	target_view.first = BoardView.NO_AIM


## A weapon that needs it goes in hand, or back; the others just say what they do.
func _on_chip(weapon: String) -> void:
	var take: bool = weapon in ["lookout", "rocket", "salvo"] and hand != weapon
	_put_away()
	if take:
		hand = weapon
	else:
		_say(Armory.ABOUT[weapon])
	_refresh()


func _on_target(cell: PackedInt32Array) -> void:
	var at := _v(cell)
	if phase != Phase.PLAY or players[m.turn].ai != null:
		return
	if hand == "rocket" or m.sides[1 - m.turn].board.shots.has(cell):  # it starts from the edge; or already struck
		feel.play("no")
	elif hand == "":
		_human_move({"weapon": "missile", "cell": cell})
	elif hand == "lookout":
		target_view.aim = at
		_refresh()
	elif target_view.first == BoardView.NO_AIM or target_view.first == at:  # the same cell again takes it back
		target_view.first = at if target_view.first == BoardView.NO_AIM else BoardView.NO_AIM
		feel.play("tap")
		_refresh()
	else:
		_human_move({"weapon": "salvo", "cell": PackedInt32Array([target_view.first.x, target_view.first.y]), "other": cell})


func _human_move(move: Dictionary) -> void:
	if phase != Phase.PLAY or players[m.turn].ai != null:
		return
	if m.arsenal(m.turn)[move.weapon] == 0:
		_say("Nessun colpo per l'arma %s: navi abbattute o scariche." % Armory.NAMES[move.weapon])
		feel.play("no")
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
	elif players[1].ai:
		players[1].ai.overhear(e)
	_sound(e)
	var ray := ""
	if e.has("exit"):
		ray = "è rimasto intrappolato tra le navi" if e.echo < 0 else "è tornato in %d passi" % e.echo if e.echo > 0 else "è uscito: segui il segno " + BoardView.ROMAN[(e.n - 1) % BoardView.ROMAN.size()]
	if e.weapon == "radar":
		return "%s: il radar %s." % [who.name, ray]
	if e.weapon == "rocket" and e.result == "miss":
		return "%s: razzo a vuoto, nessuna nave su tutta la linea." % who.name
	var text := _outcome(e)
	if e.has("more"):
		text += ", poi " + _outcome(e.more)
	if e.has("lines") and not e.lines.is_empty():
		text += ". In rosso, la linea dove si nasconde una nave"
	if ray != "":
		text += ". Il raggio " + ray
	return "%s: %s %s." % [who.name, Armory.NAMES[e.weapon], text]


func _outcome(strike: Dictionary) -> String:
	var text: String = {"miss": "a vuoto", "hit": "a segno", "sunk": "a segno, nave abbattuta", "parried": "fermato dalla contraerea"}[strike.result]
	return text + (" (" + Armory.NAMES[strike.lost] + ")" if strike.has("lost") else "")


## The strongest thing that happened in a move is the one to hear, after the shot itself.
func _sound(e: Dictionary) -> void:
	if e.weapon == "radar":
		feel.play("radar")
		return
	feel.play("fire")
	var results := [e.result, e.more.result if e.has("more") else "miss"]
	var loudest: String = ["sunk", "hit", "parried", "miss"].filter(func(r): return results.has(r))[0]
	feel.play(loudest)
	if loudest in ["sunk", "hit"]:
		feel.shake(root, 9.0 if loudest == "sunk" else 4.0)


func _after_move(message: String) -> void:
	if m.is_over():
		_finish(message)
		return
	var next: Dictionary = players[m.turn]
	if next.ai:
		_keep()
		_say(message)
		_refresh()
		var now := m
		await get_tree().create_timer(REPLY).timeout  # your shot first: thinking freezes the picture for a moment
		if m == now:
			await _zoom_in()
		if m == now:
			_after_move(message + "\n" + _fire(next.ai.choose(m.arsenal(m.turn))))
			_zoom_out()
	elif players[1].ai == null:
		_pass_to(next, "tocca a te.", message)
	else:
		_keep()
		_say(message)
		_refresh()


## In portrait the own board is too small to see where the enemy strikes: it grows over the other one, stays
## until the attack has been seen, and goes back.
func _zoom_in() -> void:
	if own_view.box >= target_view.box:
		return
	zoom_view.follow(own_view)
	zoom_tap.show()
	_refresh()
	_place_zoom(0.0)
	zoom_tween = create_tween()
	zoom_tween.tween_method(_place_zoom, 0.0, 1.0, ZOOM_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	await zoom_tween.finished


func _zoom_out() -> void:
	if zoom_tap.visible:
		zoom_tween = create_tween()
		zoom_tween.tween_interval(zoom_view.left_to_watch())
		zoom_tween.tween_method(_place_zoom, 1.0, 0.0, ZOOM_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
		zoom_tween.finished.connect(_zoom_away)


func _zoom_away() -> void:
	var open := zoom_tap.visible
	zoom_tap.hide()
	zoom_view.set_process(false)
	if open:
		if zoom_tween and zoom_tween.is_running():
			zoom_tween.custom_step(60.0)  # to its end, for whoever waits for it
		target_view.modulate.a = 1.0  # after that step, which sets it too
		_refresh()


## 0: over the small own board. 1: over the enemy's, that fades out: the edges of a board are see-through.
func _place_zoom(t: float) -> void:
	var small := own_view.get_global_rect()
	var big := target_view.get_global_rect()
	zoom_view.position = small.position.lerp(big.position, t)
	zoom_view.scale = Vector2.ONE * lerpf(small.size.x / big.size.x, 1.0, t)
	target_view.modulate.a = 1.0 - t


func _finish(message: String) -> void:
	phase = Phase.LAST
	_say(message)
	if level >= 0 and m.winner == 0:  # saved now: the app may close on the last shot
		campaign.win(m.sides[0].board.ships.map(func(s): return s.is_sunk()))
	elif level >= 0:
		campaign.lose()
	print("Match saved: ", ProjectSettings.globalize_path(m.save()))
	_refresh()
	var ended := m
	await get_tree().create_timer(LAST_LOOK).timeout
	if m == ended:  # no new match in the meantime
		phase = Phase.OVER
		_zoom_away()
		feel.play("lose" if players[1].ai and m.winner == 1 else "win")
		_refresh()


func _pass_to(side: Dictionary, what: String, before := "") -> void:
	_say(before)
	overlay.text = "%s\n\n%s, %s\n\nPassa il dispositivo e tocca lo schermo." % [before, side.name, what]
	overlay.show()


# --- View ---

## Portrait screens stack the boards, landscape ones put them side by side.
func _layout() -> void:
	var window := get_window()
	var portrait := window.size.y > window.size.x
	window.content_scale_size = PORTRAIT if portrait else LANDSCAPE
	boards.vertical = portrait
	header.visible = portrait
	boards.add_theme_constant_override("separation", 2 if portrait else 40)
	_refresh()
	_place_rose()


## Playing in portrait, the own board is just for watching: it shrinks to the height left over,
## and the last message, the fleet, the weapons and restart move beside it to leave it as much height as possible.
func _arrange_own() -> void:
	var over := phase == Phase.OVER  # the final verdict takes the place of the own board
	var playing := phase != Phase.PLACE
	var portrait := boards.vertical
	var beside := over or portrait and playing
	var height := int(get_viewport_rect().size.y)
	own_view.box = BOARD if not portrait else clampi(height - PORTRAIT_USED, 132, OWN_MAX) if playing else clampi(height - PLACE_USED, 300, BOARD)
	own_view.visible = not over
	own_box.custom_minimum_size.y = own_view.box if over else 0  # the boards do not jump
	own_box.vertical = not beside
	var wide: int = PORTRAIT.x - own_view.box - 6 if beside and not over else BOARD
	bar.visible = not beside and playing
	restart_button.visible = over
	status.visible = not over
	if portrait and playing != (status.get_parent() == own_side):
		status.reparent(own_side if playing else root)
		(own_side if playing else root).move_child(status, 0 if playing else 2)
	elif not portrait and status.get_parent() != root:
		status.reparent(root)
		root.move_child(status, 2)
	status.custom_minimum_size = Vector2(wide if portrait else BOARD, 24 if portrait and not playing else 40)
	var titled := over or portrait and playing  # a name in fine script; while placing, a story to read
	own_title.add_theme_font_override("font", Style.SCRIPT if titled else Style.PEN)
	own_title.add_theme_font_size_override("font_size", 44 if over else 30 if titled else 20)
	own_title.custom_minimum_size.x = wide
	foot.custom_minimum_size.x = wide
	ammo_label.autowrap_mode = TextServer.AUTOWRAP_WORD if over else TextServer.AUTOWRAP_OFF
	ammo_label.custom_minimum_size.x = wide if over else 0
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if beside != (ammo_label.get_parent() == foot):
		ammo_label.reparent(foot if beside else bar)
		ammo_label.get_parent().move_child(ammo_label, 0)
	target_title.add_theme_font_size_override("font_size", 20)
	var fleet: Array = [] if not playing or over else _fleet(_viewer())
	var crowded := portrait and playing and Armory.NAMES.keys().filter(_carried).size() > 4  # two rows of small chips
	status.add_theme_font_size_override("normal_font_size", 20 if not portrait or not playing else 18 if not crowded and status.get_parsed_text().length() < 100 else 15)
	ammo_label.visible = over or not crowded or own_view.box >= OWN_MAX  # the title warns when they run low
	for chip in chips.values():
		chip.custom_minimum_size = Vector2(mini(50, wide / 4), 46) if crowded else Vector2(76, 84)
		chip.add_theme_font_size_override("font_size", 17 if crowded else 21)
	own_title.visible = not portrait or not playing or over or not crowded and own_view.box >= OWN_MAX
	ledger.visible = portrait and playing and not over and not crowded and height - PORTRAIT_USED >= 222 + Ledger.LINE * fleet.size()  # only where there is room
	ledger.custom_minimum_size.x = wide
	ledger.write(fleet)


## Every ship has missiles and radars; the rest only if a ship was built for it.
func _carried(weapon: String) -> bool:
	return weapon in ["missile", "radar"] or m.sides[_viewer()].weapons.has(weapon)


## The fleet of `side` for the ledger.
func _fleet(side: int) -> Array:
	var ships: Array = m.sides[side].board.ships
	return range(ships.size()).map(func(i):
		var weapon: String = m.sides[side].weapons[i]
		return [Ledger.name_of(ships[i].cells.size(), weapon), str(m.sides[side].ammo[i][weapon]), ships[i].is_sunk()])


## Where we are: the place of this level in the campaign, or a free sky.
func _show_place() -> void:
	var first := 0
	for place in EXPEDITIONS if level >= 0 else []:
		if level < first + place[1]:
			header.show_sky(place[0], level - first + 1, place[1], level)
			return
		first += place[1]
	header.show_sky("Cielo libero", 0, 0, hash(m.to_dict().seed))


## The side whose screen we are showing: always the human against the AI. With two players, at the
## end it is the loser: the winner's fleet is the one still to discover.
func _viewer() -> int:
	if phase == Phase.OVER and players[1].ai == null:
		return 1 - m.winner
	return m.turn if players[1].ai == null else 0


func _refresh() -> void:
	var placing_phase := phase == Phase.PLACE
	place_bar.visible = placing_phase
	chip_row.visible = phase == Phase.PLAY or phase == Phase.LAST
	menu.entries.sound.text = "Suono: no" if feel.muted else "Suono: sì"
	menu.entries.restart.text = "Nuova partita" if level < 0 else "Ricomincia il livello"
	menu.show_entry("campaign", level < 0)
	menu.rose.texture_normal = header.rose
	_show_place()
	_arrange_own()
	target_box.visible = not placing_phase
	if placing_phase:
		var board = m.sides[placing].board
		own_view.weapons = m.sides[placing].weapons
		own_view.setup(board, [], true)
		own_view.tags = _tags(placing)
		own_title.text = "%s: posiziona la flotta" % players[placing].name if level < 0 else "%s: %s" % [m.rules.title.capitalize(), Campaign.LEVELS[level].story]
		var fleet: Array = m.sides[placing].fleet
		var placed: int = board.ships.size()
		rotate_button.text = "Gira"
		ready_button.disabled = placed < fleet.size()
		ammo_label.text = ""
		_say("Nave %s da %d, %s: tocca dove inizia." % [Armory.NAMES[m.sides[placing].weapons[placed]], fleet[placed], ORIENTATION_NAMES[orientation]] if placed < fleet.size() else "Flotta pronta: premi Pronto.")
		own_view.queue_redraw()
		return
	var v := _viewer()
	var me: Dictionary = m.sides[v]
	target_view.weapons = m.sides[1 - v].weapons
	own_view.weapons = m.sides[v].weapons
	target_view.setup(m.sides[1 - v].board, _marks(v), phase == Phase.OVER)
	own_view.setup(me.board, _marks(1 - v), true)
	target_view.parried = m.sides[1 - v].parried
	own_view.parried = m.sides[v].parried
	target_view.lines = _lines(v)
	own_view.lines = _lines(1 - v)
	own_view.tags = _tags(v)
	if zoom_tap.visible:
		zoom_view.weapons = own_view.weapons
		zoom_view.setup(me.board, own_view.rays, true)
		zoom_view.parried = own_view.parried
		zoom_view.lines = own_view.lines
		zoom_view.tags = own_view.tags
	target_view.tags = _tags(1 - v) if phase == Phase.OVER else {}
	var left := m.arsenal(v)
	var theirs := m.strikes(1 - v)
	var mine := m.strikes(v)
	target_title.text = "casella: missile  ·  bordo: radar"
	own_title.text = "La mia flotta" if players[v].name == "Tu" else "Flotta di %s" % players[v].name
	for weapon in chips:
		var chip: Button = chips[weapon]
		chip.visible = _carried(weapon)
		chip.disabled = left[weapon] == 0
		chip.text = str(left[weapon])
		chip.set_pressed_no_signal(weapon == hand or hand == "" and weapon in ["missile", "radar"])
	restart_button.text = _restart_text()
	ammo_label.text = "%s: %d colpi" % [players[1 - v].name, theirs]
	target_title.remove_theme_color_override("font_color")
	if phase == Phase.OVER:
		target_title.text = "Flotta di %s svelata" % players[1 - v].name
		own_title.text = _verdict()
		ammo_label.text = "%s\nColpi rimasti — %s: %d · %s: %d" % [_why(), players[v].name, mine, players[1 - v].name, theirs]
	elif phase == Phase.PLAY and hand == "lookout":
		target_title.text = "Vedetta: tocca la casella dove cade" if target_view.aim == BoardView.NO_AIM else "Vedetta: tocca una freccia, è lì che guarda"
	elif phase == Phase.PLAY and hand == "salvo":
		target_title.text = "Salva: tocca la prima casella" if target_view.first == BoardView.NO_AIM else "Salva: ora la seconda"
	elif phase == Phase.PLAY and hand == "rocket":
		target_title.text = "Razzo: tocca il bordo, colpisce la prima nave sulla linea"
	elif phase == Phase.PLAY and mini(mine, theirs) <= LOW:
		target_title.text = "Missili quasi finiti — %s: %d · %s: %d" % [players[v].name, mine, players[1 - v].name, theirs]
		target_title.add_theme_color_override("font_color", WARNING)
	if zoom_tap.visible:
		target_title.text = "La tua flotta sotto attacco — tocca per saltare"
		target_title.add_theme_color_override("font_color", WARNING)
	target_view.queue_redraw()
	own_view.queue_redraw()


func _restart_text() -> String:
	if level < 0:
		return "Nuova partita"
	return ["Ricomincia", "Avanti", "Riprova"][m.winner + 1]


func _verdict() -> String:
	return "Vince %s" % players[m.winner].name if players[1].ai == null else "Hai vinto!" if m.winner == 0 else "Hai perso"


## Why the match ended, in the loser's name.
func _why() -> String:
	var you: bool = players[1 - m.winner].name == "Tu"
	var who: String = "L'IA" if players[1 - m.winner].ai else players[1 - m.winner].name
	if m.defeat() == "sunk":
		return "La tua flotta è stata abbattuta." if you else "%s ha perso tutta la flotta." % who
	var down := m.wasted(1 - m.winner)
	return ("Hai finito i missili" if you else "%s ha finito i missili" % who) + (": altri %d sono caduti con le navi abbattute." % down if down > 0 else ": senza missili la partita finisce.")


## The speciality of each ship of `side`, and how many shots of it are left.
## Wrecks are left out until the final screen, which shows their weapon alone.
func _tags(side: int) -> Dictionary:
	var out := {}
	var ships: Array = m.sides[side].board.ships
	for i in ships.size():
		if not ships[i].is_sunk():
			out[ships[i]] = [m.sides[side].weapons[i], str(m.sides[side].ammo[i][m.sides[side].weapons[i]])]
		elif phase == Phase.OVER:
			out[ships[i]] = [m.sides[side].weapons[i], ""]
	return out


## Where `side` heard enemy ships that still fly.
func _lines(side: int) -> Array:
	return m.sides[side].lines.filter(func(l): return not m.sides[1 - side].board.ships[l.ship].is_sunk())


## Edge markers for the rays `side` fired: the margin cell where each one entered and left.
func _marks(side: int) -> Array:
	var out := []
	for i in m.sides[side].rays.size():
		out.append(_mark(m.sides[side].rays[i], i + 1))
	return out


func _mark(ray: Dictionary, n: int) -> Dictionary:
	var dir := _v(ray.dir)
	return {"in": _v(ray.start) - (Vector2i.ZERO if ray.dropped else dir), "dir": Vector2(dir), "out": _v(ray.exit) + _v(ray.exit_dir), "away": Vector2(_v(ray.exit_dir)), "n": n, "echo": ray.echo, "path": ray.path, "rocket": ray.has("rocket")}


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
	label.custom_minimum_size.x = BOARD
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	view.size_flags_horizontal = SIZE_SHRINK_CENTER
	box.add_child(label)
	box.add_child(view)
	parent.add_child(box)
	return box


func _v(cell: PackedInt32Array) -> Vector2i:
	return Vector2i(cell[0], cell[1])
