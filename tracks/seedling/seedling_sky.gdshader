// Rocket Run's sky: a bright toon sky to match Project Seedling's look.
// - a blue gradient with a pale band at the horizon,
// - puffy cel-shaded clouds (flat white tops, lavender shade, a soft ink rim)
//   that drift slowly,
// - the sun with a ringed halo,
// - two layers of rolling hills round the horizon (far ones hazy).
// The reflection/ambient cubemap gets just the gradient (cheap, and no
// clouds ghosting in shiny things).
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.27, 0.6, 0.95);
uniform vec3 horizon_color : source_color = vec3(0.79, 0.93, 1.0);
uniform vec3 warm_color : source_color = vec3(1.0, 0.9, 0.78);
uniform vec3 cloud_light : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shade : source_color = vec3(0.8, 0.84, 0.97);
uniform vec3 cloud_ink : source_color = vec3(0.56, 0.64, 0.86);
uniform vec3 hill_far : source_color = vec3(0.6, 0.8, 0.86);
uniform vec3 hill_near : source_color = vec3(0.42, 0.7, 0.55);
uniform vec3 ground_color : source_color = vec3(0.38, 0.68, 0.27);
/** How much sky the clouds cover (lower = more cloud). */
uniform float cloud_cover = 0.57;
uniform float cloud_scale = 0.75;
uniform float drift = 0.012;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Puffy: big rounded lumps first, little bumps on their edges.
float clouds(vec2 p) {
	float v = noise(p) * 0.62;
	v += noise(p * 2.03 + 7.1) * 0.24;
	v += noise(p * 4.1 + 2.3) * 0.1;
	v += noise(p * 8.3 + 5.7) * 0.04;
	return v;
}

// Hill outline (height above the horizon) round the azimuth.
float hills(vec2 dir, float seed, float base, float amp) {
	// (Sampled round a circle, so there is no seam behind you.)
	float h = noise(dir * 2.2 + seed) * 0.6 + noise(dir * 5.5 + seed * 2.0) * 0.3 + noise(dir * 12.0 + seed * 3.0) * 0.1;
	return base + h * amp;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 sun_dir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(0.3, 0.8, 0.5));
	float sun_dot = dot(d, sun_dir);

	vec3 col = mix(horizon_color, top_color, smoothstep(0.0, 0.55, h));
	// A warm glow toward the sun.
	col = mix(col, warm_color, pow(max(sun_dot, 0.0), 6.0) * 0.35);

	if (AT_CUBEMAP_PASS) {
		COLOR = h < 0.0 ? mix(horizon_color, ground_color, smoothstep(0.0, -0.2, h)) : col;
	} else {
		// Sun: a disc and two soft rings.
		col = mix(col, vec3(1.0, 0.98, 0.9), smoothstep(0.9975, 0.9982, sun_dot));
		col += vec3(1.0, 0.95, 0.8) * smoothstep(0.985, 0.996, sun_dot) * 0.25;
		col += vec3(1.0, 0.95, 0.8) * (smoothstep(0.955, 0.962, sun_dot) - smoothstep(0.964, 0.971, sun_dot)) * 0.12;

		// Clouds, on a flat layer overhead (so they bunch up toward the horizon).
		if (h > 0.0) {
			vec2 uv = d.xz / (h + 0.32) * cloud_scale + vec2(TIME * drift, TIME * drift * 0.35);
			float n = clouds(uv);
			// Light from the sun side: the shade is the cloud a step toward the sun.
			vec2 toward = normalize(sun_dir.xz + vec2(0.0001)) * 0.09;
			float ns = clouds(uv + toward);
			float body = smoothstep(cloud_cover, cloud_cover + 0.012, n);
			float lit = smoothstep(cloud_cover + 0.035, cloud_cover + 0.05, ns);
			vec3 cc = mix(cloud_shade, cloud_light, lit);
			// Soft ink rim round the edge.
			float rim = smoothstep(cloud_cover - 0.002, cloud_cover + 0.006, n) - smoothstep(cloud_cover + 0.006, cloud_cover + 0.02, n);
			cc = mix(cc, cloud_ink, clamp(rim, 0.0, 1.0) * 0.6);
			// Thin out far away so the horizon stays clean.
			float fade = smoothstep(0.08, 0.3, h);
			col = mix(col, cc, body * fade);
		}

		// Rolling hills round the horizon: hazy far ones, greener near ones.
		vec2 ring = normalize(d.xz + vec2(0.00001));
		float far = hills(ring, 3.0, 0.035, 0.09);
		float near = hills(ring, 11.0, 0.015, 0.05);
		if (h < far) {
			col = mix(hill_far, horizon_color, 0.25);
		}
		if (h < near) {
			col = hill_near;
			// A lighter lip along the top of the near hills.
			col = mix(col, hill_near * 1.18, smoothstep(near - 0.004, near, h));
		}
		if (h < 0.0) {
			col = mix(hill_near, ground_color, smoothstep(0.0, -0.08, h));
		}
		COLOR = col;
	}
}
