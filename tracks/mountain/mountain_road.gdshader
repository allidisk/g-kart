// Mount Bingit's surfaces, one look per style:
// 0 snow road  - packed snow, pale blue-grey, with tyre ruts and red-white edge poles' paint.
// 1 ice road   - the lake's ice where the course crosses it, orange marker dashes either side.
// 2 concrete   - the avalanche shed's floor, damp and grey.
// 3 cobbles    - the village streets and the lodge plaza, snow in the joints.
// 4 lake ice   - the open ice of the frozen lake (cracks, deep blue patches).
// 5 timber     - the ski jump's run-up deck.
// UV.x 0..1 across (width metres wide), UV.y metres along.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform int style = 0;
uniform float width = 16.0;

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
	vec3 color = vec3(0.8);
	float rough = 0.8;
	float spec = 0.3;
	if (style == 0) {
		float n = noise(world.xz * 0.7) * 0.5 + noise(world.xz * 5.0) * 0.5;
		color = mix(vec3(0.74, 0.8, 0.88), vec3(0.88, 0.92, 0.97), n);
		// Ruts: two worn lanes either side of the middle.
		float c = abs(x - width * 0.5);
		float rut = smoothstep(1.4, 0.4, abs(c - 3.2)) + smoothstep(1.2, 0.3, abs(c - 6.0)) * 0.6;
		color = mix(color, vec3(0.6, 0.67, 0.78), rut * 0.45 * (0.6 + 0.4 * noise(world.xz * 2.0)));
		float stripe = (1.0 - smoothstep(0.35, 0.45, edge)) * step(0.5, fract(along / 4.0));
		color = mix(color, vec3(0.86, 0.2, 0.2), stripe);
		rough = 0.85;
		spec = 0.35;
	} else if (style == 1 || style == 4) {
		float n = noise(world.xz * 0.15) * 0.6 + noise(world.xz * 1.1) * 0.4;
		color = mix(vec3(0.3, 0.58, 0.82), vec3(0.58, 0.82, 0.95), n);
		// Cracks.
		vec2 g = world.xz * 0.35 + vec2(noise(world.xz * 0.5) * 2.0);
		vec2 f = abs(fract(g) - 0.5);
		float crack = 1.0 - smoothstep(0.0, 0.025, min(f.x, f.y));
		color = mix(color, vec3(0.95, 0.98, 1.0), crack * 0.5 * step(0.5, hash(floor(g))));
		// Snow dusting.
		color = mix(color, vec3(0.93, 0.96, 1.0), smoothstep(0.55, 0.8, noise(world.xz * 0.3 + 7.0)) * 0.6);
		if (style == 1) {
			float dash = step(0.5, fract(along / 5.0));
			float mark = (1.0 - smoothstep(0.4, 0.55, edge)) * dash;
			color = mix(color, vec3(1.0, 0.55, 0.12), mark);
		}
		rough = 0.25;
		spec = 0.8;
	} else if (style == 2) {
		float n = noise(world.xz * 0.9) * 0.5 + noise(world.xz * 8.0) * 0.5;
		color = mix(vec3(0.42, 0.43, 0.47), vec3(0.52, 0.53, 0.57), n);
		float joint = 1.0 - smoothstep(0.03, 0.06, abs(fract(along / 6.0) - 0.5) * 6.0 - 2.9);
		color *= 1.0 - 0.0 * joint;
		float line = (1.0 - smoothstep(0.12, 0.17, abs(x - width * 0.5))) * step(fract(along / 6.0), 0.55);
		color = mix(color, vec3(0.95, 0.8, 0.2), line);
		rough = 0.6;
	} else if (style == 3) {
		vec2 c = world.xz / vec2(0.9, 0.6);
		c.x += floor(c.y) * 0.5;
		vec2 f = abs(fract(c) - 0.5);
		float grout = smoothstep(0.41, 0.48, max(f.x, f.y));
		float tone = hash(floor(c));
		color = mix(vec3(0.46, 0.4, 0.38), vec3(0.6, 0.53, 0.48), tone);
		color = mix(color, vec3(0.92, 0.95, 1.0), grout);
		color = mix(color, vec3(0.92, 0.95, 1.0), smoothstep(0.6, 0.85, noise(world.xz * 0.4)) * 0.7);
		rough = 0.8;
	} else {
		vec2 b = vec2(along / 0.5, x / 3.0);
		b.y += hash(vec2(floor(b.x), 1.0)) * 3.0;
		vec2 f = abs(fract(b) - 0.5);
		float seam = smoothstep(0.42, 0.48, f.x) + smoothstep(0.485, 0.495, f.y);
		float grain = noise(vec2(along * 0.7, x * 6.0));
		color = mix(vec3(0.55, 0.35, 0.2), vec3(0.7, 0.48, 0.28), hash(floor(b)) * 0.6 + grain * 0.4);
		color = mix(color, vec3(0.28, 0.16, 0.08), clamp(seam, 0.0, 1.0) * 0.7);
		color = mix(color, vec3(0.92, 0.95, 1.0), (1.0 - smoothstep(0.8, 1.6, edge)) * 0.8);
		rough = 0.6;
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
