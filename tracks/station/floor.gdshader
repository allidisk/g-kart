// Channel G Studios floors. UV.x goes 0..1 across the road (left to right),
// UV.y is metres along it. style: 0 station tile, 1 concrete path,
// 2 warning-track clay, 3 locker-room rubber, 4 street asphalt.
shader_type spatial;
render_mode diffuse_toon;

uniform int style = 0;
uniform float road_width = 16.0;
uniform vec4 stripe_a : source_color = vec4(0.16, 0.45, 0.95, 1.0);
uniform vec4 stripe_b : source_color = vec4(0.95, 0.3, 0.25, 1.0);
/** 0..1: how wet (darker, shinier) the floor is. */
uniform float wet = 0.0;
/** 0..1: how much snow is lying on it. */
uniform float snow = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void fragment() {
	float x = UV.x * road_width;   // metres from the left edge
	float along = UV.y;
	float edge = min(x, road_width - x);
	vec3 col;
	if (style == 5) {
		// The newsroom floor: slate-blue checker tiles with dark grout.
		vec2 t = UV / 2.5;
		vec2 f = fract(t);
		float grout = step(0.95, max(f.x, f.y));
		float chk = mod(floor(t.x) + floor(t.y), 2.0);
		col = mix(vec3(0.15, 0.2, 0.29), vec3(0.2, 0.26, 0.36), chk);
		col = mix(col, vec3(0.08, 0.1, 0.16), grout);
		edge = road_width;
	} else if (style == 0) {
		// Big glossy tiles, thin grout, guide stripes near each edge.
		vec2 t = vec2(x, along) / 2.0;
		vec2 f = fract(t);
		float grout = step(0.96, max(f.x, f.y));
		vec3 tile = mix(vec3(0.86, 0.88, 0.92), vec3(0.8, 0.83, 0.88), step(0.5, hash(floor(t))));
		col = mix(tile, vec3(0.62, 0.65, 0.72), grout);
		if (abs(edge - 1.1) < 0.18) col = x < road_width * 0.5 ? stripe_a.rgb : stripe_b.rgb;
		if (abs(x - road_width * 0.5) < 0.1 && mod(along, 4.0) < 2.0) col = vec3(0.98, 0.82, 0.25);
	} else if (style == 1) {
		vec2 t = vec2(x / 4.0, along / 4.0);
		vec2 f = fract(t);
		float joint = step(0.975, max(f.x, f.y));
		col = mix(vec3(0.74, 0.73, 0.7), vec3(0.7, 0.69, 0.66), step(0.6, hash(floor(vec2(x, along) * 3.0))));
		col = mix(col, vec3(0.5, 0.49, 0.47), joint);
	} else if (style == 2) {
		// Red-brown clay with raked lines.
		float rake = 0.5 + 0.5 * sin(x * 5.0 + sin(along * 0.4) * 0.6);
		col = mix(vec3(0.72, 0.38, 0.24), vec3(0.66, 0.33, 0.2), rake * 0.6 + hash(floor(vec2(x, along) * 6.0)) * 0.4);
		if (edge < 0.25) col = vec3(0.95, 0.95, 0.92);
	} else if (style == 3) {
		col = mix(vec3(0.2, 0.22, 0.27), vec3(0.24, 0.26, 0.31), step(0.5, hash(floor(vec2(x, along) * 4.0))));
		if (abs(x - road_width * 0.5) < 1.2) col = mix(col, stripe_a.rgb, 0.75);
		if (abs(x - road_width * 0.5) < 0.25) col = vec3(0.95, 0.95, 0.92);
	} else {
		col = mix(vec3(0.38, 0.38, 0.41), vec3(0.35, 0.35, 0.38), step(0.7, hash(floor(vec2(x, along) * 5.0))));
		if (abs(edge - 0.5) < 0.12) col = vec3(0.95, 0.95, 0.92);
		if (abs(x - road_width * 0.5) < 0.12 && mod(along, 6.0) < 3.0) col = vec3(0.98, 0.85, 0.3);
	}
	col = mix(col, col * 0.62, wet);
	float drift = smoothstep(0.35, 0.75, hash(floor(vec2(x * 0.7, along * 0.7))) * 0.5 + (1.0 - edge / (road_width * 0.5)) * 0.7);
	col = mix(col, vec3(0.95, 0.97, 1.0), snow * mix(0.35, 1.0, drift));
	ALBEDO = col;
	ROUGHNESS = mix(0.6, 0.1, wet);
}

void light() {
	float fall = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;   // (lamps fade with distance, shade side too)
	float lit = step(0.05, dot(NORMAL, LIGHT)) * (LIGHT_IS_DIRECTIONAL ? ATTENUATION : 1.0);
	DIFFUSE_LIGHT += ALBEDO * mix(0.62, 1.0, lit) * fall * LIGHT_COLOR / PI * 1.1;
	if (wet > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		SPECULAR_LIGHT += step(0.97, dot(NORMAL, h)) * wet * LIGHT_COLOR * 0.4;
	}
}
