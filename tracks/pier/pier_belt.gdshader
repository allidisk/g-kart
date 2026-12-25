// A prize conveyor: a dark belt with glowing chevrons running along it.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform float way = 1.0;
uniform vec4 ink : source_color = vec4(0.3, 1.0, 0.55, 1.0);

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float v = UV.y - way * TIME * 6.0;
	float c = fract((v + way * x * 1.3) / 3.2);
	float on = step(c, 0.32) * step(x, 0.82);
	vec3 col = mix(vec3(0.13, 0.12, 0.28), ink.rgb, on);
	if (x > 0.93) {
		col = vec3(0.65, 0.66, 0.86);
	}
	ALBEDO = pow(col, vec3(2.2));
	EMISSION = ink.rgb * on * 0.8;
	ROUGHNESS = 1.0;
}
