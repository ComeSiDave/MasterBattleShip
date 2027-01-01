shader_type canvas_item;
// Shows the cloud deck (cloud_deck.gd). The puffs open the holes themselves (puffs.gdshader); here the chinks
// between them stop being filled, so you see the land, with the shadow of the clouds on it.
// Past the grid the clouds go on for a little, mirrored, and dissolve into the paper.

uniform sampler2D sheet : filter_linear, repeat_disable;  // colours already multiplied by alpha
uniform vec4 holes[64];  // x, y, radius in cells, how clear 0..1
uniform int count = 0;
uniform vec2 cells = vec2(10.0);
uniform float spill = 0.6;  // how far they go on, in cells
uniform vec3 deep = vec3(0.36, 0.54, 0.57);  // chinks between the puffs are in shade, see light.gdshader
uniform vec2 sun = vec2(-0.62, -0.78);

varying vec2 at;  // on the screen

// 1 in the middle of a hole, 0 away from it.
float hole(vec2 p) {
	float open = 0.0;
	for (int i = 0; i < count; i++) {
		float gap = holes[i].z * smoothstep(0.35, 1.0, holes[i].w);
		open = max(open, smoothstep(0.35, 0.6, holes[i].w) * (1.0 - smoothstep(gap, gap + 0.3, length(p - holes[i].xy))));
	}
	return open;
}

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
	vec2 p = UV * (cells + 2.0 * spill) - spill;
	vec2 uv = 1.0 - abs(1.0 - abs(p / cells));
	vec4 puffs = texture(sheet, uv);
	float chink = 1.0 - puffs.a;
	float open = hole(p);
	float cast = 0.55 * texture(sheet, uv + sun * 0.22 / cells).a;  // shadow of the rim on the land
	vec3 under = mix(deep, vec3(0.02, 0.09, 0.12) * cast, open);  // multiplied by alpha, like the puffs
	float alpha = puffs.a + chink * mix(1.0, cast, open);
	vec3 color = (puffs.rgb + chink * under) / max(alpha, 0.001);
	color *= vec3(1.0, 0.97, 0.91) * (1.0 + 0.09 * noise(at / 0.8) + 0.05 * noise(at / 5.0));  // printed on the skin
	float out_by = length(max(max(-p, p - cells), 0.0)) / spill;
	float ragged = out_by + 0.8 * noise(at / 9.0) + 0.4 * noise(at / 3.0) + 0.35 * noise(at / 1.2);
	color = mix(color, vec3(0.77, 0.67, 0.48), 0.45 * min(out_by, 1.0));
	COLOR = vec4(color, alpha * (1.0 - smoothstep(0.0, 0.85, ragged) * step(0.0001, out_by)) * step(out_by, 1.0));
}
