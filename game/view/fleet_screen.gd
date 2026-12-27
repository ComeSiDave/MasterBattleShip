extends ColorRect
## A full screen of ship cards between the levels: choose the fleet, spend the repairs, see who came home.
## The cards scroll, the buttons below them stay. `closed` gives the indexes of the cards picked.

signal closed(picked: Array)

const BoardView := preload("res://view/board_view.gd")
const Armory := preload("res://view/armory.gd")
const Rules := preload("res://core/match_rules.gd")
const PICKED := Color("a8301c")

var title := Label.new()
var text := Label.new()
var scroll := ScrollContainer.new()
var cards := HFlowContainer.new()
var done := Button.new()
var back := Button.new()  # leaves with no cards
var about := ColorRect.new()  # what a weapon does, over everything
var about_icon := TextureRect.new()
var about_name := Label.new()
var about_text := Label.new()
var items := []
var limit := 0
var exact := false
var done_text := ""


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = BoardView.CREAM
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	title.add_theme_font_size_override("font_size", 30)
	for label in [title, text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(label)
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 10  # a finger that slides scrolls, one that stays picks
	box.add_child(scroll)
	cards.alignment = FlowContainer.ALIGNMENT_CENTER
	cards.size_flags_horizontal = SIZE_EXPAND_FILL
	cards.add_theme_constant_override("v_separation", 8)
	scroll.add_child(cards)
	done.custom_minimum_size.y = 52
	done.pressed.connect(func(): hide(); closed.emit(_picked()))
	box.add_child(done)
	back.text = "Indietro"
	back.pressed.connect(func(): hide(); closed.emit([]))
	box.add_child(back)
	_build_about()
	hide()


func _build_about() -> void:
	about.color = BoardView.CREAM
	about.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	about.hide()
	add_child(about)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 28)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 20)
	about.add_child(box)
	about_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	about_icon.modulate = BoardView.INK
	box.add_child(about_icon)
	about_name.add_theme_font_size_override("font_size", 30)
	about_text.add_theme_font_size_override("font_size", 20)
	for label in [about_name, about_text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(label)
	var close := Button.new()
	close.text = "Ho capito"
	close.custom_minimum_size.y = 52
	close.pressed.connect(about.hide)
	box.add_child(close)


## `items`: {ship, text, free: whether it can be picked}. Up to `p_limit` picks, or exactly that many.
func open(p_title: String, p_text: String, p_items: Array, p_limit: int, p_exact: bool, p_done: String, can_go_back := false) -> void:
	back.visible = can_go_back
	about.hide()
	title.text = p_title
	text.text = p_text
	items = p_items
	limit = p_limit
	exact = p_exact
	done_text = p_done
	for card in cards.get_children():
		cards.remove_child(card)
		card.queue_free()
	for item in items:
		cards.add_child(_card(item))
	scroll.scroll_vertical = 0
	_count()
	show()


func _card(item: Dictionary) -> Button:
	var card := Button.new()
	card.text = item.text
	card.icon = BoardView.art(item.ship.length, item.ship.weapon)[0]
	card.expand_icon = true
	card.add_theme_constant_override("icon_max_width", 30 * item.ship.length)
	card.alignment = HORIZONTAL_ALIGNMENT_LEFT
	card.custom_minimum_size = Vector2(404, 62)
	card.toggle_mode = item.free
	card.mouse_filter = MOUSE_FILTER_PASS if item.free else MOUSE_FILTER_IGNORE  # the drags go on to the scroll
	card.self_modulate.a = 1.0 if item.free else 0.75
	var style := StyleBoxFlat.new()
	style.bg_color = PICKED
	style.set_corner_radius_all(6)
	style.set_content_margin_all(7)
	for state in ["pressed", "hover_pressed"]:
		card.add_theme_stylebox_override(state, style)
	card.toggled.connect(func(_on): _count())
	var symbol := Button.new()
	symbol.icon = Armory.ICONS[item.ship.weapon]
	symbol.expand_icon = true
	symbol.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	symbol.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	symbol.offset_left = -60
	symbol.pressed.connect(_explain.bind(item.ship.weapon))
	card.add_child(symbol)
	return card


func _explain(weapon: String) -> void:
	about_icon.texture = Armory.ICONS[weapon]
	about_name.text = Armory.NAMES[weapon].capitalize()
	about_text.text = Armory.kind(weapon) + ".\n" + Armory.ABOUT[weapon]
	about.show()


func _picked() -> Array:
	return range(cards.get_child_count()).filter(func(i): return cards.get_child(i).button_pressed)


## Past the limit the other cards wait: untick one to change your mind.
func _count() -> void:
	var picked := _picked()
	var n := picked.size()
	for card in cards.get_children():
		card.disabled = card.toggle_mode and n >= limit and not card.button_pressed
	# A fleet that cannot strike has lost before it starts. After a win some ship can: it struck last.
	var harmless := exact and n == limit and not picked.any(func(i): return Rules.STRIKERS.has(items[i].ship.weapon))
	done.disabled = exact and n < limit or harmless
	done.text = "Serve almeno una nave che colpisce" if harmless else done_text if limit == 0 else "%s (%d di %d)" % [done_text, n, limit]
