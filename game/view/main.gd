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
const Engraving := preload("res://view/engraving.gd")
const Header := preload("res://view/header.gd")
const Ledger := preload("res://view/ledger.gd")
const Lesson := preload("res://view/lesson.gd")
const Drill := preload("res://view/drill.gd")
const Harbour := preload("res://view/harbour.gd")
const Menu := preload("res://view/menu.gd")
const Style := preload("res://view/style.gd")
const Tip := preload("res://view/tip.gd")
const TripsScreen := preload("res://view/trips_screen.gd")
const RULES := preload("res://data/default_rules.tres")
const BOARD := 440  # the longest side of a full-size board, frame included: the whole width of a phone
const TURNS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(1, -1)]  # the ways a ship can lie, one tap after the other
const HOLD := 0.4  # seconds a finger stays on a weapon before it tells how to use it
const EDGE := ["radar", "rocket"]  # weapons that start from the edge

const LANDSCAPE := Vector2i(1152, 648)
const PORTRAIT := Vector2i(440, 790)  # one full board across; the height left over goes to the own board
const PORTRAIT_USED := 616  # height of everything but the own board, in portrait
const OWN_MAX := 204  # longest side of the own board: a tap makes it large

const LEAVE := {"resign": "Arrenditi", "restart": "Ricomincia"}  # the two ways out of a match
const WARNING := Style.RED
const LOW := 5  # missiles left when the warning starts
const REPLY := 1.1  # seconds to watch your own shot before the AI answers
const ZOOM_TIME := 0.25  # seconds the own board takes to grow, and to go back
const LAST_LOOK := 2.5  # seconds to watch the last shot before the final screen

enum Phase { PLACE, PLAY, LAST, OVER }  # LAST: the match is over, the last shot is still on show

var campaign := Campaign.new()
var trips := TripsScreen.new()
var level := -1  # campaign level being played, -1 in a free match
var m: Match
var players: Array = []  # {name, ai}: who plays side 0 and side 1
var placing := 0
var phase := Phase.PLACE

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
var restart_button := Button.new()
var note := ""  # what the last thing done by hand came to
var leak := ""  # what it gave away
var last := {}  # what it came to, see Match.play
var sure := ""  # the entry of the menu that has asked once, before throwing the match away
var hand := ""  # the weapon picked from the chips; none: missile on a cell, radar on the edge
var chips := {}  # weapon -> its button, with the shots left
var chip_row := HBoxContainer.new()
var chip_scroll := ScrollContainer.new()  # more than two weapons slide sideways
var holding := ""  # the weapon under the finger
var told := false  # and whether it has already said how it is used
var tip := Tip.new()
var lesson := Lesson.new()
var drilling := false  # the match is the one of the tutorial
var drawn := false  # the drawing of the radar has been shown
var told_steps := []  # of the tutorial, those whose answer has been explained
var harbour: Harbour  # made the first time somebody goes there
var engraving := Engraving.new()
var feel := Feel.new()
var root := VBoxContainer.new()
var paper := ColorRect.new()
var header := Header.new()
var ledger := Ledger.new()
var foot := HFlowContainer.new()
var menu := Menu.new()
var status := RichTextLabel.new()  # two inks: red for what the enemy does
var why := Label.new()  # why the match ended
var boards := BoxContainer.new()
var place_bar: Control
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
	add_child(engraving)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root)
	root.add_theme_constant_override("separation", 3)
	header.item_rect_changed.connect(func():
		paper.material.set_shader_parameter("top", header.global_position.y)
		_place_rose())
	root.add_child(header)

	status.bbcode_enabled = true
	status.fit_content = true
	status.scroll_active = false
	status.mouse_filter = MOUSE_FILTER_IGNORE
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(status)

	place_bar = _row(root)
	_button(place_bar, "Rimescola", func(): m.place_random(placing); _refresh())
	ready_button.text = "Pronto"
	ready_button.pressed.connect(_on_ready)
	place_bar.add_child(ready_button)
	place_bar.add_theme_constant_override("h_separation", 8)
	for b in place_bar.get_children():
		b.custom_minimum_size.y = 54
	Style.main(ready_button)
	ready_button.custom_minimum_size.x = 120

	boards.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(boards)
	root.move_child(place_bar, -1)  # below the board, near the thumb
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
	chip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	chip_row.size_flags_horizontal = SIZE_EXPAND_FILL
	chip_row.add_theme_constant_override("separation", 6)
	chip_row.mouse_filter = MOUSE_FILTER_PASS
	chip_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chip_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	chip_scroll.scroll_deadzone = int(Feel.SLIP)
	chip_scroll.add_child(chip_row)
	own_side.add_child(chip_scroll)
	for weapon in Armory.NAMES:
		var chip := _button(chip_row, "", _on_chip.bind(weapon))
		chip.toggle_mode = true
		chip.icon = Armory.ICONS[weapon]
		chip.expand_icon = true
		chip.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		chip.add_theme_constant_override("h_separation", 0)
		chip.custom_minimum_size = Vector2(78, 88)
		chip.add_theme_font_size_override("font_size", 21)
		chip.mouse_filter = MOUSE_FILTER_PASS  # the drags go on to the scroll
		chip.button_down.connect(_hold.bind(weapon))
		chip.button_up.connect(func(): holding = "")
		chip.add_theme_font_override("font", Style.TYPE)
		Style.held(chip)
		chips[weapon] = chip
	restart_button.pressed.connect(_on_restart)
	restart_button.custom_minimum_size = Vector2(220, 58)
	Style.main(restart_button)
	foot.alignment = FlowContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("h_separation", 10)
	own_side.add_child(foot)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_child(why)
	foot.add_child(restart_button)

	target_view.foe = true
	target_view.cell_pressed.connect(_on_target)
	target_view.edge_pressed.connect(func(start, dir):
		if hand == "" or hand in EDGE:  # half way through another weapon, the edge would be a slip of the finger
			_human_move({"weapon": "radar" if hand == "" else hand, "start": start, "dir": dir})
		else:
			_not_there())
	target_view.arrow_pressed.connect(func(dir):
		_human_move({"weapon": "lookout", "cell": PackedInt32Array([target_view.aim.x, target_view.aim.y]), "dir": dir}))
	own_view.ship_tapped.connect(_turn_ship)
	own_view.ship_dropped.connect(_drop_ship)
	own_view.fits = func(i, by): return _lay(_moved(i, by), false)
	own_view.watched.connect(_zoom_in)
	for view in [target_view, own_view, zoom_view]:
		view.stroked.connect(func(): if hand == "": feel.breeze())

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
	trips.chosen.connect(func(trip): trips.hide(); campaign.set_out(trip); _continue())
	add_child(tip)
	add_child(lesson)
	add_child(trips)  # below the menu: the rose can be touched there too
	_fill_menu()
	add_child(menu)
	overlay.visibility_changed.connect(func(): menu.visible = not overlay.visible)
	add_child(fleet_screen)
	free_screen.chosen.connect(func(rules, vs_ai, ai): free = {"rules": rules, "vs_ai": vs_ai, "ai": ai}; _new_game())
	add_child(free_screen)

	_new_game()  # what lies behind the campaign screens
	if campaign.taught.is_empty() and campaign.level == 0 and campaign.stage == "play" and campaign.duel.is_empty():  # somebody new
		_drill(-1)
	else:
		_continue()
	get_window().size_changed.connect(_layout)
	_layout()


