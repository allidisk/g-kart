// Deep space all round: dark blue-black, purple and teal nebula clouds, a
// band of the galaxy, and stars that twinkle.
shader_type sky;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 col = vec3(0.012, 0.016, 0.05);
	// The galaxy's band across the sky.
	float band = exp(-pow(dot(d, normalize(vec3(0.3, 0.9, 0.2))) * 3.2, 2.0));
	// Nebula clouds from layered waves on the direction itself: smooth
	// everywhere, no seams, no pinching straight up or down.
	vec3 q = d * 3.0;
	float neb = sin(q.x * 1.7 + sin(q.y * 2.3 + q.z)) * sin(q.z * 1.3 + sin(q.x * 1.9 - q.y));
	neb += 0.5 * sin(q.y * 3.1 + sin(q.z * 2.7 + q.x * 1.4)) * sin(q.x * 2.9 - q.z * 1.1);
	neb = neb * 0.35 + 0.5;
	float neb2 = sin(q.z * 2.1 + sin(q.x * 1.6 + 2.0)) * sin(q.y * 1.8 + sin(q.z * 2.2 - 1.0)) * 0.5 + 0.5;
	col += vec3(0.32, 0.12, 0.42) * band * smoothstep(0.35, 0.9, neb) * 0.8;
	col += vec3(0.08, 0.3, 0.38) * smoothstep(0.5, 0.95, neb2) * 0.35;
	col += vec3(0.5, 0.45, 0.6) * band * 0.08;
	if (!AT_CUBEMAP_PASS) {
		vec3 s3 = d * 90.0;
		vec3 c3 = floor(s3);
		vec2 cell = c3.xy + c3.z * vec2(17.1, 31.7);
		vec3 off = vec3(hash(cell + 3.0), hash(cell + 8.0), hash(cell + 13.0)) * 0.6 + 0.2;
		vec2 spot = vec2(length(fract(s3) - off), 0.0);
		float tw = 0.6 + 0.4 * sin(TIME * (1.0 + hash(cell) * 3.0) + hash(cell + 5.0) * 6.0);
		float star = step(0.86 - band * 0.08, hash(cell)) * smoothstep(0.09, 0.0, length(spot)) * tw;
		col += vec3(1.0, 0.96, 0.9) * star;
		// The far sun.
		vec3 sd = normalize(vec3(-0.5, 0.55, 0.65));
		float sdot = max(dot(d, sd), 0.0);
		col += vec3(1.0, 0.9, 0.7) * (smoothstep(0.9993, 0.9996, sdot) * 3.0 + pow(sdot, 300.0) * 0.6);
	}
	COLOR = col;
}
