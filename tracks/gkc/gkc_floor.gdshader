shader_type spatial;
render_mode diffuse_toon, specular_disabled;
// G-Kart Circuit's road surfaces and hall floors. COLOR.rgb is the base
// colour, COLOR.a the style (style / 16); UV.x runs across the road (0..1),
// UV.y along it (metres). Hall floors use the world position instead.
//  0 asphalt, white edge lines     1 ice (blue lines, sheen)
//  2 garden path (packed dirt)     3 street (yellow centre dashes)
//  4 boulevard (gold edge, glitter) 5 yard pavers
//  8 museum marble (checker)       9 tunnel / garage concrete
// 10 basement carpet              11 studio stage (light grid)
// 12 roof (gravel)

varying vec3 wp;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	int st = int(COLOR.a * 16.0 + 0.5);
	vec3 c = COLOR.rgb;
	float x = UV.x;
	float y = UV.y;
	float edge = 1.0 - smoothstep(0.012, 0.02, min(abs(x - 0.035), abs(x - 0.965)));
	float grain = noise(wp.xz * 1.7) * 0.5 + noise(wp.xz * 6.0) * 0.5;
	if (st == 0) {
		c *= 0.92 + grain * 0.12;
		c = mix(c, vec3(0.95), edge);
	} else if (st == 1) {
		c *= 0.94 + noise(wp.xz * 0.6) * 0.1;
		float line = 1.0 - smoothstep(0.006, 0.012, abs(x - 0.5));
		c = mix(c, vec3(0.85, 0.15, 0.15), line * 0.8);
		c = mix(c, vec3(0.25, 0.45, 0.95), edge * 0.8);
		c += vec3(pow(noise(wp.xz * 9.0), 8.0)) * 0.6;
	} else if (st == 2) {
		c *= 0.82 + grain * 0.3;
		c = mix(c, c * 0.75, smoothstep(0.42, 0.5, abs(x - 0.5)));
	} else if (st == 3) {
		c *= 0.92 + grain * 0.12;
		c = mix(c, vec3(0.95), edge);
		float dash = step(0.5, fract(y / 6.0)) * (1.0 - smoothstep(0.008, 0.014, abs(x - 0.5)));
		c = mix(c, vec3(1.0, 0.82, 0.2), dash);
	} else if (st == 4) {
		c *= 0.92 + grain * 0.1;
		c = mix(c, vec3(1.0, 0.8, 0.25), edge);
		float g = pow(hash(floor(wp.xz * 4.0)), 30.0);
		c += vec3(1.0, 0.85, 0.5) * g * 0.8;
	} else if (st == 5) {
		vec2 t = wp.xz / 1.6;
		vec2 f = abs(fract(t) - 0.5);
		float gap = step(0.44, max(f.x, f.y));
		c *= 0.9 + hash(floor(t)) * 0.16;
		c = mix(c, vec3(0.42, 0.55, 0.3), gap);
	} else if (st == 8) {
		vec2 t = floor(wp.xz / 3.0);
		float k = mod(t.x + t.y, 2.0);
		c = mix(c, c * vec3(0.78, 0.82, 0.9), k);
		c *= 0.95 + noise(wp.xz * 0.8) * 0.08;
	} else if (st == 9) {
		c *= 0.88 + grain * 0.16;
		vec2 f = abs(fract(wp.xz / 6.0) - 0.5);
		c *= 1.0 - step(0.485, max(f.x, f.y)) * 0.25;
	} else if (st == 10) {
		c *= 0.9 + noise(wp.xz * 12.0) * 0.14;
	} else if (st == 11) {
		vec2 f = abs(fract(wp.xz / 4.0) - 0.5);
		float g = step(0.47, max(f.x, f.y));
		float pulse = 0.5 + 0.5 * sin(TIME * 2.0 + floor(wp.x / 4.0) * 0.7 + floor(wp.z / 4.0) * 1.3);
		c = mix(c, mix(vec3(0.6, 0.3, 1.0), vec3(1.0, 0.8, 0.2), pulse), g * 0.7);
		EMISSION = mix(vec3(0.6, 0.3, 1.0), vec3(1.0, 0.8, 0.2), pulse) * g * 0.5;
	} else if (st == 12) {
		c *= 0.85 + grain * 0.25;
		c = mix(c, vec3(0.95), edge * 0.6);
	}
	ALBEDO = c;
	ROUGHNESS = st == 1 || st == 8 || st == 11 ? 0.25 : 0.9;
}