func _fill_menu() -> void:
	var leave := func(action: Callable): return func(): menu.turn(false); action.call()
	menu.add("resume", "Riprendi", menu.turn.bind(false))
	Style.main(menu.entries.resume)
	menu.add("tutorial", "Tutorial", menu.read.bind("tutorial"))
	for chapter in Drill.CHAPTERS:
		menu.add(chapter[0], chapter[0], leave.call(_drill.bind(chapter[1])), "tutorial")
	menu.add("help", "Le regole in breve", menu.read.bind("help"), "tutorial")
	menu.add("sound", "", func(): feel.toggle_sound(); _refresh())
	menu.add("free", "Partita libera", leave.call(free_screen.show))
	menu.add("harbour", "Il porto (bozza)", leave.call(_to_harbour))
	menu.add("campaign", "Torna alla campagna", leave.call(_continue))
	menu.gap()
	menu.add("resign", "", _ask_twice.bind("resign", _resign))
	menu.add("restart", "", _ask_twice.bind("restart", _start_over))
	menu.add("new", "Nuova campagna", leave.call(_new_campaign))
	menu.add("back", "Indietro", menu.read.bind(""), "back")
	menu.opened.connect(func(): sure = ""; _name_entries(); feel.play("tear"))
	menu.read("")


func _to_harbour() -> void:
	if harbour == null:
		harbour = Harbour.new()
		harbour.theme = theme
		add_child(harbour)
	harbour.open()


func _name_entries() -> void:
	menu.entries.sound.text = "Suono: no" if feel.muted else "Suono: sì"
	menu.show_entry("campaign", level < 0)
	for key in LEAVE:  # before the first shot there is nothing to leave; once it is over, the button below goes on
		menu.show_entry(key, phase == Phase.PLAY and not drilling)
		menu.entries[key].text = "Sicuro? Tocca ancora" if sure == key else LEAVE[key] + (" la spedizione" if key == "restart" and level >= 0 else "")
		if sure == key:
			menu.entries[key].add_theme_color_override("font_color", WARNING)
		else:
			menu.entries[key].remove_theme_color_override("font_color")


