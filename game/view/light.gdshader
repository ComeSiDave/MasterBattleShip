shader_type canvas_item;
// Turns the relief of the clouds (puffs.gdshader) into light and colour, for the hour of the day: see HOURS in cloud_deck.gd.
// Every mountain throws its shade on what lies behind it, the lit ones throw some light back, the high edges burn.

uniform sampler2D relief : filter_linear, repeat_disable;  // light, height, smoke; multiplied by alpha
uniform vec2 cells = vec2(10.0);
uniform vec3 c_light = vec3(1.0);
uniform vec3 c_half = vec3(0.8);
uniform vec3 c_shade = vec3(0.5);
uniform vec3 deep = vec3(0.3);  // the bottom of the valleys
uniform vec3 c_rim = vec3(1.0);
uniform vec3 c_bounce = vec3(0.6);
uniform vec2 sun = vec2(-0.62, -0.78);
uniform float slant = 0.42;  // how fast the ray of the sun climbs, in heights per cell
uniform float rim = 0.5;

const int STEPS = 14;

vec4 look(vec2 p) {
	vec4 t = texture(relief, 1.0 - abs(1.0 - abs(p / cells)));
	return vec4(t.rgb / max(t.a, 0.001), t.a);
}

float high(vec4 t) {
	return (t.y - 0.15) / 0.7;
}

void fragment() {
	vec2 p = UV * cells;
	vec4 me = look(p);
	float h = high(me);
	float dark = 0.0;  // walk towards the light: does anything stand above its ray?
	for (int i = 0; i < STEPS; i++) {
		float d = (float(i) + 0.6) * 0.21;
		vec4 there = look(p + sun * d);
		dark = max(dark, smoothstep(0.02, 0.24 + 0.14 * d, high(there) * (1.0 - there.z) - h - d * slant));
	}
	float lit = clamp(me.x * 1.15, 0.0, 1.0);
	float tone = lit * (1.0 - 0.85 * dark) * 0.8 + 0.22 * clamp(h, 0.0, 1.0);
	vec3 color = mix(deep, c_shade, smoothstep(0.0, 0.26, tone));
	color = mix(color, c_half, smoothstep(0.2, 0.55, tone));
	color = mix(color, c_light, smoothstep(0.5, 0.88, tone));
	color = mix(color, c_bounce, 0.4 * look(p - sun * 0.55).x * (1.0 - smoothstep(0.1, 0.5, tone)));
	float drop = clamp((me.y - look(p + sun * 0.16).y) * 7.0, 0.0, 1.0);
	color = mix(color, c_rim, rim * drop * (1.0 - dark) * smoothstep(0.35, 0.75, h) * smoothstep(0.35, 0.75, lit));
	vec3 soot = mix(vec3(0.12, 0.11, 0.14), mix(c_half, vec3(0.45), 0.5), smoothstep(0.08, 0.55, me.x) * 0.75);
	COLOR = vec4(mix(color, soot, smoothstep(0.1, 0.9, me.z)), me.w);
}
