extends Control
## The compass rose is the menu: a tap spins it, and a second chart unrolls below with the entries. Tap the rose or outside to roll it up.

const Style := preload("res://view/style.gd")
signal opened

const TIME := 0.9  # seconds to come out of the rose and unroll
const ROSE := 94.0
const DISC := 54.0  # radius of the raised patch it lies on, see design/bozze/targhette.py
const SKIN := preload("res://assets/parchment.webp")
const DISC_RAISED := preload("res://assets/plaque_round_main.png")
const DISC_SUNK := preload("res://assets/plaque_round_sunk.png")
const ROLL := 44.0  # height of the part still rolled up, with its shadow; at first it is thicker
const SWING := 6.0  # seconds between one swing of the needle and the next: it says that the rose is alive
const HELP := "Tocca una casella: parte un missile.\n\nTocca il bordo: parte il radar. Entra, rimbalza sulle navi ed esce. I due segni con lo stesso numero dicono da dove è entrato e da dove è uscito.\n\nSe torna indietro, il numero dice quanti passi ha fatto tra andata e ritorno. Una mongolfiera lo butta di lato, a destra o a sinistra a caso.\n\nLa X è un colpo a vuoto, il fumo è una nave colpita. Una fila tratteggiata: lì una nave si è fatta sentire.\n\nIn rosso, quello che fa il nemico.\n\nQuello che è in rilievo si può toccare."

var disc := Control.new()  # stays still while the rose turns, so that the light does not
var rose := TextureButton.new()
var hub := Vector2.ZERO
var seen := false  # whether it has ever been opened: then the rose needs not call any more
var veil := ColorRect.new()
var sheet := ColorRect.new()
var roll := ColorRect.new()
var box := VBoxContainer.new()
var help := Label.new()
var entries := {}  # name -> its button
var gone := {}  # names of the entries that make no sense now
var open := false
var tween: Tween


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	veil.color = Color(Style.INK, 0.55)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil.gui_input.connect(func(event): if event is InputEventMouseButton and event.pressed: turn(false))
	veil.hide()
	add_child(veil)
	sheet.material = Style.paper()
	sheet.clip_contents = true
	sheet.hide()
	add_child(sheet)
	box.add_theme_constant_override("separation", 10)
	sheet.add_child(box)
	help.text = HELP
	help.autowrap_mode = TextServer.AUTOWRAP_WORD
	help.hide()
	box.add_child(help)
	sheet.material.set_shader_parameter("torn", true)
	roll.material = ShaderMaterial.new()
	roll.material.shader = preload("res://view/roll.gdshader")
	roll.material.set_shader_parameter("chart", preload("res://assets/parchment.webp"))
	roll.mouse_filter = MOUSE_FILTER_IGNORE
	roll.hide()
	add_child(roll)
	disc.mouse_filter = MOUSE_FILTER_IGNORE
	disc.draw.connect(_draw_disc)
	add_child(disc)
	rose.ignore_texture_size = true
	rose.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	rose.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rose.size = Vector2.ONE * ROSE
	rose.pivot_offset = rose.size / 2
	rose.button_down.connect(_press)
	rose.button_up.connect(_press)
	rose.pressed.connect(func(): turn(not open))
	add_child(rose)


