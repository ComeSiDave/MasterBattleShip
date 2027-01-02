extends ColorRect
## Home, for now: the expeditions on one sheet. The open ones are raised, the others wait. The rose of the menu lies on top.

signal chosen(trip: int)

const Campaign := preload("res://core/campaign.gd")
const Header := preload("res://view/header.gd")
const Haze := preload("res://view/haze.gd")
const Style := preload("res://view/style.gd")
const HOURS := {"alba": "dall'alba", "sera": "alla sera", "notte": "alla notte"}
const COUNT := ["", "Un cielo", "Due cieli", "Tre cieli", "Quattro cieli", "Cinque cieli"]

var text := Label.new()
var cards: Array[Button] = []


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	material = Style.paper()
	var haze := Haze.new()
	haze.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	haze.much = 0.3
	add_child(haze)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 20)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 20)
	add_child(box)
	var title := Label.new()
	title.text = "Spedizioni"
	title.add_theme_font_override("font", Style.SCRIPT)
	title.add_theme_font_size_override("font_size", 46)
	for label in [title, text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(label)
	for i in Campaign.EXPEDITIONS.size():
		var card := Button.new()
		card.custom_minimum_size = Vector2(400, 142)
		card.size_flags_horizontal = SIZE_SHRINK_CENTER
		card.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		card.draw.connect(_draw_card.bind(card, i))
		card.pressed.connect(func(): chosen.emit(i))
		box.add_child(card)
		cards.append(card)
	hide()


## `departures`: the fleet each open expedition leaves with.
func open(p_text: String, departures: Array) -> void:
	text.text = p_text
	for i in cards.size():
		cards[i].disabled = i >= departures.size()
		cards[i].set_meta("ships", departures[i].size() if i < departures.size() else 0)
		cards[i].queue_redraw()
	show()


func _draw_card(card: Button, i: int) -> void:
	var hours: Array = Campaign.EXPEDITIONS[i][1]
	var ink := Color(Style.INK, 0.45 if card.disabled else 1.0)
	var down := Vector2(0.5, 1.0) if card.button_pressed else Vector2.ZERO
	card.draw_texture_rect(Header.CARTOUCHE, Rect2(down + Vector2(8, 15), Vector2(204, 112)), false, Color(1, 1, 1, ink.a))
	_center(card, Style.TYPE, down + Vector2(110, 88), Campaign.EXPEDITIONS[i][0].to_upper(), 21, ink)
	var lines := ["%s," % COUNT[hours.size()], "%s %s" % [HOURS[hours[0]], HOURS[hours[-1]]], "Parti con %d navi" % card.get_meta("ships", 0)]
	if card.disabled:
		lines[2] = "Prima, l'%s" % Campaign.EXPEDITIONS[i - 1][0]
	for k in 3:
		_center(card, Style.PEN, down + Vector2(302, 48 + k * 28), lines[k], 20, Color(Style.WASH, ink.a))


func _center(card: Button, font: Font, at: Vector2, words: String, size: int, color: Color) -> void:
	card.draw_string(font, at - Vector2(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2, 0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
