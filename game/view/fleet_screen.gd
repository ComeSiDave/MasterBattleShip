extends ColorRect
## A full screen of ship cards between the levels: choose who flies, spend the repairs, see who came home.
## The cards scroll, the buttons below them stay. `closed` gives the indexes of the cards picked, or null for the back button.

signal closed(picked)

const BoardView := preload("res://view/board_view.gd")
const Armory := preload("res://view/armory.gd")
const Style := preload("res://view/style.gd")
const InkBox := preload("res://view/ink_box.gd")

var title := Label.new()
var text := RichTextLabel.new()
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
var least := 0
var done_text := ""


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	material = Style.paper()
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	title.add_theme_font_override("font", Style.SCRIPT)
	title.add_theme_font_size_override("font_size", 42)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(title)
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.mouse_filter = MOUSE_FILTER_IGNORE
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(text)
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 10  # a finger that slides scrolls, one that stays picks
	box.add_child(scroll)
	cards.alignment = FlowContainer.ALIGNMENT_CENTER
	cards.size_flags_horizontal = SIZE_EXPAND_FILL
	cards.add_theme_constant_override("v_separation", 8)
	scroll.add_child(cards)
	done.custom_minimum_size.y = 58
	Style.main(done)
	done.pressed.connect(func(): hide(); closed.emit(_picked()))
	box.add_child(done)
	back.text = "Indietro"
	back.custom_minimum_size.y = 50
	back.pressed.connect(func(): hide(); closed.emit(null))
	box.add_child(back)
	_build_about()
	hide()


func _build_about() -> void:
	about.material = Style.paper()
	about.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	about.hide()
	add_child(about)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 28)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 20)
	about.add_child(box)
	about_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	about_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	about_icon.custom_minimum_size.y = 260
	box.add_child(about_icon)
	about_name.add_theme_font_override("font", Style.SCRIPT)
	about_name.add_theme_font_size_override("font_size", 42)
	about_text.add_theme_font_size_override("font_size", 23)
	for label in [about_name, about_text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(label)
	var close := Button.new()
	close.text = "Ho capito"
	close.custom_minimum_size.y = 52
	close.pressed.connect(about.hide)
	box.add_child(close)


## `items`: {ship, text, free: whether it can be picked}. From `p_least` to `p_limit` picks.
func open(p_title: String, p_text: String, p_items: Array, p_limit: int, p_least: int, p_done: String, can_go_back := false) -> void:
	back.visible = can_go_back
	about.hide()
	title.text = p_title
	text.text = p_text
	items = p_items
	limit = p_limit
	least = p_least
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
	if item.free:
		Style.held(card)
		card.draw.connect(_tick.bind(card))
	else:  # only to be read
		card.add_theme_stylebox_override("normal", InkBox.new(InkBox.FLAT))
	card.toggled.connect(func(_on): _count())
	var symbol := Button.new()
	symbol.icon = Armory.ICONS[item.ship.weapon]
	symbol.expand_icon = true
	symbol.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	symbol.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	symbol.offset_left = -60
	symbol.offset_top = 5
	symbol.offset_bottom = -5
	symbol.offset_right = -5
	symbol.pressed.connect(_explain.bind(item.ship.weapon))
	card.add_child(symbol)
	return card


## Picked: a tick in ink, next to its weapon.
func _tick(card: Button) -> void:
	if card.button_pressed:
		var at := Vector2(card.size.x - 84, card.size.y / 2)
		card.draw_polyline(PackedVector2Array([at + Vector2(-9, 0), at + Vector2(-3, 8), at + Vector2(11, -11)]), Style.CHOSEN, 3.5, true)


func _explain(weapon: String) -> void:
	about_icon.texture = Armory.PLATES[weapon]
	about_name.text = Armory.NAMES[weapon].capitalize()
	about_text.text = Armory.kind(weapon) + ".\n" + Armory.ABOUT[weapon]
	about.show()


func _picked() -> Array:
	return range(cards.get_child_count()).filter(func(i): return cards.get_child(i).button_pressed)


## Past the limit the other cards wait: untick one to change your mind.
func _count() -> void:
	var n := _picked().size()
	for card in cards.get_children():
		card.disabled = card.toggle_mode and n >= limit and not card.button_pressed
	done.disabled = n < least
	done.text = done_text if limit == 0 else "%s (%d di %d)" % [done_text, n, limit]
