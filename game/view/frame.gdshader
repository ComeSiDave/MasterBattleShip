shader_type canvas_item;
// Border of an old atlas plate around the board: carved brass moulding, aged paper, graduated scale.

uniform vec2 cells = vec2(12.0);  // board plus the one-cell margin on each side

const vec3 INK = vec3(0.055, 0.16, 0.19);
const float BRASS = 0.15;  // widths, in cells from the outer edge
const float SCALE = 0.84;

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
	vec2 far = cells - p;
	vec2 near = min(p, far);
	bool upright = near.x < near.y;  // left or right side
	float e = min(near.x, near.y);
	float along = upright ? p.y : p.x;
	float px = fwidth(p.x);
	float lit = (upright ? p.x < far.x : p.y < far.y) ? 1.0 : -1.0;  // the light comes from the top left

	// Paper: stains, fibres, darker towards the moulding.
	float age = noise(p * 0.9) + 0.5 * noise(p * 2.7 + 9.0);
	float fibre = noise(vec2(p.x * 9.0, p.y * 40.0)) + noise(vec2(p.x * 40.0, p.y * 9.0));
	vec3 color = vec3(0.91, 0.84, 0.68) + 0.07 * age + 0.035 * fibre;
	color = mix(color, vec3(0.62, 0.47, 0.29), 0.5 * (1.0 - smoothstep(BRASS, 0.42, e + 0.12 * age)));

	// Graduated scale: ink and paper blocks, two per cell, between two rules.
	float block = step(0.5, fract(along));
	float inside = smoothstep(SCALE - px, SCALE, e);
	float hatch = smoothstep(0.3, 0.6, abs(fract((p.x + p.y) * 13.0) - 0.5) * 2.0);
	color = mix(color, INK, inside * block * (0.75 + 0.2 * hatch));
	color = mix(color, INK, 1.0 - smoothstep(0.5, 1.3, abs(e - SCALE) / px));
	color = mix(color, INK, 0.7 * (1.0 - smoothstep(0.3, 1.1, abs(e - SCALE + 0.05) / px)));

	// Moulding: a round bead, hatched across on its shaded half.
	float t = e / BRASS;
	float slope = cos(t * 3.1416) * lit;
	vec3 brass = vec3(0.87, 0.64, 0.20) * (0.86 + 0.34 * slope);
	brass += 0.35 * smoothstep(0.55, 0.75, slope) * (1.0 - smoothstep(0.75, 0.95, slope));
	float cut = abs(fract(along * 7.0 + e * 2.0 * lit) - 0.5) * 2.0;
	brass = mix(brass, INK, 0.75 * smoothstep(0.0, 0.25, (0.15 - slope) * 0.9 - cut));
	brass = mix(brass, INK, 1.0 - smoothstep(0.6, 1.6, min(e, BRASS - e) / px));
	color = mix(color, brass, step(e, BRASS));
	color *= 1.0 - 0.35 * step(BRASS, e) * (1.0 - smoothstep(BRASS, BRASS + 0.1, e)) * step(0.0, lit);  // its shadow
	COLOR = vec4(color, 1.0);
}