## The first tap only asks.
func _ask_twice(key: String, action: Callable) -> void:
	if sure != key:
		sure = key
		_name_entries()
		return
	menu.turn(false)
	action.call()


## The match is lost, and shows where the enemy was. Starting over, instead, tells nothing.
func _resign() -> void:
	if phase == Phase.PLAY:
		_put_away()
		_zoom_away()
		m.resign(_viewer())
		_finish("")


## The rose lies in the header; in landscape, where there is none, in the corner.
func _place_rose() -> void:
	menu.place(header.global_position + Header.HUB if header.visible else Vector2(get_viewport_rect().size.x - 64, 64))


## Writes beside the own board what the enemy just did, in red. What the player did goes above the other board, see `note`.
func _say(text: String) -> void:
	if m and phase == Phase.PLAY and players[1].ai and _low(0) != "":
		text += "\n" + _low(0)
	status.text = "\n".join(Array(text.split("\n", false)).map(func(line): return "[color=#%s]%s[/color]" % [Style.RED.to_html(false), line] if line.begins_with("Nemico:") or line.begins_with("Ti ") else line))


## Picks the campaign up from where the save left it.
func _continue() -> void:
	if drilling:  # done, or had enough: it is not offered again by itself
		drilling = false
		lesson.put_away()
		campaign.teach("tutorial")
	level = campaign.level
	overlay.hide()
	match campaign.stage:
		"choose":
			trips.open("Dove si va?", campaign.departures)
			menu.rose.texture_normal = header.rose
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
	fleet_screen.open("Nuova campagna", func(_n): return "La campagna in corso va persa", [["La mia flotta", _shown(Campaign.START, "flying")]], 0, 0, "Riparti", true)
	if await fleet_screen.closed != null:
		campaign.restart()
	_continue()


## More ships at home than a battle can hold: choose who flies.
func _show_pick() -> void:
	var all := campaign.ships.size()
	fleet_screen.open(_where(campaign.level), func(n): return "In volo %d/%d   A terra %d" % [n, RULES.MAX_FLYING, all - n], [["Chi parte?", _shown(campaign.ships, "", true)]], RULES.MAX_FLYING, 1, "Avanti")
	_then(campaign.pick)


## Who came home, who did not, and what the enemy left behind.
func _show_repairs() -> void:
	var home := campaign.ships.size()
	var items := campaign.ships + campaign.lost + campaign.spoils
	var n: int = mini(Campaign.REPAIRS[level], campaign.lost.size() + campaign.spoils.size())
	var numbers := func(picked): return "In volo %d   Abbattute %d   Riparazioni %d" % [home, campaign.lost.size(), n - picked]
	fleet_screen.open(_where(level), numbers, [["La mia flotta", _shown(campaign.ships, "flying") + _shown(campaign.lost, "broken", true)], ["Flotta nemica", _shown(campaign.spoils, "", true)]], n, 0, "Avanti")
	_then(func(picked): campaign.repair(picked.map(func(i): return items[i])))


func _show_victory() -> void:
	fleet_screen.open("Hai vinto!", func(_n): return "In volo %d" % campaign.ships.size(), [["La mia flotta", _shown(campaign.ships, "flying")]], 0, 0, "Avanti")
	_then(campaign.go_home.unbind(1))


func _shown(ships: Array, state: String, free := false) -> Array:
	return ships.map(func(s): return {"ship": s, "state": state, "free": free})


## The place of a level and how far along the expedition it is.
func _where(l: int) -> String:
	var trip := Campaign.trip_of(l)
	return "%s %d/%d" % [Campaign.EXPEDITIONS[trip][0], l - Campaign.first_level(trip) + 1, Campaign.EXPEDITIONS[trip][1].size()]


## What to do when the screen closes; then the campaign goes on.
func _then(action: Callable) -> void:
	action.call(await fleet_screen.closed)
	_continue()


func _new_game() -> void:
	level = -1
	_start(free.rules, free.vs_ai, free.ai)


## After a win the campaign goes on, after a loss the expedition is over: back to where they leave from.
func _on_restart() -> void:
	if drilling:
		_drill_repairs()
	elif level < 0:
		_new_game()
	else:
		_continue()


## Throws away the match in progress and starts again: the whole expedition, or one could play a level until it is won.
func _start_over() -> void:
	if level >= 0 and phase == Phase.PLAY:
		campaign.set_out(Campaign.trip_of(level))
	_on_restart()


