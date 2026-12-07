// Hop's House surfaces (the house is giant: everything's toy scale), one look
// per style:
// 0 carpet    - the bedroom's deep purple carpet (from Hop's room).
// 1 tiles     - the kitchen's cream-and-blue checker.
// 2 rug       - the living room's rug, wine with a pale border pattern.
// 3 boards    - the hallway's wooden floorboards.
// 4 cardboard - Hop's taped-down cardboard race track: brown, corrugated,
//               marker-pen edges and a dashed centre line, tape at the joins.
// 5 blanket   - the bed's green blanket, quilted.
// 6 book      - a library book's cloth cover.
// 7 laundry   - a heap of clothes.
// UV.x 0..1 across (width metres wide), UV.y metres along.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform int style = 0;
uniform float width = 16.0;
uniform vec3 tint : source_color = vec3(1.0);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float x = UV.x * width;
	float edge = min(x, width - x);
	float along = UV.y;
	vec3 color = vec3(0.5);
	float rough = 0.9;
	float spec = 0.2;
	if (style == 0) {
		float n = noise(world.xz * 2.5) * 0.5 + noise(world.xz * 13.0) * 0.5;
		color = mix(vec3(0.1, 0.08, 0.2), vec3(0.16, 0.13, 0.3), n);
	} else if (style == 1) {
		vec2 t = world.xz / 11.2;
		float c = mod(floor(t.x) + floor(t.y), 2.0);
		vec2 f = abs(fract(t) - 0.5);
		float grout = smoothstep(0.47, 0.49, max(f.x, f.y));
		color = mix(vec3(0.9, 0.87, 0.76), vec3(0.32, 0.5, 0.78), c);
		color = mix(color, vec3(0.55, 0.52, 0.48), grout);
		rough = 0.35;
		spec = 0.5;
	} else if (style == 2) {
		vec2 c = world.xz - vec2(308.0, 175.0);
		float n = noise(world.xz * 3.0);
		color = mix(vec3(0.42, 0.12, 0.16), vec3(0.5, 0.16, 0.2), n);
		float ring = abs(fract(max(abs(c.x) / 1.6, abs(c.y)) / 9.0) - 0.5);
		color = mix(color, vec3(0.9, 0.78, 0.55), smoothstep(0.44, 0.48, ring) * 0.8);
	} else if (style == 3) {
		vec2 b = vec2(world.x / 7.0, world.z / 2.8);
		b.x += hash(vec2(0.0, floor(b.y))) * 7.0;
		vec2 f = abs(fract(b) - 0.5);
		float seam = smoothstep(0.47, 0.495, f.y) + smoothstep(0.49, 0.498, f.x);
		float grain = noise(vec2(world.x * 0.6, world.z * 6.0));
		color = mix(vec3(0.5, 0.33, 0.2), vec3(0.62, 0.42, 0.26), hash(floor(b)) * 0.5 + grain * 0.5);
		color = mix(color, vec3(0.2, 0.12, 0.07), clamp(seam, 0.0, 1.0) * 0.8);
		rough = 0.6;
		spec = 0.4;
	} else if (style == 4) {
		float flute = 0.5 + 0.5 * sin(along * 3.0);
		float n = noise(world.xz * 0.6);
		color = mix(vec3(0.62, 0.45, 0.27), vec3(0.7, 0.52, 0.32), n * 0.7 + flute * 0.15);
		// Marker edges and dashed centre line (wobbly, hand-drawn).
		float wob = (noise(vec2(along * 0.4, 3.0)) - 0.5) * 0.25;
		color = mix(color, vec3(0.06), 1.0 - smoothstep(0.5, 0.7, edge + wob));
		float dash = step(0.45, fract(along / 7.0));
		color = mix(color, vec3(0.98, 0.95, 0.85), (1.0 - smoothstep(0.22, 0.32, abs(x - width * 0.5) + wob)) * dash);
		// Tape over the joins between sheets.
		float tape = 1.0 - smoothstep(0.9, 1.0, abs(fract(along / 24.0) - 0.5) * 24.0);
		color = mix(color, vec3(0.93, 0.88, 0.7), tape * 0.85);
		rough = 0.95;
		spec = 0.1;
	} else if (style == 5) {
		vec2 q = world.xz / 5.6;
		vec2 f = abs(fract(q) - 0.5);
		float stitch = smoothstep(0.45, 0.48, max(f.x, f.y)) * step(0.5, fract((world.x + world.z) * 1.4));
		float puff = 1.0 - length(f) * 0.6;
		color = vec3(0.18, 0.48, 0.33) * (0.8 + puff * 0.3);
		color = mix(color, vec3(0.1, 0.3, 0.2), stitch);
	} else if (style == 6) {
		float n = noise(world.xz * 8.0);
		color = mix(vec3(0.62, 0.12, 0.1), vec3(0.7, 0.16, 0.12), n);
		color = mix(color, vec3(0.95, 0.78, 0.3), (1.0 - smoothstep(0.6, 0.8, edge)) * 0.9);
		color = mix(color, vec3(0.95, 0.78, 0.3), (1.0 - smoothstep(0.1, 0.2, abs(fract(along / 9.0) - 0.5) * 9.0 - 3.8)) * 0.0);
	} else {
		float n = noise(world.xz * 0.5);
		float stripe = step(0.5, fract((world.x * 0.7 + world.z * 0.3 + noise(world.xz * 0.2) * 6.0) / 3.0));
		color = mix(vec3(0.3, 0.45, 0.75), vec3(0.85, 0.85, 0.9), stripe);
		color = mix(color, vec3(0.85, 0.35, 0.35), smoothstep(0.55, 0.7, n));
	}
	ALBEDO = color * tint;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