func add(key: String, text: String, on_press: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 54
	b.add_theme_font_size_override("font_size", 23)
	b.pressed.connect(on_press)
	box.add_child(b)
	entries[key] = b


## Room between what is used often and what throws something away.
func gap() -> void:
	var room := Control.new()
	room.custom_minimum_size.y = 12
	box.add_child(room)


func _ready() -> void:
	var swing := create_tween().set_loops()
	swing.tween_interval(SWING)
	swing.tween_callback(_swing)


## Like a compass that feels the wind.
func _swing() -> void:
	if seen or tween and tween.is_running():
		return
	tween = create_tween()
	for angle in [0.16, -0.1, 0.05, 0.0]:
		tween.tween_property(rose, "rotation", angle, 0.35).set_trans(Tween.TRANS_SINE)


## Under the finger the patch sinks, and the rose with it.
func _press() -> void:
	rose.position = hub - rose.size / 2 + (Vector2(0.5, 1.5) if rose.button_pressed else Vector2.ZERO)
	disc.queue_redraw()


func _draw_disc() -> void:
	var down := Vector2(0.5, 1.5) if rose.button_pressed else Vector2.ZERO
	var edge := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 72:  # a round of the same skin hides what is below
		edge.append(down + Vector2.from_angle(TAU * i / 72.0) * DISC)
		uvs.append((edge[i] + Vector2(140, 300)) / Vector2(440, 1000))
	disc.draw_polygon(edge, [Color.WHITE], uvs, SKIN)
	var plaque := DISC_SUNK if rose.button_pressed else DISC_RAISED
	var side := plaque.get_size() / Style.InkBox.SCALE
	disc.draw_texture_rect(plaque, Rect2(down - side / 2, side), false, Color(Style.INK, 0.92))


## Where the rose lies on the chart: its middle.
func place(p_hub: Vector2) -> void:
	hub = p_hub
	disc.position = hub
	_press()
	if open:
		_unroll(1.0)


func turn(on: bool) -> void:
	if on == open:
		return
	if on:
		seen = true
		read(false)  # before it counts as open, or it would show at full length for a moment
		opened.emit()
		_unroll(0.0)
	open = on
	veil.show()
	sheet.show()
	roll.show()
	if tween:
		tween.kill()
	tween = create_tween().set_parallel()
	tween.tween_property(rose, "rotation", TAU if on else 0.0, TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)
	tween.tween_property(veil, "modulate:a", 1.0 if on else 0.0, TIME).from(0.0 if on else 1.0)
	tween.tween_method(_unroll, 0.0 if on else 1.0, 1.0 if on else 0.0, TIME).set_trans(Tween.TRANS_SINE)
	tween.chain().tween_callback(func():
		for part in [veil, sheet, roll]:
			part.visible = open)


func show_entry(key: String, on: bool) -> void:
	if on:
		gone.erase(key)
	else:
		gone[key] = true
	entries[key].visible = on and not help.visible


## The rules in short, in place of the entries.
func read(on: bool) -> void:
	help.visible = on
	for key in entries:
		entries[key].visible = (key == "back") == on and not gone.has(key)
	if open:
		_unroll.call_deferred(1.0)


## The chart comes out from under the rose: first as a small roll that slides out and widens, then it comes down.
## Its rays start where the rose is.
func _unroll(t: float) -> void:
	var screen := get_viewport_rect().size
	var wide := minf(screen.x - 28, 640 if help.visible else 420)
	var out := smoothstep(0.0, 0.45, t)
	var fall := smoothstep(0.25, 1.0, t)
	var top := hub.y + lerpf(0.0, -10.0, out)
	var head := DISC + 26.0  # free of entries: the rose lies on it
	var left := clampf(hub.x - wide / 2, 14, screen.x - 14 - wide)
	box.position = Vector2(26, head)
	box.size = Vector2(wide - 52, 0)
	var full := minf(box.get_combined_minimum_size().y + head + 36, screen.y - top - ROLL / 2)
	var now := lerpf(DISC * 1.5, wide, out)
	sheet.position = Vector2(lerpf(hub.x - now / 2, left, out), top)
	sheet.size = Vector2(now, full * fall)
	box.position.x += left - sheet.position.x
	sheet.material.set_shader_parameter("top", hub.y - top - 62.0)
	sheet.material.set_shader_parameter("left", hub.x - sheet.position.x - 366.0)
	var thick := (ROLL + 16.0 * (1.0 - fall)) * lerpf(0.6, 1.0, out)
	roll.position = Vector2(sheet.position.x - 9, top + full * fall - thick / 2)
	roll.size = Vector2(now + 18, thick)
	roll.material.set_shader_parameter("size", roll.size)
	roll.material.set_shader_parameter("turned", full * fall)