## Plays a saved match again up to where it was, telling the AI what it had seen.
func _resume(d: Dictionary) -> void:
	if d.get("format") != Match.FORMAT or Match.from_dict(d).to_dict().rules != m.to_dict().rules:
		return  # none, or saved before the level changed: it starts over
	m = Match.new(m.rules, int(d.seed))
	players[1].ai = AI.new(m.rules.size, m.sides[0].fleet, players[1].ai.level, m.sides[0].board.peaks)  # the mountains are not where they were
	for c in d.commands:
		var e := m.apply(c)
		if e.get("side") == 1:
			players[1].ai.observe(e)
		else:
			players[1].ai.overhear(e)
	phase = Phase.PLAY
	note = "Tocca a te"
	_say("")
	_refresh()
	target_view.settle()
	own_view.settle()
	if m.turn == 1:  # closed while the AI was about to answer
		_after_move("")


## Saves the match in progress, after every shot.
func _keep() -> void:
	if level >= 0:
		campaign.keep(m.to_dict())


func _start(rules: Resource, vs_ai: bool, ai: int) -> void:
	m = Match.new(rules, randi())
	drilling = false
	told_steps = []
	trips.hide()
	_put_away()
	_zoom_away()
	players = [{"name": "Giocatore 1", "ai": null}, {"name": "Giocatore 2", "ai": null}]
	if vs_ai:
		players = [{"name": "Tu", "ai": null}, {"name": "Nemico", "ai": AI.new(rules.size, m.sides[0].fleet, ai, m.sides[0].board.peaks)}]
	m.place_random(1)
	m.place_random(0)  # ready to fly: who wants to can still move everything
	placing = 0
	phase = Phase.PLACE
	note = ""
	leak = ""
	_say("")
	overlay.hide()
	_refresh()
	_teach()


# --- Placement ---

## How the fleet lies: [first cell, step] of each ship, in order.
func _layout_now() -> Array:
	return m.sides[placing].board.ships.map(func(s): return [_v(s.cells[0]), _v(s.cells[1]) - _v(s.cells[0]) if s.cells.size() > 1 else TURNS[0]])


func _moved(i: int, by: Vector2i) -> Array:
	var spots := _layout_now()
	spots[i][0] += by
	return spots


## Tries a layout on a board of its own, and if it holds, and it is `for_good`, on the real one.
func _lay(spots: Array, for_good := true) -> bool:
	var fleet: Array = m.sides[placing].fleet
	var draft := Match.Board.new(m.rules.size)
	draft.peaks = m.sides[placing].board.peaks
	for i in spots.size():
		if not draft.place_ship(_cell(spots[i][0]), _cell(spots[i][1]), fleet[i]):
			return false
	if for_good:
		m.clear_fleet(placing)
		for spot in spots:
			m.place_ship(placing, _cell(spot[0]), _cell(spot[1]))
	return true


func _drop_ship(i: int, by: Vector2i) -> void:
	feel.play("tap" if by == Vector2i.ZERO or _lay(_moved(i, by)) else "no")
	_refresh()


## Turns a ship around its middle to the next way it can lie there; if it is too close to something, it steps aside by a cell.
func _turn_ship(i: int) -> void:
	var spots := _layout_now()
	var half: int = m.sides[placing].fleet[i] / 2
	var now := TURNS.find(spots[i][1])
	var middle: Vector2i = spots[i][0] + spots[i][1] * half
	for aside in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		for k in range(1, TURNS.size()):
			var way := TURNS[(maxi(now, 0) + k) % TURNS.size()]
			spots[i] = [middle + aside - way * half, way]
			if m.sides[placing].fleet[i] > 1 and _lay(spots):
				feel.play("tap")
				_refresh()
				return
	feel.play("no")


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
		note = ""
		_say("")
		_refresh()
		_teach()


# --- Lessons ---

## In the tutorial, the next step. In the campaign only the mountains, when they first appear.
func _teach() -> void:
	lesson.put_away()
	var now := m
	await get_tree().process_frame  # the boards find their place first
	await get_tree().process_frame
	while zoom_tap.visible and m == now:
		await get_tree().process_frame
	if m != now or trips.visible or fleet_screen.visible or phase not in [Phase.PLACE, Phase.PLAY]:
		return
	if drilling:
		_guide()
	elif level >= 0 and phase == Phase.PLAY and m.turn == 0 and not m.sides[1].board.peaks.is_empty() and not campaign.taught.has("mountains"):
		campaign.teach("mountains")
		lesson.explain(target_view.get_global_rect(), "Montagne! Il radar che ci finisce contro non torna più. Lì non ci sono navi e non si tira")


