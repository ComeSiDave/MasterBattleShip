shader_type canvas_item;
render_mode skip_vertex_transform;
// One cotton puff of the cloud deck. A gust shoves it along and aside, then it drifts back to its place.
// INSTANCE_CUSTOM: picture 0..7, how freely it moves, two random numbers.

uniform vec4 gusts[64];  // x, y in cells; seconds since the gust got there; 1 where it bursts against a hull
uniform vec2 ways[64];  // direction it blows
uniform int count = 0;
uniform float px = 64.0;  // side of a cell

void vertex() {
	vec2 rest = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy / px;
	vec2 shove = vec2(0.0);
	float weight = 0.0;
	float low = 0.0;  // pressed down right under the gust
	for (int i = 0; i < count; i++) {
		float t = gusts[i].z / 0.32;
		if (t <= 0.0) {
			continue;
		}
		vec2 d = rest - gusts[i].xy;
		float burst = gusts[i].w;
		float near = exp(-dot(d, d) / mix(0.5, 1.1, burst));
		float push = near * t * exp(1.0 - t);  // up at once, back slowly
		vec2 aside = d - ways[i] * dot(d, ways[i]) * (1.0 - burst);
		shove += push * (ways[i] * mix(0.6, 0.4, burst) + aside / (length(aside) + 0.25) * mix(1.0, 1.35, burst));
		weight += near;
		low = max(low, push * exp(-dot(aside, aside) * 6.0));
	}
	shove /= max(1.0, weight);
	float amount = length(shove);
	shove += (INSTANCE_CUSTOM.zw - 0.5) * amount * 0.7;  // no two puffs move alike
	vec2 corner = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / px - rest;
	corner *= 1.0 + 0.3 * amount - 0.55 * low;
	VERTEX = (rest + corner + shove * INSTANCE_CUSTOM.y) * px;
	float kind = floor(INSTANCE_CUSTOM.x + 0.5);
	UV.y = 1.0 - UV.y;  // a QuadMesh stands upside down in 2D
	UV = (UV + vec2(mod(kind, 4.0), floor(kind / 4.0))) / vec2(4.0, 2.0);
}
