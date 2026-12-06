shader_type canvas_item;
// Anime-style speed lines rushing out from the middle of the screen.

uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float aspect = 1.7778;

float hash(float x) {
	return fract(sin(x * 91.7) * 43758.5453);
}

void fragment() {
	vec2 uv = UV - 0.5;
	uv.x *= aspect;
	float a = atan(uv.y, uv.x);
	float r = length(uv);
	float lane = floor(a * 38.0);
	float n = hash(lane);
	float streak = step(0.72, n) * smoothstep(0.22, 0.75, r);
	float move = fract(r * 1.1 - TIME * (1.4 + n * 1.2) + n * 9.0);
	float s = streak * smoothstep(0.0, 0.25, move) * (1.0 - smoothstep(0.55, 1.0, move));
	COLOR = vec4(1.0, 1.0, 1.0, s * 0.28 * strength);
}
