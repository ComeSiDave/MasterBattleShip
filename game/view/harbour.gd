extends Control
## The port of the player: a tangle of rafts and ships over the clouds, held together by ropes. Every kind of ship has its own raft;
## the ships hang on to it, or to each other, like balloons on strings. Two fingers move closer, one wanders; a finger on a ship carries it,
## and far enough from its raft the ropes let go. The strip below builds one more of each kind.
## ponytail: a draft to be tried. It starts from its own fleet and forgets what was done; to be tied to the campaign once its rules are decided.

signal closed

const Style := preload("res://view/style.gd")
const CloudDeck := preload("res://view/cloud_deck.gd")
const BoardView := preload("res://view/board_view.gd")
const Haze := preload("res://view/haze.gd")
const PLANKS := preload("res://assets/harbour_planks.webp")  # one per row
const BOARDS := 12
const ROPE := 12  # the rows after the planks
const CORD := 13
const FRAYED := 14
const POST := 15
const ROWS := 17.0
const RAIL := 5.6  # how much higher on the screen the ropes of a bridge are than its planks
const SMOKE := preload("res://assets/smoke.png")
const WORLD := Vector2(1300, 1900)
const PUFF := 100.0  # a cell of the clouds
const CELL := 24.0  # a cell of a ship
const SNAP := 95.0  # how far a rope stretches before it lets go
const NEAR := 95.0  # let go within this from its place, a loose ship ties up again
const CLOSE := 4.5  # the largest zoom
const STRIP := 132.0  # height of the strip below
## [name, look of BoardView.SHIPS, cells]
const KINDS := [["Dirigibili", [5, 0], 5], ["Vascelli", [4, 0], 4], ["Balene", [3, 1], 3], ["Mante", [3, 0], 3], ["Palloni", [2, 0], 2], ["Mongolfiere", [1, 0], 1]]
## Everything that is not a ship: picture, which way it faces and where it gives light, its side, how wide it is for who bumps into it, weight, chimneys in cells from the middle, light it gives.
const PLACES := {
	"station": [preload("res://assets/harbour_station.webp"), preload("res://assets/harbour_station_form.webp"), 180.0, 50.0, 30.0, [Vector2(-1.25, 1.1)], 105.0],
	"yard": [preload("res://assets/harbour_yard.webp"), preload("res://assets/harbour_yard_form.webp"), 180.0, 50.0, 30.0, [Vector2(1.75, 1.0)], 105.0],
	"garden": [preload("res://assets/harbour_garden.webp"), preload("res://assets/harbour_garden_form.webp"), 180.0, 50.0, 30.0, [Vector2(2.0, 0.55)], 105.0],
	"observatory": [preload("res://assets/harbour_observatory.webp"), preload("res://assets/harbour_observatory_form.webp"), 180.0, 50.0, 30.0, [Vector2(-1.2, -1.4)], 105.0],
	"village": [preload("res://assets/harbour_village.webp"), preload("res://assets/harbour_village_form.webp"), 180.0, 50.0, 30.0, [Vector2(-0.45, -1.65), Vector2(0.7, -0.95), Vector2(-1.55, 0.2), Vector2(1.65, -0.65)], 105.0],
	"gasworks": [preload("res://assets/harbour_gasworks.webp"), preload("res://assets/harbour_gasworks_form.webp"), 180.0, 50.0, 30.0, [Vector2(0.65, -1.5), Vector2(1.15, -1.3), Vector2(1.45, 0.1)], 125.0],
	"jetty": [preload("res://assets/harbour_jetty.webp"), preload("res://assets/harbour_jetty_form.webp"), 84.0, 21.0, 8.0, [], 46.0],
	"shop": [preload("res://assets/harbour_shop.webp"), preload("res://assets/harbour_shop_form.webp"), 92.0, 21.0, 8.0, [], 46.0],
	"plot": [preload("res://assets/harbour_plot.webp"), preload("res://assets/harbour_plot_form.webp"), 84.0, 21.0, 8.0, [], 40.0],
	"beacon": [preload("res://assets/harbour_beacon.webp"), preload("res://assets/harbour_beacon_form.webp"), 84.0, 21.0, 8.0, [], 88.0],
	"rim_small": [preload("res://assets/harbour_rim_small.webp"), preload("res://assets/harbour_rim_small_form.webp"), 276.0, 113.0, 60.0, [], 0.0],
	"rim_large": [preload("res://assets/harbour_rim_large.webp"), preload("res://assets/harbour_rim_large_form.webp"), 456.0, 202.0, 90.0, [], 0.0],
}
## Where the planks of each place end, seen from its middle, every 15 degrees: there its bridges start. `_in`: the inner side of a wheel.
const EDGES := {
	"station": [71, 84, 86, 86, 68, 42, 58, 53, 62, 84, 83, 65, 68, 70, 79, 42, 47, 54, 56, 56, 66, 57, 79, 80],
	"yard": [61, 72, 82, 76, 65, 29, 26, 25, 59, 66, 83, 71, 65, 65, 67, 74, 60, 53, 54, 51, 52, 51, 56, 78],
	"garden": [60, 77, 72, 63, 54, 53, 52, 54, 55, 66, 78, 60, 60, 59, 58, 56, 54, 54, 54, 53, 55, 57, 68, 64],
	"observatory": [53, 71, 74, 64, 52, 32, 36, 34, 60, 53, 52, 53, 56, 66, 70, 57, 55, 46, 38, 52, 50, 62, 54, 51],
	"village": [70, 68, 73, 60, 62, 56, 50, 56, 41, 54, 70, 72, 39, 46, 46, 60, 64, 57, 46, 46, 50, 68, 68, 44],
	"gasworks": [50, 62, 72, 72, 44, 42, 36, 35, 47, 70, 67, 65, 46, 46, 53, 58, 58, 54, 47, 64, 63, 41, 60, 53],
	"jetty": [30, 39, 40, 30, 18, 16, 15, 20, 22, 21, 22, 26, 30, 28, 24, 17, 16, 17, 16, 18, 20, 27, 32, 30],
	"shop": [28, 28, 31, 30, 34, 30, 32, 29, 25, 26, 29, 28, 28, 34, 29, 30, 22, 19, 18, 26, 20, 28, 30, 35],
	"beacon": [36, 34, 36, 29, 24, 22, 20, 22, 32, 22, 23, 32, 21, 26, 26, 21, 24, 10, 10, 10, 24, 23, 21, 21],
	"plot": [29, 33, 24, 25, 22, 20, 20, 20, 24, 28, 31, 33, 22, 28, 28, 27, 22, 20, 22, 19, 25, 34, 32, 29],
	"rim_small": [133, 124, 123, 113, 114, 125, 114, 111, 122, 114, 121, 136, 131, 131, 131, 118, 126, 111, 114, 115, 112, 128, 124, 123],
	"rim_small_in": [93, 98, 92, 93, 91, 90, 81, 86, 85, 99, 98, 96, 95, 101, 99, 95, 90, 89, 83, 77, 89, 88, 93, 102],
	"rim_large": [220, 211, 205, 201, 192, 198, 187, 188, 206, 200, 218, 209, 223, 222, 214, 198, 198, 187, 191, 184, 195, 207, 205, 201],
	"rim_large_in": [182, 192, 182, 166, 172, 168, 157, 169, 171, 178, 182, 188, 183, 187, 203, 181, 174, 171, 157, 172, 174, 173, 185, 188],
}
## How the port grows. First a few rafts tied together as it goes, then more; at last the great wheel, short ships inside and long ones outside.
## places: [what, where]; homes: for each of KINDS, the place it hangs on; berths: how many ships a place holds all around (0: as it goes);
## bridges: pairs of places; most: ships; first: how many of each at the start; reach: half the size of what can be seen.
const PORTS := [
	{
		"places": [["station", Vector2(-67, -235)], ["yard", Vector2(130, -115)], ["garden", Vector2(-137, -24)], ["observatory", Vector2(121, 98)], ["village", Vector2(-5, 14)], ["gasworks", Vector2(-74, 202)], ["jetty", Vector2(30, -115)], ["shop", Vector2(42, 180)]],
		"homes": [0, 1, 2, 3, 4, 5], "berths": [0, 0, 0, 0, 0, 0],
		"bridges": [[4, 6], [6, 0], [6, 1], [4, 2], [2, 0], [4, 3], [3, 7], [7, 5], [5, 2]],
		"most": 18, "first": [1, 2, 2, 2, 3, 4], "reach": Vector2(275, 365),
	},
	{
		"places": [["station", Vector2(-75, -262)], ["yard", Vector2(128, -142)], ["garden", Vector2(-152, -62)], ["observatory", Vector2(142, 128)], ["village", Vector2(2, 14)], ["gasworks", Vector2(-72, 226)], ["shop", Vector2(46, -228)], ["jetty", Vector2(-18, -130)], ["plot", Vector2(-82, 84)], ["beacon", Vector2(44, 232)], ["jetty", Vector2(70, 72)], ["shop", Vector2(-162, 150)], ["plot", Vector2(108, -16)], ["beacon", Vector2(-172, -182)], ["jetty", Vector2(150, 250)]],
		"homes": [0, 1, 2, 3, 4, 5], "berths": [0, 0, 0, 0, 0, 0],
		"bridges": [[4, 7], [7, 0], [7, 2], [4, 2], [4, 12], [12, 1], [1, 6], [6, 0], [13, 0], [13, 2], [4, 8], [8, 5], [8, 2], [4, 10], [10, 3], [3, 12], [5, 9], [9, 3], [11, 5], [11, 8], [14, 3], [14, 9], [10, 5]],
		"most": 36, "first": [4, 4, 5, 4, 6, 8], "reach": Vector2(300, 400),
	},
	{
		"places": [["rim_large", Vector2(0, -20)], ["rim_small", Vector2(0, -20)], ["village", Vector2(0, -20)], ["gasworks", Vector2(-120, 440)], ["station", Vector2(-105, -462)], ["garden", Vector2(150, 408)], ["observatory", Vector2(150, -446)], ["yard", Vector2(40, 560)], ["shop", Vector2(20, 344)], ["jetty", Vector2(30, -366)], ["beacon", Vector2(-232, 330)], ["plot", Vector2(30, -540)], ["beacon", Vector2(252, -330)], ["jetty", Vector2(-20, 500)]],
		"homes": [0, 0, 1, 1, 2, 3], "berths": [26, 15, 8, 9],
		"bridges": [[2, 1], [2, 1], [2, 1], [1, 0], [1, 0], [1, 0], [1, 0], [1, 0], [0, 8], [8, 3], [8, 5], [0, 9], [9, 4], [9, 6], [10, 3], [0, 10], [11, 4], [11, 6], [12, 6], [0, 12], [13, 3], [13, 7], [7, 5], [13, 8]],
		"most": 60, "first": [10, 10, 7, 6, 7, 8], "reach": Vector2(330, 620),
	},
]
const FLAGS := [Color("c2492d"), Color("efe0b9"), Color("4a76a8"), Color("d9a33a"), Color("5f8f88")]

