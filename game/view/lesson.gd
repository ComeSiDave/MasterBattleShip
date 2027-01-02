extends Control
## The first steps of a campaign, learned by doing: a printer's hand shows the gesture, a slip of paper says it in a few words.
## Only the drawing of the radar stops the game, until a tap. For the rest who already knows plays on, and the lesson goes by. What has been taught is kept with the campaign.

const Tip := preload("res://view/tip.gd")
const Rays := preload("res://view/rays.gd")
const Style := preload("res://view/style.gd")
const HAND := preload("res://assets/hand.png")
const TALL := 104.0  # pixels of the hand
const TIP := Vector2(0.26, 0.02)  # where its finger ends, 0..1 of the picture
const BEAT := 1.5  # seconds from one tap to the next
const TRAIL := 1.8  # seconds to draw the way of a ray
const READ := 9.0  # seconds a slip waits to be read, if nobody touches it away

signal seen  # the drawing of the radar

var tip := Tip.new()
var sheet := Tip.new()  # the drawing of the radar
var trail := PackedVector2Array()  # the way of the last ray, on the screen
var ran := 0.0  # seconds since it started
var at := Vector2.INF  # where the hand points, on the screen
var along := Vector2.ZERO  # and how far it drags
var clock := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(tip)
	sheet.stays = true
	var skin := StyleBoxFlat.new()  # a piece of the chart, torn like the menu: a plate is not that tall
	skin.set_content_margin_all(34)
	sheet.add_theme_stylebox_override("panel", skin)
	sheet.material = Style.paper()
	sheet.material.set_shader_parameter("torn", true)
	sheet.material.set_shader_parameter("rip", 9999.0)
	sheet.box.add_theme_constant_override("separation", 10)
	sheet.box.add_child(Rays.new())
	var go := Button.new()
	go.text = "Provo io"
	go.size_flags_horizontal = SIZE_SHRINK_CENTER
	go.pressed.connect(seen.emit)
	sheet.box.add_child(go)
	add_child(sheet)


func _gui_input(event: InputEvent) -> void:  # only while the drawing is up
	if event is InputEventMouseButton and event.pressed:
		seen.emit()


## The drawing of the radar, over everything, until a tap.
func show_radar() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	sheet.say(get_viewport_rect(), "Il radar entra dal bordo e corre dritto finché non urta una nave")
	sheet.box.get_child(1).clock = 0.0
	queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	sheet.global_position = (get_viewport_rect().size - sheet.size) / 2
	await seen
	mouse_filter = MOUSE_FILTER_IGNORE
	sheet.hide()
	queue_redraw()


## The way of a ray over the clouds, drawn as it runs, or whole.
func follow(way: PackedVector2Array, whole := false) -> void:
	trail = way
	ran = INF if whole else 0.0


## `near`: the board it is about; the slip stays just above it. Without `p` there is no hand.
func show_how(near: Rect2, text: String, p := Vector2.INF, drag := Vector2.ZERO) -> void:
	if at != p:
		clock = 0.0
	at = p
	along = drag
	tip.stays = true
	tip.say(near, text)
	queue_redraw()


## Says something and waits until it has been read.
func explain(near: Rect2, text: String) -> void:
	show_how(near, text)
	clock = 0.0
	tip.stays = false
	tip.left = READ
	await tip.hidden


func put_away() -> void:
	at = Vector2.INF
	trail = []
	tip.hide()
	queue_redraw()


func _process(delta: float) -> void:
	clock += delta
	ran += delta
	if at != Vector2.INF or not trail.is_empty():
		queue_redraw()


func _draw() -> void:
	if sheet.visible:
		draw_rect(get_viewport_rect(), Color(Style.INK, 0.5))
	if not trail.is_empty():
		Rays.trail(self, trail, ran / TRAIL, 4.4)
	if at == Vector2.INF:
		return
	var t := fmod(clock, BEAT) / BEAT
	var size := Vector2(TALL * HAND.get_width() / HAND.get_height(), TALL)
	var away := Vector2(10, 20) * (1.0 - smoothstep(0.0, 0.25, t) + smoothstep(0.75, 1.0, t))  # down on the chart, and up again
	var p := at + along * smoothstep(0.3, 0.7, t) + away
	draw_texture_rect(HAND, Rect2(p - size * TIP + away * 0.4 + Vector2(3, 5), size), false, Color(0.05, 0.1, 0.12, 0.28))
	draw_texture_rect(HAND, Rect2(p - size * TIP, size), false)