# --- Tutorial ---

## A guided match, from any of its chapters, as often as one likes. It is a free match: the campaign waits where it was.
func _drill(from: int) -> void:
	level = -1
	_start(Drill.rules(), true, 1)
	drilling = true
	drawn = false
	Drill.hide_foes(m)
	if from >= 0:
		Drill.skip_to(m, mini(from, Drill.STEPS.size()))
		phase = Phase.PLAY
		target_view.settle()
		own_view.settle()
	_refresh()
	if from >= Drill.STEPS.size():
		phase = Phase.OVER
		_drill_repairs()


func _step() -> int:
	return m.commands.filter(func(c): return c.type in ["radar", "missile"]).size() / 2


func _guide() -> void:
	var now := m
	if phase == Phase.PLACE:
		var cells: Array = m.sides[0].board.ships[0].cells
		lesson.show_how(own_view.get_global_rect(), "Questa è la tua flotta. Trascina le navi dove vuoi, con un tocco girano. Poi tocca Pronto", own_view.spot(_v(cells[cells.size() / 2])), Vector2(own_view.cell_size * (1.5 if cells[0][0] < m.rules.size[0] / 2 else -1.5), 0))
		return
	if m.turn != 0:
		return
	var i := _step()
	if i == 0 and not drawn:
		drawn = true
		await lesson.show_radar()
	elif i > 0 and not told_steps.has(i) and Drill.ANSWERS[i - 1] != "":
		told_steps.append(i)
		await lesson.explain(own_view.get_global_rect(), Drill.ANSWERS[i - 1])
	if m != now or not drilling or phase != Phase.PLAY:
		return
	var step: Array = Drill.STEPS[i]
	var at := Vector2i(step[1][0], step[1][1])
	if step[0] == "radar":
		at -= Vector2i(step[2][0], step[2][1])
	else:
		lesson.follow(_way(m.sides[0].rays[1 if i < 4 else 0]), true)  # the ray that gave the ship away
	lesson.show_how(target_view.get_global_rect(), step[3], target_view.spot(at))


## Only what the hand shows is played: the lesson would make no sense otherwise.
func _off_the_track(move: Dictionary) -> bool:
	return drilling and move != Drill.move(_step())


## What the move just made came to, told before the enemy answers.
func _explain(e: Dictionary) -> void:
	var i := _step()
	if not drilling or Drill.STEPS[i][4] == "":
		return
	var now := m
	if e.weapon == "radar":
		await get_tree().create_timer(BoardView.ECHO_TIME + 0.3).timeout
		if m != now:
			return
		lesson.follow(_way(m.sides[0].rays[-1]))
	await lesson.explain(target_view.get_global_rect(), Drill.STEPS[i][4])


## After the match: a ship to repair and one to take, with the hand on them.
func _drill_repairs() -> void:
	var lost: Dictionary = Campaign.START[Drill.VICTIM]
	var home := Campaign.START.filter(func(s): return not is_same(s, lost))
	var foes: Array = range(m.sides[1].fleet.size()).map(func(i): return {"length": m.sides[1].fleet[i], "weapon": m.sides[1].weapons[i]})
	var items := home + [lost] + foes
	fleet_screen.open("Dopo la vittoria", func(n): return "In volo %d   Abbattute 1   Riparazioni %d" % [home.size(), 2 - n], [["La mia flotta", _shown(home, "flying") + _shown([lost], "broken", true)], ["Flotta nemica", _shown(foes, "", true)]], 2, 2, "Avanti")
	_guide_repairs(home.size())
	var picked = await fleet_screen.closed
	lesson.put_away()
	if not drilling:
		return
	fleet_screen.open("Pronti a partire", func(_n): return "In volo %d. Il tutorial è finito: lo ritrovi nel menu, sotto la rosa dei venti" % (home.size() + picked.size()), [["La mia flotta", _shown(home + picked.map(func(i): return items[i]), "flying")]], 0, 0, "Alla campagna")
	await fleet_screen.closed
	if drilling:
		_continue()


func _guide_repairs(broken: int) -> void:
	var was := -1
	move_child(lesson, -1)
	while drilling and fleet_screen.visible and fleet_screen.limit > 0:
		var picked: Array = fleet_screen._picked()
		var now := 2 if picked.size() == 2 else 1 if picked.has(broken) else 0
		if now != was:
			was = now
			await get_tree().process_frame
			await get_tree().process_frame
			var on: Control = [fleet_screen.tiles[broken], fleet_screen.tiles[broken + 1], fleet_screen.done][now]
			if now < 2:
				fleet_screen.scroll.ensure_control_visible(on)
			await get_tree().process_frame
			var area := on.get_global_rect()
			lesson.show_how(area, ["Questa è la nave che ti hanno abbattuto. Toccala: la ripari e torna a volare", "Ti resta una riparazione: usala su una nave nemica e diventa tua", "Ogni vittoria ti dà qualche riparazione: scegli tu se riparare o catturare"][now], area.position + area.size * Vector2(0.5, 0.4))
		await get_tree().create_timer(0.1).timeout
	lesson.put_away()
	move_child(lesson, trips.get_index())


