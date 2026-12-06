// Heist Highway's night sky, in the colours of Project Echo's museum
// windows (aero_window): deep blue to aqua, slow aurora ribbons, stars, a
// big soft moon, and a warm city glow low on the horizon.
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.01, 0.04, 0.14);
uniform vec3 horizon_color : source_color = vec3(0.06, 0.3, 0.48);
uniform vec3 city_glow : source_color = vec3(0.55, 0.45, 0.6);
uniform vec3 ground_color : source_color = vec3(0.04, 0.05, 0.08);
uniform vec3 moon_dir = vec3(-0.45, 0.42, 0.79);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, smoothstep(0.0, 0.6, h));
	col += city_glow * exp(-max(h, 0.0) * 18.0) * 0.35;
	if (AT_CUBEMAP_PASS) {
		COLOR = h < 0.0 ? ground_color : col;
	} else {
		if (h > 0.0) {
			// Aurora: three wavy ribbons across the sky.
			vec2 ring = normalize(d.xz + vec2(0.00001));
			float az = atan(ring.y, ring.x);
			for (int i = 0; i < 3; i++) {
				float k = float(i);
				float wave = 0.32 + 0.1 * k + 0.07 * sin(az * (2.0 + k) + TIME * 0.05 + k * 1.7) + 0.03 * sin(az * 7.0 - TIME * 0.08);
				float ribbon = exp(-pow((h - wave) * 11.0, 2.0)) * (0.55 + 0.45 * noise(vec2(az * 6.0 + k * 3.0, TIME * 0.06)));
				col += mix(vec3(0.1, 0.8, 0.5), vec3(0.2, 0.5, 1.0), k * 0.5) * ribbon * 0.4;
			}
			// Stars (fewer near the horizon glow).
			vec2 uv = d.xz / (h + 0.25) * 60.0;
			vec2 cell = floor(uv);
			vec2 spot = fract(uv) - vec2(0.3 + 0.4 * hash(cell + 3.0), 0.3 + 0.4 * hash(cell + 8.0));
			float twinkle = 0.7 + 0.3 * sin(TIME * (1.0 + hash(cell) * 3.0) + hash(cell + 5.0) * 6.0);
			col += vec3(1.0) * step(0.86, hash(cell)) * smoothstep(0.1, 0.0, length(spot)) * smoothstep(0.03, 0.25, h) * twinkle;
			// The moon, with a soft halo and a couple of craters.
			vec3 m = normalize(moon_dir);
			float md = dot(d, m);
			float disc = smoothstep(0.99935, 0.9995, md);
			vec3 moon = vec3(0.92, 0.96, 1.0);
			vec3 side = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
			vec3 up = cross(side, m);
			vec2 mp = vec2(dot(d, side), dot(d, up)) / 0.035;
			float crater = smoothstep(0.24, 0.2, length(mp - vec2(0.3, 0.2))) + smoothstep(0.16, 0.12, length(mp - vec2(-0.35, -0.25)));
			moon = mix(moon, vec3(0.75, 0.82, 0.92), clamp(crater, 0.0, 1.0));
			col = mix(col, moon, disc);
			col += vec3(0.5, 0.65, 1.0) * pow(max(md, 0.0), 300.0) * 0.4;
		}
		if (h < 0.0) {
			col = ground_color;
		}
		COLOR = col;
	}
}
