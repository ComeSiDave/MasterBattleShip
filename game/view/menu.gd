extends Control
## The compass rose is the menu: after a while without a touch it sways in the wind like a needle. A tap tears the chart open around it, down to the entries. Tap the rose or outside to close it.

const Style := preload("res://view/style.gd")
signal opened

const TIME := 0.9  # seconds to tear the chart open
const ROSE := 100.0
const INK := 0.76  # of the rose, see print.gdshader; under the finger it is darker
const SWING := 5.0  # seconds between one gust on the needle and the next
const IDLE := 5.0  # seconds without a touch before the wind takes it
const REST := 1.0  # seconds it takes to come to rest
const WIND := Vector2(0.64, -0.77)  # as on the clouds, see CloudDeck.WIND
const HELP := "Tocca una casella: parte un missile.\n\nTocca il bordo: parte il radar. Entra, rimbalza sulle navi ed esce. I due segni con lo stesso numero dicono da dove è entrato e da dove è uscito.\n\nSe torna indietro, resta solo una freccia. Una mongolfiera lo butta di lato, a destra o a sinistra a caso.\n\nLe montagne fermano radar e razzi: il radar non torna più. Lì non ci sono navi e non si tira.\n\nLa X è un colpo a vuoto, il fumo è una nave colpita. Una fila tratteggiata: lì una nave si è fatta sentire.\n\nIn rosso, quello che fa il nemico."

var rose := TextureButton.new()
var hub := Vector2.ZERO
var clock := 0.0
var idle := 0.0  # seconds since the last touch
var life := 0.0  # how much the needle moves, 0 to 1
var veil := ColorRect.new()
var sheet := ColorRect.new()
var box := VBoxContainer.new()
var help := Label.new()
var entries := {}  # name -> its button
var pages := {}  # name -> the page it is on, "" the first
var page := ""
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
	sheet.hide()
	add_child(sheet)
	box.add_theme_constant_override("separation", 10)
	sheet.add_child(box)
	help.text = HELP
	help.add_theme_font_size_override("font_size", 19)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD
	help.hide()
	box.add_child(help)
	sheet.material.set_shader_parameter("torn", true)
	rose.material = ShaderMaterial.new()
	rose.material.shader = preload("res://view/print.gdshader")
	rose.ignore_texture_size = true
	rose.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	rose.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rose.size = Vector2.ONE * ROSE
	rose.pivot_offset = rose.size / 2
	rose.button_down.connect(_press)
	rose.button_up.connect(_press)
	rose.pressed.connect(func(): turn(not open))
	add_child(rose)


func add(key: String, text: String, on_press: Callable, on_page := "") -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 54
	b.add_theme_font_size_override("font_size", 23)
	b.pressed.connect(on_press)
	box.add_child(b)
	entries[key] = b
	pages[key] = on_page


## Room between what is used often and what throws something away.
func gap() -> void:
	var room := Control.new()
	room.custom_minimum_size.y = 12
	box.add_child(room)


func _input(_event: InputEvent) -> void:
	idle = 0.0


## Forgotten for a while, the needle is caught by the wind: each gust pushes it the way the clouds go, and it swings back.
func _process(delta: float) -> void:
	if open or tween and tween.is_running():
		return
	idle += delta
	life = move_toward(life, 1.0 if idle > IDLE else 0.0, delta / REST)
	clock = clock + delta if life > 0.0 else 0.0
	var since := fmod(clock, SWING)
	var gust := smoothstep(0.0, 0.5, since) * exp(-0.9 * since)
	var much := smoothstep(0.0, 1.0, life)
	rose.rotation = much * (0.05 * sin(clock * TAU / SWING) + gust * (0.35 + 0.6 * sin(since * 4.5)))  # clockwise first: the wind blows to the right
	rose.position = hub - rose.size / 2 + WIND * much * 5.0 * gust


func _press() -> void:
	rose.material.set_shader_parameter("ink", 1.0 if rose.button_pressed else INK)


## Where the rose lies on the chart: its middle.
func place(p_hub: Vector2) -> void:
	hub = p_hub
	rose.position = hub - rose.size / 2
	if open:
		_tear(1.0)


func turn(on: bool) -> void:
	if on == open:
		return
	if on:
		read("")  # before it counts as open, or it would show at full length for a moment
		opened.emit()
		_tear(0.0)
	open = on
	veil.show()
	sheet.show()
	if tween:
		tween.kill()
	tween = create_tween().set_parallel()
	rose.position = hub - rose.size / 2
	tween.tween_property(rose, "rotation", TAU if on else 0.0, TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)
	tween.tween_property(veil, "modulate:a", 1.0 if on else 0.0, TIME).from(0.0 if on else 1.0)
	tween.tween_method(_tear, 0.0 if on else 1.0, 1.0 if on else 0.0, TIME)
	tween.chain().tween_callback(func():
		clock = 0.0
		life = 0.0
		veil.visible = open
		sheet.visible = open)


func show_entry(key: String, on: bool) -> void:
	if on:
		gone.erase(key)
	else:
		gone[key] = true
	entries[key].visible = _here(key)


func _here(key: String) -> bool:
	return not gone.has(key) and (pages[key] == page or key == "back" and page != "")


## Another page in place of the entries: the rules in short, or the chapters of the tutorial.
func read(p_page: String) -> void:
	page = p_page
	help.visible = page == "help"
	for key in entries:
		entries[key].visible = _here(key)
	if open:
		_tear.call_deferred(1.0)


## The chart gives way around the rose, down to the sheet below.
func _tear(t: float) -> void:
	var screen := get_viewport_rect().size
	var wide := minf(screen.x - 4, 640 if help.visible else 440)
	var top := hub.y - minf(ROSE / 2 + 8.0, hub.y)
	var head := hub.y - top + ROSE / 2 + 16.0  # free of entries: the rose is there
	sheet.position = Vector2(clampf(hub.x - wide / 2, 2, screen.x - 2 - wide), top)
	box.position = Vector2(34, head)
	box.size = Vector2(wide - 68, 0)
	sheet.size = Vector2(wide, minf(box.get_combined_minimum_size().y + head + 36, screen.y - top - 6))
	var from := hub - sheet.position
	var rip := (0.35 * t + 0.65 * t * t * (3.0 - 2.0 * t)) * 1.5 * sheet.size.length()
	for entry: Control in box.get_children():  # each one shows once the tear is past it
		var area := Rect2(box.position + entry.position, entry.size)
		var far := maxf(from.distance_to(area.end), from.distance_to(Vector2(area.position.x, area.end.y)))
		entry.modulate.a = 1.0 if t == 1.0 else smoothstep(far, far + 60.0, rip * 0.75)
	sheet.material.set_shader_parameter("hub", from)
	sheet.material.set_shader_parameter("rip", rip)
	sheet.material.set_shader_parameter("top", from.y - 62.0)
	sheet.material.set_shader_parameter("left", from.x - 366.0)
