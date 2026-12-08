// Galaxy Cruise's road. UV.x 0..1 across, UV.y metres along from the start.
// Aboard the ship: dark deck panels, glowing cyan edge strips and a dashed
// centre line. The star bridge (`glass`): a glowing glass deck with a grid.
// The moon (`moon`): a dusty pale track. The spar and the corkscrew
// (`spar`): steel plates with yellow-and-black edges.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform float road_width = 14.0;
uniform vec2 glass = vec2(0.0);
uniform vec2 moon = vec2(0.0);
uniform vec2 spar = vec2(0.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

bool inside(float a, vec2 r) {
	return a >= r.x && a < r.y;
}

void fragment() {
	float x = UV.x;
	float along = UV.y;
	float across = x * road_width;
	float edge = min(x, 1.0 - x) * road_width;   // metres from the nearer edge
	vec3 col;
	vec3 glow = vec3(0.0);
	if (inside(along, glass)) {
		vec2 g = fract(vec2(across, along) / 3.5);
		float grid = step(0.94, max(g.x, g.y));
		col = mix(vec3(0.12, 0.36, 0.52), vec3(0.3, 0.75, 0.95), grid);
		col += vec3(0.05, 0.1, 0.14) * hash(floor(vec2(across, along) / 3.5));
		if (edge < 0.45) {
			col = vec3(0.6, 0.98, 1.0);
			glow = col * 1.2;
		}
		// Chevrons pointing the way, every 18 m.
		float c = mod(along, 18.0);
		float v = abs(across - road_width * 0.5);
		if (c < 3.0 && abs(c - 1.5 - v * 0.35) < 0.35 && v < 3.0) {
			col = vec3(0.75, 1.0, 1.0);
			glow = col * 0.8;
		}
	} else if (inside(along, moon)) {
		float n = hash(floor(vec2(across, along) * 1.3));
		col = mix(vec3(0.6, 0.58, 0.66), vec3(0.55, 0.53, 0.6), step(0.6, n));
		if (edge < 0.5) {
			col = vec3(0.95, 0.94, 0.98);
		}
		if (abs(across - road_width * 0.5) < 0.12 && mod(along, 6.0) < 3.0) {
			col = vec3(0.98, 0.82, 0.4);
		}
	} else if (inside(along, spar)) {
		vec2 g = fract(vec2(across / 3.5, along / 2.2));
		float seam = step(0.95, max(g.x, g.y));
		col = mix(vec3(0.44, 0.46, 0.53), vec3(0.28, 0.29, 0.35), seam);
		col *= 0.94 + 0.08 * hash(floor(vec2(across / 3.5, along / 2.2)));
		if (edge < 0.7) {
			col = mod(along + across, 2.0) < 1.0 ? vec3(0.98, 0.78, 0.15) : vec3(0.1, 0.1, 0.12);
		}
	} else {
		vec2 g = fract(vec2(across / 3.5, along / 3.5));
		float seam = step(0.96, max(g.x, g.y));
		col = mix(vec3(0.27, 0.29, 0.38), vec3(0.17, 0.18, 0.25), seam);
		if (edge < 0.45) {
			col = vec3(0.45, 0.92, 1.0);
			glow = col * 0.9;
		} else if (abs(across - road_width * 0.5) < 0.12 && mod(along, 6.0) < 3.0) {
			col = vec3(0.98, 0.9, 0.5);
		}
	}
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = 1.0;
}