## A ship, or a raft: it bumps and it is pulled.
class Floater extends RigidBody2D:
	var home := Vector2.ZERO  # of a raft
	var what := []  # of a raft, one of PLACES
	var name_of := ""  # of a raft
	var skin: CanvasTexture  # of a raft
	var slot := -1  # its berth, if it has one
	var kind := -1  # of a ship, one of KINDS
	var tie: Floater  # what it hangs on: a raft or a ship
	var rope := 0.0  # how long
	var knot := Vector2.ZERO  # where, on the other one
	var friend: Floater  # a line thrown to another ship, just to be seen
	var drift := Vector2.ZERO  # where it pulls
	var salt := 0.0
	var tint := Color.WHITE
	var age := 9.0
	var gone := -1.0  # seconds since it was let go
	var way := Vector2.ZERO  # where it goes then


## Pieces cut from the sheet of the planks, drawn all in one go.
class Batch:
	static var corners := PackedInt32Array()
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var ink := PackedColorArray()

	func clear() -> void:
		points.clear()
		uv.clear()
		ink.clear()

	## From `a` to `b`, `half` wide on each side, out of `row` from `u` to `v`.
	func piece(a: Vector2, b: Vector2, half: float, row: int, lit := 1.0, u := 0.0, v := 1.0) -> void:
		var q := (b - a).normalized().orthogonal() * half
		var c := Color(lit, lit, lit)
		points.append_array([a + q, b + q, b - q, a - q])
		uv.append_array([Vector2(u, row / ROWS), Vector2(v, row / ROWS), Vector2(v, (row + 1) / ROWS), Vector2(u, (row + 1) / ROWS)])
		ink.append_array([c, c, c, c])

	func rope(line: PackedVector2Array, half: float, lit := 1.0) -> void:
		var u := 0.0
		for i in line.size() - 1:
			var long := minf(line[i].distance_to(line[i + 1]) / (half * 8.0), 0.87)
			piece(line[i], line[i + 1], half, ROPE, lit, u, u + long)
			u = fposmod(u + long, 0.125)  # the twist comes again eight times in a row

	func draw(on: Node2D) -> void:
		var n := points.size() / 4 * 6
		if n == 0:
			return
		while corners.size() < n:
			var k := corners.size() / 6 * 4
			corners.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), corners.slice(0, n), points, ink, uv, PackedInt32Array(), PackedFloat32Array(), PLANKS.get_rid())


