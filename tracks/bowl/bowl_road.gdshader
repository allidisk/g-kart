// Share Bowl's road: a frosted glass shelf with a red edge, a white dashed
// middle and bright glints where light catches it. The bowl's shelf (UV2.x = 1)
// is white quartz instead.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform float road_width = 14.0;
uniform vec4 frost : source_color = vec4(0.74, 0.9, 0.95, 1.0);
uniform vec4 frost_dark : source_color = vec4(0.6, 0.8, 0.9, 1.0);
uniform vec4 quartz : source_color = vec4(0.97, 0.96, 0.95, 1.0);
uniform vec4 edge_red : source_color = vec4(0.88, 0.22, 0.17, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float x = (UV.x - 0.5) * road_width;
	float v = UV.y;
	float n = noise(vec2(x * 0.6, v * 0.25));
	vec3 col = mix(frost_dark.rgb, frost.rgb, n);
	col = mix(col, quartz.rgb * (0.95 + 0.05 * n), UV2.x);
	// Long soft streaks along the glass, like it was pulled hot.
	col *= 0.97 + 0.06 * noise(vec2(x * 3.0, v * 0.02));
	// White dashes down the middle.
	if (abs(x) < 0.18 && fract(v / 7.0) < 0.5) {
		col = vec3(1.0);
	}
	// Red edges with a white line inside them.
	float edge = road_width * 0.5 - abs(x);
	col = mix(col, vec3(1.0), step(edge, 0.85) * step(0.55, edge));
	col = mix(col, edge_red.rgb, step(edge, 0.55));
	// Glints.
	vec2 cell = floor(vec2(x, v) / 1.6);
	vec2 at = (cell + 0.3 + 0.4 * vec2(hash(cell), hash(cell + 7.0))) * 1.6;
	float glint = step(0.86, hash(cell + 3.0)) * smoothstep(0.12, 0.0, length(vec2(x, v) - at));
	col = mix(col, vec3(1.0), glint * 0.8);
	ALBEDO = col;
	ROUGHNESS = 0.4;
}
