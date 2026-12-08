// The pool: bright blue with drifting ripples.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

void fragment() {
	vec2 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	float r = sin(p.x * 0.8 + TIME * 1.3) * sin(p.y * 0.7 - TIME * 1.1);
	vec3 col = mix(vec3(0.12, 0.6, 0.92), vec3(0.45, 0.85, 1.0), smoothstep(0.55, 0.9, r));
	ALBEDO = col;
	EMISSION = col * 0.25;
}
