shader_type canvas_item;
render_mode blend_mul;
// Printed on the chart: the skin, its stains and its rays show through the ink.

uniform float ink = 0.76;  // how much of it the skin took

void fragment() {
	vec4 plate = texture(TEXTURE, UV);
	COLOR = vec4(mix(vec3(1.0), plate.rgb, plate.a * ink), 1.0);
}