var world := Node2D.new()
var bodies := Node2D.new()  # what moves and bumps: never scaled, never drawn
var sky := ColorRect.new()
var deck := CloudDeck.new()
var haze := Haze.new()
var shade := Node2D.new()  # every shadow on the clouds
var low := Node2D.new()  # rafts
var over := Node2D.new()  # bridges
var high := Node2D.new()  # ships, smoke, birds
var glow := Node2D.new()
var planks := Batch.new()
var ropes := Batch.new()  # of the bridges, with their posts
var lines := Batch.new()  # of the ships
var landings := []  # of each bridge: where it starts and ends, seen from its two rafts
var fall := Vector2(0.55, 0.7)  # the way of the shadows
var halo := GradientTexture2D.new()
var strip := ColorRect.new()
var tally := Label.new()
var note := Label.new()
var builders: Array[Button] = []
var rafts: Array[Floater] = []
var ships: Array[Floater] = []
var grown := 0  # which of PORTS
var steps: Array[Button] = []
var hour := "sera"
var painted := -1.0  # when the port was last drawn
var left := 0.0  # seconds the note stays
var clock := 0.0
var drawn := 0.0  # when the clouds were last drawn
var zoom := 0.6
var middle := Vector2.ZERO  # of the screen, in the world
var touches := {}
var held: Floater  # the ship under the finger, and where it is held
var grip := Vector2.ZERO
var finger := Vector2.ZERO
var panning := false
var gusts := []
var rng := RandomNumberGenerator.new()


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clip_contents = true
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(deck)
	deck.dress(WORLD / PUFF, 84.0, 9)
	sky.material = _shader("uniform sampler2D sheet : filter_linear; uniform vec3 deep; void fragment(){ vec4 s = texture(sheet, UV); COLOR = vec4(s.rgb + deep * (1.0 - s.a), 1.0); }")
	sky.mouse_filter = MOUSE_FILTER_IGNORE
	sky.material.set_shader_parameter("sheet", deck.get_texture())
	# Shadows are soft, and bend over the clouds they fall on.
	shade.material = _shader("""uniform sampler2D sheet : filter_linear; uniform vec2 from; uniform float zoom; uniform vec2 world; varying vec2 p; varying vec4 ink;
void vertex(){ ink = COLOR; p = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment(){ vec3 s = texture(sheet, (p - from) / zoom / world + 0.5).rgb; float high = dot(s, vec3(0.33)) - 0.62;
 vec2 uv = UV + high * vec2(-0.03, -0.05); vec2 rim = min(UV, 1.0 - UV);
 float soft = (0.6 * textureLod(TEXTURE, uv, 3.0).a + 0.4 * textureLod(TEXTURE, uv, 4.6).a) * smoothstep(0.0, 0.09, rim.x) * smoothstep(0.0, 0.09, rim.y);
 COLOR = vec4(0.04, 0.11, 0.17, ink.a * (ink.r > 0.5 ? textureLod(TEXTURE, UV, 1.5).a : soft)); }""")
	shade.material.set_shader_parameter("sheet", deck.get_texture())
	shade.material.set_shader_parameter("world", WORLD)
	# The rafts take the light of the hour on the side that faces the sun, and light their lamps.
	low.material = _shader("""uniform vec2 sun; uniform float climb; uniform vec3 warm; uniform vec3 cold; uniform float lamps;
void fragment(){ vec4 c = texture(TEXTURE, UV); vec3 f = texture(NORMAL_TEXTURE, UV).rgb; vec2 n = f.rg * 2.0 - 1.0; float up = sqrt(max(0.0, 1.0 - dot(n, n)));
 float lit = clamp(dot(vec3(n, up), normalize(vec3(sun, climb + 0.35))) * 1.25, 0.0, 1.0); vec3 glow = vec3(1.0, 0.62, 0.24) * (f.b * 1.5 + textureLod(NORMAL_TEXTURE, UV, 3.0).b * 1.4 + textureLod(NORMAL_TEXTURE, UV, 4.5).b * 1.3) * lamps;
 COLOR = vec4(c.rgb * mix(cold, warm, lit) + c.rgb * glow * 1.6 + glow * 0.18, c.a); }""")
	sky.size = WORLD
	sky.position = -WORLD / 2
	add_child(bodies)
	add_child(world)
	world.add_child(sky)
	shade.draw.connect(_draw_shade)
	low.draw.connect(_draw_low)
	over.draw.connect(func():
		planks.draw(over)
		ropes.draw(over))
	high.draw.connect(_draw_high)
	glow.draw.connect(_draw_glow)
	glow.material = CanvasItemMaterial.new()
	glow.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for layer in [shade, low, over, high, glow]:
		world.add_child(layer)
	halo.gradient = Gradient.new()
	halo.gradient.colors = [Color.WHITE, Color(1, 1, 1, 0.28), Color(1, 1, 1, 0)]
	halo.gradient.offsets = [0.0, 0.3, 1.0]
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2.ONE * 0.5
	halo.fill_to = Vector2(1.0, 0.5)
	haze.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(haze)
	_dress_strip()
	grow(0)
	hide()


## The port at one of its sizes, with the ships it starts with.
func grow(to: int) -> void:
	grown = to
	held = null
	for body in ships + rafts:
		bodies.remove_child(body)
		body.queue_free()
	ships.clear()
	rafts.clear()
	rng.seed = 7
	for place in PORTS[grown].places:
		var what: Array = PLACES[place[0]]
		var shape := CircleShape2D.new()
		shape.radius = what[3]
		var raft := _body(place[1], what[4], shape)
		raft.angular_damp = 6.0
		raft.home = place[1]
		raft.what = what
		raft.name_of = place[0]
		raft.skin = CanvasTexture.new()
		raft.skin.diffuse_texture = what[0]
		raft.skin.normal_texture = what[1]
		if place[0].begins_with("rim"):  # a ring: what is inside does not feel it
			raft.collision_layer = 4 if place[0] == "rim_large" else 2
			raft.collision_mask = 0
		rafts.append(raft)
	_find_landings()
	for i in KINDS.size():
		for k in PORTS[grown].first[i]:
			_build(i, false)
	for i in steps.size():
		steps[i].set_pressed_no_signal(i == grown)
	zoom = 0.0
	middle = Vector2.ZERO
	if is_inside_tree():
		_look()
	_count()


