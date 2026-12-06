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

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 m = vec2(UV.x * road_width, UV.y);
	float n = noise(m * 0.35) * 0.6 + noise(m * 1.3) * 0.4;
	vec3 col = mix(dirt_dark.rgb, dirt_light.rgb, smoothstep(0.25, 0.8, n));
	col = mix(col, dirt.rgb, 0.35);
	// Worn ruts where wheels run.
	float x = abs(UV.x - 0.5) * road_width;
	float rut = smoothstep(1.2, 0.0, abs(x - road_width * 0.22));
	col = mix(col, dirt_dark.rgb, rut * 0.22);
	// Edges darken into the grass.
	float edge = min(UV.x, 1.0 - UV.x) * road_width;
	col = mix(dirt_dark.rgb * 0.8, col, smoothstep(0.0, 1.4, edge + (noise(m * 0.8) - 0.5)));
	ALBEDO = col;
}

void light() {
	float lit = step(0.05, dot(NORMAL, LIGHT)) * ATTENUATION;
	DIFFUSE_LIGHT += ALBEDO * mix(0.62, 1.0, lit) * LIGHT_COLOR / PI * 1.1;
}
