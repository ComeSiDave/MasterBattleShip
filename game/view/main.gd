extends Control
## M1 match: player vs random AI on 10x10 boards, missile (tap a cell) and radar (tap the edge).

const Board := preload("res://core/board.gd")
const BoardView := preload("res://view/board_view.gd")
const SIZE := [10, 10]
const FLEET := [5, 4, 3, 3, 2]

var rng := RandomNumberGenerator.new()
var player
var enemy
var over := false
var ray_count := 0
var enemy_view := BoardView.new()
var player_view := BoardView.new()
var status := Label.new()


func _ready() -> void:
	rng.randomize()
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root)

	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	var new_game := Button.new()
	new_game.text = "Nuova partita"
	new_game.pressed.connect(_new_game)
	bar.add_child(new_game)
	status.custom_minimum_size.x = 700
	status.autowrap_mode = TextServer.AUTOWRAP_WORD
	bar.add_child(status)
	root.add_child(bar)

	var boards := HBoxContainer.new()
	boards.alignment = BoxContainer.ALIGNMENT_CENTER
	boards.add_theme_constant_override("separation", 40)
	boards.add_child(_titled("Flotta nemica — tocca una cella: missile · tocca il bordo: radar", enemy_view))
	boards.add_child(_titled("La tua flotta", player_view))
	root.add_child(boards)

	enemy_view.cell_pressed.connect(_on_missile)
	enemy_view.edge_pressed.connect(_on_radar)
	_new_game()


func _titled(title: String, view: Control) -> Control:
	var box := VBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 12 * BoardView.CELL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(label)
	box.add_child(view)
	return box


func _new_game() -> void:
	player = Board.new(PackedInt32Array(SIZE))
	enemy = Board.new(PackedInt32Array(SIZE))
	player.place_random_fleet(FLEET, rng)
	enemy.place_random_fleet(FLEET, rng)
	over = false
	ray_count = 0
	player_view.show_ships = true
	enemy_view.show_ships = false
	player_view.setup(player)
	enemy_view.setup(enemy)
	status.text = "Tocca a te."


func _on_missile(cell: PackedInt32Array) -> void:
	if over or enemy.shots.has(cell):
		return
	var result: String = enemy.fire_missile(cell)
	_end_turn("Missile su %s: %s." % [_name(cell), _result_text(result)])


func _on_radar(start: PackedInt32Array, dir: PackedInt32Array) -> void:
	if over:
		return
	var t: Dictionary = enemy.trace_ray(start, dir)
	ray_count += 1
	var entry := _v(start) - _v(dir)
	var exit := _v(t.exit) + _v(t.exit_dir)
	enemy_view.rays.append({"in": entry, "out": exit, "n": ray_count})
	var text := "è tornato indietro" if entry == exit else "è uscito da " + _edge_name(exit)
	_end_turn("Radar %d da %s: %s." % [ray_count, _edge_name(entry), text])


func _end_turn(message: String) -> void:
	if enemy.all_sunk():
		_finish(message + " Hai vinto!")
		return
	var free := []
	for x in SIZE[0]:
		for y in SIZE[1]:
			var c := PackedInt32Array([x, y])
			if not player.shots.has(c):
				free.append(c)
	var target: PackedInt32Array = free[rng.randi_range(0, free.size() - 1)]
	var result: String = player.fire_missile(target)
	message += "  IA: missile su %s, %s." % [_name(target), _result_text(result)]
	if player.all_sunk():
		_finish(message + " Hai perso.")
		return
	status.text = message
	enemy_view.queue_redraw()
	player_view.queue_redraw()


func _finish(message: String) -> void:
	over = true
	enemy_view.show_ships = true
	status.text = message
	enemy_view.queue_redraw()
	player_view.queue_redraw()


func _result_text(result: String) -> String:
	return {"miss": "acqua", "hit": "colpito", "sunk": "colpito e affondato"}[result]


func _name(cell: PackedInt32Array) -> String:
	return BoardView.LETTERS[cell[0]] + str(cell[1] + 1)


func _edge_name(p: Vector2i) -> String:
	if p.x < 0:
		return "riga %d, lato sinistro" % (p.y + 1)
	if p.x >= SIZE[0]:
		return "riga %d, lato destro" % (p.y + 1)
	if p.y < 0:
		return "colonna %s, in alto" % BoardView.LETTERS[p.x]
	return "colonna %s, in basso" % BoardView.LETTERS[p.x]


func _v(cell: PackedInt32Array) -> Vector2i:
	return Vector2i(cell[0], cell[1])