func _home(ship: Floater) -> Floater:
	return rafts[PORTS[grown].homes[ship.kind]]


func _shader(code: String) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = Shader.new()
	made.shader.code = "shader_type canvas_item; " + code
	return made


func _dress_strip() -> void:
	strip.material = Style.paper()
	strip.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	strip.offset_top = -STRIP
	add_child(strip)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	box.add_theme_constant_override("separation", 4)
	strip.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	tally.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(tally)
	var back := Button.new()
	back.text = "Indietro"
	back.pressed.connect(func(): hide(); closed.emit())
	head.add_child(back)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	box.add_child(row)
	for i in KINDS.size():
		var b := Button.new()
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(62, 66)
		b.icon = BoardView.SHIPS[KINDS[i][1][0]][KINDS[i][1][1]][0]
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_font_override("font", Style.TYPE)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func(): _build(i, true))
		row.add_child(b)
		builders.append(b)
	var sizes := HBoxContainer.new()  # only to try them: later the port grows with the expeditions
	head.add_child(sizes)
	head.move_child(sizes, 1)
	for i in PORTS.size():
		var b := Button.new()
		b.text = ["I", "II", "III"][i]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(44, 44)
		b.add_theme_font_override("font", Style.TYPE)
		b.pressed.connect(grow.bind(i))
		sizes.add_child(b)
		steps.append(b)
	note.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	note.offset_top = 14
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.add_theme_font_size_override("font_size", 22)
	note.add_theme_color_override("font_color", Style.INK)
	note.add_theme_color_override("font_outline_color", Color(Style.CREAM, 0.9))
	note.add_theme_constant_override("outline_size", 8)
	note.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(note)


## Opens on the light of the real hour.
func open() -> void:
	var now: int = Time.get_datetime_dict_from_system().hour
	light("alba" if now in range(5, 9) else "giorno" if now in range(9, 16) else "sera" if now in range(16, 20) else "notte")
	show()
	zoom = 0.0
	middle = Vector2.ZERO
	_look()
	_count()


func light(p_hour: String) -> void:
	hour = p_hour
	deck.light(hour)
	sky.material.set_shader_parameter("deep", CloudDeck.HOURS[hour].deep)
	haze.light(hour)
	var now: Dictionary = CloudDeck.HOURS[hour]
	fall = -now.sun * 0.9
	for key in ["sun", "climb"]:
		low.material.set_shader_parameter(key, now[key])
	low.material.set_shader_parameter("warm", {"alba": Color(1.2, 1.06, 0.92), "giorno": Color(1.16, 1.13, 1.06), "sera": Color(1.28, 1.06, 0.8), "notte": Color(1.12, 1.16, 1.22)}[hour])
	low.material.set_shader_parameter("cold", {"alba": Color(0.66, 0.66, 0.8), "giorno": Color(0.66, 0.74, 0.8), "sera": Color(0.56, 0.54, 0.7), "notte": Color(0.5, 0.56, 0.74)}[hour])
	low.material.set_shader_parameter("lamps", {"alba": 0.25, "giorno": 0.0, "sera": 0.45, "notte": 1.5}[hour])
	for layer in [low, over, high]:
		layer.modulate = {"alba": Color("ffeedd"), "giorno": Color.WHITE, "sera": Color("ffe3bd"), "notte": Color("8593bd")}[hour]


# --- What floats ---

func _body(at: Vector2, heavy: float, shape: Shape2D) -> Floater:
	var body := Floater.new()
	body.position = at
	body.mass = heavy
	body.gravity_scale = 0.0
	body.linear_damp = 1.3
	body.angular_damp = 2.2
	body.can_sleep = false
	var skin := CollisionShape2D.new()
	skin.shape = shape
	body.add_child(skin)
	bodies.add_child(body)
	return body


## One more ship of a kind, tied to its raft or to another ship. `flying`: it comes in from afar.
func _build(kind: int, flying: bool) -> void:
	if ships.size() >= PORTS[grown].most:
		return
	var long: float = KINDS[kind][2] * CELL
	var shape := CapsuleShape2D.new()
	shape.radius = CELL * (0.5 if KINDS[kind][2] != 2 else 0.44)
	shape.height = maxf(long * 0.96, shape.radius * 2)
	var ship := _body(Vector2.ZERO, 1.0 + KINDS[kind][2] * 0.5, shape)
	ship.get_child(0).rotation = PI / 2
	ship.kind = kind
	ship.salt = rng.randf() * 100.0
	ship.tint = Color.from_hsv(rng.randf_range(0.02, 0.14), rng.randf_range(0.0, 0.16), rng.randf_range(0.88, 1.0))
	ship.friend = ships[rng.randi() % ships.size()] if ships.size() > 3 and rng.randf() < 0.6 else null
	var raft := _home(ship)
	var mates := ships.filter(func(s): return s.kind == kind and s.tie == raft)
	var free := _berths(kind)
	if free.is_empty() and PORTS[grown].berths[PORTS[grown].homes[kind]] == 0:  # anywhere, far from the middle of the port
		var out := raft.home.normalized().rotated(rng.randf_range(-1.9, 1.9)) if raft.home.length() > 50 else Vector2.from_angle(rng.randf() * TAU)
		ship.position = raft.position + out * (raft.what[3] + long * 0.5 + rng.randf_range(10, 60))
		ship.drift = out
		_tie(ship, raft if mates.size() < 2 or rng.randf() < 0.5 else mates[rng.randi() % mates.size()])
	elif free.is_empty():
		ship.drift = Vector2.from_angle(rng.randf() * TAU)
		ship.position = raft.position + ship.drift * (raft.what[3] + long)
		_tie(ship, mates[rng.randi() % mates.size()] if not mates.is_empty() else raft)
	else:
		_moor(ship, raft, free[rng.randi() % free.size()])
		ship.position = raft.position + ship.drift * (raft.what[3] + long * 0.5 + 8)
	ship.rotation = ship.drift.angle() + rng.randf_range(-0.3, 0.3)
	if flying:
		ship.age = 0.0
		ship.position = middle + ship.drift * 560.0 / zoom
	ships.append(ship)
	_count()


