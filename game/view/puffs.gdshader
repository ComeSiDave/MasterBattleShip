shader_type canvas_item;
render_mode skip_vertex_transform;
// One cotton puff of the cloud deck. It travels with the wind at its own altitude, swells where a mountain of
// cloud reaches that altitude and melts where it does not. Gusts and blasts shove it aside for a moment.
// INSTANCE_CUSTOM: picture 0..7, altitude 0..1 (-1: the floor, always there), two random numbers.

uniform vec4 peaks[64];  // mountains: x, y, radius in cells, height 0..1
uniform int peak_count = 0;
uniform vec2 drift = vec2(0.0);  // how far the wind has blown, in cells
uniform vec2 field = vec2(14.0);  // the board and its margin: what leaves on one side comes back on the other
uniform vec4 gusts[64];  // x, y in cells; seconds since the gust got there; 1 where it bursts
uniform vec2 ways[64];  // direction it blows
uniform int count = 0;
uniform float px = 64.0;  // side of a cell

const vec2 TO_LIGHT = vec2(-0.62, -0.78);  // top left, like everything else

float height(vec2 p) {
	float h = 0.0;
	for (int i = 0; i < peak_count; i++) {
		vec2 d = (p - peaks[i].xy) / peaks[i].z;
		h = max(h, peaks[i].w * sqrt(max(0.0, 1.0 - dot(d, d))));
	}
	return h;
}

void vertex() {
	vec2 home = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy / px;
	vec2 corner = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / px - home;
	float high = INSTANCE_CUSTOM.y;
	vec2 rest = mod(home + drift * (0.85 + 0.35 * high), field) - 2.0;  // the margin, see MARGIN

	float h = height(rest);
	float grown = 1.0;
	vec3 tint = vec3(0.45, 0.66, 0.72);  // valley floor
	if (high >= 0.0) {
		grown = high == 0.0 ? 1.0 : smoothstep(high - 0.02, high + 0.14, h);
		grown *= 1.0 - smoothstep(high + 0.45, high + 0.55, h);  // buried ones are not drawn
	}
	if (grown > 0.0 && high >= 0.0) {
		float facing = height(rest - TO_LIGHT * 0.35) - height(rest + TO_LIGHT * 0.35);
		float shadow = 0.0;
		for (int i = 1; i < 5; i++) {
			shadow = max(shadow, height(rest + TO_LIGHT * float(i) * 0.5) - h - float(i) * 0.14);
		}
		float lit = clamp(0.42 + 0.5 * h - 1.15 * facing - 1.3 * shadow, 0.0, 1.0);
		tint = lit < 0.5 ? mix(tint, vec3(0.80, 0.91, 0.93), lit * 2.0) : mix(vec3(0.80, 0.91, 0.93), vec3(1.12, 1.08, 1.0), lit * 2.0 - 1.0);
	}
	COLOR.rgb *= tint;
	COLOR.a *= smoothstep(0.0, 0.6, grown);  // it condenses out of thin air, already almost full size
	corner *= grown > 0.0 ? 0.6 + 0.4 * grown : 0.0;

	vec2 shove = vec2(0.0);
	float weight = 0.0;
	float low = 0.0;  // pressed down right under the gust
	for (int i = 0; i < count; i++) {
		float t = gusts[i].z / 0.32;
		if (t <= 0.0) {
			continue;
		}
		vec2 from = rest - gusts[i].xy;
		float burst = gusts[i].w;
		float near = exp(-dot(from, from) / mix(0.5, 1.1, burst));
		float push = near * t * exp(1.0 - t);  // up at once, back slowly
		vec2 aside = from - ways[i] * dot(from, ways[i]) * (1.0 - burst);
		shove += push * (ways[i] * mix(0.7, 0.4, burst) + aside / (length(aside) + 0.25) * mix(1.2, 1.35, burst));
		weight += near;
		low = max(low, push * exp(-dot(aside, aside) * 6.0));
	}
	shove /= max(1.0, weight);
	float amount = length(shove);
	shove += (INSTANCE_CUSTOM.zw - 0.5) * amount * 0.7;  // no two puffs move alike
	corner *= 1.0 + 0.3 * amount - 0.55 * low;
	VERTEX = (rest + corner + shove * (high < 0.0 ? 0.4 : 0.85 + 0.25 * high)) * px;
	float kind = floor(INSTANCE_CUSTOM.x + 0.5);
	UV.y = 1.0 - UV.y;  // a QuadMesh stands upside down in 2D
	UV = (UV + vec2(mod(kind, 4.0), floor(kind / 4.0))) / vec2(4.0, 2.0);
}
