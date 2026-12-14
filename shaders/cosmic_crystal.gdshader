// Star Pieces: chunks of rainbow cosmic crystal. From Small Round World
// (its shaders/cosmic_crystal.gdshader), so they look as they do at home: the
// colour runs through the rainbow across the facets and shifts as the chunk
// turns, the edges glow, and tiny stars twinkle inside. (Here hue_shift is an
// ordinary uniform, each chunk has its own material, and the colours are
// stronger, to read at racing speed.)
shader_type spatial;
render_mode unshaded;

uniform float hue_shift = 0.0;
uniform float glow : hint_range(0.0, 2.0) = 1.25;
uniform float star_density : hint_range(0.0, 1.0) = 0.06;

vec3 hsv(float h, float s, float v) {
	vec3 k = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	return v * mix(vec3(1.0), k, s);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float hue = hue_shift + dot(world_normal, vec3(0.31, 0.53, 0.71)) * 0.6 + edge * 0.45 + TIME * 0.07;
	vec3 rainbow = hsv(fract(hue), 0.95, 1.0);
	vec3 deep = hsv(fract(hue + 0.45), 0.9, 0.3);
	vec3 bent = refract(-VIEW, NORMAL, 0.8);
	vec2 cells = bent.xy * 9.0 + world_normal.xz * 3.0;
	vec2 cell = floor(cells);
	vec2 inside = fract(cells) - 0.5;
	float has_star = step(1.0 - star_density, hash(cell));
	float twinkle = 0.5 + 0.5 * sin(TIME * 5.0 + hash(cell + 7.0) * 30.0);
	float star = has_star * twinkle * smoothstep(0.16, 0.0, length(inside));
	float lit = 0.55 + 0.45 * clamp(dot(world_normal, normalize(vec3(0.4, 1.0, 0.3))), 0.0, 1.0);
	vec3 body = mix(deep, rainbow, 0.7 + 0.3 * edge) * lit;
	float shine = smoothstep(0.8, 0.98, edge) * 0.4;
	ALBEDO = body * glow + vec3(shine) + vec3(1.0) * star * 2.0;
}
