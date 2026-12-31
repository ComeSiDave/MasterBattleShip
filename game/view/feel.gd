extends Node
## What the hand feels: every button sinks and springs back, every event has its sound, the phone shivers.
## Buttons need nothing: whatever enters the tree is wired here.

const SETTINGS := "user://settings.cfg"
const SOUNDS := {
	"tap": preload("res://assets/tap.wav"),
	"no": preload("res://assets/no.wav"),
	"fire": preload("res://assets/fire.wav"),
	"miss": preload("res://assets/miss.wav"),
	"hit": preload("res://assets/hit.wav"),
	"sunk": preload("res://assets/sunk.wav"),
	"radar": preload("res://assets/radar.wav"),
	"parried": preload("res://assets/parry.wav"),
	"win": preload("res://assets/win.wav"),
	"lose": preload("res://assets/lose.wav"),
}
const SHIVER := {"tap": 15, "hit": 40, "parried": 25, "sunk": 140}  # milliseconds

var muted := false
var players := {}


func _init() -> void:
	for key in SOUNDS:
		players[key] = AudioStreamPlayer.new()
		players[key].stream = SOUNDS[key]
		players[key].max_polyphony = 3
		add_child(players[key])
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
	remember("sound", "muted", muted)
	play("tap")


## Writes one setting and keeps the others.
static func remember(section: String, key: String, value: Variant) -> void:
	var saved := ConfigFile.new()
	saved.load(SETTINGS)
	saved.set_value(section, key, value)
	saved.save(SETTINGS)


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
