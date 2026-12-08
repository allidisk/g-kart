// The ceiling inside the liner (UV = x, z metres): grey with light panels.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

void fragment() {
	vec2 f = fract(UV / 8.0);
	vec3 col = vec3(0.4, 0.42, 0.5);
	vec3 glow = vec3(0.0);
	if (abs(f.x - 0.5) < 0.18 && abs(f.y - 0.5) < 0.06) {
		col = vec3(1.0, 0.97, 0.88);
		glow = col * 1.2;
	}
	ALBEDO = col;
	EMISSION = glow;
}
