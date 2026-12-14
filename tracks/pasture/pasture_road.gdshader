// Windmill Pasture's path: packed earth, paler where wheels have run, with
// soft wobbly edges and little stones. Darker and warmer inside the burrow (UV2.x).
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform float road_width = 16.0;
uniform vec4 earth : source_color = vec4(0.835, 0.69, 0.49, 1.0);
uniform vec4 pale : source_color = vec4(0.90, 0.775, 0.575, 1.0);
uniform vec4 rim : source_color = vec4(0.70, 0.535, 0.35, 1.0);
uniform vec4 burrow : source_color = vec4(0.62, 0.55, 0.50, 1.0);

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
	float w = noise(vec2(x * 0.35, v * 0.16));
	vec3 col = earth.rgb;
	// Two pale wheel tracks, wandering a little.
	float wander = (noise(vec2(v * 0.05, 3.0)) - 0.5) * 2.4;
	float tracks = min(abs(x - 2.9 - wander), abs(x + 2.9 - wander));
	col = mix(col, pale.rgb, smoothstep(0.08, -0.08, tracks - 1.0 - (w - 0.5) * 0.9));
	// The trodden edge.
	float edge = road_width * 0.5 - abs(x);
	col = mix(col, rim.rgb, smoothstep(0.06, -0.06, edge - 0.75 - (noise(vec2(v * 0.5, sign(x) * 7.0)) - 0.5) * 0.7));
	// Stones.
	vec2 cell = floor(vec2(x, v) / 1.9);
	vec2 at = (cell + 0.25 + 0.5 * vec2(hash(cell), hash(cell + 9.0))) * 1.9;
	float r = 0.1 + 0.13 * hash(cell + 4.0);
	float stone = step(0.72, hash(cell + 2.0)) * smoothstep(r + 0.03, r - 0.03, length((vec2(x, v) - at) * vec2(1.0, 0.8)));
	col = mix(col, rim.rgb * 1.02, stone);
	ALBEDO = mix(col, col * burrow.rgb * 1.25, UV2.x);
}
