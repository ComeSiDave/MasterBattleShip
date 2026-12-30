extends Control
## The compass rose is the menu: a tap spins it, and a second chart unrolls below with the entries. Tap the rose or outside to roll it up.

const Style := preload("res://view/style.gd")
const TIME := 0.55  # seconds to unroll
const ROSE := 118.0
const ROLL := 22.0  # height of the part still rolled up
const HELP := "Tocca una casella: parte un missile.\n\nTocca il bordo: parte il radar. Entra, rimbalza sulle navi ed esce. I due segni con lo stesso numero dicono da dove è entrato e da dove è uscito.\n\nSe torna indietro, il numero dice quanti passi ha fatto tra andata e ritorno.\n\nLa X è un colpo a vuoto, il fumo è una nave colpita.\n\nIn rosso, quello che fa il nemico.\n\nTocca un'arma per sapere che cosa fa."

var rose := TextureButton.new()
var sign := Label.new()
var veil := ColorRect.new()
var sheet := ColorRect.new()
var roll := TextureRect.new()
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
	var shade := Gradient.new()
	shade.offsets = PackedFloat32Array([0.0, 0.3, 0.75, 1.0])
	shade.colors = PackedColorArray([Color("8a6438"), Color("ecd6a0"), Color("b98f56"), Color("5a3a1e")])
	roll.texture = GradientTexture2D.new()
	roll.texture.gradient = shade
	roll.texture.fill_to = Vector2(0, 1)
	roll.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	roll.mouse_filter = MOUSE_FILTER_IGNORE
	roll.hide()
	add_child(roll)
	rose.ignore_texture_size = true
	rose.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	rose.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rose.size = Vector2.ONE * ROSE
	rose.pivot_offset = rose.size / 2
	rose.pressed.connect(func(): turn(not open))
	add_child(rose)
	var slip := StyleBoxFlat.new()
	slip.bg_color = Style.CREAM
	slip.border_color = Style.INK
	slip.set_border_width_all(1)
	slip.content_margin_left = 7
	slip.content_margin_right = 7
	sign.add_theme_stylebox_override("normal", slip)
	sign.text = "Menu"
	sign.add_theme_font_size_override("font_size", 17)
	sign.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(sign)


func add(key: String, text: String, on_press: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 56
	b.add_theme_font_size_override("font_size", 23)
	b.pressed.connect(on_press)
	box.add_child(b)
	entries[key] = b


## Where the rose lies on the chart: its middle.
func place(hub: Vector2) -> void:
	rose.position = hub - rose.size / 2
	sign.reset_size()
	sign.position = hub + Vector2(-sign.size.x / 2, ROSE / 2 - 32)
	if open:
		_unroll(1.0)


func turn(on: bool) -> void:
	if on == open:
		return
	open = on
	if on:
		read(false)
	veil.show()
	sheet.show()
	roll.show()
	if tween:
		tween.kill()
	tween = create_tween().set_parallel()
	tween.tween_property(rose, "rotation", TAU if on else 0.0, TIME * 1.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(veil, "modulate:a", 1.0 if on else 0.0, TIME).from(0.0 if on else 1.0)
	tween.tween_method(_unroll, 0.0 if on else 1.0, 1.0 if on else 0.0, TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)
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


func _unroll(t: float) -> void:
	var screen := get_viewport_rect().size
	var wide := minf(screen.x - 28, 640 if help.visible else 420)
	var top := rose.position.y + ROSE + 4
	box.position = Vector2(26, 24)
	box.size = Vector2(wide - 52, 0)
	var full := minf(box.get_combined_minimum_size().y + 52, screen.y - top - ROLL)
	sheet.position = Vector2(clampf(rose.position.x + ROSE / 2 - wide / 2, 14, screen.x - 14 - wide), top)
	sheet.size = Vector2(wide, full * t)
	roll.position = Vector2(sheet.position.x - 5, top + full * t - 2)
	roll.size = Vector2(wide + 10, ROLL)
