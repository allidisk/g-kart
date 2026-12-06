shader_type spatial;
// Copied from Project Echo (shaders/aero_*.gdshader) for Heist Highway.
// Room floors. Flat normals only: to sonar every floor is a plain floor.

uniform vec3 base : source_color = vec3(0.5);
uniform int pattern = 0; // 1 wood, 2 carpet, 3 gravel, 4 metal, 5 stone
uniform vec4 rect; // x, z, width, depth

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = world.xz;
	vec3 color = base;
	float rough = 0.5;
	vec2 inside = min(p - rect.xy, rect.xy + rect.zw - p);
	float border = min(inside.x, inside.y);
	if (pattern == 1) {
		float row = floor(p.y / 0.35);
		vec2 plank = vec2(p.x / 2.4 + hash(vec2(row, 1.0)) * 3.0, p.y / 0.35);
		color *= 0.8 + 0.35 * hash(floor(plank));
		color *= 1.0 - 0.45 * max(smoothstep(0.46, 0.5, abs(fract(plank.y) - 0.5)), smoothstep(0.492, 0.5, abs(fract(plank.x) - 0.5)));
		color *= 0.94 + 0.06 * sin(p.x * 22.0 + 4.0 * sin(p.y * 9.0 + row));
		rough = 0.3;
	} else if (pattern == 2) {
		float weave = hash(floor(p * 40.0));
		color *= 0.88 + 0.16 * weave;
		float ring = smoothstep(0.05, 0.0, abs(border - 0.7)) + smoothstep(0.03, 0.0, abs(border - 0.95));
		color = mix(color, vec3(0.95, 0.85, 0.55), 0.7 * clamp(ring, 0.0, 1.0));
		vec2 m = fract(p / 2.0) - 0.5;
		color = mix(color, color * 1.45, smoothstep(0.02, 0.0, abs(abs(m.x) + abs(m.y) - 0.32)));
		rough = 0.95;
	} else if (pattern == 3) {
		vec2 cell = floor(p * 5.0);
		vec2 at = fract(p * 5.0) - vec2(0.3 + 0.4 * hash(cell), 0.3 + 0.4 * hash(cell + 4.0));
		float stone = smoothstep(0.34, 0.24, length(at));
		float path = smoothstep(1.7, 1.4, abs(p.x)) + smoothstep(1.7, 1.4, abs(p.y));
		vec3 pebbles = mix(vec3(0.5, 0.48, 0.42), vec3(0.8, 0.78, 0.7) * (0.75 + 0.4 * hash(cell + 9.0)), stone);
		vec3 grass = color * (0.8 + 0.35 * hash(floor(p * 14.0)));
		color = mix(grass, pebbles, clamp(path, 0.0, 1.0));
		rough = 0.95;
	} else if (pattern == 4) {
		vec2 plate = p / 1.2;
		color *= 0.92 + 0.12 * hash(floor(plate));
		vec2 f = abs(fract(plate) - 0.5);
		color *= 1.0 - 0.5 * smoothstep(0.475, 0.495, max(f.x, f.y));
		vec2 d = fract(p * 5.0) - 0.5;
		float lean = mod(floor(p.x * 5.0) + floor(p.y * 5.0), 2.0) < 0.5 ? 1.0 : -1.0;
		color *= 1.0 + 0.22 * smoothstep(0.09, 0.05, abs(d.x + lean * d.y)) * smoothstep(0.34, 0.28, length(d));
		float hazard = step(0.5, fract((p.x + p.y) * 1.2)) * step(border, 0.35);
		color = mix(color, border < 0.35 ? vec3(0.95, 0.75, 0.1) : color, 0.8);
		color = mix(color, vec3(0.08), hazard * 0.85);
		rough = 0.3;
	} else if (pattern == 5) {
		vec2 slab = vec2(p.x / 2.0 + 0.5 * mod(floor(p.y / 1.4), 2.0), p.y / 1.4);
		color *= 0.85 + 0.25 * hash(floor(slab));
		vec2 f = abs(fract(slab) - 0.5);
		color *= 1.0 - 0.35 * smoothstep(0.475, 0.495, max(f.x, f.y));
		color *= 0.95 + 0.08 * sin(p.x * 3.0 + 2.0 * sin(p.y * 2.3));
		rough = 0.22;
	} else {
		vec2 tile = p / 1.0;
		float checker = mod(floor(tile.x) + floor(tile.y), 2.0);
		color *= 0.85 + 0.25 * checker;
		vec2 f = abs(fract(tile) - 0.5);
		color = mix(color, vec3(0.85, 0.97, 1.0), 0.5 * smoothstep(0.475, 0.49, max(f.x, f.y)));
		rough = 0.12;
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
}
