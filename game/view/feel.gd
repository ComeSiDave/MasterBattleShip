extends Node
## What the hand feels: every button sinks and springs back, every event has its sound, the phone shivers.
## Buttons need nothing: whatever enters the tree is wired here.

const SETTINGS := "user://settings.cfg"
const SOUNDS := {
	"tap": preload("res://assets/tap.wav"),
	"no": preload("res://assets/no.wav"),
	"tear": preload("res://assets/tear.wav"),
	"miss": preload("res://assets/miss.wav"),
	"hit": preload("res://assets/hit.wav"),
	"sunk": preload("res://assets/sunk.wav"),
	"radar": preload("res://assets/radar.wav"),
	"parried": preload("res://assets/parry.wav"),
	"win": preload("res://assets/win.wav"),
	"lose": preload("res://assets/lose.wav"),
}
const SHIVER := {"tap": 15, "hit": 40, "parried": 25, "sunk": 140}  # milliseconds

const SLIP := 12.0  # pixels a finger can slide and still choose

static var touch := Vector2.ZERO  # where the finger came down, and how far it went from there
static var moved := 0.0

var muted := false
var players := {}
var wind := AudioStreamPlayer.new()
var blowing := 0.0  # seconds the breeze still has
var breath := 0.0  # how strong it is now, 0 to 1


func _init() -> void:
	for key in SOUNDS:
		players[key] = AudioStreamPlayer.new()
		players[key].stream = SOUNDS[key]
		players[key].max_polyphony = 3
		add_child(players[key])
	wind.stream = preload("res://assets/wind.wav")
	add_child(wind)
	var saved := ConfigFile.new()
	if saved.load(SETTINGS) == OK:
		muted = saved.get_value("sound", "muted", false)


func _enter_tree() -> void:
	get_tree().node_added.connect(_wire)


func play(key: String) -> void:
	if not muted:
		if key == "tap":
			players[key].pitch_scale = randf_range(0.88, 1.15)  # paper never crumples twice the same way
		players[key].play()
	if SHIVER.has(key):
		Input.vibrate_handheld(SHIVER[key])


func toggle_sound() -> void:
	muted = not muted
	var saved := ConfigFile.new()
	saved.set_value("sound", "muted", muted)
	saved.save(SETTINGS)
	play("tap")


## A breath of wind for as long as the finger strokes the clouds.
func breeze() -> void:
	blowing = 0.35
	if not muted and not wind.playing:
		wind.play(randf() * wind.stream.get_length())


func _process(delta: float) -> void:
	blowing -= delta
	breath = move_toward(breath, 1.0 if blowing > 0.0 else 0.0, delta / (0.35 if blowing > 0.0 else 0.9))
	wind.volume_linear = 0.0 if muted else breath * breath
	if breath == 0.0 and wind.playing:
		wind.stop()


## Whether the finger moved since it came down: then it was scrolling, not choosing.
static func slid() -> bool:
	return moved > SLIP


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		touch = event.position
		moved = 0.0
	elif event is InputEventMouseMotion:
		moved = maxf(moved, event.position.distance_to(touch))


## Shakes a control and leaves it where it was. Only for what no container moves around.
func shake(what: Control, strength: float) -> void:
	var tween := what.create_tween()
	for i in 6:
		tween.tween_property(what, "position", Vector2.from_angle(i * 2.4) * strength * (1.0 - i / 6.0), 0.04)
	tween.tween_property(what, "position", Vector2.ZERO, 0.04)


func _wire(node: Node) -> void:
	if not node is BaseButton:
		return
	node.button_down.connect(func():
		play("tap")
		_squash(node, 0.93, 0.05, Tween.TRANS_QUAD))
	node.button_up.connect(func(): _squash(node, 1.0, 0.35, Tween.TRANS_ELASTIC))


func _squash(button: BaseButton, to: float, seconds: float, how: Tween.TransitionType) -> void:
	button.pivot_offset = button.size / 2
	button.create_tween().set_trans(how).set_ease(Tween.EASE_OUT).tween_property(button, "scale", Vector2.ONE * to, seconds)
