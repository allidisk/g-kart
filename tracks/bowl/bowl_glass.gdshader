// Share Bowl's blown glass: clear and pale blue, brighter where you look across
// it at a slant, with a few soft upright streaks of light. Both sides show.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.6, 0.9, 1.0, 1.0);
uniform float base_alpha = 0.07;
uniform float edge_alpha = 0.5;
uniform float streaks = 1.0;

void fragment() {
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	f = f * f * f;
	float streak = streaks * smoothstep(0.93, 1.0, sin(UV.x * 6.2831 * 5.0 + 0.7)) * 0.22;
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(f * 0.7 + streak, 0.0, 1.0));
	ALPHA = clamp(base_alpha + f * edge_alpha + streak, 0.0, 0.85);
}
