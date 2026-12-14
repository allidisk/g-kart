shader_type spatial;
// Robin's coat (GAME_DESIGN.md "Robin's humanoid form"): worn cloth on the
// outside; the inside is a universe of its own. Wherever the lining shows you
// look into deep space: stars, nebulae, galaxies and planets, as if through a
// window (sampled by view direction, so it shifts with the camera like real
// distance). Never explained, just a look.
render_mode cull_disabled, diffuse_toon, specular_toon;

uniform vec3 cloth : source_color = vec3(0.5, 0.41, 0.33);
uniform float hem_band = 0.12; // darker band at the bottom (object-space y)
uniform float turn_speed = 0.02;

varying float obj_y;

void vertex() {
	obj_y = VERTEX.y;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

// Bright points: one star per cell at most.
float stars(vec3 dir, float scale, float chance) {
	vec3 p = dir * scale;
	vec3 cell = floor(p);
	float h = hash(cell);
	if (h > chance) {
		return 0.0;
	}
	vec3 at = cell + vec3(hash(cell + 3.1), hash(cell + 7.7), hash(cell + 1.3));
	float d = length(p - at);
	return smoothstep(0.12, 0.0, d) * (0.5 + 0.5 * hash(cell + 9.2));
}

// Coordinates on the plane facing `centre`, for things placed in the sky.
vec2 local(vec3 dir, vec3 centre) {
	vec3 side = normalize(cross(centre, vec3(0.0, 1.0, 0.1)));
	vec3 up = cross(side, centre);
	return vec2(dot(dir, side), dot(dir, up)) / max(dot(dir, centre), 0.001);
}

// A spiral galaxy seen at a slant.
vec3 galaxy(vec3 dir, vec3 centre, float size, float tilt, vec3 tint, float t) {
	if (dot(dir, centre) < 0.5) {
		return vec3(0.0);
	}
	vec2 q = local(dir, centre) / size;
	q.y /= tilt;
	float r = length(q);
	float a = atan(q.y, q.x);
	float arms = 0.5 + 0.5 * cos(2.0 * a - log(r + 0.001) * 5.0 + t);
	float body = exp(-r * 3.0) * (0.35 + 0.65 * arms) + exp(-r * 18.0) * 1.5;
	return tint * body;
}

// A round planet with a lit side.
vec3 planet(vec3 dir, vec3 centre, float size, vec3 colour) {
	if (dot(dir, centre) < 0.5) {
		return vec3(0.0);
	}
	vec2 q = local(dir, centre) / size;
	float r = length(q);
	if (r > 1.0) {
		return colour * 0.25 * smoothstep(1.15, 1.0, r); // thin glow
	}
	vec3 n = vec3(q, sqrt(1.0 - r * r));
	float lit = clamp(dot(n, normalize(vec3(-0.6, 0.5, 0.6))), 0.0, 1.0);
	float bands = 0.85 + 0.15 * sin(q.y * 14.0 + q.x * 2.0);
	return colour * (0.08 + 0.9 * lit) * bands;
}

vec3 universe(vec3 dir) {
	float t = TIME * turn_speed;
	float c = cos(t);
	float s = sin(t);
	dir = vec3(c * dir.x - s * dir.z, dir.y, s * dir.x + c * dir.z);
	vec3 col = mix(vec3(0.01, 0.005, 0.04), vec3(0.06, 0.02, 0.12), fbm(dir * 2.0));
	float cloud = fbm(dir * 3.5 + vec3(4.0));
	float cloud2 = fbm(dir * 5.0 + vec3(11.0));
	col += vec3(0.55, 0.15, 0.75) * smoothstep(0.45, 0.8, cloud) * 0.9;
	col += vec3(0.1, 0.45, 0.8) * smoothstep(0.5, 0.85, cloud2) * 0.7;
	float twinkle = 0.75 + 0.25 * sin(TIME * 3.0 + dir.x * 40.0);
	col += vec3(1.0, 0.95, 0.9) * stars(dir, 35.0, 0.45) * 2.5 * twinkle;
	col += vec3(0.8, 0.85, 1.0) * stars(dir, 90.0, 0.5) * 1.5;
	col += galaxy(dir, normalize(vec3(0.5, 0.3, 0.8)), 0.32, 0.45, vec3(1.0, 0.8, 0.6), t * 4.0);
	col += galaxy(dir, normalize(vec3(-0.7, -0.2, 0.4)), 0.22, 0.8, vec3(0.6, 0.75, 1.0), -t * 3.0);
	col += galaxy(dir, normalize(vec3(0.1, -0.6, -0.8)), 0.26, 0.35, vec3(1.0, 0.6, 0.9), t * 5.0);
	col += planet(dir, normalize(vec3(-0.3, 0.4, 0.85)), 0.14, vec3(0.95, 0.6, 0.35));
	col += planet(dir, normalize(vec3(0.8, -0.1, 0.2)), 0.06, vec3(0.45, 0.8, 0.9));
	col += planet(dir, normalize(vec3(-0.5, 0.1, -0.85)), 0.08, vec3(0.7, 0.55, 0.95));
	return col;
}

void fragment() {
	if (FRONT_FACING) {
		float band = smoothstep(hem_band + 0.02, hem_band, obj_y + 2.75);
		ALBEDO = mix(cloth, cloth * 0.7, band);
		ROUGHNESS = 1.0;
	} else {
		vec3 dir = normalize(mat3(INV_VIEW_MATRIX) * VERTEX);
		ALBEDO = vec3(0.0);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		EMISSION = universe(dir) * 2.2;
	}
}
