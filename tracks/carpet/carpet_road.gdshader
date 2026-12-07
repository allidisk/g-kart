// Red Carpet Runway's floors, one look per style:
// 0 red carpet  - deep red pile with a gold trim either side.
// 1 street      - night asphalt, yellow dashed centre line, white edges.
// 2 plaza       - warm pale paving stones (the after-party).
// 3 lobby       - polished black-and-cream marble checker, gold inlay lines.
// 4 aisle       - dark theatre floor with a red runner down the middle.
// 5 stage       - honey wooden boards.
// 6 backstage   - scuffed grey concrete with yellow tape lines.
// 7 pavement    - grey paving slabs (everything off the road outside).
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
	vec3 color = vec3(0.5);
	float rough = 0.8;
	float spec = 0.3;
	vec3 glow = vec3(0.0);
	if (style == 0) {
		float pile = noise(world.xz * 9.0) * 0.5 + noise(world.xz * 31.0) * 0.5;
		color = mix(vec3(0.5, 0.03, 0.06), vec3(0.66, 0.06, 0.09), pile);
		float trim = 1.0 - smoothstep(0.55, 0.62, edge);
		float inner = smoothstep(0.62, 0.7, edge) * (1.0 - smoothstep(0.82, 0.9, edge));
		color = mix(color, vec3(0.95, 0.72, 0.25), trim);
		color = mix(color, vec3(0.8, 0.55, 0.15), inner);
		rough = mix(0.95, 0.35, trim);
		spec = mix(0.1, 0.6, trim);
	} else if (style == 1) {
		float grain = noise(world.xz * 4.0) * 0.6 + noise(world.xz * 23.0) * 0.4;
		color = mix(vec3(0.14, 0.14, 0.17), vec3(0.2, 0.2, 0.24), grain);
		float centre = abs(x - width * 0.5);
		float dash = step(fract(along / 6.0), 0.55);
		color = mix(color, vec3(0.98, 0.82, 0.3), (1.0 - smoothstep(0.12, 0.17, centre)) * dash);
		color = mix(color, vec3(0.92, 0.92, 0.9), 1.0 - smoothstep(0.55, 0.62, edge) - (1.0 - smoothstep(0.3, 0.36, edge)));
		rough = 0.7;
		spec = 0.45;
	} else if (style == 2) {
		vec2 c = world.xz / vec2(1.6, 0.8);
		c.x += floor(c.y) * 0.5;
		vec2 f = abs(fract(c) - 0.5);
		float grout = smoothstep(0.44, 0.48, max(f.x * 1.0, f.y));
		float tone = hash(floor(c));
		color = mix(vec3(0.78, 0.7, 0.6), vec3(0.88, 0.8, 0.68), tone);
		color = mix(color, vec3(0.5, 0.44, 0.38), grout);
		rough = 0.85;
	} else if (style == 3) {
		vec2 tile = world.xz / 2.0;
		vec2 f = abs(fract(tile) - 0.5);
		float line = smoothstep(0.47, 0.49, max(f.x, f.y));
		float checker = mod(floor(tile.x) + floor(tile.y), 2.0);
		float vein = noise(world.xz * 3.0 + vec2(noise(world.xz * 1.3) * 3.0));
		color = mix(vec3(0.09, 0.08, 0.1), vec3(0.93, 0.89, 0.8), checker);
		color *= 0.9 + vein * 0.15;
		color = mix(color, vec3(0.95, 0.72, 0.25), line);
		rough = mix(0.08, 0.4, line);
		spec = 0.8;
	} else if (style == 4) {
		float d = abs(x - width * 0.5);
		float pile = noise(world.xz * 11.0);
		color = vec3(0.17, 0.08, 0.1) * (0.9 + pile * 0.2);
		float runner = 1.0 - smoothstep(4.6, 4.7, d);
		float gold = (1.0 - smoothstep(4.6, 4.7, d)) * smoothstep(4.2, 4.3, d);
		float diamond = step(0.82, abs(fract((world.x + world.z) / 2.4) - 0.5) * 2.0 + abs(fract((world.x - world.z) / 2.4) - 0.5) * 2.0 - 0.6);
		vec3 rc = mix(vec3(0.58, 0.05, 0.08), vec3(0.68, 0.12, 0.12), pile);
		rc = mix(rc, vec3(0.78, 0.5, 0.18), diamond * 0.6);
		color = mix(color, rc, runner);
		color = mix(color, vec3(0.95, 0.72, 0.25), gold);
		rough = 0.9;
	} else if (style == 5) {
		vec2 b = vec2(world.x / 0.3, world.z / 3.0);
		b.y += hash(vec2(floor(b.x), 0.0)) * 3.0;
		vec2 f = abs(fract(b) - 0.5);
		float seam = smoothstep(0.42, 0.48, f.x) + smoothstep(0.485, 0.495, f.y);
		float grain = noise(vec2(world.x * 6.0, world.z * 0.7));
		float tone = hash(floor(b));
		color = mix(vec3(0.62, 0.38, 0.17), vec3(0.78, 0.52, 0.26), tone * 0.6 + grain * 0.4);
		color = mix(color, vec3(0.3, 0.17, 0.08), clamp(seam, 0.0, 1.0) * 0.7);
		rough = 0.45;
		spec = 0.5;
	} else if (style == 6) {
		float n = noise(world.xz * 0.8) * 0.5 + noise(world.xz * 7.0) * 0.5;
		color = mix(vec3(0.17, 0.17, 0.19), vec3(0.25, 0.25, 0.27), n);
		float tape = (1.0 - smoothstep(1.0, 1.08, edge)) * smoothstep(0.8, 0.88, edge);
		color = mix(color, vec3(0.95, 0.78, 0.12), tape);
		rough = 0.9;
	} else {
		vec2 c = world.xz / 2.0;
		vec2 f = abs(fract(c) - 0.5);
		float grout = smoothstep(0.46, 0.49, max(f.x, f.y));
		color = mix(vec3(0.15, 0.15, 0.17), vec3(0.19, 0.18, 0.2), hash(floor(c)));
		color = mix(color, vec3(0.09, 0.09, 0.11), grout);
		rough = 0.9;
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = glow;
}
