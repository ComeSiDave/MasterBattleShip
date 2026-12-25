shader_type canvas_item;
// The table the board lies on: an old sheet of map paper, stained and darker towards the edges.

uniform vec2 area = vec2(440.0, 790.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 9871.7);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y) - 0.5;
}

void fragment() {
	vec2 p = UV * area / 36.0;
	float stain = noise(p * 0.35) + 0.5 * noise(p * 0.9 + 7.0) + 0.25 * noise(p * 2.3 + 3.0);
	float fibre = noise(vec2(p.x * 6.0, p.y * 26.0)) + noise(vec2(p.x * 26.0, p.y * 6.0));
	vec3 color = vec3(0.80, 0.70, 0.52) + 0.10 * stain + 0.03 * fibre;
	vec2 rim = min(p, area / 36.0 - p);
	float edge = 1.0 - smoothstep(0.0, 2.6, min(rim.x + 0.8, rim.y) + stain * 1.4);
	COLOR = vec4(mix(color, vec3(0.50, 0.37, 0.22), 0.55 * edge), 1.0);
}