## Where a ray ran, from edge to edge, on the screen: only where it starts, turns and ends.
func _way(ray: Dictionary) -> PackedVector2Array:
	var cells: Array = [_v(ray.start) - _v(ray.dir)] + ray.path.map(_v) + [_v(ray.exit) + _v(ray.exit_dir)]
	var out := PackedVector2Array()
	for i in cells.size():
		if i == 0 or i == cells.size() - 1 or cells[i] - cells[i - 1] != cells[i + 1] - cells[i]:
			out.append(target_view.spot(cells[i]))
	for end in [[0, 1], [-1, -2]]:  # free of the marks in the margin
		out[end[0]] = out[end[0]].move_toward(out[end[1]], target_view.cell_size * 0.5)
	return out


# --- Turns ---

## Back to the plain missile.
func _put_away() -> void:
	hand = ""
	target_view.aim = BoardView.NO_AIM
	target_view.first = BoardView.NO_AIM
	target_view.show_where("")


## Kept under the finger, a weapon tells how it is used; a defence, what it does.
func _hold(weapon: String) -> void:
	holding = weapon
	told = false
	await get_tree().create_timer(HOLD).timeout
	if holding == weapon and not told and not Feel.slid():
		told = true
		_tell(weapon)


func _tell(weapon: String) -> void:
	tip.say(chips[weapon].get_global_rect(), Armory.HOW.get(weapon, Armory.ABOUT[weapon]))


## A weapon goes in hand, or back; the defences work by themselves and just say what they do.
func _on_chip(weapon: String) -> void:
	if Feel.slid():  # it was scrolling
		chips[weapon].set_pressed_no_signal(weapon == hand)
		return
	var take := hand != weapon or told
	_put_away()
	if Armory.DEFENCES.has(weapon):
		if not told:
			_tell(weapon)
	elif take:
		hand = weapon
		note = ""
		_point_out()
	_refresh()


func _point_out() -> void:
	target_view.show_where("" if hand == "" else "edges" if hand in EDGE else "cells")


## The weapon in hand does not strike there: the marks beat again where it does.
func _not_there() -> void:
	feel.play("no")
	_point_out()


## With a weapon that starts from the edge, a cell only shows its row and its column; then the last cell of either, or the edge beyond it, fires.
func _cross(at: Vector2i) -> void:
	var c := target_view.cross
	var last := Vector2i(m.rules.size[0] - 1, m.rules.size[1] - 1)
	var way := Vector2i.ZERO
	if c != BoardView.NO_AIM and at != c:
		if at.y == c.y and at.x in [0, last.x]:
			way.x = 1 if at.x == 0 else -1
		elif at.x == c.x and at.y in [0, last.y]:
			way.y = 1 if at.y == 0 else -1
	if way != Vector2i.ZERO:
		_human_move({"weapon": hand, "start": _cell(at), "dir": _cell(way)})
		return
	target_view.cross = at
	feel.play("tap")
	target_view.queue_redraw()


func _on_target(cell: PackedInt32Array) -> void:
	var at := _v(cell)
	if phase != Phase.PLAY or players[m.turn].ai != null:
		return
	if hand in EDGE:
		_cross(at)
	elif m.sides[1 - m.turn].board.shots.has(cell) or m.sides[1 - m.turn].board.peaks.has(cell):
		feel.play("no")
	elif hand in ["", "missile"]:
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
		note = "Colpi finiti"
		feel.play("no")
		_refresh()
		return
	if _off_the_track(move):
		feel.play("no")
		return
	var before := m.commands.size()
	var message := _fire(move)
	if m.commands.size() > before:
		_put_away()
		note = message
		lesson.put_away()
		_after_move(leak if players[1].ai else message)
	else:  # into a mountain
		_not_there()


