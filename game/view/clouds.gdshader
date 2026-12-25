shader_type canvas_item;
// Engraved cloud sheet, transparent where `tear` says a missile or a falling ship went through.

uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform sampler2D tear : filter_linear, repeat_disable, hint_default_white;  // distance from a hole, in cells
uniform vec2 piece = vec2(0.7);  // part of the sheet this board shows
uniform vec2 offset = vec2(0.0);
uniform vec2 cells = vec2(10.0);
uniform vec4 puffs[32];  // gusts of the radar: x, y in cells, then how far they drag the clouds
uniform int puff_count = 0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 9871.7);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y) - 0.5;
}

void fragment() {
	vec2 p = UV * cells;
	float ragged = noise(p * 4.0 + offset * 50.0) * 0.13 + noise(p * 11.0) * 0.05;
	float d = texture(tear, UV).r + ragged;
	float soft = fwidth(p.x) * 0.8;
	vec2 push = vec2(0.0);  // only moves the engraving: no fading, so nothing below shows through
	for (int i = 0; i < puff_count; i++) {
		vec2 away = (p - puffs[i].xy) / 0.7;
		push += (puffs[i].zw + away * length(puffs[i].zw) * 0.6) * exp(-dot(away, away) * 1.6);
	}
	vec2 rim = smoothstep(0.0, 0.6, min(p, cells - p));  // the frame holds the clouds
	push *= rim.x * rim.y;
	vec3 color = texture(sheet, offset + (UV - push / cells) * piece).rgb;
	color = mix(color, vec3(0.95, 0.98, 0.93), 1.0 - smoothstep(0.43, 0.53, d));  // torn, puffed up lip
	color = mix(color, vec3(0.05, 0.17, 0.20), 1.0 - smoothstep(0.40, 0.40 + soft, d));  // inked edge
	float cloud = smoothstep(0.37 - soft, 0.37, d);
	// Below the clouds: their shadow falls on the land from the top left.
	float over = texture(tear, UV - vec2(0.13, 0.17) / cells).r + ragged;
	COLOR = vec4(mix(vec3(0.03, 0.12, 0.15), color, cloud), max(cloud, 0.08 + 0.5 * smoothstep(0.22, 0.42, over)));
}
