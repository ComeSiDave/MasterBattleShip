extends ColorRect
## The end of a match: a picture of the fleet in the formation the player gave it, flying home over the clouds in the
## evening light or going down at dusk. The picture is a small paper theatre: ship drawings cut out in layers above a
## sheet of clouds, seen from a tilted camera. Drawn once, it does not move.

signal again

const BoardView := preload("res://view/board_view.gd")
const CloudDeck := preload("res://view/cloud_deck.gd")
const CLOUDS := """shader_type spatial;
render_mode unshaded;
uniform sampler2D sheet;
uniform vec3 tone;
void fragment() {
	vec4 puffs = texture(sheet, UV);
	ALBEDO = (puffs.rgb + (1.0 - puffs.a) * vec3(0.33, 0.56, 0.63)) * tone;
}"""
const CELL := 96.0  # pixels of a cell in the ship drawings
const LAYERS := 7  # sheets of paper in a hull
const SKY := 10.0  # cells of the clouds in the sheet: as many as it can fill

var title := Label.new()
var picture := TextureRect.new()
var text := Label.new()
var next := Button.new()
var stage := SubViewport.new()
var deck := CloudDeck.new()
var camera := Camera3D.new()
var sheet := MeshInstance3D.new()
var actors := Node3D.new()


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = BoardView.CREAM
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	title.add_theme_font_size_override("font_size", 34)
	for label in [title, text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD
	picture.texture = stage.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.size_flags_vertical = SIZE_EXPAND_FILL
	picture.clip_contents = true
	next.custom_minimum_size.y = 52
	next.pressed.connect(func(): hide(); again.emit())
	var look := Button.new()
	look.text = "Guarda la flotta nemica"
	look.pressed.connect(hide)
	for part in [title, picture, text, next, look]:
		box.add_child(part)
	stage.size = Vector2i(1080, 1080)
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(stage)
	add_child(deck)
	sheet.mesh = PlaneMesh.new()
	var clouds := Shader.new()
	clouds.code = CLOUDS
	sheet.material_override = ShaderMaterial.new()
	sheet.material_override.shader = clouds
	sheet.material_override.set_shader_parameter("sheet", deck.get_texture())
	camera.fov = 34
	for part in [sheet, camera, actors]:
		stage.add_child(part)
	hide()


func open(p_title: String, p_text: String, board, weapons: Array, won: bool, p_next: String) -> void:
	title.text = p_title
	text.text = p_text
	next.text = p_next
	show()
	var light := Color(1.0, 0.93, 0.8) if won else Color(0.5, 0.56, 0.72)
	var span: float = maxf(board.dims[0], board.dims[1])
	sheet.material_override.set_shader_parameter("tone", Vector3(light.r, light.g, light.b))
	deck.dress(Vector2.ONE * SKY, 200.0, board.get_meta("sky", 0))
	deck.blow([], PackedVector4Array(), [], 0.0)
	for actor in actors.get_children():
		actors.remove_child(actor)
		actor.queue_free()
	var middle := Vector3(board.dims[0], 0, board.dims[1]) / 2.0
	for i in board.ships.size():
		_stand(board.ships[i], weapons[i], middle, light)
	camera.look_at_from_position(Vector3(0, 1.5, 1.05) * span, Vector3(0, 0, 0.02 * span))
	await get_tree().process_frame  # the clouds first, and the layout
	await get_tree().process_frame
	stage.size = Vector2i(picture.size / maxf(picture.size.x, picture.size.y) * 1080.0).maxi(64)
	var wide := stage.size.x / float(stage.size.y)
	camera.keep_aspect = Camera3D.KEEP_HEIGHT if wide > 1.0 else Camera3D.KEEP_WIDTH  # the whole formation fits the short side
	sheet.mesh.size = Vector2.ONE * span * maxf(3.2, wide * 1.8)
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE


## A ship where the player put it: afloat, high over its shadow; sunk, tilted and sinking into the clouds.
func _stand(ship, weapon: String, middle: Vector3, light: Color) -> void:
	var a: PackedInt32Array = ship.cells[0]
	var b: PackedInt32Array = ship.cells[-1]
	var way := Vector2(b[0] - a[0], b[1] - a[1]).normalized()
	var step := Vector2(ship.cells[1][0] - a[0], ship.cells[1][1] - a[1])
	var down: bool = ship.is_sunk()
	var pivot := Node3D.new()
	pivot.position = Vector3(a[0] + b[0] + 1, 0, a[1] + b[1] + 1) / 2.0 - middle
	pivot.rotation.y = -way.angle()
	actors.add_child(pivot)
	var drawing: Texture2D = BoardView.art(ship.cells.size(), weapon)[maxi(0, BoardView.POSES.find(step))]
	var hull := Node3D.new()
	hull.position.y = 0.25 if down else 0.9
	hull.rotation.z = -0.3 if down else 0.0  # bow down
	pivot.add_child(hull)
	var length: float = ship.cells.size() * step.length()
	for i in LAYERS:  # the lower sheets, darker, are the side of the hull
		var paper := _card(drawing, length)
		paper.position.y = i * 0.03
		var shade := (0.55 if i < LAYERS - 1 else 1.0) * (0.55 if down else 1.0)
		paper.modulate = Color(light.r * shade, light.g * shade, light.b * shade)
		paper.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		hull.add_child(paper)
	if not down:
		var shadow := _card(drawing, length)
		shadow.modulate = Color(0.03, 0.14, 0.2, 0.4)
		pivot.add_child(shadow)
		shadow.global_position = pivot.position + Vector3(0.45, 0.02, 0.5)
	for k in ship.cells.size():
		if ship.hits.has(ship.cells[k]):
			_burn(hull, Vector3((k - (ship.cells.size() - 1) / 2.0) * step.length(), 0.25, 0), down)


func _card(drawing: Texture2D, length: float) -> Sprite3D:
	var card := Sprite3D.new()
	card.texture = drawing
	card.axis = Vector3.AXIS_Y
	card.pixel_size = 1.0 / CELL
	card.scale.x = length * CELL / drawing.get_width()
	return card


## Smoke over a hit cell, with fire on a ship still afloat.
func _burn(hull: Node3D, at: Vector3, down: bool) -> void:
	for book in [BoardView.SMOKE] if down else [BoardView.SMOKE, BoardView.FIRE]:
		var puff := Sprite3D.new()
		puff.texture = book[0]
		puff.hframes = book[1]
		puff.vframes = book[2] / book[1]
		puff.frame = 9
		puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		puff.pixel_size = (1.7 if book == BoardView.SMOKE else 1.0) * book[1] / book[0].get_width()
		puff.modulate = Color(0.3, 0.29, 0.31) if book == BoardView.SMOKE else Color.WHITE
		puff.render_priority = 1 if book == BoardView.SMOKE else 2
		hull.add_child(puff)
		puff.position = at
		if book == BoardView.SMOKE:  # leaning with the wind, whichever way the ship points
			puff.global_position += Vector3(0.45, 0.5, -0.2)
