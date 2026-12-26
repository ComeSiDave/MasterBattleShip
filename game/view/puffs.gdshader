shader_type canvas_item;
render_mode skip_vertex_transform;
// One cotton puff of the cloud deck. It travels with the wind at its own altitude, swells where a mountain of
// cloud reaches that altitude and melts where it does not. Gusts and blasts shove it aside for a moment.
// A missile digs a crater in the heights: puffs are shoved outwards, sink along its walls and melt.
// Smoke is made of the same puffs, born black in the crater and carried off by the wind.
// INSTANCE_CUSTOM: picture 0..7, altitude 0..1 (-1: the floor, always there; 2 + n: smoke of source n), two random numbers.

uniform vec4 peaks[64];  // mountains: x, y, radius in cells, height 0..1
uniform int peak_count = 0;
uniform vec2 drift = vec2(0.0);  // how far the wind has blown, in cells
uniform vec2 field = vec2(14.0);  // the board and its margin: what leaves on one side comes back on the other
uniform vec4 gusts[64];  // x, y in cells; seconds since the gust got there; 1 where it bursts
uniform vec2 ways[64];  // direction it blows
uniform int count = 0;
uniform vec4 holes[48];  // craters: x, y, radius in cells, how open 0..1
uniform int hole_count = 0;
uniform vec4 sources[64];  // smoke: x, y; size of the plume, negative for a tuft that stays there; 0 black .. 1 grey
uniform int source_count = 0;
uniform float now = 0.0;
uniform vec2 wind = vec2(0.64, -0.77);  // direction only
uniform float px = 64.0;  // side of a cell

varying float smoky;  // 1 dense smoke, 0 cloud
varying float whole;  // 1 a full puff; below, it is eaten away in shreds
varying vec2 grain;  // where to read the shreds

const vec2 TO_LIGHT = vec2(-0.62, -0.78);  // top left, like everything else

// Radius where nothing is left, not even the floor.
float gap(vec4 hole) {
	return hole.z * smoothstep(0.35, 1.0, hole.w);
}

vec3 soot(float grey) {
	return mix(vec3(0.20, 0.20, 0.23), vec3(0.33, 0.37, 0.40), grey);
}

float height(vec2 p) {
	float h = 0.0;
	for (int i = 0; i < peak_count; i++) {
		vec2 d = (p - peaks[i].xy) / peaks[i].z;
		h = max(h, peaks[i].w * sqrt(max(0.0, 1.0 - dot(d, d))));
	}
	for (int i = 0; i < hole_count; i++) {
		float rim = gap(holes[i]);
		float wall = smoothstep(rim - 0.1, rim + 0.6, length(p - holes[i].xy));
		h = min(h, mix(h, wall * 1.1, smoothstep(0.0, 0.5, holes[i].w)));
	}
	return h;
}

void vertex() {
	smoky = 0.0;
	whole = 1.0;
	grain = UV * 5.0 + INSTANCE_CUSTOM.zw * 37.0;
	float kind = floor(INSTANCE_CUSTOM.x + 0.5);
	UV.y = 1.0 - UV.y;  // a QuadMesh stands upside down in 2D
	UV = (UV + vec2(mod(kind, 4.0), floor(kind / 4.0))) / vec2(4.0, 2.0);
	if (INSTANCE_CUSTOM.y > 1.5) {
		int n = int(INSTANCE_CUSTOM.y - 1.5);
		vec4 source = n < source_count ? sources[n] : vec4(0.0);
		float age = fract(now / 22.0 + INSTANCE_CUSTOM.z);
		float side = INSTANCE_CUSTOM.w - 0.5;  // across the plume: -0.5 is towards the light
		float far = 1.45 * (1.0 - pow(1.0 - age, 1.7));  // bursts out, then slows down
		vec2 at = wind * (far - 0.15) + vec2(-wind.y, wind.x) * side * -(0.25 + 0.6 * far);
		float grown = 0.42 + 0.75 * sqrt(age);
		if (source.z < 0.0) {
			float turn = INSTANCE_CUSTOM.z * 40.0;
			at = vec2(cos(turn), sin(turn)) * 0.42 * sqrt(INSTANCE_CUSTOM.w) + wind * 0.2 * (age - 0.5);
			side = dot(at, -TO_LIGHT);
			grown = 0.95;
		}
		grown *= smoothstep(0.0, 0.12, age);
		VERTEX = (source.xy + at * abs(source.z) + (MODEL_MATRIX * vec4(VERTEX, 0.0, 0.0)).xy / px * abs(source.z) * grown) * px;
		float spent = source.z < 0.0 ? 0.0 : smoothstep(0.38, 0.9, age);  // smoke ends up as cloud
		smoky = 1.0 - spent;
		COLOR.rgb *= mix(soot(source.w) * (1.1 - 0.9 * side), vec3(0.80, 0.91, 0.93), spent);
		whole = 1.0 - smoothstep(0.6, 1.0, age);
	} else {
	vec2 home = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy / px;
	vec2 corner = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / px - home;
	float high = INSTANCE_CUSTOM.y;
	vec2 rest = mod(home + drift * (0.85 + 0.35 * high), field) - 2.0;  // the margin, see MARGIN

	float h = height(rest);
	float grown = 1.0;
	vec3 tint = vec3(0.45, 0.66, 0.72);  // valley floor
	if (high >= 0.0) {
		grown = high == 0.0 ? 1.0 : smoothstep(high - 0.06, high + 0.24, h);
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
	COLOR.a *= smoothstep(0.0, 0.85, grown);  // it thickens out of thin air, already almost full size
	corner *= grown > 0.0 ? 0.85 + 0.15 * grown : 0.0;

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

	// Craters: out of the way first, then what still hangs over the gap melts.
	float radius = 0.42 * length(MODEL_MATRIX[0].xy) / px;
	vec2 moved = rest;
	for (int i = 0; i < hole_count; i++) {
		vec2 from = rest - holes[i].xy + (INSTANCE_CUSTOM.zw - 0.5) * 0.1;
		float inside = max(0.0, gap(holes[i]) + radius * 0.8 - length(from)) * step(0.36, holes[i].w);
		moved += from / (length(from) + 0.02) * inside * 0.6;
	}
	float room = 1.0;
	for (int i = 0; i < hole_count; i++) {
		if (holes[i].w > 0.36) {
			room = min(room, (length(moved - holes[i].xy) - gap(holes[i]) + 0.1) / radius);
		}
	}
	room = clamp(room, 0.0, 1.0);
	corner *= room;
	whole = smoothstep(0.0, 0.6, room);
	VERTEX = (moved + corner + shove * (high < 0.0 ? 0.4 : 0.85 + 0.25 * high)) * px;
	}
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void fragment() {
	if (whole < 0.99) {
		float shreds = 0.65 * noise(grain) + 0.35 * noise(grain * 2.7);
		COLOR.a *= smoothstep(0.0, 0.3, shreds - 0.85 + whole * 1.15);
	}
	float relief = texture(TEXTURE, UV).g;
	COLOR.rgb *= mix(1.0, 0.35 + 2.0 * pow(relief, 5.0), smoky);  // dark smoke needs a stronger relief to show it
}
