// The water in Share Bowl's bulb: see-through teal with drifting ripples.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, shadows_disabled;

uniform vec4 deep : source_color = vec4(0.2, 0.7, 0.72, 1.0);
uniform vec4 light : source_color = vec4(0.6, 0.95, 0.92, 1.0);

void fragment() {
	vec2 p = UV * 40.0;
	float r = sin(p.x * 1.3 + TIME * 1.1) * sin(p.y * 1.1 - TIME * 0.9) + sin((p.x + p.y) * 0.7 + TIME * 0.6);
	float w = smoothstep(0.9, 1.6, r);
	ALBEDO = mix(deep.rgb, light.rgb, w);
	ALPHA = 0.5 + 0.25 * w;
}
