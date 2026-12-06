shader_type canvas_item;
// Slow-Mo Replay, seen from inside: Tingot Clicker's "instant replay" look.
// Washed-out colour with a purple tint, chunky scanlines and a soft frame.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 tint = mix(vec3(g), vec3(g * 0.95, g * 0.8, g * 1.15), 0.8);
	tint = mix(tint, c, 0.25);
	float lines = 0.86 + 0.14 * step(0.5, fract(FRAGCOORD.y / 6.0));
	tint *= lines;
	tint *= 1.0 - 0.5 * smoothstep(0.45, 1.0, length((SCREEN_UV - 0.5) * vec2(1.25, 1.0)));
	COLOR = vec4(mix(c, tint, amount), 1.0);
}
