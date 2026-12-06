shader_type spatial;
// Copied from Project Echo (shaders/aero_*.gdshader) for Heist Highway.
render_mode unshaded;
// A night view painted on the wall: aurora, stars, hills and a glass gleam.

uniform bool hills = true;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float along = world.x + world.z;
	vec3 color = mix(vec3(0.02, 0.1, 0.3), vec3(0.08, 0.5, 0.75), uv.y);
	for (int i = 0; i < 3; i++) {
		float k = float(i);
		float y = 0.25 + 0.12 * k + 0.06 * sin(along * (0.8 + 0.3 * k) + TIME * 0.15 + k);
		color += mix(vec3(0.1, 0.8, 0.5), vec3(0.2, 0.5, 1.0), k * 0.5) * 0.3 * exp(-pow((uv.y - y) * 9.0, 2.0));
	}
	vec2 sky = vec2(along, uv.y * 1.4) * 14.0;
	vec2 cell = floor(sky);
	vec2 spot = fract(sky) - vec2(0.3 + 0.4 * hash(cell + 3.0), 0.3 + 0.4 * hash(cell + 8.0));
	color += vec3(1.0) * step(0.75, hash(cell)) * (1.0 - uv.y) * smoothstep(0.16, 0.0, length(spot));
	float hill = 0.78 + 0.06 * sin(along * 0.9) + 0.02 * sin(along * 2.3);
	if (hills)
	color = mix(color, mix(vec3(0.3, 0.7, 0.2), vec3(0.05, 0.3, 0.15), uv.y), smoothstep(hill - 0.005, hill + 0.005, uv.y));
	color += vec3(1.0) * 0.1 * smoothstep(0.1, 0.0, abs(uv.x + uv.y * 0.6 - 0.75));
	ALBEDO = color * 0.45;
}
