extends ColorRect
## A free match: how wide and how tall the sky is, against whom. The fleets grow with the sky.

signal chosen(rules: Resource, vs_ai: bool, ai_level: int)

const Style := preload("res://view/style.gd")
const Rules := preload("res://core/match_rules.gd")

var width := HSlider.new()
var height := HSlider.new()
var about := Label.new()
var names := []
var ai_level := ButtonGroup.new()


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	material = Style.paper()
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 28)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	add_child(box)
	var title := Label.new()
	title.text = "Partita libera"
	title.add_theme_font_override("font", Style.SCRIPT)
	title.add_theme_font_size_override("font_size", 42)
	about.add_theme_font_size_override("font_size", 23)
	for label in [title, about]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(label)
	for slider in [width, height]:
		var name_label := Label.new()
		box.add_child(name_label)
		names.append(name_label)
		slider.min_value = Rules.MIN_SIDE
		slider.max_value = Rules.MAX_SIDE
		slider.value = 8
		slider.custom_minimum_size.y = 40
		slider.value_changed.connect(func(_v): _tell())
		box.add_child(slider)
	var levels := HBoxContainer.new()
	levels.add_theme_constant_override("separation", 8)
	for level in ["Facile", "Medio", "Difficile"]:
		var b := Button.new()
		b.text = level
		b.toggle_mode = true
		b.button_group = ai_level
		b.button_pressed = level == "Difficile"
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 50
		Style.held(b)
		levels.add_child(b)
	box.add_child(levels)
	for vs_ai in [true, false]:
		var start := Button.new()
		start.text = "Gioca contro il nemico" if vs_ai else "Gioca in due"
		start.custom_minimum_size.y = 56
		if vs_ai:
			Style.main(start)
		start.pressed.connect(func(): hide(); chosen.emit(_rules(), vs_ai, ai_level.get_pressed_button().get_index()))
		box.add_child(start)
	var back := Button.new()
	back.text = "Indietro"
	back.custom_minimum_size.y = 50
	back.pressed.connect(hide)
	box.add_child(back)
	_tell()
	hide()


func _rules() -> Resource:
	return Rules.sized(int(width.value), int(height.value))


func _tell() -> void:
	names[0].text = "Larghezza: %d" % width.value
	names[1].text = "Altezza: %d" % height.value
	about.text = "Cielo %d per %d\nNavi per parte: %s caselle" % [width.value, height.value, ", ".join(Array(_rules().fleet).map(func(n): return str(n)))]
