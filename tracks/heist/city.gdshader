// Heist Highway's far-off city: plain boxes with a grid of lit windows.
// Seen only from a distance, so it's all done here: dark walls tinted per
// building (INSTANCE_CUSTOM.r), windows in a grid on the walls (some lit warm,
// some cool, most dark), a flat dark roof. Unshaded, so the night stays dark
// round them and the windows glow.
shader_type spatial;
render_mode unshaded;

varying vec3 world;
varying vec3 wnormal;
varying float seed;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	seed = INSTANCE_CUSTOM.r;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 wall = mix(vec3(0.05, 0.07, 0.13), vec3(0.11, 0.13, 0.2), seed);
	if (wnormal.y > 0.5) {
		ALBEDO = wall * 0.7;
	} else {
		// Along the wall: x or z, whichever the face runs along.
		float u = abs(wnormal.x) > 0.5 ? world.z : world.x;
		vec2 cell = vec2(u / 3.2, world.y / 3.6);
		vec2 f = fract(cell);
		float window = step(0.25, f.x) * step(f.x, 0.75) * step(0.3, f.y) * step(f.y, 0.8);
		float h = hash(floor(cell) + seed * 91.0);
		vec3 lit = h > 0.9 ? vec3(0.55, 0.85, 1.0) : vec3(1.0, 0.82, 0.5);
		float on = step(0.6, h);
		vec3 col = wall;
		col = mix(col, vec3(0.08, 0.1, 0.16), window);
		col = mix(col, lit * 1.3, window * on);
		ALBEDO = col;
	}
}