## Plays a move for the side whose turn it is, tells that side's AI what it saw, and returns the
## line for the status bar: "" when the chart already shows it all.
func _fire(move: Dictionary) -> String:
	var who: Dictionary = players[m.turn]
	var e := m.play(move)
	if e.is_empty():
		return ""
	last = e
	if who.ai:
		who.ai.observe(e)
	elif players[1].ai:
		players[1].ai.overhear(e)
	_sound(e)
	leak = "Ti hanno sentito" if players[1].ai and not who.ai and not e.get("lines", []).is_empty() else ""
	var text := _mine(e) if players[1].ai else "%s: %s" % [who.name, _theirs(e)]
	if who.ai and text != "":
		text = "Nemico: " + text
	if who.ai and not e.get("lines", []).is_empty():
		if not note.ends_with("!"):  # a ship just shot down matters more
			note = "Sentita una nave"
	return text


## What the chart does not show by itself of a shot against the AI, or of the AI.
func _mine(e: Dictionary) -> String:
	var results := [e.result if e.has("result") else ""] + ([e.more.result] if e.has("more") else [])
	if results.has("sunk"):
		return "nave abbattuta" if players[e.side].ai else "Nave abbattuta!"
	if results.has("parried"):
		return "fermato" if players[e.side].ai else "Fermato"
	return "Il raggio non esce" if e.weapon == "radar" and e.echo < 0 and not players[e.side].ai else ""


## The whole of a shot, for the other player who was not looking.
func _theirs(e: Dictionary) -> String:
	if e.weapon == "radar":
		return "radar"
	var results := [e.result] + ([e.more.result] if e.has("more") else [])
	if results.has("sunk"):
		return "nave abbattuta"
	var weapon: String = Armory.NAMES[e.weapon] + " "
	return weapon + ("a segno" if results.has("hit") else "fermato" if results.has("parried") else "a vuoto")


## The strongest thing that happened in a move is the one to hear.
func _sound(e: Dictionary) -> void:
	if e.weapon == "radar":
		feel.play("radar")
		return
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
		await _explain(last)
		await get_tree().create_timer(REPLY).timeout  # your shot first: thinking freezes the picture for a moment
		if m == now and not m.is_over():  # nobody gave up in the meantime
			await _zoom_in()
		if m == now and not m.is_over():
			_after_move(_fire(Drill.answer(m, _step()) if drilling else next.ai.choose(m.arsenal(m.turn))) + ("\n" + message if message != "" else ""))
			_zoom_out()
	elif players[1].ai == null:
		note = ""
		_pass_to(next, "tocca a te.", message)
	else:
		_keep()
		_say(message)
		_refresh()
		_teach()


## In portrait the own board is too small to see where the enemy strikes: it grows over the other one, stays
## until the attack has been seen, and goes back.
func _zoom_in() -> void:
	if own_view.box >= target_view.box or zoom_tap.visible or phase not in [Phase.PLAY, Phase.LAST]:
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
	lesson.put_away()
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
	own_view.box = BOARD if not portrait else clampi(height - PORTRAIT_USED, 132, OWN_MAX) if playing else BOARD
	own_view.visible = not over
	own_view.movable = not playing
	own_box.custom_minimum_size.y = own_view.box if over else 0  # the boards do not jump
	own_box.vertical = not beside
	var wide: int = PORTRAIT.x - own_view.box - 6 if beside and not over else BOARD
	restart_button.visible = over
	status.visible = not over
	if portrait and playing != (status.get_parent() == own_side):
		status.reparent(own_side if playing else root)
		(own_side if playing else root).move_child(status, 0 if playing else 2)
	elif not portrait and status.get_parent() != root:
		status.reparent(root)
		root.move_child(status, 2)
	var titled := over or portrait and playing  # a name in fine script; while placing, a story to read
	own_title.add_theme_font_override("font", Style.SCRIPT if titled else Style.PEN)
	own_title.add_theme_font_size_override("font_size", 44 if over else 30 if titled else 20)
	own_title.custom_minimum_size.x = wide
	foot.custom_minimum_size.x = wide
	why.visible = over
	why.custom_minimum_size.x = wide
	target_title.add_theme_font_size_override("font_size", 20)
	var fleet: Array = [] if not playing or over else _fleet(_viewer())
	status.custom_minimum_size = Vector2(wide if portrait else BOARD, 24 if portrait else 48)
	status.add_theme_font_size_override("normal_font_size", 20 if not portrait or not playing else 19)
	chip_scroll.custom_minimum_size = Vector2(wide, 92)
	for chip in chips.values():  # past three, the next one peeps out: there is more to see
		chip.custom_minimum_size.x = 78 if Armory.NAMES.keys().filter(_carried).size() < 4 else 70
	own_title.visible = not portrait or not playing or over or own_view.box >= OWN_MAX
	ledger.visible = portrait and playing and not over and height - PORTRAIT_USED >= 170 + Ledger.LINE * fleet.size()  # only where there is room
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
	if level >= 0:
		var trip := Campaign.trip_of(level)
		var place: Array = Campaign.EXPEDITIONS[trip]
		var sky := level - Campaign.first_level(trip)
		engraving.show_sky(level)
		header.show_sky(place[0], sky + 1, place[1].size(), level)
		_light(place[1][sky])
		return
	engraving.show_sky(hash(m.rng_seed))
	header.show_sky("Tutorial" if drilling else "Cielo libero", 0, 0, hash(m.rng_seed))
	_light(BoardView.CloudDeck.HOURS.keys()[hash(m.rng_seed) % BoardView.CloudDeck.HOURS.size()])  # another match, another hour


