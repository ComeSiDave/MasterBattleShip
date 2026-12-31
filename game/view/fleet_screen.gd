extends ColorRect
## The ships between the levels, in symbols: choose who flies, spend the repairs, see who came home. The own fleet and the enemy's lie apart.
## The ships scroll, the buttons below them stay. `closed` gives the indexes of the ships picked, or null for the back button.

signal closed(picked)

const BoardView := preload("res://view/board_view.gd")
const Armory := preload("res://view/armory.gd")
const Feel := preload("res://view/feel.gd")
const RULES := preload("res://data/default_rules.tres")  # the shots of every ship
const STATES := {"flying": preload("res://assets/icon_flying.png"), "broken": preload("res://assets/icon_broken.png")}
const Style := preload("res://view/style.gd")
const Tip := preload("res://view/tip.gd")
const TILE := Vector2(134, 152)

var title := Label.new()
var tally := Label.new()
var scroll := ScrollContainer.new()
var fleets := VBoxContainer.new()
var done := Button.new()
var back := Button.new()  # leaves with no ships
var tip := Tip.new()
var tiles: Array[Control] = []  # one for each ship, of all the fleets in a row
var count := Callable()  # how many are picked -> the line below the title
var limit := 0
var least := 0


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	material = Style.paper()
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	title.add_theme_font_override("font", Style.SCRIPT)
	title.add_theme_font_size_override("font_size", 46)
	tally.add_theme_font_size_override("font_size", 22)
	for label in [title, tally]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(label)
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # a bar would take the room of a ship
	scroll.scroll_deadzone = int(Feel.SLIP)
	box.add_child(scroll)
	fleets.size_flags_horizontal = SIZE_EXPAND_FILL
	fleets.add_theme_constant_override("separation", 6)
	scroll.add_child(fleets)
	done.custom_minimum_size.y = 58
	Style.main(done)
	done.pressed.connect(func(): hide(); closed.emit(_picked()))
	box.add_child(done)
	back.text = "Indietro"
	back.custom_minimum_size.y = 50
	back.pressed.connect(func(): hide(); closed.emit(null))
	box.add_child(back)
	add_child(tip)
	hide()


## `p_fleets`: [name, ships] each, a ship being {ship, free: whether it can be picked, state: one of STATES, or ""}. From `p_least` to `p_limit` picks.
func open(p_title: String, p_count: Callable, p_fleets: Array, p_limit: int, p_least: int, p_done: String, can_go_back := false) -> void:
	back.visible = can_go_back
	title.text = p_title
	count = p_count
	limit = p_limit
	least = p_least
	done.text = p_done
	tiles.clear()
	for old in fleets.get_children():
		fleets.remove_child(old)
		old.queue_free()
	for fleet in p_fleets:
		if fleet[1].is_empty():
			continue
		var named := Label.new()
		named.text = fleet[0]
		named.add_theme_font_override("font", Style.SCRIPT)
		named.add_theme_font_size_override("font_size", 32)
		named.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fleets.add_child(named)
		var row := HFlowContainer.new()
		row.alignment = FlowContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 8)
		row.mouse_filter = MOUSE_FILTER_PASS
		fleets.add_child(row)
		for item in fleet[1]:
			tiles.append(_tile(item))
			row.add_child(tiles[-1])
	scroll.scroll_vertical = 0
	_count()
	show()


## A ship with its size and its state above, and below its weapons, each with its shots.
func _tile(item: Dictionary) -> Control:
	var tile: Control = Button.new() if item.free else Control.new()
	tile.custom_minimum_size = TILE
	tile.mouse_filter = MOUSE_FILTER_PASS  # the drags go on to the scroll
	tile.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tile.draw.connect(_draw_tile.bind(tile, item))
	if item.free:
		tile.toggle_mode = true
		Style.held(tile)
		tile.toggled.connect(func(on):
			var on_weapon := tile.get_children().any(func(symbol): return symbol.get_global_rect().has_point(Feel.touch))
			if Feel.slid() or on_weapon:  # it was scrolling, or asking what a weapon does
				tile.set_pressed_no_signal(not on)
			_count())
	var shots: Dictionary = RULES.loadout(item.ship.length, item.ship.weapon)
	var wide := 40.0
	for i in shots.size():
		var weapon: String = shots.keys()[i]
		var symbol := Button.new()
		symbol.icon = Armory.ICONS[weapon]
		symbol.text = str(shots[weapon])
		symbol.expand_icon = true
		symbol.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		symbol.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		symbol.add_theme_constant_override("h_separation", 0)
		symbol.add_theme_font_override("font", Style.TYPE)
		symbol.add_theme_font_size_override("font_size", 17)
		for state in ["normal", "hover", "pressed", "disabled"]:
			symbol.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		symbol.mouse_filter = MOUSE_FILTER_PASS
		symbol.position = Vector2(TILE.x / 2 + (i - shots.size() / 2.0) * wide, TILE.y - 62)
		symbol.size = Vector2(wide, 56)
		symbol.pressed.connect(func():
			if not Feel.slid():
				tip.say(symbol.get_global_rect(), Armory.ABOUT[weapon]))
		tile.add_child(symbol)
	return tile


func _draw_tile(tile: Control, item: Dictionary) -> void:
	var picked: bool = tile is Button and tile.button_pressed
	var length: int = item.ship.length
	var art: Texture2D = BoardView.art(length, item.ship.weapon)[0]
	var cell := minf(34.0, 116.0 / length)
	var hull := Vector2(length, BoardView.SPRITE) * cell
	var down: bool = item.state == "broken" and not picked
	tile.draw_texture_rect(art, Rect2(Vector2(TILE.x / 2, 62) - hull / 2, hull), false, Color(0.75, 0.66, 0.55, 0.6) if down else Color.WHITE)
	var corner := Vector2(12, 11)  # one cell of the grid, with how many the ship takes
	for i in 2:
		tile.draw_line(corner + Vector2(-2.5, i * 23), corner + Vector2(25.5, i * 23 + 0.6), Color(Style.INK, 0.75), 1.1, true)
		tile.draw_line(corner + Vector2(i * 23, -2.5), corner + Vector2(i * 23 + 0.6, 25.5), Color(Style.INK, 0.75), 1.1, true)
	tile.draw_string(Style.TYPE, corner + Vector2(0, 18), str(length), HORIZONTAL_ALIGNMENT_CENTER, 23, 18, Style.INK)
	if picked:
		var at := Vector2(TILE.x - 24, 23)
		tile.draw_polyline(PackedVector2Array([at + Vector2(-9, 0), at + Vector2(-3, 8), at + Vector2(11, -11)]), Style.CHOSEN, 3.5, true)
	elif item.state != "":
		tile.draw_texture_rect(STATES[item.state], Rect2(TILE.x - 48, 4, 38, 38), false)


func _picked() -> Array:
	return range(tiles.size()).filter(func(i): return tiles[i] is Button and tiles[i].button_pressed)


## Past the limit the other ships wait: untick one to change your mind.
func _count() -> void:
	var n := _picked().size()
	for tile in tiles:
		if tile is Button:
			tile.disabled = n >= limit and not tile.button_pressed
			tile.modulate.a = 0.55 if tile.disabled else 1.0
			tile.queue_redraw()
	done.disabled = n < least
	tally.text = count.call(n)
