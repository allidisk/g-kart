// The liner's deck (UV = track-local x, z metres): grey panels in the halls,
// warm polished tiles on the promenade (`mall`: x0, z0, x1, z1), teal tiles
// round the pool in the dome (`dome`: x, z, radius).
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform vec4 mall = vec4(0.0);
uniform vec3 dome = vec3(0.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void fragment() {
	vec2 p = UV;
	vec3 col;
	bool in_mall = p.x > mall.x && p.x < mall.z && p.y > mall.y && p.y < mall.w;
	bool in_dome = distance(p, dome.xy) < dome.z;
	if (in_dome) {
		vec2 t = p / 2.0;
		vec2 f = fract(t);
		float grout = step(0.92, max(f.x, f.y));
		col = mix(vec3(0.55, 0.85, 0.86), vec3(0.62, 0.9, 0.9), hash(floor(t)));
		col = mix(col, vec3(0.92, 0.97, 0.98), grout);
	} else if (in_mall) {
		vec2 t = p / 3.0;
		vec2 f = fract(t);
		float checker = mod(floor(t.x) + floor(t.y), 2.0);
		col = mix(vec3(0.93, 0.89, 0.82), vec3(0.85, 0.78, 0.7), checker);
		col = mix(col, vec3(0.7, 0.62, 0.55), step(0.97, max(f.x, f.y)));
	} else {
		vec2 t = p / 4.0;
		vec2 f = fract(t);
		col = mix(vec3(0.6, 0.63, 0.72), vec3(0.54, 0.57, 0.66), hash(floor(t)));
		col = mix(col, vec3(0.38, 0.4, 0.5), step(0.96, max(f.x, f.y)));
		// Hazard stripes every so often.
		vec2 h = fract(p / 24.0);
		if (h.x < 0.02) {
			col = mod(floor((p.y + p.x) * 0.8), 2.0) < 1.0 ? vec3(0.98, 0.8, 0.2) : vec3(0.15, 0.15, 0.18);
		}
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
