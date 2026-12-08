// Rainbow Downhill's glass bridges: a see-through red-pink deck with a glowing
// grid, bright edges and chevrons pointing the way.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;

uniform float road_width = 14.0;

void fragment() {
	float across = UV.x * road_width;
	float along = UV.y;
	float edge = min(UV.x, 1.0 - UV.x) * road_width;
	vec2 g = fract(vec2(across, along) / 3.5);
	float grid = step(0.93, max(g.x, g.y));
	vec3 col = mix(vec3(0.95, 0.35, 0.4), vec3(1.0, 0.75, 0.8), grid);
	float a = mix(0.55, 0.9, grid);
	if (edge < 0.5) {
		col = vec3(1.0, 0.85, 0.9);
		a = 1.0;
	}
	float c = mod(along, 16.0);
	float v = abs(across - road_width * 0.5);
	if (c < 3.0 && abs(c - 1.5 - v * 0.35) < 0.35 && v < 3.0) {
		col = vec3(1.0, 0.95, 0.7);
		a = 1.0;
	}
	ALBEDO = col * 1.15;
	ALPHA = a;
}
