// The liner's inside walls (UV.x metres along, UV.y metres up): white panels,
// a navy skirting, a glowing cyan strip at 1 m and porthole-blue panels up top.
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

void fragment() {
	float x = UV.x;
	float y = UV.y;
	vec3 col = vec3(0.92, 0.93, 0.97);
	vec3 glow = vec3(0.0);
	if (fract(x / 4.0) > 0.97) {
		col = vec3(0.75, 0.78, 0.86);
	}
	if (y < 0.7) {
		col = vec3(0.16, 0.2, 0.4);
	} else if (y > 1.05 && y < 1.3) {
		col = vec3(0.45, 0.92, 1.0);
		glow = col * 1.1;
	} else if (y > 5.0 && y < 7.4) {
		vec2 c = vec2(fract(x / 6.0) - 0.5, (y - 6.2) / 6.0);
		if (length(c) < 0.16) {
			col = vec3(0.12, 0.16, 0.38);
			glow = vec3(0.1, 0.12, 0.3);
		}
	}
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = 1.0;
}
