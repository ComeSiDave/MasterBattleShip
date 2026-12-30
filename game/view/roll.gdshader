shader_type canvas_item;
// The end of a chart still rolled up: a tube of old skin, worn along its edge, with the coils showing at both ends.

uniform sampler2D chart : filter_linear, repeat_enable;
uniform vec2 size = vec2(400.0, 40.0);
uniform float turned = 0.0;  // how far it has rolled, in pixels

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 9871.7);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y) - 0.5;
}

void fragment() {
	vec2 at = UV * size;
	float side = min(at.x, size.x - at.x);  // from the nearer end
	float r = size.y * 0.5 - 7.0;  // room below for the shadow
	float middle = r + 1.0 + 1.6 * noise(vec2(at.x / 70.0, 3.0));  // no tube of skin is straight
	float thick = r - 1.5 + 1.8 * noise(vec2(at.x / 45.0, 9.0));
	float y = (at.y - middle) / thick;  // -1 top, 1 bottom
	float deep = r * 0.42;  // the end is a circle seen almost from the side
	float bow = deep * sqrt(max(0.0, 1.0 - y * y));
	float body = smoothstep(0.0, 1.2, side - deep + bow) * smoothstep(1.0, 0.93, abs(y));

	float around = asin(clamp(y, -1.0, 1.0));
	vec3 skin = texture(chart, vec2(at.x / 440.0, (around * r + turned) / 1000.0)).rgb;
	float light = 0.42 + 0.68 * pow(max(0.0, cos(around + 0.55)), 0.8);
	light += 0.10 * noise(vec2(at.x / 26.0, y * 2.0)) + 0.06 * noise(at / vec2(5.0, 1.5));
	vec3 color = skin * light;
	float lip = y - 0.38 - 0.16 * noise(vec2(at.x / 22.0, 1.0)) - 0.10 * noise(vec2(at.x / 6.0, 5.0));  // the free edge of the skin, torn
	color *= 1.0 - 0.5 * smoothstep(0.16, 0.0, lip) * step(0.0, lip);
	color = mix(color, vec3(0.93, 0.83, 0.60), 0.45 * smoothstep(0.07, 0.0, abs(lip + 0.04)));

	// The coils, on the ellipse at each end.
	vec2 end = vec2((side - deep) / deep, y);
	float far = length(end);
	if (far < 1.0) {
		float coil = fract(far * 3.2 - atan(end.y, end.x) / TAU);
		vec3 cut = mix(vec3(0.86, 0.72, 0.47), vec3(0.24, 0.14, 0.08), smoothstep(0.55, 0.75, coil) * smoothstep(1.0, 0.9, coil));
		cut *= 0.65 + 0.35 * far;
		color = mix(color, cut, smoothstep(1.0, 0.9, far));
		body = max(body, smoothstep(1.0, 0.92, far));
	}
	float shadow = 0.5 * smoothstep(size.y, size.y - 13.0, at.y) * step(middle, at.y) * smoothstep(0.0, 14.0, side);
	COLOR = vec4(mix(vec3(0.10, 0.06, 0.03), color, body), max(body, shadow));
}
