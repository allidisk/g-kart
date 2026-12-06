shader_type canvas_item;
// Sonar Pulse, seen from inside: the world as Project Echo's blind players
// get it. Dark, with only faint outlines, lit up by sonar rings that sweep
// out from your kart and fade.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform vec2 origin = vec2(0.5, 0.8);

vec3 px(vec2 uv) {
	return texture(screen, uv).rgb;
}

void fragment() {
	vec2 o = SCREEN_PIXEL_SIZE * 1.5;
	vec2 uv = SCREEN_UV;
	// Sobel on colour, so hue changes count as edges too.
	vec3 tl = px(uv + vec2(-o.x, -o.y)), t = px(uv + vec2(0.0, -o.y)), tr = px(uv + vec2(o.x, -o.y));
	vec3 l = px(uv + vec2(-o.x, 0.0)), r = px(uv + vec2(o.x, 0.0));
	vec3 bl = px(uv + vec2(-o.x, o.y)), b = px(uv + vec2(0.0, o.y)), br = px(uv + vec2(o.x, o.y));
	vec3 gx = (tr + 2.0 * r + br) - (tl + 2.0 * l + bl);
	vec3 gy = (bl + 2.0 * b + br) - (tl + 2.0 * t + tr);
	float edge = clamp((length(gx) + length(gy)) * 0.9, 0.0, 1.0);
	edge = smoothstep(0.12, 0.7, edge);
	// Rings sweeping out from the kart.
	vec2 d = (uv - origin) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float dist = length(d);
	float wave = fract(dist * 1.4 - TIME * 0.75);
	float lit = 0.18 + 0.95 * pow(wave, 5.0);
	float ring = smoothstep(0.965, 1.0, wave) * (1.0 - smoothstep(0.4, 1.3, dist));
	vec3 col = vec3(0.015, 0.03, 0.08);
	col += vec3(0.3, 0.92, 1.0) * edge * lit;
	col += vec3(0.25, 0.75, 1.0) * ring * 0.35;
	// A soft vignette to close it in.
	col *= 1.0 - 0.55 * smoothstep(0.35, 0.95, length((uv - 0.5) * vec2(1.3, 1.0)));
	COLOR = vec4(mix(px(uv), col, amount), 1.0);
}
