extends PanelContainer
## A slip of paper that comes up next to what is under the finger and says in a few words what it does. The next touch takes it away.

const Style := preload("res://view/style.gd")
const InkBox := preload("res://view/ink_box.gd")
const STAY := 4.0  # seconds
const PAPER := Color("e3cb97")

var words := Label.new()
var box := VBoxContainer.new()  # the words, and what somebody adds below them
var left := 0.0
var stays := false  # until somebody takes it away


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 10
	var plate := InkBox.new(InkBox.RAISED)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		plate.set_content_margin(side, 18)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		plate.set_content_margin(side, 12)
	plate.fill = PAPER
	add_theme_stylebox_override("panel", plate)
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
	show()
	reset_size()
	await get_tree().process_frame  # the height follows from the width
	reset_size()
	var room := get_viewport_rect().size - size - Vector2.ONE * 8
	var at := Vector2(near.get_center().x - size.x / 2, near.position.y - size.y - 10)
	if at.y < 8:
		at.y = near.end.y + 10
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
