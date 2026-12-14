// The rocket track's trail: packed dirt in Project Seedling's dirt colour,
// mottled, a darker worn rut down each wheel line, and soft darker edges
// (the pebbles lining it are meshes, SeedlingScenery). UV.x 0..1 across,
// UV.y metres along.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform vec4 dirt : source_color = vec4(0.66, 0.5, 0.33, 1.0);
uniform vec4 dirt_dark : source_color = vec4(0.5, 0.38, 0.25, 1.0);
uniform vec4 dirt_light : source_color = vec4(0.74, 0.59, 0.41, 1.0);
uniform float road_width = 18.0;

// (A sin-free hash: stays random far along the track, where big UV.y
// values made the old one repeat in squares.)
float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Each layer turned a different way, so no square grid shows through.
const mat2 TURN_A = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
const mat2 TURN_B = mat2(vec2(0.5, -0.87), vec2(0.87, 0.5));

varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// (Mottled by where it is, not along the road: that smeared in tight bends.)
	vec2 m = ground + 512.0;
	float wide = UV2.x > 0.5 ? UV2.x : road_width;
	float n = noise(TURN_A * m * 0.35) * 0.6 + noise(TURN_B * m * 1.3) * 0.4;
	vec3 col = mix(dirt_dark.rgb, dirt_light.rgb, smoothstep(0.25, 0.8, n));
	col = mix(col, dirt.rgb, 0.35);
	// Worn ruts where wheels run.
	float x = abs(UV.x - 0.5) * road_width;
	float rut = smoothstep(1.2, 0.0, abs(x - road_width * 0.22));
	col = mix(col, dirt_dark.rgb, rut * 0.22);
	// Edges darken into the grass.
	float edge = min(UV.x, 1.0 - UV.x) * wide;
	col = mix(dirt_dark.rgb * 0.8, col, smoothstep(0.0, 1.4, edge + (noise(m * 0.8) - 0.5)));
	ALBEDO = col;
}

void light() {
	float fall = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;   // (lamps fade with distance, shade side too)
	float lit = step(0.05, dot(NORMAL, LIGHT)) * (LIGHT_IS_DIRECTIONAL ? ATTENUATION : 1.0);
	DIFFUSE_LIGHT += ALBEDO * mix(0.62, 1.0, lit) * fall * LIGHT_COLOR / PI * 1.1;
}