## The berths still free around the place of a kind. Where a bridge leaves there is none.
func _berths(kind: int) -> Array:
	var port: Dictionary = PORTS[grown]
	var place: int = port.homes[kind]
	var n: int = port.berths[place]
	var raft := rafts[place]
	return range(n).filter(func(i):
		var way := _berth(i, n)
		for bridge in port.bridges:
			if place in bridge:
				var to: Vector2 = rafts[bridge[1] if bridge[0] == place else bridge[0]].home - raft.home
				if to.length() > 60 and absf(way.angle_to(to)) < 1.25 * CELL / raft.what[3]:
					return false
		return not ships.any(func(s): return s.tie == raft and s.slot == i))


func _berth(i: int, n: int) -> Vector2:
	return Vector2.from_angle((i + 0.3 * sin(i * 7.7)) * TAU / n - 1.3)


func _moor(ship: Floater, raft: Floater, slot: int) -> void:
	ship.slot = slot
	ship.tie = raft
	ship.drift = _berth(slot, PORTS[grown].berths[PORTS[grown].homes[ship.kind]])
	ship.knot = ship.drift * raft.what[3] * 0.98
	ship.rope = rng.randf_range(9.0, 20.0)
	ship.collision_mask = 1 | raft.collision_layer


func _tie(ship: Floater, to: Floater) -> void:
	ship.tie = to
	ship.slot = -1
	ship.rope = rng.randf_range(10.0, 42.0) + (16.0 if to in rafts else 0.0)
	ship.knot = Vector2.from_angle(rng.randf_range(-0.5, 0.5) + (ship.position - to.position).angle() - to.rotation) * to.what[3] * 0.8 if to in rafts else Vector2(-KINDS[ship.kind][2] * CELL * 0.2, 0)


func _nose(ship: Floater) -> Vector2:
	return ship.transform * Vector2(-KINDS[ship.kind][2] * CELL * 0.4, 0)


func _knot(ship: Floater) -> Vector2:
	return ship.tie.transform * ship.knot


func _last_of(kind: int) -> bool:
	return ships.filter(func(s): return s.kind == kind and s.tie != null).size() < 2


## The ropes of a ship let go; whatever hung on it goes back to the raft.
func _untie(ship: Floater) -> void:
	for other in ships:
		if other.friend == ship:
			other.friend = null
		if other.tie == ship:
			_tie(other, _home(other))
	ship.tie = null
	ship.slot = -1
	ship.collision_mask = 1


func _count() -> void:
	tally.text = "%d navi su %d" % [ships.size(), PORTS[grown].most]
	for i in builders.size():
		builders[i].text = str(ships.filter(func(s): return s.kind == i).size())
		builders[i].disabled = ships.size() >= PORTS[grown].most


func _physics_process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	for raft in rafts:
		var t: float = clock * 0.16 + raft.get_index() * 1.7
		raft.apply_central_force((raft.home + Vector2(sin(t), cos(t * 0.83)) * 16.0 - raft.position) * raft.mass * 0.9)
		raft.apply_torque((0.07 * sin(t * 1.3) - raft.rotation) * raft.mass * 2000.0)
	for ship in ships:
		var salt: float = ship.salt
		ship.age += delta
		var gust := Vector2(sin(clock * 0.5 + salt), cos(clock * 0.37 + salt * 1.3)) * 9.0 * ship.mass
		ship.apply_central_force(gust)
		var tie = ship.tie
		if tie:
			var nose := _nose(ship)
			var pull := _knot(ship) - nose
			var over := maxf(0.0, pull.length() - ship.rope)
			var force := pull.normalized() * minf(over * 16.0, 900.0) * ship.mass
			ship.apply_force(force, nose - ship.position)
			tie.apply_force(-force * 0.25, _knot(ship) - tie.position)
			ship.apply_force(ship.drift * 15.0 * ship.mass, ship.transform.x * 10.0)  # it pulls away, as a balloon does
			if ship == held and over > SNAP:
				if _last_of(ship.kind):
					_say("L'ultima del suo tipo resta nel porto")
				else:
					_untie(ship)
					_say("Le corde hanno ceduto. Lasciala lontano e se ne va")
			if ship != held and over > 30.0:  # caught behind something: the rope is paid out
				ship.rope += 12.0 * delta
		if ship == held:
			var at := ship.transform * grip
			ship.apply_force(((finger - at) * 60.0 - ship.linear_velocity * 11.0) * ship.mass, at - ship.position)
	for ship in ships.filter(func(s): return s.gone >= 0.0):
		ship.gone += delta
		ship.apply_central_force(ship.way * 190.0 * ship.mass)
		if ship.gone > 3.0:
			ships.erase(ship)
			ship.queue_free()
			_count()


func _say(text: String) -> void:
	note.text = text
	note.modulate.a = 1.0
	left = 3.5


# --- Fingers ---

func _look() -> void:
	var room := size - Vector2(0, STRIP)
	var reach_out: Vector2 = PORTS[grown].reach
	var least := maxf(room.x / (reach_out.x * 2.1), room.y / (reach_out.y * 2.1))
	zoom = clampf(zoom, maxf(least, maxf(size.x / WORLD.x, size.y / WORLD.y)), CLOSE)
	var reach := (reach_out + Vector2.ONE * 40 - room / zoom / 2).max(Vector2.ZERO)
	middle = middle.clamp(-reach, reach)
	world.scale = Vector2.ONE * zoom
	world.position = room / 2 - middle * zoom


func _to_world(at: Vector2) -> Vector2:
	return (at - world.position) / zoom


