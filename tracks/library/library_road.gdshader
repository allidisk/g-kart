// Hop's Library's road, all paper. UV.x 0..1 across, UV.y metres along.
// UV2.x: 0 the paper strip on the floor, 1 book covers up the pile, 2 the
// cupboards' wood, 3 the strip over the table, 4 an open book's pages,
// 5 the sides of the books (UV2.y = height). `pulse`: 1 on the beat, fading.
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float road_width = 15.0;
uniform float pulse = 0.0;

const vec3 INK = vec3(0.17, 0.11, 0.08);
const vec3 PAPER = vec3(0.86, 0.8, 0.7);

vec3 cover(float n) {
	float k = mod(n, 5.0);
	if (k < 0.5) return vec3(0.86, 0.33, 0.28);
	if (k < 1.5) return vec3(0.31, 0.5, 0.82);
	if (k < 2.5) return vec3(0.89, 0.69, 0.24);
	if (k < 3.5) return vec3(0.35, 0.61, 0.36);
	return vec3(0.5, 0.36, 0.67);
}

void vertex() {
	// The pile squashes a little on every beat.
	if (UV2.x > 0.5 && UV2.x < 1.5) {
		VERTEX.y -= 0.07 * pulse;
	}
}

void fragment() {
	float across = UV.x * road_width;
	float edge = min(UV.x, 1.0 - UV.x) * road_width;
	float mid = abs(across - road_width * 0.5);
	float v = UV.y;
	float w = fwidth(v);
	vec3 col = PAPER;
	int kind = int(UV2.x + 0.5);
	if (kind == 0 || kind == 3) {
		vec3 rim = kind == 0 ? vec3(0.31, 0.64, 0.91) : vec3(1.0, 0.82, 0.3);
		if (edge < 0.18) {
			col = vec3(1.0);
		} else if (edge < 0.3) {
			col = INK;
		} else if (edge < 0.85) {
			col = rim;
		} else if (edge < 0.97) {
			col = INK;
		} else if (mid < 0.2 && mod(v, 7.0) < 3.2) {
			col = mix(PAPER, rim, 0.8);
		}
	} else if (kind == 1) {
		float b = v / 5.2;
		float f = fract(b) * 5.2;
		col = cover(floor(b));
		if (f < 0.16 + w || f > 5.04 - w) {
			col = INK;
		} else if (f < 0.9) {
			col = PAPER * (0.9 + 0.1 * step(0.5, fract(f * 5.0)));
		} else if (f < 1.04) {
			col = INK;
		} else if (edge > 1.2 && (abs(f - 1.7) < 0.12 || abs(f - 4.4) < 0.12)) {
			col = mix(col, vec3(1.0, 0.93, 0.7), 0.75);
		}
		if (edge < 0.18) {
			col = INK;
		}
	} else if (kind == 2) {
		float g = sin(across * 1.7 + sin(v * 0.16) * 1.8) * sin(across * 4.3 + v * 0.05);
		col = mix(vec3(0.7, 0.47, 0.31), vec3(0.62, 0.4, 0.26), smoothstep(0.1, 0.16, g));
		if (edge < 0.18) {
			col = INK;
		} else if (edge < 0.7) {
			col = vec3(0.8, 0.57, 0.38);
		} else if (edge < 0.8) {
			col = INK;
		}
	} else if (kind == 4) {
		// Lines of print down both pages, and the fold between them.
		float line = fract(v / 1.5);
		float word = fract(sin(floor(v / 1.5) * 91.7 + floor(across * 0.8) * 37.3) * 4375.5);
		if (edge < 0.25) {
			col = INK;
		} else if (edge < 0.8) {
			col = vec3(0.86, 0.33, 0.28);
		} else if (mid < 0.14) {
			col = INK;
		} else if (mid < 0.7) {
			col = PAPER * mix(0.78, 1.0, mid / 0.7);
		} else if (edge > 1.6 && mid > 1.1 && line < 0.36 && word > 0.16) {
			col = mix(PAPER, vec3(0.45, 0.4, 0.45), 0.75 * (1.0 - smoothstep(0.35, 0.9, w)));
		}
	} else {
		float h = UV2.y / 1.5;
		float f = fract(h);
		col = f < 0.12 ? INK : (f < 0.3 || f > 0.9 ? cover(floor(h + 0.1) + 2.0) : PAPER * (0.86 + 0.14 * step(0.5, fract(h * 9.0))));
	}
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = pow(col, vec3(2.2));
	ROUGHNESS = 1.0;
}
