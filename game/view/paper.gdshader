shader_type canvas_item;
// A nautical chart on skin, darker and uneven towards the edges of the screen. It never stretches: past its own size it goes on mirrored.

uniform sampler2D chart : filter_linear, repeat_disable;
uniform bool torn = false;  // seen through a tear in the chart above
uniform vec2 hub;  // where the tear starts
uniform float rip = 0.0;  // how far it has gone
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

// How far inside the hole a point is; negative outside.
float hole(vec2 p, vec2 size) {
	float rough = 11.0 * noise(p / 55.0) + 6.0 * noise(p / 17.0) + 3.0 * noise(p / 5.0) + 1.2 * noise(p / 1.8);
	float tear = rip * (1.0 + 0.5 * noise(hub / 9.0 + normalize(p - hub + 0.01) * 2.2)) - length(p - hub);
	return min(min(min(p.x, p.y), min(size.x - p.x, size.y - p.y)) - 13.0, tear) - rough;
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
		vec2 size = at + far;
		float open = hole(at, size);
		float wide = 1.0 + 13.0 * pow(clamp(noise(at / 40.0 + 40.0) + 0.5, 0.0, 1.0), 2.2) + 3.0 * noise(at / 5.0) + 1.5 * noise(at / 1.7);
		float under = hole(at - vec2(4.0, 7.0), size);  // the light comes from the top left
		vec3 ink = vec3(0.20, 0.13, 0.08);  // drawn with the pen, like the buttons: outline of the tear, back of the paper, hatched shadow
		float w = wide * 0.8 + 1.5;
		vec3 core = vec3(0.72, 0.61, 0.43) + 0.07 * noise(at / 2.0);  // no lighter than this, or it glows against the dimmed chart
		float hatch = smoothstep(0.55, 0.8, abs(fract((at.x - at.y) / 3.6 + 0.5 * noise(at / 9.0)) - 0.5) * 2.0);
		float deep = 15.0 * (1.0 - smoothstep(0.0, 15.0, under)) + 7.0 * noise(at / 6.0);
		COLOR.rgb *= mix(0.8, 1.0, smoothstep(-2.0, 17.0, under));
		COLOR.rgb = mix(COLOR.rgb, ink, 0.7 * hatch * smoothstep(3.0, 7.0, deep));
		COLOR.rgb = mix(core, COLOR.rgb, smoothstep(-0.6, 0.6, open));
		float line = 0.9 + 1.0 * noise(at / 11.0);
		COLOR.rgb = mix(COLOR.rgb, ink, 0.9 * (1.0 - smoothstep(line, line + 0.8, abs(open))));
		COLOR.rgb = mix(COLOR.rgb, ink, 0.75 * (1.0 - smoothstep(0.3, 1.1, abs(open + w - 0.8))));
		COLOR.a = smoothstep(-0.6, 0.6, open + w) * step(0.5, rip);
	}
}
