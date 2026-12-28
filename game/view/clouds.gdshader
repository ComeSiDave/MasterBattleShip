shader_type canvas_item;
// Shows the cloud deck (cloud_deck.gd). The puffs open the holes themselves (puffs.gdshader); here the chinks
// between them stop being filled, so you see the land, with the shadow of the clouds on it.

uniform sampler2D sheet : filter_linear, repeat_disable;  // colours already multiplied by alpha
uniform vec4 holes[48];  // x, y, radius in cells, how clear 0..1
uniform int count = 0;
uniform vec2 cells = vec2(10.0);

// 1 in the middle of a hole, 0 away from it.
float hole(vec2 p) {
	float open = 0.0;
	for (int i = 0; i < count; i++) {
		float gap = holes[i].z * smoothstep(0.35, 1.0, holes[i].w);
		open = max(open, smoothstep(0.35, 0.6, holes[i].w) * (1.0 - smoothstep(gap, gap + 0.3, length(p - holes[i].xy))));
	}
	return open;
}

void fragment() {
	vec4 puffs = texture(sheet, UV);
	float chink = 1.0 - puffs.a;
	float open = hole(UV * cells);
	vec3 shade = vec3(0.36, 0.54, 0.57);  // chinks between the puffs are in shade, SHADE in puffs.gdshader
	float cast = 0.55 * texture(sheet, UV - vec2(0.13, 0.17) / cells).a;  // shadow of the rim on the land
	vec3 under = mix(shade, vec3(0.02, 0.09, 0.12) * cast, open);  // multiplied by alpha, like the puffs
	float alpha = puffs.a + chink * mix(1.0, cast, open);
	COLOR = vec4((puffs.rgb + chink * under) / max(alpha, 0.001), alpha);
}
