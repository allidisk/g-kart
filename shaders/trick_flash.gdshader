shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// The trick flash (scripts/kart/trick_flash.gd): a camera-facing quad that
// draws either a soft bright ring (shape 0) or a four-point star glint
// (shape 1). White-hot in the middle, tinted toward the kart's paint, with a
// little sheen that slides round the ring.

uniform int shape = 0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;
// Ring: radius and thickness as a share of the quad's half-size.
uniform float radius = 0.8;
uniform float thickness = 0.12;

void vertex() {
	// Billboard: keep the quad's size, face the camera.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = 0.0;
	vec3 col = tint;
	if (shape == 0) {
		float d = abs(length(p) - radius) / thickness;
		float core = exp(-d * d * 2.5);
		float halo = exp(-d * d * 0.35) * 0.35;
		float ang = atan(p.y, p.x);
		float sheen = 0.65 + 0.35 * sin(ang * 3.0 + TIME * 9.0);
		a = (core + halo) * sheen;
		col = mix(tint, vec3(1.0), core * 0.75);
	} else {
		// Four-point star: thin bright cross that pinches to points.
		vec2 q = abs(p);
		float star = max(1.0 - (q.x * 7.0 + q.y), 0.0) + max(1.0 - (q.y * 7.0 + q.x), 0.0);
		float dot_ = exp(-dot(p, p) * 18.0);
		a = clamp(star * 1.3 + dot_, 0.0, 1.5);
		col = mix(tint, vec3(1.0), clamp(dot_ + star * 0.6, 0.0, 1.0));
	}
	ALBEDO = col * a * fade * 1.6;
	ALPHA = 1.0;
}
