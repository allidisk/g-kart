// Red Carpet Runway's night: deep violet overhead, warm city glow low down
// (the premiere lights the whole sky up), twinkling stars, a thin moon.
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.03, 0.02, 0.12);
uniform vec3 horizon_color : source_color = vec3(0.22, 0.1, 0.32);
uniform vec3 city_glow : source_color = vec3(1.0, 0.55, 0.35);
uniform vec3 ground_color : source_color = vec3(0.05, 0.04, 0.08);
uniform vec3 moon_dir = vec3(0.5, 0.45, -0.74);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, smoothstep(0.0, 0.55, h));
	col += city_glow * exp(-max(h, 0.0) * 14.0) * 0.4;
	if (AT_CUBEMAP_PASS) {
		COLOR = h < 0.0 ? ground_color : col;
	} else {
		if (h > 0.0) {
			vec2 uv = d.xz / (h + 0.25) * 60.0;
			vec2 cell = floor(uv);
			vec2 spot = fract(uv) - vec2(0.3 + 0.4 * hash(cell + 3.0), 0.3 + 0.4 * hash(cell + 8.0));
			float twinkle = 0.6 + 0.4 * sin(TIME * (1.0 + hash(cell) * 3.0) + hash(cell + 5.0) * 6.0);
			col += vec3(1.0, 0.95, 0.85) * step(0.87, hash(cell)) * smoothstep(0.1, 0.0, length(spot)) * smoothstep(0.05, 0.3, h) * twinkle;
			// A crescent moon.
			vec3 m = normalize(moon_dir);
			float md = dot(d, m);
			vec3 m2 = normalize(m + vec3(0.012, 0.008, 0.0));
			float disc = smoothstep(0.99935, 0.9995, md) * (1.0 - smoothstep(0.99935, 0.9995, dot(d, m2)));
			col = mix(col, vec3(1.0, 0.96, 0.85), disc);
			col += vec3(0.9, 0.7, 1.0) * pow(max(md, 0.0), 400.0) * 0.25;
		} else {
			col = ground_color;
		}
		COLOR = col;
	}
}
