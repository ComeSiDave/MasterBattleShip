shader_type canvas_item;
// Land far below: a painted map of a real place, lit by the same sun as the clouds. Slopes that turn away are in
// shade and every ridge throws its shadow. Lit only where a hole lets it be seen.

uniform sampler2D tint : filter_linear_mipmap, repeat_disable;
uniform sampler2D form : filter_linear_mipmap, repeat_disable;  // slope x and y; height in the alpha, which compression leaves alone
uniform vec4 holes[64];  // x, y, radius in cells, how clear 0..1
uniform int count = 0;
uniform vec2 cells = vec2(10.0);
uniform vec2 across = vec2(24.0, 18.0);  // cells the map covers
uniform vec2 origin = vec2(0.0);  // which piece of it is below, in cells
uniform vec3 c_light = vec3(1.0);  // the hour, see cloud_deck.gd
uniform vec3 c_shade = vec3(0.5);
uniform vec3 deep = vec3(0.3);
uniform vec2 sun = vec2(-0.62, -0.78);

const float TALL = 1.6;  // cells, of the highest peak
const float SLANT = 0.75;  // how fast a ray of sun climbs

void fragment() {
	vec2 p = UV * cells;
	vec2 at = (p + origin) / across;
	vec3 paint = texture(tint, at).rgb;  // out of the branch, which has no mipmaps
	float far = max(0.0, log2(fwidth(at.x) * float(textureSize(form, 0).x)));
	bool seen = false;
	for (int i = 0; i < count; i++) {
		seen = seen || length(p - holes[i].xy) < holes[i].z;
	}
	if (seen) {
		vec4 me = textureLod(form, at, far);
		vec2 n = me.xy * 2.0 - 1.0;
		vec3 to = normalize(vec3(sun, 0.62));
		float lit = clamp(dot(vec3(-n, sqrt(max(0.0, 1.0 - dot(n, n)))), to), 0.0, 1.0) / to.z;  // 1 on flat ground
		float dark = 0.0;
		for (int i = 1; i < 20; i++) {
			float d = float(i) * 0.075;
			dark = max(dark, smoothstep(0.0, 0.14, (textureLod(form, at + sun * d / across, far).a - me.a) * TALL - d * SLANT));
		}
		lit *= 1.0 - 0.8 * dark;
		// Water mirrors the sky, not the sun.
		vec3 bright = mix(c_light, vec3(dot(c_light, vec3(0.333))), 0.65 * smoothstep(0.0, 0.25, paint.b - paint.r));
		paint *= mix(mix(deep, c_shade, 0.7) * 1.05, bright * 1.02, smoothstep(0.05, 1.05, lit));
		paint += c_light * 0.16 * smoothstep(1.1, 1.6, lit);
	}
	COLOR = vec4(paint, 1.0);
}
