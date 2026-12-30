extends RefCounted
## The look of a chart drawn by hand, shared by every screen: paper, inks and the three hands that write on it.

const InkBox := preload("res://view/ink_box.gd")
const PEN := preload("res://assets/pen.tres")  # ledgers and notes; thickened, to read it on a phone
const SCRIPT := preload("res://assets/script.tres")  # titles
const TYPE := preload("res://assets/OldStandard-Bold.ttf")  # engraved names and small figures
const INK := Color("33231a")
const WASH := Color("5a4330")  # the same ink from the pen: thinner, as light as the engravings
const RED := Color("8f2a18")  # the enemy, and danger: nothing else
const CHOSEN := InkBox.CHOSEN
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


## A button that does something more important than the others around it.
static func main(button: Button) -> void:
	button.add_theme_stylebox_override("normal", InkBox.new(InkBox.MAIN))
	button.add_theme_stylebox_override("hover", InkBox.new(InkBox.MAIN))
	button.add_theme_font_size_override("font_size", 23)


## A button that stays chosen: it does not sink, it comes up in the hand.
static func held(button: Button) -> void:
	for state in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, InkBox.new(InkBox.HELD))


## Everything is written with the pen; what can be touched is an engraved plate, see InkBox.
static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = PEN
	t.default_font_size = 20
	t.set_color("font_color", "Label", WASH)
	t.set_constant("line_spacing", "Label", 0)
	t.set_color("default_color", "RichTextLabel", WASH)
	t.set_font_size("font_size", "Button", 20)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(state, "Button", InkBox.new(InkBox.OFF if state == "disabled" else InkBox.SUNK if "pressed" in state else InkBox.RAISED))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(state, "Button", WASH)
	t.set_color("font_disabled_color", "Button", Color(WASH, 0.6))
	var knob: Image = preload("res://assets/rose_1.png").get_image()
	knob.resize(44, 44, Image.INTERPOLATE_LANCZOS)
	for state in ["grabber", "grabber_highlight"]:
		t.set_icon(state, "HSlider", ImageTexture.create_from_image(knob))
	for part in [["slider", Color(INK, 0.45)], ["grabber_area", INK], ["grabber_area_highlight", INK]]:
		var line := StyleBoxLine.new()
		line.color = part[1]
		line.thickness = 2
		line.grow_begin = 0
		line.grow_end = 0
		t.set_stylebox(part[0], "HSlider", line)
	return t
