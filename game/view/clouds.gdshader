shader_type canvas_item;
// Shows the cloud deck (cloud_deck.gd). Holes are not cut: the vapour thins out, dark hollows first, in
// ragged wisps, and closes again. Through them you see the land, with the shadow of the clouds on it.

uniform sampler2D sheet : filter_linear, repeat_disable;  // colours already multiplied by alpha
uniform vec4 holes[48];  // x, y, radius in cells, how clear 0..1
uniform int count = 0;
uniform vec2 cells = vec2(10.0);
uniform float now = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y) - 0.5;
}

// How far the vapour is gone, 0..1.
float thin(vec2 p) {
	float open = 0.0;
	for (int i = 0; i < count; i++) {
		open = max(open, holes[i].w * (1.0 - length(p - holes[i].xy) / holes[i].z));
	}
	return open;
}

void fragment() {
	vec4 puffs = texture(sheet, UV);
	vec3 cloud = puffs.rgb + (1.0 - puffs.a) * vec3(0.33, 0.56, 0.63);  // chinks between the puffs are in shade
	float alpha = 1.0;
	vec2 p = UV * cells;
	float open = thin(p);
	if (open > 0.0) {
		vec2 q = p - vec2(0.085, -0.04) * now;  // wisps go with the wind
		float wisps = noise(q * 3.0 + 7.0) * 0.55 + noise(q * 7.0) * 0.3 + noise(q * 15.0) * 0.15;
		float gone = smoothstep(0.12, 0.5, open * 1.5 + wisps * 0.55 * smoothstep(0.0, 0.2, open) + (0.75 - cloud.g) * 0.5 * smoothstep(0.0, 0.3, open));
		cloud = mix(cloud, vec3(0.93, 0.97, 0.95), 0.75 * smoothstep(0.0, 0.5, gone));  // thin vapour is bright
		alpha = 1.0 - gone;
		float cast = 0.5 * (1.0 - smoothstep(0.1, 0.5, thin(p - vec2(0.13, 0.17)) * 1.5));  // shadow of the rim on the land
		float all = alpha + (1.0 - alpha) * cast;
		cloud = (cloud * alpha + vec3(0.02, 0.09, 0.12) * (1.0 - alpha) * cast) / max(all, 0.001);
		alpha = all;
	}
	COLOR = vec4(cloud, alpha);
}
