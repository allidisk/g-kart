// The Cooking Show's surfaces, after Tingot Clicker's cooking show art, one
// look per style:
// 0 checker  - the studio's black and white checkered floor.
// 1 mat      - the road on the floor: a slate kitchen mat.
// 2 counter  - the brown worktop with its little dashes.
// 3 board    - the orange cutting board, with knife cuts.
// 4 spatula  - brushed metal with slots.
// 5 stove    - the dark stovetop.
// 6 oven     - the oven's floor and open door: dark enamel, amber glass.
// 7 tiles    - pastel square wall tiles (tint).
// 8 brick    - the studio's dark red brick.
// 9 planks   - the serving set's wood panelling.
// 10 worktop - beside the road: paler wood.
// Roads: UV.x 0..1 across (width metres), UV.y metres along. Walls use the world.
shader_type spatial;

uniform int style = 0;
uniform float width = 16.0;
uniform vec3 tint : source_color = vec3(1.0);

varying vec3 world;
varying vec3 wn;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// A line at the edges of unit cells, soft enough not to shimmer far off.
float grid(vec2 p, float w) {
	vec2 d = fwidth(p) + 0.0001;
	vec2 f = 0.5 - abs(fract(p) - 0.5);
	vec2 l = 1.0 - smoothstep(vec2(w), vec2(w) + d, f);
	l *= clamp(w * 2.0 / d + 0.25, 0.0, 1.0);
	return max(l.x, l.y);
}

void fragment() {
	float x = UV.x * width;
	float edge = min(x, width - x);
	float along = UV.y;
	float aa = fwidth(x) + 0.01;
	vec2 wall = wn.y > 0.6 ? world.xz : (wn.x > wn.z ? world.zy : world.xy);
	vec3 color = vec3(0.5);
	float rough = 0.85;
	float spec = 0.2;
	if (style == 0) {
		vec2 t = world.xz / 10.0;
		float c = mod(floor(t.x) + floor(t.y), 2.0);
		color = mix(vec3(0.035, 0.035, 0.05), vec3(0.83, 0.84, 0.86), c);
		color = mix(color, vec3(0.3), grid(t, 0.012));
		rough = 0.3;
		spec = 0.5;
	} else if (style == 1) {
		color = vec3(0.095, 0.135, 0.2);
		vec2 q = vec2(x, along) / 1.0;
		color *= 1.0 - 0.12 * grid(q, 0.08);
		float dash = step(0.5, fract(along / 8.0));
		color = mix(color, vec3(0.5, 0.58, 0.68), (1.0 - smoothstep(0.2, 0.2 + aa, abs(x - width * 0.5))) * dash);
		color = mix(color, vec3(0.95, 0.72, 0.16), 1.0 - smoothstep(0.7, 0.7 + aa, edge));
	} else if (style == 2) {
		vec2 c = vec2(along / 6.0 + 0.5 * mod(floor(x / 4.0), 2.0), x / 4.0);
		vec2 f = abs(fract(c) - 0.5);
		float dash = (1.0 - smoothstep(0.2, 0.22, f.x)) * (1.0 - smoothstep(0.04, 0.06, f.y));
		color = mix(vec3(0.26, 0.1, 0.035), vec3(0.13, 0.05, 0.02), dash);
		color = mix(color, vec3(0.1, 0.035, 0.015), 1.0 - smoothstep(0.6, 0.6 + aa, edge));
		color = mix(color, vec3(0.95, 0.85, 0.65), smoothstep(0.6, 0.6 + aa, edge) * (1.0 - smoothstep(0.95, 0.95 + aa, edge)));
	} else if (style == 3) {
		color = mix(vec3(0.68, 0.34, 0.11), vec3(0.75, 0.4, 0.15), hash(vec2(floor(x / 2.0), 1.0)));
		vec2 cell = floor(vec2(x / 4.0, along / 3.0));
		vec2 f = fract(vec2(x / 4.0, along / 3.0)) - 0.5;
		float slant = (hash(cell) - 0.5) * 0.7;
		float cut = (1.0 - smoothstep(0.012, 0.03, abs(f.y - f.x * slant))) * step(abs(f.x), 0.4) * step(0.45, hash(cell + 7.0));
		color = mix(color, vec3(0.45, 0.2, 0.06), cut * 0.8);
		color = mix(color, vec3(0.98, 0.86, 0.62), 1.0 - smoothstep(0.5, 0.5 + aa, edge));
	} else if (style == 4) {
		color = vec3(0.24, 0.28, 0.34) * (0.94 + 0.1 * hash(vec2(floor(x * 6.0), 0.0)));
		float slot = (1.0 - smoothstep(0.5, 0.5 + aa, abs(mod(x, 4.0) - 2.0))) * step(6.0, along) * step(along, 30.0);
		color = mix(color, vec3(0.08, 0.1, 0.14), slot);
		rough = 0.3;
		spec = 0.7;
	} else if (style == 5) {
		color = vec3(0.035, 0.04, 0.06);
		color = mix(color, vec3(0.3, 0.33, 0.4), 1.0 - smoothstep(0.3, 0.3 + aa, edge));
		rough = 0.25;
		spec = 0.6;
	} else if (style == 6) {
		color = vec3(0.1, 0.03, 0.03);
		float glass = smoothstep(2.4, 2.4 + aa, edge) * step(22.0, along) * step(along, 41.0);
		color = mix(color, mix(vec3(0.85, 0.3, 0.04), vec3(1.0, 0.5, 0.1), step(0.75, fract((x + along) / 9.0))), glass);
		color = mix(color, vec3(0.95, 0.72, 0.16), 1.0 - smoothstep(0.6, 0.6 + aa, edge));
		rough = 0.35;
	} else if (style == 7) {
		color = mix(tint, tint * vec3(0.82, 0.76, 0.72), grid(wall / 4.0, 0.035));
		rough = 0.4;
	} else if (style == 8) {
		vec2 b = vec2(wall.x / 6.0, wall.y / 2.5);
		b.x += 0.5 * mod(floor(b.y), 2.0);
		color = vec3(0.24, 0.055, 0.045) * (0.8 + 0.4 * hash(floor(b)));
		color = mix(color, vec3(0.05, 0.015, 0.02), grid(b, 0.05));
	} else if (style == 9) {
		color = vec3(0.7, 0.54, 0.36);
		color = mix(color, vec3(0.5, 0.36, 0.22), 1.0 - smoothstep(0.03, 0.05, 0.5 - abs(fract(wall.x / 6.0) - 0.5)));
	} else {
		float n = hash(vec2(floor(world.z / 5.0), 3.0));
		color = mix(vec3(0.8, 0.5, 0.25), vec3(0.86, 0.56, 0.3), n);
		color = mix(color, vec3(0.62, 0.36, 0.16), 1.0 - smoothstep(0.02, 0.04, 0.5 - abs(fract(world.z / 5.0) - 0.5)));
		rough = 0.6;
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
