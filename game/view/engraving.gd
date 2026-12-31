extends TextureRect
## An old engraving printed large on the chart, behind everything: every sky has its own, as big and wherever it happens to be.

const Style := preload("res://view/style.gd")
const ART := [preload("res://assets/print_warship.webp"), preload("res://assets/print_monster.webp"), preload("res://assets/print_caravel.webp"), preload("res://assets/print_ship.webp"), preload("res://assets/print_beluga.webp"), preload("res://assets/print_mountains.webp")]


func _init() -> void:
	material = Style.worn()
	expand_mode = EXPAND_IGNORE_SIZE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = MOUSE_FILTER_IGNORE
	modulate.a = 0.34  # what is written over it must stay readable


## It keeps out of the middle, where the clouds would hide it: above them or below, and it may run off the sheet.
func show_sky(salt: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(salt)
	texture = ART[posmod(salt, ART.size())]
	var screen := get_viewport_rect().size
	size = texture.get_size() * dice.randf_range(230.0, 330.0) / maxf(texture.get_width(), texture.get_height())
	var low := dice.randf() < 0.6
	position = Vector2(dice.randf_range(-0.15, 0.45) * screen.x, screen.y - size.y * dice.randf_range(0.8, 1.0) if low else dice.randf_range(-0.1, 0.05) * size.y)
