extends ColorRect
## Shreds of thin cloud that pass by, with their faint shadow: over the port, the grids, the sheet of the expeditions.

const SHEET := preload("res://assets/haze.webp")
const CloudDeck := preload("res://view/cloud_deck.gd")
const TONES := {"alba": [Color("f6dcc8"), 1.0], "giorno": [Color("f9f7ef"), 0.9], "sera": [Color("f3cf9f"), 0.9], "notte": [Color("b4c2d8"), 0.7]}  # and how thick

var much := 0.25  # how thick at most
var wide := 800.0  # pixels before the same shreds come again: a shred is about a third of it
var speed := 6.0  # pixels a second
var at := Vector2.ZERO  # the middle, and how close the eye is
var zoom := 1.0
var run := randf() * 900.0  # how far they have gone
var hour := "giorno"


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform sampler2D sheet : filter_linear_mipmap, repeat_enable;
uniform sampler2D below : filter_linear;  // the clouds of a grid: where they are torn the haze is thin
uniform bool torn = false; uniform vec2 at; uniform vec2 span; uniform vec2 run; uniform float wide; uniform float much; uniform float fade; uniform vec3 tone; uniform vec3 deep;
float shred(vec2 p) { return max(texture(sheet, (p - run) / wide).r, 0.75 * texture(sheet, (p - run * 1.8) / (wide * 0.47) + 0.37).r); }
void fragment() {
	vec2 p = at + (UV - 0.5) * span;
	float a = shred(p) * much, dark = shred(p - vec2(0.02, 0.026) * wide) * much * 0.4;
	vec2 rim = min(UV, 1.0 - UV) * span;
	if (fade > 0.0) { float e = smoothstep(0.0, fade, min(rim.x, rim.y)); a *= e; dark *= e; }
	if (torn) { float whole = mix(0.15, 1.0, smoothstep(0.5, 0.95, texture(below, UV).a)); a *= whole; dark *= whole; }
	float all = a + dark * (1.0 - a);
	COLOR = vec4((tone * a + deep * dark * (1.0 - a)) / max(all, 0.001), all);
}"""
	material = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("sheet", SHEET)
	light(hour)


func light(p_hour: String) -> void:
	hour = p_hour
	material.set_shader_parameter("tone", TONES[hour][0])
	material.set_shader_parameter("deep", CloudDeck.HOURS[hour].deep.darkened(0.45))


## `sheet`: the clouds of a grid; the haze stays within their edge.
func over(sheet: Texture2D, edge: float) -> void:
	material.set_shader_parameter("below", sheet)
	material.set_shader_parameter("torn", true)
	material.set_shader_parameter("fade", edge)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	run += delta * speed / zoom
	for pair in [["at", at], ["span", size / zoom], ["run", CloudDeck.WIND.normalized() * run], ["wide", wide], ["much", much * TONES[hour][1]]]:
		material.set_shader_parameter(pair[0], pair[1])