func _closer(by: float, at: Vector2) -> void:
	var still := _to_world(at)
	zoom *= by
	_look()
	middle += still - _to_world(at)
	_look()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touches[event.index] = event.position
		else:
			touches.erase(event.index)
		if touches.size() > 1:
			_drop()
			panning = false
	elif event is InputEventScreenDrag and touches.size() > 1:
		var other: Vector2 = touches[touches.keys().filter(func(k): return k != event.index)[0]]
		var was: Vector2 = touches.get(event.index, event.position)
		touches[event.index] = event.position
		_closer(event.position.distance_to(other) / maxf(was.distance_to(other), 1.0), (event.position + other) / 2)
		middle -= (event.position - was) / 2 / zoom
		_look()
	elif event is InputEventMagnifyGesture:
		_closer(event.factor, event.position)
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			_closer(1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / 1.12, event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			finger = _to_world(event.position)
			if event.double_click:
				create_tween().tween_method(func(z): _closer(z / zoom, event.position), zoom, 2.6 if zoom < 1.6 else 0.1 + size.x / (PORTS[grown].reach.x * 2.1), 0.45).set_trans(Tween.TRANS_SINE)
			if event.pressed and touches.size() < 2:
				held = _ship_at(finger)
				panning = held == null
				if held:
					grip = held.transform.affine_inverse() * finger
					held.gone = -1.0
			else:
				_drop()
				panning = false
	elif event is InputEventMouseMotion and touches.size() < 2:
		if held:
			finger = _to_world(event.position)
			if gusts.is_empty() or gusts[0][0].distance_to((finger + WORLD / 2) / PUFF) > 0.25:
				gusts.push_front([(finger + WORLD / 2) / PUFF, clock, event.relative.normalized(), false])
				gusts.resize(mini(gusts.size(), 24))
		elif panning:
			middle -= event.relative / zoom
			_look()


func _drop() -> void:
	if held and held.tie == null:
		var raft := _home(held)
		if held.position.distance_to(raft.position) < raft.what[3] + NEAR:
			var free := _berths(held.kind)
			free.sort_custom(func(a, b): return absf(_berth(a, PORTS[grown].berths[PORTS[grown].homes[held.kind]]).angle_to(held.position - raft.position)) < absf(_berth(b, PORTS[grown].berths[PORTS[grown].homes[held.kind]]).angle_to(held.position - raft.position)))
			if free.is_empty():
				_tie(held, raft)
			else:
				_moor(held, raft, free[0])
			_say("Di nuovo a casa")
		else:
			held.gone = 0.0
			held.way = (held.position - raft.position).normalized()
	held = null


func _ship_at(at: Vector2) -> Floater:
	var best: Floater
	var least := maxf(CELL * 0.55, 15.0 / zoom)
	for ship in ships:
		var p := ship.transform.affine_inverse() * at
		var far := p.distance_to(Vector2(clampf(p.x, -1, 1) if KINDS[ship.kind][2] == 1 else clampf(p.x, -0.5 * (KINDS[ship.kind][2] - 1) * CELL, 0.5 * (KINDS[ship.kind][2] - 1) * CELL), 0))
		if far < least:
			least = far
			best = ship
	return best


# --- What is drawn ---

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	clock += delta
	if left > 0.0:
		left -= delta
		note.modulate.a = clampf(left, 0.0, 1.0)
	if clock - drawn > 1.0 / BoardView.LIVE_FPS:
		drawn = clock
		deck.blow(gusts, PackedVector4Array(), [], clock)
	haze.at = middle * 1.15  # closer than the port, so it slides a little faster
	haze.zoom = zoom
	haze.much = lerpf(0.42, 0.22, smoothstep(1.0, 2.4, zoom))
	shade.material.set_shader_parameter("from", world.global_position)
	shade.material.set_shader_parameter("zoom", zoom)
	if clock - painted > 0.03:  # 30 times a second are enough for what swings; the hand that moves the map does not wait for it
		painted = clock
		planks.clear()
		ropes.clear()
		for i in landings.size():
			_lay_bridge(i)
		for layer in [shade, low, over, high, glow]:
			layer.queue_redraw()


## Whether any of it is on the screen.
func _seen(at: Vector2, wide: float) -> bool:
	return Rect2(-world.position / zoom, size / zoom).grow(wide).has_point(at)


func _shade() -> Color:
	return Color(0.04, 0.11, 0.17, 0.36)


func _picture(on: Node2D, art: Texture2D, at: Transform2D, box: Vector2, tint := Color.WHITE) -> void:
	on.draw_set_transform_matrix(at)
	on.draw_texture_rect(art, Rect2(-box / 2, box), false, tint)
	on.draw_set_transform(Vector2.ZERO)


func _art(ship: Floater) -> Texture2D:
	var look: Array = KINDS[ship.kind][1]
	return BoardView.SHIPS[look[0]][look[1]][0]


func _pose(ship: Floater) -> Transform2D:
	var rise := 1.0 + 0.02 * sin(clock * 0.9 + ship.salt)
	if ship.gone >= 0.0:
		rise *= 1.0 - 0.3 * ship.gone / 3.0
	return Transform2D(ship.rotation, Vector2.ONE * rise, 0.0, ship.position)


func _solid(ship: Floater) -> float:
	return 1.0 - smoothstep(1.2, 3.0, ship.gone) if ship.gone >= 0.0 else smoothstep(0.0, 0.8, ship.age)


func _draw_shade() -> void:
	var dark := Color(_shade(), 0.5)
	for raft in rafts:
		if raft.home == Vector2.ZERO or _seen(raft.position, raft.what[2]):
			_picture(shade, raft.what[0], raft.transform.translated(fall * 30.0), Vector2.ONE * raft.what[2], dark)
	for ship in ships:
		if _seen(ship.position, 110.0):
			_picture(shade, _art(ship), _pose(ship).translated(fall * (30.0 + (22.0 if ship == held else 0.0))), _art(ship).get_size() / 96.0 * CELL, Color(dark, 0.55 * _solid(ship)))
	var inks := planks.ink.duplicate()
	planks.ink.fill(Color(1, 1, 1, 0.32))  # white: so many small pieces of one sheet, not to be blurred
	shade.draw_set_transform(fall * 26.0)
	planks.draw(shade)
	shade.draw_set_transform(Vector2.ZERO)
	planks.ink = inks


func _draw_low() -> void:
	for raft in rafts:
		_picture(low, raft.skin, raft.transform, Vector2.ONE * raft.what[2])


func _edge(raft: Floater, way: Vector2, inner := false) -> Vector2:
	var ring: Array = EDGES[raft.name_of + ("_in" if inner else "")]
	return way * (ring[roundi(fposmod(way.angle(), TAU) / TAU * 24) % 24] + (5.0 if inner else -5.0))


## Where each bridge rests on its two rafts. Inside a wheel the bridges are its spokes.
func _find_landings() -> void:
	landings.clear()
	for i in PORTS[grown].bridges.size():
		var pair: Array = PORTS[grown].bridges[i]
		var a := rafts[pair[0]]
		var b := rafts[pair[1]]
		var from: Vector2
		var to: Vector2
		if a.home == b.home:
			var spoke := Vector2.from_angle(i * 2.25 + 0.4 + (0.9 if a.what[3] > 60 else 0.0))
			from = _edge(a, spoke)
			to = _edge(b, spoke.rotated(0.12 * sin(i * 3.0)), true)
		else:
			var way := (b.home - a.home).normalized()
			from = _edge(a, way.rotated(0.25 * sin(i * 2.3)))
			to = _edge(b, -way.rotated(0.3 * cos(i * 1.7)))
			var gap := (b.home + to - a.home - from).dot(way)
			if gap < 20.0:  # too close: a gangway from deck to deck
				from -= way * (20.0 - gap) / 2
				to += way * (20.0 - gap) / 2
		landings.append([a, b, from, to, (b.home + to).distance_to(a.home + from)])


func _ends(i: int) -> Array:
	return [landings[i][0].transform * landings[i][2], landings[i][1].transform * landings[i][3]]


## Old planks between two ropes, with two more above to hold on to, tied to posts at the ends. Some planks are missing, some are
## broken, one hangs by an end; cords have snapped too. It hangs in the middle and swings: a wave runs along it, and it turns on itself.
func _lay_bridge(salt: int) -> void:
	var ends := _ends(salt)
	var from: Vector2 = ends[0]
	var to: Vector2 = ends[1]
	if not _seen((from + to) / 2, from.distance_to(to) / 2 + 20):
		return
	var rest: float = landings[salt][4]
	var slack := sqrt(maxf(0.0, pow(rest * 1.06, 2) - from.distance_squared_to(to))) * 0.22 * (1 if salt % 2 else -1)
	var across := (to - from).normalized().orthogonal()
	var bend := (from + to) / 2 + across * slack
	var low_by := minf(rest * 0.07, 9.0)
	var free := minf(1.0, rest / 60.0)  # a short one hardly swings
	var near := zoom > 0.9
	var step := 4.1 if near else 6.0  # from afar fewer and wider planks look the same
	var n := maxi(4, int(rest / step))
	var spots := PackedVector2Array()
	for i in n + 1:
		var t := i / float(n)
		var loose := sin(t * PI)  # the middle swings, the ends are tied
		spots.append(from.lerp(bend, t).lerp(bend.lerp(to, t), t) + Vector2(0, low_by * loose) + across * loose * free * (2.6 * sin(clock * 1.5 + salt * 1.9 - t * 4.0) + 1.4 * sin(clock * 2.7 + salt - t * 9.0)))
	var rails := [PackedVector2Array(), PackedVector2Array()]
	var sides := [PackedVector2Array(), PackedVector2Array()]
	for i in n + 1:
		var luck := fposmod(sin(i * 12.9 + salt * 4.1) * 437.5, 1.0)
		var chance := fposmod(luck * 91.7, 1.0)
		var along := (spots[mini(i + 1, n)] - spots[maxi(i - 1, 0)]).normalized()
		var loose := sin(i / float(n) * PI)
		var roll := sin(clock * 1.5 + salt * 1.9 - i * 0.3) * loose * free  # the bridge turns on itself: a side comes up
		var half := 6.6 * (1.0 - 0.1 * absf(roll))
		var q := along.orthogonal()
		for s in 2:
			var out := q * (1 - 2 * s)
			sides[s].append(spots[i] + out * (half - 0.6))
			rails[s].append(spots[i] + out * (half + 2.0) + Vector2(0, -RAIL * (1.0 - 0.28 * loose + 0.2 * roll * (1 - 2 * s))))
			if near and chance > 0.9 - s * 0.06 and i % 2 == s and i > 0 and i < n:  # a piece of rope left hanging
				var knot := spots[i] + out * half
				ropes.piece(knot, knot + Vector2(1.6 * sin(clock * 1.9 + i), 7.0 + 30.0 * (chance - 0.84)), 0.9, FRAYED, 0.85)
		if luck < 0.1 and i > 0 and i < n:
			continue
		var turn := (luck - 0.5) * 0.3 + 0.05 * sin(clock * 2.0 + i)
		var at := spots[i]
		if luck > 0.95 and loose > 0.3:  # it hangs by one end
			at += q * half * 1.2
			turn += 0.9 + 0.25 * sin(clock * 2.2 + i)
		var reach := q.rotated(turn) * half * (0.98 + 0.24 * chance)
		planks.piece(at - reach, at + reach, step * 0.73, int(luck * 977.0) % BOARDS, 0.94 + 0.12 * roll)
	for s in 2:
		if near:
			ropes.rope(sides[s], 0.75, 0.8)
		for i in range(1, n, 2 if near else 3):
			var luck := fposmod(sin(i * 7.3 + salt * 2.9 + s * 1.7) * 291.3, 1.0)
			if luck < 0.12:  # snapped: it dangles from the rope above
				ropes.piece(rails[s][i], rails[s][i] + Vector2(1.2 * sin(clock * 2.3 + i), 5.0), 0.7, FRAYED)
			else:
				ropes.piece(sides[s][i], rails[s][clampi(i + int(luck * 3.0) - 1, 0, n)], 0.65, CORD, 0.9)
		var torn := n if salt % 4 or s == 0 else int(n * 0.62)  # one in four has lost a piece of its rope
		ropes.rope(rails[s].slice(0, torn + 1), 1.25)
		if torn < n:
			ropes.piece(rails[s][torn], rails[s][torn] + Vector2(2.0 * sin(clock * 1.7), 9.0), 1.2, FRAYED)
			ropes.rope(rails[s].slice(mini(torn + 3, n - 1)), 1.25)
		for i in [0, n]:
			var foot: Vector2 = rails[s][i] + Vector2(0, RAIL + 2.0)
			ropes.piece(foot, foot + Vector2(0.5 * sin(salt + i + s * 2.0), -13.0), 2.7, POST + (salt + s + i) % 2)


## A rope that hangs: what is not stretched sags to a side.
func _rope(a: Vector2, b: Vector2, long: float, salt: float, flags := false) -> void:
	if not _seen((a + b) / 2, a.distance_to(b) / 2 + 40):
		return
	var sag := sqrt(maxf(0.0, long * long - a.distance_squared_to(b))) * 0.4
	var bend := (a + b) / 2 + ((b - a).normalized().orthogonal() * sin(salt * 3.0) + Vector2.DOWN * 0.6) * (sag + 1.5 * sin(clock + salt))
	var line := PackedVector2Array()
	var n := 10 if flags or zoom > 1.0 else 4
	for i in n + 1:
		line.append(a.lerp(bend, i / float(n)).lerp(bend.lerp(b, i / float(n)), i / float(n)))
	lines.rope(line, 1.1)
	if flags:
		for i in range(1, 10):
			var p := line[i]
			var d := (line[i + 1] - line[i - 1]).normalized() * minf(2.6, a.distance_to(b) * 0.035)
			var tip := p + Vector2(0.8 * sin(clock * 3.0 + i), 5.0)
			high.draw_colored_polygon([p - d, p + d, tip], FLAGS[(i + int(salt)) % FLAGS.size()])
			if zoom > 1.0:
				high.draw_polyline([p - d, tip, p + d], Color(Style.INK, 0.8), 0.5, true)


func _draw_high() -> void:
	lines.clear()
	for ship in ships:
		if ship.tie:
			_rope(_knot(ship), _nose(ship), ship.rope, ship.salt)
		var mate = ship.friend  # a line thrown to another ship, now and then with flags
		if mate and ship.position.distance_to(mate.position) < 150.0 and ship.gone < 0.0:
			_rope(ship.position, mate.position, ship.position.distance_to(mate.position) * 1.08, ship.salt + 1.0, int(ship.salt) % 2 == 0)
	for i in range(0, landings.size(), 3):  # lines of little flags from raft to raft, never along a bridge
		var ends := _ends(i)
		var side: Vector2 = (ends[1] - ends[0]).normalized().orthogonal() * 16.0
		_rope(ends[0] + side, ends[1] - side * 0.4, ends[0].distance_to(ends[1]) * 1.06, i * 2.0 + 1.0, true)
	lines.draw(high)
	for ship in ships:
		if ship != held:
			_draw_ship(ship)
	if held:
		_draw_ship(held)
	for i in rafts.size():
		for k in rafts[i].what[5].size():
			_draw_smoke(rafts[i].transform * (rafts[i].what[5][k] * CELL), i * 3.1 + k * 1.7)
	_draw_birds()


func _draw_ship(ship: Floater) -> void:
	if not _seen(ship.position, 90.0):
		return
	var pose := _pose(ship)
	var long: float = KINDS[ship.kind][2] * CELL
	_picture(high, _art(ship), pose, _art(ship).get_size() / 96.0 * CELL, Color(ship.tint, _solid(ship)))
	# a pennant of its own colour, streaming from the stern
	var salt: float = ship.salt
	var at := pose * Vector2(-long * 0.42, 0)
	var wind := Vector2(0.75, -0.45)
	var cloth := PackedVector2Array()
	for i in 6:
		cloth.append(at + wind * i * 2.6 + wind.orthogonal() * (1.9 - i * 0.28 + sin(clock * 4.0 - i * 0.9 + salt) * i * 0.3))
	for i in range(5, -1, -1):
		cloth.append(at + wind * i * 2.6 - wind.orthogonal() * (1.9 - i * 0.28 - sin(clock * 4.0 - i * 0.9 + salt) * i * 0.3))
	high.draw_colored_polygon(cloth, Color(FLAGS[int(salt) % FLAGS.size()], _solid(ship)))
	if zoom < 1.0:
		return
	cloth.append(cloth[0])
	high.draw_polyline(cloth, Color(Style.INK, 0.85 * _solid(ship)), 0.6, true)


func _draw_smoke(at: Vector2, salt: float) -> void:
	if not _seen(at, 90.0):
		return
	for i in 6:
		var age := fposmod(clock * 0.16 + i / 6.0 + salt, 1.0)
		var frame := int(age * 23.0)
		var wide := lerpf(9.0, 40.0, age)
		var p := at + Vector2(0.72, -0.62) * age * 62.0 + Vector2(sin(age * 5.0 + salt + i), cos(age * 4.0 + i)) * 5.0 * age
		var side := SMOKE.get_width() / 6.0
		high.draw_texture_rect_region(SMOKE, Rect2(p - Vector2.ONE * wide / 2, Vector2.ONE * wide), Rect2(Vector2(frame % 6, frame / 6) * side, Vector2.ONE * side), Color(1.0, 0.95, 0.88, 0.75 * smoothstep(0.0, 0.1, age) * smoothstep(1.0, 0.45, age)))


func _draw_birds() -> void:
	for i in 9:
		var t := clock * (0.05 + 0.006 * i) + i * 2.1
		var at := Vector2(sin(t * 1.3 + i) * 330.0, cos(t + i * 0.7) * 480.0)
		var way := Vector2(cos(t * 1.3 + i) * 1.3 * 330.0, -sin(t + i * 0.7) * 480.0).normalized()
		var flap := 0.55 + 0.35 * sin(clock * 5.0 + i * 2.0) if fposmod(t * 3.0, 2.0) < 1.2 else 0.9
		for drop in [fall * 60.0, Vector2.ZERO]:
			var ink := Color(_shade(), 0.25) if drop != Vector2.ZERO else Color("fbf3df")
			for s in [-1, 1]:
				var q: Vector2 = way.orthogonal() * s
				var wing := PackedVector2Array([at + drop + way * 1.6, at + drop + q * 4.0 * flap + way * 2.2, at + drop + q * 8.5 * flap - way * 1.5, at + drop + q * 3.6 * flap - way * 0.2, at + drop - way * 2.0])
				high.draw_colored_polygon(wing, ink)
				if drop == Vector2.ZERO:
					high.draw_polyline(wing, Color(Style.INK, 0.8), 0.6, true)


## Lamps, furnaces and a light on every ship, when the sun is low.
func _draw_glow() -> void:
	var much: float = {"alba": 0.3, "giorno": 0.0, "sera": 0.6, "notte": 1.7}[hour]
	if much == 0.0:
		return
	for i in rafts.size():
		if rafts[i].what[6] > 0.0:
			_lamp(rafts[i].position, rafts[i].what[6], 0.3 * much, i)
	for ship in ships:
		_lamp(_pose(ship) * Vector2(KINDS[ship.kind][2] * CELL * 0.3, 0), 13.0, 0.55 * much * _solid(ship), ship.salt)


func _lamp(at: Vector2, wide: float, much: float, salt: float) -> void:
	var beat := much * (0.9 + 0.1 * sin(clock * 7.0 + salt * 9.0) * sin(clock * 3.1 + salt))
	glow.draw_texture_rect(halo, Rect2(at - Vector2.ONE * wide, Vector2.ONE * wide * 2), false, Color(1.0, 0.68, 0.3, beat))
