// Bingit Quest floors. UV is metres from the room's centre (x across, y down
// the map). style 0: a rink's ice with its markings (red centre line, blue
// lines, faceoff circles, a crease at each end) sized to room_half;
// style 1: the halls' stone flags; style 2: the secret room's purple ice.
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform int style = 0;
uniform vec2 room_half = vec2(34.0, 30.0);
uniform bool markings = true;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float ring(vec2 p, vec2 c, float r, float w) {
	return 1.0 - smoothstep(w * 0.5 - 0.05, w * 0.5 + 0.05, abs(length(p - c) - r));
}

float band(float v, float c, float w) {
	return 1.0 - smoothstep(w * 0.5 - 0.05, w * 0.5 + 0.05, abs(v - c));
}

void fragment() {
	vec2 p = UV;
	vec3 col;
	if (style == 1) {
		vec2 t = p / vec2(2.6, 1.8);
		t.x += step(1.0, mod(floor(t.y), 2.0)) * 0.5;
		vec2 f = fract(t);
		float grout = step(0.93, max(f.x, f.y));
		float h = hash(floor(t));
		col = mix(vec3(0.42, 0.39, 0.47), vec3(0.5, 0.47, 0.55), h);
		col = mix(col, vec3(0.2, 0.18, 0.24), grout);
	} else {
		vec3 ice = style == 2 ? vec3(0.8, 0.7, 0.93) : vec3(0.8, 0.88, 0.96);
		// Faint skate scratches.
		float s = hash(floor(p * vec2(0.6, 7.0)));
		ice -= vec3(0.03) * step(0.93, s);
		col = ice;
		vec3 red = vec3(0.86, 0.16, 0.13);
		vec3 blue = vec3(0.2, 0.34, 0.86);
		if (markings) {
		// Lines across the long side (x).
		col = mix(col, red, band(p.x, 0.0, 0.6));
		col = mix(col, blue, band(abs(p.x), room_half.x * 0.36, 0.6));
		col = mix(col, red, band(abs(p.x), room_half.x * 0.86, 0.25));
		col = mix(col, blue, ring(p, vec2(0.0), 6.0, 0.25));
		col = mix(col, blue, 1.0 - step(0.5, length(p)));
		for (int i = 0; i < 4; i++) {
			vec2 c = vec2(i < 2 ? -1.0 : 1.0, mod(float(i), 2.0) < 0.5 ? -1.0 : 1.0) * vec2(room_half.x * 0.62, room_half.y * 0.45);
			col = mix(col, red, ring(p, c, 4.5, 0.2));
			col = mix(col, red, 1.0 - step(0.6, length(p - c)));
		}
		}
		// The boards' shadow line round the edge.
		vec2 e = room_half - abs(p);
		float edge = min(e.x, e.y);
		col *= mix(0.86, 1.0, smoothstep(0.0, 1.2, edge));
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
