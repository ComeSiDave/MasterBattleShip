extends Control
## The fleet written down by hand: a line for each ship with what is left of its speciality. The lost ones are struck out.

const Style := preload("res://view/style.gd")
const LINE := 21.0
const NAMES := {1: "Mongolfiera", 2: "Pallone", 3: "Balena", 4: "Vascello", 5: "Dirigibile"}  # after the look of each ship, see BoardView.SHIPS

var rows: Array = []  # [name, shots left, whether it is down]


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	material = Style.worn()


func write(p_rows: Array) -> void:
	rows = p_rows
	custom_minimum_size.y = LINE * rows.size()
	queue_redraw()


static func name_of(length: int, weapon: String) -> String:
	return "Manta" if length == 3 and weapon == "missile" else NAMES[clampi(length, 1, 5)]


func _draw() -> void:
	for i in rows.size():
		var y := LINE * (i + 0.75)
		var ink := Color(Style.WASH, 0.6 if rows[i][2] else 1.0)
		draw_string(Style.PEN, Vector2(14, y), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, ink)
		draw_string(Style.TYPE, Vector2(size.x - 44, y), rows[i][1], HORIZONTAL_ALIGNMENT_RIGHT, 30, 17, ink)
		draw_line(Vector2(maxf(108.0, 20.0 + Style.PEN.get_string_size(rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x), y - 3), Vector2(size.x - 46, y - 3), Color(Style.INK, 0.5), 0.6, true)
		if rows[i][2]:
			draw_line(Vector2(10, y - 3), Vector2(size.x - 12, y - 6), Style.RED, 1.3, true)
