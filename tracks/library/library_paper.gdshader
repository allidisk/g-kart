// Flat printed surfaces that take light and shadow: the checker floor, the
// wallpaper and the bookcases' fronts. `tile`: metres per repeat (world space,
// floors only); 0 uses the mesh's UVs. `wax`: a shiny patch (x0, z0, x1, z1).
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform vec4 wax = vec4(0.0);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = tile > 0.0 ? at.xz / tile : UV;
	vec3 col = texture(art, uv).rgb * tint.rgb;
	if (tile > 0.0 && at.x > wax.x && at.x < wax.z && at.z > wax.y && at.z < wax.w) {
		float band = fract((at.x + at.z * 0.7) / 16.0 + TIME * 0.05);
		col = col * 1.25 + vec3(0.05);
		col += vec3(0.16) * (step(0.44, band) * step(band, 0.56) + step(0.62, band) * step(band, 0.66));
	}
	ALBEDO = col;
	EMISSION = col * glow;
	ROUGHNESS = 1.0;
}
