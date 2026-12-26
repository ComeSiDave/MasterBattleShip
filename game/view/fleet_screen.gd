extends ColorRect
## A full screen of ship cards between the levels: choose the fleet, spend the repairs, see who came home.
## `closed` gives the indexes of the cards picked.

signal closed(picked: Array)

const BoardView := preload("res://view/board_view.gd")
const PICKED := Color("a8301c")

var title := Label.new()
var text := Label.new()
var cards := HFlowContainer.new()
var done := Button.new()
var back := Button.new()  # leaves with no cards
var limit := 0
var exact := false
var done_text := ""


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = BoardView.CREAM
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	title.add_theme_font_size_override("font_size", 30)
	for label in [title, text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(label)
	cards.alignment = FlowContainer.ALIGNMENT_CENTER
	box.add_child(cards)
	done.custom_minimum_size.y = 52
	done.pressed.connect(func(): hide(); closed.emit(_picked()))
	box.add_child(done)
	back.text = "Indietro"
	back.pressed.connect(func(): hide(); closed.emit([]))
	box.add_child(back)
	hide()


## `items`: {ship, text, free: whether it can be picked}. Up to `p_limit` picks, or exactly that many.
func open(p_title: String, p_text: String, items: Array, p_limit: int, p_exact: bool, p_done: String, can_go_back := false) -> void:
	back.visible = can_go_back
	title.text = p_title
	text.text = p_text
	limit = p_limit
	exact = p_exact
	done_text = p_done
	for card in cards.get_children():
		cards.remove_child(card)
		card.queue_free()
	for item in items:
		var card := Button.new()
		card.text = item.text
		card.icon = BoardView.art(item.ship.length, item.ship.weapon)[0]
		card.expand_icon = true
		card.add_theme_constant_override("icon_max_width", 36 * item.ship.length)
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.custom_minimum_size = Vector2(404, 62)
		card.toggle_mode = item.free
		card.mouse_filter = MOUSE_FILTER_STOP if item.free else MOUSE_FILTER_IGNORE
		card.modulate.a = 1.0 if item.free else 0.75
		var style := StyleBoxFlat.new()
		style.bg_color = PICKED
		style.set_corner_radius_all(6)
		style.set_content_margin_all(7)
		for state in ["pressed", "hover_pressed"]:
			card.add_theme_stylebox_override(state, style)
		card.toggled.connect(func(_on): _count())
		cards.add_child(card)
	_count()
	show()


func _picked() -> Array:
	return range(cards.get_child_count()).filter(func(i): return cards.get_child(i).button_pressed)


## Past the limit the other cards wait: untick one to change your mind.
func _count() -> void:
	var n := _picked().size()
	for card in cards.get_children():
		card.disabled = card.toggle_mode and n >= limit and not card.button_pressed
	done.disabled = exact and n < limit
	done.text = done_text if limit == 0 else "%s (%d di %d)" % [done_text, n, limit]