func _light(hour: String) -> void:
	for view in [target_view, own_view, zoom_view]:
		view.light(hour)


## The side whose screen we are showing: always the human against the AI. With two players, at the
## end it is the loser: the winner's fleet is the one still to discover.
func _viewer() -> int:
	if phase == Phase.OVER and players[1].ai == null:
		return 1 - m.winner
	return m.turn if players[1].ai == null else 0


func _refresh() -> void:
	var placing_phase := phase == Phase.PLACE
	place_bar.visible = placing_phase
	chip_scroll.visible = phase == Phase.PLAY or phase == Phase.LAST
	_name_entries()
	menu.rose.texture_normal = header.rose
	_show_place()
	_arrange_own()
	target_box.visible = not placing_phase
	if placing_phase:
		var board = m.sides[placing].board
		own_view.weapons = m.sides[placing].weapons
		own_view.setup(board, [], true)
		own_view.tags = _tags(placing)
		own_view.quiet = false
		own_title.text = ("" if players[1].ai else players[placing].name + ". ") + "Trascina le navi, tocca per girarle"
		_say("")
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
	own_view.tags = {} if boards.vertical and phase != Phase.OVER else _tags(v)  # too small there: they would hide the ships
	target_view.armed = phase == Phase.PLAY
	own_view.quiet = true
	if zoom_tap.visible:
		zoom_view.weapons = own_view.weapons
		zoom_view.setup(me.board, own_view.rays, true)
		zoom_view.parried = own_view.parried
		zoom_view.lines = own_view.lines
		zoom_view.tags = _tags(v)
	target_view.tags = _tags(1 - v) if phase == Phase.OVER else {}
	var left := m.arsenal(v)
	own_title.text = "La mia flotta" if players[v].name == "Tu" else "Flotta di %s" % players[v].name
	for weapon in chips:
		var chip: Button = chips[weapon]
		chip.visible = _carried(weapon)
		chip.disabled = left[weapon] == 0
		chip.text = str(left[weapon])
		chip.set_pressed_no_signal(weapon == hand)
		if weapon == "missile" and left[weapon] <= LOW:
			chip.add_theme_color_override("font_color", WARNING)
		else:
			chip.remove_theme_color_override("font_color")
	restart_button.text = _restart_text()
	target_title.text = _headline(v)
	target_title.remove_theme_color_override("font_color")
	if phase == Phase.OVER:
		own_title.text = _verdict()
		why.text = _why()
	if zoom_tap.visible and m.turn != _viewer():
		target_title.add_theme_color_override("font_color", WARNING)
	target_view.queue_redraw()
	own_view.queue_redraw()


## The line above the enemy's board: what the last shot came to, if the chart does not show it.
func _headline(_v: int) -> String:
	if zoom_tap.visible:
		return "La mia flotta" if m.turn == _viewer() else "Sotto attacco"
	if phase == Phase.OVER:
		return "La flotta nemica" if players[1].ai else "Flotta di %s" % players[1 - _v].name
	return note


## The missiles of the enemy about to run out. Those of the player turn red on their plate.
func _low(v: int) -> String:
	return "Nemico: %d missili" % m.strikes(1 - v) if phase == Phase.PLAY and m.strikes(1 - v) <= LOW else ""


func _restart_text() -> String:
	if drilling:
		return "Avanti"
	if level < 0:
		return "Nuova partita"
	return "Avanti" if m.winner == 0 else "Alle spedizioni"


func _verdict() -> String:
	return "Vince %s" % players[m.winner].name if players[1].ai == null else "Hai vinto!" if m.winner == 0 else "Hai perso"


## Why the match ended, in the loser's name.
func _why() -> String:
	var you: bool = players[1 - m.winner].name == "Tu"
	var who: String = "Il nemico" if players[1 - m.winner].ai else players[1 - m.winner].name
	if m.defeat() == "resigned":
		return "Hai alzato bandiera bianca." if you else "%s ha alzato bandiera bianca." % who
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


func _cell(at: Vector2i) -> PackedInt32Array:
	return PackedInt32Array([at.x, at.y])
