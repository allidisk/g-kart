// Cartoon road: asphalt with a soft speckle, red-and-white kerbs on both
// edges and dashed centre line. UV.x goes 0..1 across the road (left to
// right), UV.y is metres along it.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform vec4 asphalt : source_color = vec4(0.42, 0.41, 0.43, 1.0);
uniform vec4 asphalt_dark : source_color = vec4(0.39, 0.38, 0.40, 1.0);
uniform vec4 kerb_a : source_color = vec4(0.93, 0.22, 0.2, 1.0);
uniform vec4 kerb_b : source_color = vec4(0.97, 0.96, 0.92, 1.0);
uniform vec4 line_color : source_color = vec4(0.98, 0.9, 0.45, 1.0);
/** Kerb width as a fraction of the road width. */
uniform float kerb = 0.06;
uniform float road_width = 14.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void fragment() {
	float x = UV.x;
	float along = UV.y;
	vec2 cell = floor(vec2(x * road_width, along) * 5.0);
	vec3 col = mix(asphalt.rgb, asphalt_dark.rgb, step(0.7, hash(cell)));
	float edge = min(x, 1.0 - x);
	if (edge < kerb) {
		col = mod(floor(along / 1.5), 2.0) < 1.0 ? kerb_a.rgb : kerb_b.rgb;
	} else if (edge < kerb + 0.008) {
		col = vec3(0.15);
	} else if (abs(x - 0.5) * road_width < 0.12 && mod(along, 6.0) < 3.0) {
		col = line_color.rgb;
	}
	ALBEDO = col;
}

void light() {
	float fall = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;   // (lamps fade with distance, shade side too)
	float lit = step(0.05, dot(NORMAL, LIGHT)) * (LIGHT_IS_DIRECTIONAL ? ATTENUATION : 1.0);
	DIFFUSE_LIGHT += ALBEDO * mix(0.62, 1.0, lit) * fall * LIGHT_COLOR / PI * 1.1;
}
