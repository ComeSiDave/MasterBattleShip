shader_type canvas_item;
// Land far below, made up on the spot from noise and different in every match: sea with engraved waterlines,
// beaches, woods, rivers, mountains with snow. Worked out only where a hole lets it be seen.

uniform vec4 holes[48];  // x, y, radius in cells, how clear 0..1
uniform int count = 0;
uniform vec2 cells = vec2(10.0);
uniform vec2 origin = vec2(0.0);  // which piece of the world is below, in cells

vec2 hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy) * 2.0 - 1.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(dot(hash(i), f), dot(hash(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)), u.x),
			mix(dot(hash(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)), dot(hash(i + vec2(1.0)), f - vec2(1.0)), u.x), u.y);
}

float hills(vec2 p) {
	return noise(p) + 0.5 * noise(p * 2.1 + 5.0) + 0.25 * noise(p * 4.3 + 11.0) + 0.12 * noise(p * 8.7 + 3.0);
}

// Below 0 it is sea, around 1 a snowy peak.
float height(vec2 p) {
	float coast = hills(p * 0.33) * 1.3 + 0.16;
	float ridge = max(0.0, 1.0 - abs(hills(p * 0.62 + 40.0)) * 2.6);
	return coast * 0.55 + ridge * ridge * 0.85 * smoothstep(0.02, 0.35, coast) + 0.05 * noise(p * 9.0);
}

void fragment() {
	COLOR = vec4(0.12, 0.33, 0.40, 1.0);
	bool seen = false;
	for (int i = 0; i < count; i++) {
		seen = seen || length(UV * cells - holes[i].xy) < holes[i].z;
	}
	if (seen) {
		vec2 p = UV * cells + origin;
		float h = height(p);
		vec2 e = vec2(0.04, 0.0);
		vec2 slope = vec2(height(p + e.xy) - h, height(p + e.yx) - h) / e.x;
		float lit = clamp(0.62 + dot(slope, vec2(0.62, 0.78)) * 0.55, 0.0, 1.25);  // light from the top left
		vec3 ink = vec3(0.06, 0.17, 0.20);

		vec3 sea = mix(vec3(0.05, 0.22, 0.31), vec3(0.27, 0.56, 0.57), smoothstep(-0.32, 0.0, h));
		float rings = abs(fract(sqrt(max(-h, 0.0)) * 14.0) - 0.5) * 2.0;  // waterlines along the coast
		sea = mix(sea, vec3(0.62, 0.80, 0.76), 0.5 * smoothstep(0.62, 0.95, rings) * smoothstep(-0.13, 0.0, h));

		vec3 ground = mix(vec3(0.50, 0.58, 0.33), vec3(0.70, 0.62, 0.38), smoothstep(-0.2, 0.3, noise(p * 1.3 + 20.0)));
		float trees = smoothstep(0.0, 0.08, noise(p * 1.7 + 60.0) + 0.35 * noise(p * 7.0));
		float crowns = 0.5 + 0.9 * noise(p * 26.0);
		ground = mix(ground, mix(vec3(0.13, 0.27, 0.20), vec3(0.33, 0.47, 0.27), crowns), trees * (1.0 - smoothstep(0.3, 0.42, h)));
		ground = mix(ground, mix(vec3(0.50, 0.39, 0.29), vec3(0.36, 0.31, 0.29), smoothstep(0.45, 0.8, h)), smoothstep(0.32, 0.46, h + 0.1 * noise(p * 12.0)));
		ground = mix(ground, vec3(0.96, 0.96, 0.92), smoothstep(0.93, 1.0, h + 0.25 * noise(p * 10.0)));
		float river = abs(noise(p * 0.8 + 90.0) + 0.2 * noise(p * 3.0));
		ground = mix(ground, vec3(0.20, 0.45, 0.52), (1.0 - smoothstep(0.012, 0.028, river)) * (1.0 - smoothstep(0.2, 0.32, h)));
		ground *= 0.45 + 0.8 * lit;
		// Gullies: strokes down the slopes, as on old maps. Snow only on the summits, or it would pass for cloud.
		float gully = abs(fract(dot(p, vec2(-0.78, 0.62)) * 9.0 + 2.5 * noise(p * 4.0)) - 0.5) * 2.0;
		ground = mix(ground, ink, 0.55 * smoothstep(0.55, 0.95, gully) * smoothstep(0.4, 0.6, h) * (1.0 - smoothstep(0.5, 0.95, lit)));
		ground = mix(vec3(0.90, 0.82, 0.60), ground, smoothstep(0.004, 0.03, h));  // beach

		vec3 color = mix(sea, ground, smoothstep(-0.003, 0.003, h));
		color = mix(color, ink, 0.6 * (1.0 - smoothstep(0.002, 0.007, abs(h))));
		COLOR.rgb = mix(color, vec3(0.50, 0.70, 0.76), 0.14);  // the air in between
	}
}
