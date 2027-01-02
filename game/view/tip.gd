extends PanelContainer
## A slip of paper that comes up next to what is under the finger and says in a few words what it does. The next touch takes it away.

const Style := preload("res://view/style.gd")
const STAY := 4.0  # seconds

var words := Label.new()
var box := VBoxContainer.new()  # the words, and what somebody adds below them
var left := 0.0
var stays := false  # until somebody takes it away


func _init() -> void:
	words.add_theme_color_override("font_color", Color("2b1a0e"))
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 10
	var skin := StyleBoxFlat.new()  # a scrap torn from a chart
	skin.set_content_margin_all(27)
	skin.content_margin_left = 32
	skin.content_margin_right = 32
	add_theme_stylebox_override("panel", skin)
	material = Style.paper()
	for key in ["torn", "slip"]:
		material.set_shader_parameter(key, true)
	material.set_shader_parameter("rip", 9999.0)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(words)
	add_child(box)
	hide()


## `near`: what it is about, on the screen.
func say(near: Rect2, text: String) -> void:
	words.text = text
	words.custom_minimum_size.x = minf(250.0, Style.PEN.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 6)
	left = STAY
	for key in ["left", "top"]:  # every scrap from another place of the chart
		material.set_shader_parameter(key, -float(hash(text + key) % 300))
	show()
	reset_size()
	await get_tree().process_frame  # the height follows from the width
	reset_size()
	var room := get_viewport_rect().size - size - Vector2.ONE * 8
	var at := Vector2(near.get_center().x - size.x / 2, near.position.y - size.y)
	if at.y < 8:
		at.y = near.end.y
	global_position = at.clamp(Vector2.ONE * 8, room.max(Vector2.ONE * 8))


func _process(delta: float) -> void:
	if stays:
		return
	left -= delta
	if left <= 0.0:
		hide()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not stays:
		hide()
