// Night over the bay (Arlo 2's boardwalk sky): bands of deep blue to purple,
// a warm glow on the horizon, stars and a crescent moon.
shader_type sky;

uniform vec3 moon_dir = vec3(-0.62, 0.42, 0.66);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void sky() {
	float h = EYEDIR.y;
	vec3 top = vec3(0.035, 0.03, 0.16);
	vec3 mid = vec3(0.13, 0.05, 0.3);
	vec3 low = vec3(0.3, 0.13, 0.42);
	vec3 rim = vec3(0.5, 0.2, 0.46);
	// Soft steps, like the game's dithered bands.
	vec3 col = mix(rim, low, smoothstep(0.03, 0.07, h));
	col = mix(col, mid, smoothstep(0.17, 0.23, h));
	col = mix(col, top, smoothstep(0.42, 0.52, h));
	if (h < 0.0) {
		col = vec3(0.05, 0.1, 0.25);
	}
	vec2 p = vec2(atan(EYEDIR.x, EYEDIR.z) * 32.0, asin(clamp(h, -1.0, 1.0)) * 46.0);
	vec2 cell = floor(p);
	float seed = hash(cell);
	if (seed > 0.86 && h > 0.06 && h < 0.93) {
		vec2 at = cell + 0.25 + 0.5 * vec2(hash(cell + 3.0), hash(cell + 7.0));
		float r = 0.045 + 0.06 * hash(cell + 11.0);
		float tw = 0.75 + 0.25 * sin(TIME * (1.0 + 2.0 * seed) + seed * 90.0);
		col += vec3(1.0, 1.0, 0.9) * smoothstep(r, r * 0.4, length(p - at)) * tw;
	}
	vec3 m = normalize(moon_dir);
	vec3 side = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
	vec2 q = vec2(dot(EYEDIR, side), dot(EYEDIR, cross(side, m)));
	if (dot(EYEDIR, m) > 0.0) {
		float disc = smoothstep(0.062, 0.058, length(q));
		float bite = smoothstep(0.052, 0.056, length(q - vec2(0.026, 0.016)));
		col = mix(col, vec3(1.0, 0.98, 0.86), disc * bite);
		col += vec3(0.25, 0.2, 0.32) * smoothstep(0.3, 0.0, length(q)) * 0.5;
	}
	COLOR = pow(max(col, vec3(0.0)), vec3(2.2));
}
