// The long grass along Windmill Pasture's bridges: it breathes when it's calm
// and leans over (lean 0..1) the way the wind blows, a moment before it does.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform vec4 green : source_color = vec4(0.5, 0.74, 0.36, 1.0);
uniform vec3 way = vec3(1.0, 0.0, 0.0);
uniform float lean = 0.0;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	float h = max(p.y - root.y, 0.0);
	float id = root.x * 1.7 + root.z * 2.3;
	float bend = 0.95 * lean + 0.05 * sin(TIME * 1.6 + id) + 0.16 * lean * sin(TIME * 22.0 + id);
	p += way * sin(bend) * h;
	p.y -= (1.0 - cos(bend)) * h;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	ALBEDO = green.rgb;
}
