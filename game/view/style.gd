extends RefCounted
## The look of a chart drawn by hand, shared by every screen: paper, inks and the three hands that write on it.

const InkBox := preload("res://view/ink_box.gd")
const PEN := preload("res://assets/pen.tres")  # ledgers and notes; thickened, to read it on a phone
const SCRIPT := preload("res://assets/script.tres")  # titles
const TYPE := preload("res://assets/OldStandard-Bold.ttf")  # engraved names and small figures
const INK := Color("33231a")
const RED := Color("8f2a18")
const CREAM := Color("f0e0b8")


static func paper() -> ShaderMaterial:
	var sheet := ShaderMaterial.new()
	sheet.shader = preload("res://view/paper.gdshader")
	sheet.set_shader_parameter("chart", preload("res://assets/parchment.webp"))
	return sheet


static func worn() -> ShaderMaterial:
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://view/ink.gdshader")
	return ink


## Everything is written with the pen; buttons are boxes ruled by hand, red when in hand.
static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = PEN
	t.default_font_size = 20
	t.set_color("font_color", "Label", INK)
	t.set_constant("line_spacing", "Label", 0)
	t.set_color("default_color", "RichTextLabel", INK)
	for type in ["Button", "OptionButton"]:
		t.set_font_size("font_size", type, 19)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			t.set_stylebox(state, type, InkBox.new(RED if "pressed" in state else Color(INK, 0.45 if state == "disabled" else 1.0), "pressed" not in state))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(state, type, INK)
		t.set_color("font_disabled_color", type, Color(INK, 0.45))
	for part in [["slider", Color(INK, 0.45)], ["grabber_area", RED], ["grabber_area_highlight", RED]]:
		var line := StyleBoxLine.new()
		line.color = part[1]
		line.thickness = 2
		line.grow_begin = 0
		line.grow_end = 0
		t.set_stylebox(part[0], "HSlider", line)
	return t
