shader_type sky;
// Deep blue space with scattered stars. Each star sits in a cell of the sky;
// a hash decides whether a cell has one and how bright it is.

uniform vec3 top_color : source_color = vec3(0.03, 0.04, 0.16);
uniform vec3 bottom_color : source_color = vec3(0.1, 0.05, 0.22);
uniform float star_density : hint_range(0.0, 0.02) = 0.004;
uniform float star_cells = 140.0;
// A painted panorama under the stars (Kenney's Skyboxes, equirectangular), if set.
uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform float panorama_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec3 panorama_tint : source_color = vec3(1.0);

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 dir = EYEDIR;
	vec3 col = mix(bottom_color, top_color, dir.y * 0.5 + 0.5);
	col = mix(col, texture(panorama, SKY_COORDS).rgb * panorama_tint, panorama_mix);
	vec3 cell = floor(dir * star_cells);
	float h = hash(cell);
	if (h > 1.0 - star_density) {
		vec3 offset = fract(dir * star_cells) - 0.5;
		float glow = 1.0 - smoothstep(0.0, 0.3, length(offset));
		col += vec3(glow) * (0.4 + 0.6 * (h - (1.0 - star_density)) / star_density);
	}
	COLOR = col;
}
