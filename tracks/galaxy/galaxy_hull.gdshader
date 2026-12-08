// The liner's sides (UV.x metres round, UV.y height): white, a navy band
// along the waterline-ish keel, a gold pinstripe and rows of lit windows.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

void fragment() {
	float x = UV.x;
	float y = UV.y;
	vec3 col = vec3(0.95, 0.96, 0.99);
	vec3 glow = vec3(0.0);
	if (y < -2.0) {
		col = vec3(0.16, 0.21, 0.42);
	} else if (y < -1.5) {
		col = vec3(1.0, 0.79, 0.24);
	}
	for (int row = 0; row < 2; row++) {
		float wy = 2.0 + float(row) * 3.4;
		if (abs(y - wy) < 0.7 && fract(x / 3.0) < 0.6) {
			col = vec3(1.0, 0.9, 0.55);
			glow = col * 0.9;
		}
	}
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = 1.0;
}
