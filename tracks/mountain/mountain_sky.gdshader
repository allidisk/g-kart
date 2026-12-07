// Mount Bingit's bright winter sky: deep blue overhead, pale at the
// horizon, a low sun with a soft halo, and a few drifting cloud puffs.
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.2, 0.45, 0.85);
uniform vec3 horizon_color : source_color = vec3(0.78, 0.88, 0.98);
uniform vec3 ground_color : source_color = vec3(0.85, 0.9, 0.96);
uniform vec3 sun_dir = vec3(-0.45, 0.42, 0.78);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, smoothstep(0.0, 0.6, h));
	if (h < 0.0) {
		col = ground_color;
	} else if (!AT_CUBEMAP_PASS) {
		vec2 uv = d.xz / (h + 0.25) * 1.4 + vec2(TIME * 0.004, 0.0);
		float cl = noise(uv) * 0.6 + noise(uv * 2.3) * 0.3 + noise(uv * 5.0) * 0.1;
		cl = smoothstep(0.45, 1.0, cl) * smoothstep(0.03, 0.25, h) * 0.8;
		col = mix(col, vec3(1.0), cl * 0.9);
	}
	vec3 s = normalize(sun_dir);
	float sd = max(dot(d, s), 0.0);
	col += vec3(1.0, 0.92, 0.75) * (pow(sd, 600.0) * 3.0 + pow(sd, 12.0) * 0.25);
	COLOR = col;
}
