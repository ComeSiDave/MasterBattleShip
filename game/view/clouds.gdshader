shader_type canvas_item;
// Shows the cloud deck (cloud_deck.gd). Chinks between the puffs are filled with shade, except in the holes
// that missiles and falling ships leave: there the land shows, with the shadow of the clouds on it.

uniform sampler2D sheet : filter_linear, repeat_disable;  // colours already multiplied by alpha
uniform sampler2D tear : filter_linear, repeat_disable, hint_default_white;  // distance from a hole, in cells
uniform vec2 cells = vec2(10.0);

void fragment() {
	vec4 puffs = texture(sheet, UV);
	float hole = 1.0 - smoothstep(0.46, 0.54, texture(tear, UV).r);
	float cast = 0.5 * texture(sheet, UV - vec2(0.1, 0.14) / cells).a + 0.3 * texture(sheet, UV - vec2(0.05, 0.07) / cells).a;
	vec4 below = mix(vec4(0.33, 0.56, 0.63, 1.0), vec4(0.02, 0.09, 0.12, cast), hole);
	float alpha = puffs.a + (1.0 - puffs.a) * below.a;
	COLOR = vec4((puffs.rgb + (1.0 - puffs.a) * below.a * below.rgb) / max(alpha, 0.001), alpha);
}
