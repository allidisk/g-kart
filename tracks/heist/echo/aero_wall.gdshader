shader_type spatial;
// Copied from Project Echo (shaders/aero_*.gdshader) for Heist Highway.
// Glossy white walls with aqua and leaf swooshes and bubbles. Never touches NORMAL: sonar
// reads normals, and the blind must not be able to see the decoration.

varying vec3 world;
varying vec3 face;
uniform float wall_scale = 1.0;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = abs(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float band(float y, float at, float width) {
	return smoothstep(width, 0.0, abs(y - at));
}

void fragment() {
	float along = face.x > face.z ? world.z : world.x;
	float up = world.y / wall_scale;   // (G-Kart: taller walls, same bands)
	vec3 color = mix(vec3(0.3, 0.72, 0.92), vec3(0.97, 1.0, 1.0), smoothstep(0.0, 2.4, up));
	float one = 0.85 + 0.28 * sin(along * 0.55) + 0.1 * sin(along * 1.3 + 1.0);
	float two = 1.05 + 0.34 * sin(along * 0.42 + 2.0);
	color = mix(color, vec3(0.02, 0.55, 0.95), 0.95 * band(up, one, 0.36));
	color = mix(color, vec3(0.35, 0.8, 0.1), 0.95 * band(up, two - 0.25, 0.2));
	color = mix(color, vec3(1.0), 0.8 * band(up, one + 0.2, 0.05));
	vec2 cell = vec2(along, up) * 0.9;
	vec2 id = floor(cell);
	vec2 at = fract(cell) - vec2(0.3 + 0.4 * hash(id), 0.3 + 0.4 * hash(id + 7.0));
	float radius = 0.06 + 0.16 * hash(id + 3.0);
	float d = length(at);
	float bubble = step(0.45, hash(id + 11.0)) * (smoothstep(radius, radius - 0.02, d) * 0.12 + smoothstep(0.025, 0.0, abs(d - radius)) * 0.5);
	color = mix(color, vec3(1.0), bubble);
	ALBEDO = color;
	ROUGHNESS = 0.4;
	SPECULAR = 0.25;
}
