// Weathered boards: the pier beside the road (darker), 1.2 m each, with nail
// heads. World space, so every deck lines up. `floor_kind`: 0 boards,
// 1 the dodgems' steel floor, 2 the arcade's carpet.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform int floor_kind = 0;
varying vec3 at;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	vec3 col;
	vec3 glow = vec3(0.0);
	if (floor_kind == 1) {
		vec2 g = p / 4.0;
		vec2 f = min(fract(g), 1.0 - fract(g));
		float w = max(fwidth(g.x), fwidth(g.y));
		col = mod(floor(g.x) + floor(g.y), 2.0) < 1.0 ? vec3(0.2, 0.26, 0.5) : vec3(0.25, 0.32, 0.6);
		col = mix(col, vec3(0.5, 0.6, 0.9), 1.0 - smoothstep(0.02, 0.02 + w, min(f.x, f.y)));
	} else if (floor_kind == 2) {
		// Arcade carpet: dark, with neon squiggles and dots.
		vec2 c = floor(p / 3.0);
		vec2 f = fract(p / 3.0) - 0.5;
		float k = hash(c);
		float shape = k < 0.4 ? abs(length(f) - 0.22) - 0.05 : (k < 0.75 ? abs(f.y - 0.12 * sin(f.x * 14.0)) - 0.05 + step(0.34, abs(f.x)) : length(f) - 0.1);
		vec3 ink = k < 0.33 ? vec3(1.0, 0.36, 0.78) : (k < 0.66 ? vec3(0.3, 0.9, 1.0) : vec3(1.0, 0.85, 0.35));
		col = mix(vec3(0.17, 0.13, 0.38), ink, smoothstep(0.03, 0.0, shape));
		glow = col * 0.25;
	} else {
		float b = p.y / 1.2;
		float f = fract(b);
		float w = fwidth(b);
		float len = floor((p.x + floor(b) * 3.7) / 6.0);
		col = mix(vec3(0.42, 0.25, 0.24), vec3(0.5, 0.31, 0.27), hash(vec2(floor(b), len)));
		col = mix(col, vec3(0.24, 0.13, 0.18), (1.0 - smoothstep(0.05, 0.05 + w, min(f, 1.0 - f))) * clamp(1.4 - w * 2.0, 0.0, 1.0));
	}
	ALBEDO = pow(col, vec3(2.2));
	EMISSION = pow(max(glow, vec3(0.0)), vec3(2.2));
	ROUGHNESS = 1.0;
}
