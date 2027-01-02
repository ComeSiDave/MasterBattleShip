shader_type canvas_item;
render_mode blend_disabled;
// Mountains that come through the clouds: a piece of a real massif, cut along their cells so that they make one range.
// Lit by the sun of the hour like the land and the clouds; their shadow falls on the clouds beside them.

uniform sampler2D tint : filter_linear_mipmap, repeat_disable;  // bare on the left, under snow on the right
uniform sampler2D form : filter_linear_mipmap, repeat_disable;  // slope x and y; height in the alpha
uniform vec2 peaks[16];  // their middles, in cells
uniform int count = 0;
uniform vec2 origin = vec2(0.0);  // where the sky begins on the massif, in cells
uniform vec2 cells = vec2(10.0);
uniform float spill = 0.4;  // how far past the grid they go on, before they dissolve into the paper
uniform vec3 c_light = vec3(1.0);  // the hour, see cloud_deck.gd
uniform vec3 c_half = vec3(0.8);
uniform vec3 c_shade = vec3(0.5);
uniform vec3 deep = vec3(0.3);
uniform vec2 sun = vec2(-0.62, -0.78);

const float ACROSS = 6.5;  // cells the massif covers
const float TALL = 1.5;  // cells, of a summit
const float SLANT = 0.72;  // how fast a ray of sun climbs

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 9871.7);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y) - 0.5;
}

// Valleys sink below the clouds, ridges stand out.
float crag(float a) {
	return 0.10 + 0.95 * smoothstep(0.15, 0.95, a);
}

// How much of the massif stands here: all of it over a mountain cell, nothing one cell away. Neighbours join.
float body(vec2 p) {
	p += 0.34 * vec2(noise(p * 2.3), noise(p * 2.3 + 19.0)) + 0.12 * vec2(noise(p * 7.0), noise(p * 7.0 + 5.0));
	float gap = 1.0;
	for (int i = 0; i < count; i++) {
		gap *= 1.0 - 0.96 * smoothstep(1.12, 0.05, length(p - peaks[i]));
	}
	return 1.0 - gap;
}

float high(vec2 p) {
	float b = body(p);
	return b < 0.02 ? 0.0 : b * crag(textureLod(form, (p + origin) / ACROSS, 1.0).a);
}

void fragment() {
	vec2 p = UV * (cells + 2.0 * spill) - spill;
	vec2 at = (p + origin) / ACROSS;
	float b = body(p);
	vec4 me = textureLod(form, at, 0.5);
	float h = b * crag(me.a);
	float dark = 0.0;
	for (int i = 1; i < 28; i++) {
		float d = float(i) * 0.06;
		dark = max(dark, smoothstep(0.0, 0.10, (high(p + sun * d) - max(h, 0.16)) * TALL - d * SLANT));
	}
	float foot = h + 0.09 * noise(p * 5.0) + 0.07 * noise(p * 15.0);  // the clouds lap it
	float rock = smoothstep(0.20, 0.27, foot);
	vec3 color = deep * 0.55;
	if (b > 0.02) {
		vec2 wide = vec2(0.5, 1.0);
		float snow = smoothstep(0.46, 0.60, h + 0.10 * noise(p * 9.0));
		vec3 paint = mix(textureLod(tint, at * wide, 0.5).rgb, textureLod(tint, at * wide + vec2(0.5, 0.0), 0.5).rgb, snow);
		vec3 n = vec3(me.xy * 2.0 - 1.0, 0.0);
		n.z = sqrt(max(0.05, 1.0 - dot(n.xy, n.xy)));
		vec2 lean = vec2(body(p + vec2(0.04, 0.0)) - body(p - vec2(0.04, 0.0)), body(p + vec2(0.0, 0.04)) - body(p - vec2(0.0, 0.04))) / 0.08;
		vec2 slope = n.xy / n.z * b * 1.25 + lean * crag(me.a) * 0.8;
		vec3 to = normalize(vec3(sun, 0.75));
		float lit = clamp(dot(normalize(vec3(-slope, 1.0)), to), 0.0, 1.0) / to.z;
		lit *= 1.0 - 0.75 * dark;
		paint *= mix(mix(deep, c_shade, 0.75) * 1.05, c_light, smoothstep(0.05, 1.25, lit));
		paint += c_light * 0.10 * (1.0 - snow) * smoothstep(1.0, 1.4, lit);
		paint = mix(paint, mix(c_shade, c_half, 0.6), 0.5 * (1.0 - smoothstep(0.20, 0.36, foot)));  // haze at its feet
		color = mix(color, paint, rock);
	}
	COLOR = vec4(color, max(rock, 0.55 * dark * (1.0 - rock)));
	vec2 out_by = max(max(-p, p - cells), 0.0);
	COLOR.a *= 1.0 - smoothstep(0.05, 0.8, length(out_by) / spill + 0.9 * noise(p * 11.0) * step(0.001, length(out_by)));
}
