shader_type canvas_item;
render_mode skip_vertex_transform;
// One cotton puff of the cloud deck. It travels with the wind at its own altitude, swells where a mountain of
// cloud reaches that altitude and melts where it does not. Gusts and blasts shove it aside for a moment.
// A missile digs a crater in the heights: puffs are shoved outwards, sink along its walls and melt.
// Smoke is made of the same puffs, born black in the crater and carried off by the wind.
// A puff carries only its relief: slope in red and green, creases in blue. One light falls on the slope of the puff
// and of the mountain under it together, so a mountain reads as one round body and not as a heap of scales.
// The colours, and the shade a mountain throws on the others, come afterwards: light.gdshader.
// INSTANCE_CUSTOM: picture 0..7, altitude 0..1 (-1: the floor, always there; 2 + n: smoke of source n), two random numbers.

uniform vec4 peaks[100];  // mountains: x, y, radius in cells, height 0..1
uniform int peak_count = 0;
uniform vec2 drift = vec2(0.0);  // how far the wind has blown, in cells
uniform vec2 field = vec2(14.0);  // the board and its margin: what leaves on one side comes back on the other
uniform vec4 gusts[64];  // x, y in cells; seconds since the gust got there; 1 where it bursts
uniform vec2 ways[64];  // direction it blows; its length is the size of the gust
uniform int count = 0;
uniform vec4 holes[64];  // craters: x, y, radius in cells, how open 0..1
uniform int hole_count = 0;
uniform vec4 sources[64];  // smoke: x, y; size of the plume, negative for a tuft that stays there; 0 black .. 1 grey
uniform int source_count = 0;
uniform float now = 0.0;
uniform vec2 wind = vec2(0.64, -0.77);  // direction only
uniform float px = 64.0;  // side of a cell

varying float smoky;  // 1 dense smoke, 0 cloud
varying vec3 tone;  // of the smoke
varying float whole;  // 1 a full puff; below, it is eaten away in shreds
varying vec2 slope;  // of the mountain, at this very point
varying vec2 ground;  // its height, and how much another mountain shades it
varying vec2 grain;  // where to read the shreds

uniform vec2 sun = vec2(-0.62, -0.78);  // towards the light: always more or less top left, like everything else
uniform float climb = 0.66;  // how high it stands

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
	tone = vec3(0.0);
	slope = vec2(0.0);
	ground = vec2(0.4, 0.0);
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
			side = dot(at, -sun);
			grown = 0.95;
		}
		grown *= smoothstep(0.0, 0.12, age);
		VERTEX = (source.xy + at * abs(source.z) + (MODEL_MATRIX * vec4(VERTEX, 0.0, 0.0)).xy / px * abs(source.z) * grown) * px;
		float spent = source.z < 0.0 ? 0.0 : smoothstep(0.38, 0.9, age);  // smoke ends up as cloud
		smoky = 1.0 - spent;
		tone = soot(source.w) * (1.1 - 0.9 * side);
		whole = 1.0 - smoothstep(0.6, 1.0, age);
	} else {
	vec2 home = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy / px;
	vec2 corner = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / px - home;
	float high = INSTANCE_CUSTOM.y;
	vec2 rest = mod(home + drift * (0.85 + 0.35 * high), field) - 2.0;  // the margin, see MARGIN

	float h = height(rest);
	float grown = 1.0;
	if (high >= 0.0) {
		grown = high == 0.0 ? 1.0 : smoothstep(high - 0.06, high + 0.24, h);
		grown *= 1.0 - smoothstep(high + 0.45, high + 0.55, h);  // buried ones are not drawn
	}
	if (grown > 0.0) {
		vec2 p = rest + corner;  // each corner looks for itself: the light runs across the puffs without a break
		float here = height(p);
		slope = (vec2(height(p + vec2(0.3, 0.0)), height(p + vec2(0.0, 0.3))) - here) / 0.3;
		slope *= min(1.0, 1.3 / (length(slope) + 0.001)) * smoothstep(0.0, 0.3, here);  // the foot of a mountain is steep: no glare there
		float shadow = 0.0;
		for (int i = 1; i < 5; i++) {
			shadow = max(shadow, height(p + sun * float(i) * 0.45) - here - float(i) * 0.1);
		}
		ground = vec2(here, shadow + max(0.0, here - max(high, 0.0) - 0.35));  // deep inside a mountain it is dark
	}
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
		float burst = gusts[i].w;
		float big = mix(length(ways[i]), 1.0, burst);
		vec2 from = (rest - gusts[i].xy) / big;
		float near = exp(-dot(from, from) / mix(0.5, 1.1, burst));
		float push = near * t * exp(1.0 - t);  // up at once, back slowly
		vec2 way = ways[i] / big;
		vec2 aside = from - way * dot(from, way) * (1.0 - burst);
		shove += push * big * (way * mix(0.7, 0.4, burst) + aside / (length(aside) + 0.25) * mix(1.2, 1.35, burst));
		weight += near;
		low = max(low, push * exp(-dot(aside, aside) * 6.0));
	}
	shove /= max(1.0, weight);
	float amount = length(shove);
	shove += (INSTANCE_CUSTOM.zw - 0.5) * amount * 0.7;  // no two puffs move alike
	corner *= 1.0 + 0.3 * amount - 0.55 * low;
	ground += vec2(0.7 * amount * (1.0 - low), 0.55 * smoothstep(0.1, 0.6, low));  // the radar leaves a furrow: dark, between lit banks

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
	moved.y -= 0.45 * h * room;  // the tops lean up, as if seen a little from the side: a tower hides what is behind it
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
	vec3 toward = normalize(vec3(sun * 0.75, climb));
	vec4 relief = texture(TEXTURE, UV);
	vec2 tuft = relief.rg * 4.0 - 2.0;
	// No colours yet: how much light it takes, how high it is, how much it is smoke. light.gdshader does the rest.
	float sooty = 0.45 + 0.9 * clamp(dot(normalize(vec3(-tuft, 1.0)), toward), 0.0, 1.0) * relief.b;
	float lit = clamp(dot(normalize(vec3(-(tuft * 0.42 + slope * 1.5), 1.0)), toward), 0.0, 1.0);
	lit = lit * 1.05 + 0.42 * ground.x - 1.3 * min(ground.y, 0.45) - 0.45 * (1.0 - relief.b) - 0.26;
	float high = ground.x + 0.16 * (relief.b - 0.5);
	COLOR.rgb = vec3(mix(clamp(lit, 0.0, 1.0), clamp(dot(tone, vec3(0.333)) * sooty, 0.0, 1.0), smoky), clamp(high * 0.7 + 0.15, 0.0, 1.0), smoky);
}
