shader_type spatial;
// Copied from Project Echo (shaders/aero_*.gdshader) for Heist Highway.
// Polished tiles. Flat normals only, so the sonar view sees a plain floor.

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 tile = world.xz / 1.5;
	vec2 f = abs(fract(tile) - 0.5);
	float grout = smoothstep(0.475, 0.49, max(f.x, f.y));
	float checker = mod(floor(tile.x) + floor(tile.y), 2.0);
	vec3 color = mix(vec3(0.12, 0.45, 0.62), vec3(0.2, 0.56, 0.7), checker);
	float ring = length(world.xz) * 0.18;
	color = mix(color, vec3(0.4, 0.8, 0.3), 0.5 * smoothstep(0.12, 0.0, abs(fract(ring) - 0.5) - 0.02));
	color = mix(color, vec3(0.88, 0.98, 1.0), grout * 0.7);
	ALBEDO = color * 0.75;
	ROUGHNESS = mix(0.1, 0.4, grout);
	SPECULAR = 0.6;
}
