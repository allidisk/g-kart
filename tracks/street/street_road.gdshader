// Main Street's road: Arena Cards' photo asphalt (world-projected), a double
// yellow line down the middle (two-way traffic), white edge lines and a
// concrete gutter. UV.x goes 0..1 across the road (left to right), UV.y is
// metres along it.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform sampler2D asphalt : source_color, filter_linear_mipmap, repeat_enable;
uniform float road_width = 18.0;
uniform vec4 yellow : source_color = vec4(0.93, 0.76, 0.2, 1.0);
uniform vec4 white : source_color = vec4(0.92, 0.92, 0.88, 1.0);
uniform vec4 gutter : source_color = vec4(0.62, 0.6, 0.56, 1.0);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = texture(asphalt, world.xz * 0.125).rgb * 0.95;
	float m = (UV.x - 0.5) * road_width;   // metres from the middle
	float edge = (0.5 - abs(UV.x - 0.5)) * road_width;   // metres from the kerb
	if (abs(abs(m) - 0.22) < 0.09) {
		col = yellow.rgb;
	} else if (edge < 0.55) {
		col = gutter.rgb * (0.9 + 0.1 * texture(asphalt, world.xz * 0.5).r);
	} else if (abs(edge - 1.0) < 0.1) {
		col = white.rgb;
	}
	ALBEDO = col;
}

void light() {
	float lit = step(0.05, dot(NORMAL, LIGHT)) * (LIGHT_IS_DIRECTIONAL ? ATTENUATION : 1.0);
	float fall = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	DIFFUSE_LIGHT += ALBEDO * mix(0.62, 1.0, lit) * fall * LIGHT_COLOR / PI * 1.1;
}
