shader_type canvas_item;
// A nautical chart on skin, darker and uneven towards the edges of the screen. It never stretches: past its own size it goes on mirrored.

uniform sampler2D chart : filter_linear, repeat_disable;
uniform bool torn = false;  // seen through a tear in the chart above
uniform bool slip = false;  // a small piece lying on the chart: creased, lit from above, with its shadow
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
		float open = hole(at, at + far);
		float fray = open + 6.0 * noise(at / 14.0) + 3.0 * noise(at / 4.0);
		COLOR.rgb = mix(COLOR.rgb, COLOR.rgb * vec3(0.80, 0.64, 0.46), 1.0 - smoothstep(1.0, 17.0, fray));  // browned with age
		COLOR.rgb = mix(COLOR.rgb, vec3(0.42, 0.28, 0.16), 0.85 * (1.0 - smoothstep(0.8, 3.0, open + 1.6 * noise(at / 7.0))));  // the dark is the very edge: nothing lies past it
		COLOR.a = smoothstep(-0.7, 0.7, open) * step(0.5, rip);
		if (slip) {
			vec2 size = at + far;
			vec2 p = at + vec2(left, top);
			float lit = 0.0;  // the paper is not flat: waves, wrinkles, grain
			lit += 1.5 * (noise(p / 46.0 + 0.06) - noise(p / 46.0));
			lit += 1.1 * (abs(noise(p / 21.0 + 0.09)) - abs(noise(p / 21.0)));
			lit += 0.10 * noise(p / 1.6) + 0.08 * noise(p / vec2(9.0, 1.3));
			float fold = at.x - size.x * 0.36 - 5.0 * noise(at / 24.0) - 0.05 * at.y;  // it was kept folded in a pocket
			float other = at.y - size.y * 0.56 - 4.0 * noise(at / 30.0) + 0.03 * at.x;
			lit += 0.16 * exp(-abs(fold - 2.0) / 3.5) - 0.24 * exp(-abs(fold + 1.5) / 3.0) + 0.14 * exp(-abs(other - 2.0) / 3.5) - 0.2 * exp(-abs(other + 1.5) / 3.0);
			float rise = open - hole(at + vec2(-2.5, -3.0), size);
			lit += clamp(-rise, -2.0, 2.0) * 0.10 * (1.0 - smoothstep(2.0, 11.0, open));  // the torn edge curls up
			COLOR.rgb *= 1.0 + lit;
			float stain = smoothstep(0.16, 0.34, noise(p / 37.0 + 7.0)) * 0.22;
			COLOR.rgb = mix(COLOR.rgb, COLOR.rgb * vec3(0.78, 0.62, 0.42), stain);
			float shade = 0.5 * smoothstep(-5.0, 4.0, hole(at - vec2(4.0, 6.0), size));
			COLOR = vec4(mix(vec3(0.07, 0.05, 0.04), COLOR.rgb, COLOR.a), max(COLOR.a, shade));
		}
	}
}
