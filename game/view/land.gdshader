shader_type canvas_item;
// Random land seen from very high, drawn like an old engraved map: ruled sea, inked coast, hatched mountains.

uniform sampler2D land : filter_linear, repeat_disable;  // r: coast level, g: mountains, b: river
uniform vec2 area = vec2(360.0);  // size in canvas units, so strokes keep the same pitch at every size

float ruled(vec2 p, float angle, float bend, float dark) {
	float line = abs(fract((p.x * sin(angle) + p.y * cos(angle) + bend) / 2.9) - 0.5) * 2.0;
	return clamp((dark - line) * 2.4 + 0.5, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * area;
	vec3 m = texture(land, UV).rgb;
	vec2 e = vec2(1.2 / 128.0, 0.0);
	float east = texture(land, UV + e.xy).g - texture(land, UV - e.xy).g;
	float south = texture(land, UV + e.yx).g - texture(land, UV - e.yx).g;
	float shade = clamp(0.5 + (east + south) * -3.2, 0.0, 1.0);  // light from the top left
	vec3 ink = vec3(0.08, 0.20, 0.22);

	vec3 sea = mix(vec3(0.13, 0.36, 0.43), vec3(0.24, 0.50, 0.54), smoothstep(-0.35, 0.0, m.r));
	sea = mix(sea, ink, 0.45 * ruled(p, 0.0, 0.0, 0.34));
	vec3 ground = mix(vec3(0.60, 0.62, 0.38), vec3(0.72, 0.56, 0.33), smoothstep(0.08, 0.5, m.g));
	ground = mix(ground, vec3(0.88, 0.82, 0.68), smoothstep(0.62, 0.95, m.g));
	ground *= mix(0.72, 1.12, 1.0 - shade);
	float relief = smoothstep(0.05, 0.25, m.g);
	ground = mix(ground, ink, 0.7 * relief * ruled(p, 0.5, m.g * 26.0, (shade - 0.42) * 1.7));
	float bed = abs(m.b) / max(fwidth(m.b), 0.0001);
	ground = mix(ground, vec3(0.16, 0.40, 0.47), (1.0 - smoothstep(1.0, 2.2, bed)) * (1.0 - relief));

	float coast = m.r / max(fwidth(m.r), 0.0001);
	vec3 color = mix(sea, ground, clamp(coast + 0.5, 0.0, 1.0));
	color = mix(color, ink, 0.85 * (1.0 - smoothstep(0.6, 1.8, abs(coast))));
	COLOR = vec4(color, 1.0);
}
