shader_type canvas_item;
// A nautical chart on skin, darker and uneven towards the edges of the screen. It never stretches: past its own size it goes on mirrored.

uniform sampler2D chart : filter_linear, repeat_disable;
uniform bool torn = false;  // a loose sheet, with worn edges
uniform float left = 0.0;
uniform float top = 0.0;  // where the chart starts, so that its rays meet under the compass rose

const vec2 SHEET = vec2(440.0, 1000.0);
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
	vec2 uv = mod(abs((at - vec2(left, top)) / SHEET), 2.0);
	vec3 color = texture(chart, 1.0 - abs(1.0 - uv)).rgb;
	vec2 far = at / max(UV, vec2(0.0001)) - at;
	float rim = min(min(at.x, at.y), min(far.x, far.y)) + 16.0 * noise(at / 30.0) + 7.0 * noise(at / 9.0);
	COLOR = vec4(mix(color, vec3(0.41, 0.25, 0.13), 0.5 * pow(clamp(1.0 - rim / 34.0, 0.0, 1.0), 2.4)), 1.0);
	if (torn) {
		float edge = min(min(at.x, at.y), far.x) - 4.0 - 7.0 * noise(at / 38.0) - 4.0 * noise(at / 7.0) - 1.5 * noise(at / 2.0);
		COLOR.rgb *= mix(0.62, 1.0, smoothstep(0.0, 3.5, edge));
		COLOR.a = smoothstep(-0.6, 0.6, edge);
	}
}
