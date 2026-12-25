// Neon Boardwalk's road. UV.x 0..1 across, UV.y metres along. UV2.x: 0 = the
// pier (scrubbed boards between pink neon tubes), 1 = the coaster (purple deck
// on wooden ties, with the ride's steel rails). UV2.y: the lift hill's chain,
// running up the middle.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform float road_width = 15.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void fragment() {
	float across = UV.x * road_width;
	float along = UV.y;
	float edge = min(UV.x, 1.0 - UV.x) * road_width;
	float mid = abs(across - road_width * 0.5);
	vec3 col;
	vec3 glow = vec3(0.0);
	if (UV2.x < 0.5) {
		// Boards across the road, 0.9 m each, a seam between.
		float b = along / 0.9;
		float f = fract(b);
		float w = fwidth(b);
		col = mix(vec3(0.79, 0.52, 0.33), vec3(0.87, 0.61, 0.4), hash(vec2(floor(b), floor((across + floor(b) * 2.3) / 5.0))));
		col = mix(col, vec3(0.5, 0.29, 0.22), (1.0 - smoothstep(0.05, 0.05 + w, min(f, 1.0 - f))) * clamp(1.4 - w * 2.0, 0.0, 1.0));
		if (edge < 0.36) {
			col = vec3(1.0, 0.36, 0.78);
			glow = col * 0.55;
		} else if (edge < 0.62) {
			col = vec3(0.36, 0.1, 0.32);
		} else if (mid < 0.16 && mod(along, 7.0) < 3.4) {
			col = vec3(1.0, 0.9, 0.55);
			glow = col * 0.4;
		}
	} else {
		// Wooden ties under a purple deck.
		float t = along / 1.6;
		float f = fract(t);
		float w = fwidth(t);
		col = mix(vec3(0.5, 0.26, 0.66), vec3(0.37, 0.17, 0.5), smoothstep(0.62 - w, 0.62 + w, f));
		float rail = min(abs(mid - 2.6), abs(mid - 5.2));
		if (rail < 0.17) {
			col = vec3(0.93, 0.93, 1.0);
			glow = col * 0.2;
		} else if (rail < 0.28) {
			col = vec3(0.24, 0.12, 0.34);
		}
		if (edge < 0.3) {
			col = vec3(0.98, 0.97, 1.0);
			glow = col * 0.35;
		}
		if (UV2.y > 0.5 && mid < 0.62) {
			float c = fract((along - TIME * 6.0) / 1.5);
			col = c < 0.55 ? vec3(1.0, 0.8, 0.3) : vec3(0.16, 0.1, 0.24);
			glow = c < 0.55 ? col * 0.5 : vec3(0.0);
		}
	}
	ALBEDO = pow(col, vec3(2.2));
	EMISSION = pow(max(glow, vec3(0.0)), vec3(2.2));
	ROUGHNESS = 1.0;
}
