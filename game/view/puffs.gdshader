shader_type canvas_item;
render_mode skip_vertex_transform;
// One cotton puff of the cloud deck. It breathes slowly, stands around the holes instead of being cut by
// them, and a gust shoves it along and aside before it drifts back to its place.
// INSTANCE_CUSTOM: picture 0..7, height 0..1, two random numbers.

uniform sampler2D tear : filter_linear, repeat_disable, hint_default_white;  // distance from a hole, in cells
uniform vec4 gusts[64];  // x, y in cells; seconds since the gust got there; 1 where it bursts against a hull
uniform vec2 ways[64];  // direction it blows
uniform int count = 0;
uniform float now = 0.0;
uniform float px = 64.0;  // side of a cell
uniform vec2 cells = vec2(10.0);

void vertex() {
	vec2 rest = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy / px;
	vec2 corner = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / px - rest;
	float high = INSTANCE_CUSTOM.y;

	// Holes: a puff that would cover one stands on its rim. High ones stay further out, so the hole is a funnel.
	float d = textureLod(tear, rest / cells, 0.0).r;
	float radius = abs(corner.x) * 0.84;
	float slim = mix(min(1.0, 0.24 / radius), 1.0, smoothstep(0.5, 1.0, d));
	float rim = 0.3 + 0.1 * high + radius * slim * 0.9;
	if (d < rim) {
		vec2 e = vec2(0.13, 0.0);
		vec2 out_of = vec2(textureLod(tear, (rest + e.xy) / cells, 0.0).r - textureLod(tear, (rest - e.xy) / cells, 0.0).r,
				textureLod(tear, (rest + e.yx) / cells, 0.0).r - textureLod(tear, (rest - e.yx) / cells, 0.0).r);
		float steep = length(out_of);
		rest += out_of / max(steep, 0.001) * (rim - d) * 0.95;
		slim *= smoothstep(0.03, 0.1, steep);  // right in the middle: blown away
		slim *= smoothstep(0.6, 0.85, textureLod(tear, rest / cells, 0.0).r / rim);  // pushed into another hole: too
	}
	COLOR.rgb = mix(COLOR.rgb, vec3(1.12, 1.08, 1.0), 0.75 * (1.0 - smoothstep(rim, rim + 0.25, d)) * step(0.01, high));  // torn edges catch the light
	corner *= slim;

	// Breathing: slow waves roll through the deck, more at the top than in the valleys.
	float wave = now * 0.45 + dot(rest, vec2(0.55, 0.38));
	rest += vec2(sin(wave), cos(wave * 0.8 + INSTANCE_CUSTOM.z)) * 0.075 * high;
	corner *= 1.0 + 0.05 * sin(now * 0.6 + INSTANCE_CUSTOM.w * 6.28);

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
		shove += push * (ways[i] * mix(0.6, 0.4, burst) + aside / (length(aside) + 0.25) * mix(1.0, 1.35, burst));
		weight += near;
		low = max(low, push * exp(-dot(aside, aside) * 6.0));
	}
	shove /= max(1.0, weight);
	float amount = length(shove);
	shove += (INSTANCE_CUSTOM.zw - 0.5) * amount * 0.7;  // no two puffs move alike
	corner *= 1.0 + 0.3 * amount - 0.55 * low;
	VERTEX = (rest + corner + shove * (0.45 + 0.55 * high)) * px;
	float kind = floor(INSTANCE_CUSTOM.x + 0.5);
	UV.y = 1.0 - UV.y;  // a QuadMesh stands upside down in 2D
	UV = (UV + vec2(mod(kind, 4.0), floor(kind / 4.0))) / vec2(4.0, 2.0);
}
