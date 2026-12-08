// Rainbow Downhill's road. COLOR = the zone's paint; UV.x 0..1 across, UV.y
// metres along. Painted panels with white edge lines and a dashed centre.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform float road_width = 14.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void fragment() {
	float across = UV.x * road_width;
	float along = UV.y;
	float edge = min(UV.x, 1.0 - UV.x) * road_width;
	vec3 paint = COLOR.rgb;
	vec2 cell = floor(vec2(across / 3.5, along / 4.0));
	vec3 col = paint * (0.78 + 0.1 * hash(cell));
	vec2 g = fract(vec2(across / 3.5, along / 4.0));
	col *= 1.0 - 0.18 * step(0.96, max(g.x, g.y));
	if (edge < 0.55 && edge > 0.2) {
		col = vec3(0.97, 0.96, 1.0);
	} else if (edge <= 0.2) {
		col = paint * 0.55;
	} else if (abs(across - road_width * 0.5) < 0.14 && mod(along, 6.0) < 3.0) {
		col = vec3(0.98, 0.97, 0.92);
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
