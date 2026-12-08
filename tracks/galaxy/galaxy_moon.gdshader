// The moon's dust (UV = x, z metres): grey speckle, darker in the dips.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

varying float h;

void vertex() {
	h = VERTEX.y;
}

void fragment() {
	float n = hash(floor(UV * 1.5));
	vec3 col = mix(vec3(0.46, 0.44, 0.52), vec3(0.4, 0.38, 0.46), step(0.55, n));
	col *= 0.9 + 0.1 * smoothstep(12.0, 14.5, h);
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
