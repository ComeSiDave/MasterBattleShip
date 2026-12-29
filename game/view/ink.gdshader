shader_type canvas_item;
// Ink on skin: it never takes evenly.

varying vec2 at;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 9871.7);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y) - 0.5;
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	COLOR.a *= clamp(0.9 + 0.3 * noise(at / 14.0) + 0.3 * noise(at / 3.0) + 0.5 * noise(at / 0.7), 0.4, 1.0);
}
