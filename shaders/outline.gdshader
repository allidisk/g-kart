// Thick cartoon ink outline: an inflated, inside-out copy of the mesh drawn
// behind it, a fixed number of screen pixels wide at any distance (but it
// thins out far away so distant karts don't turn into black blobs).
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.04, 0.03, 0.05, 1.0);
/** Line width in pixels at 1080p. */
uniform float width = 3.0;
instance uniform vec3 bend = vec3(0.0);
instance uniform float bend_height = 1.0;

/** "Mickey's ears": turn the mesh about its own upright axis so its front (-Z)
    always faces whichever camera is looking (each one, in split screen). */
uniform bool face_camera = false;
/** ...but swing round behind, to the other side, while the model's face points
    to the left of the picture (so it never hangs in front of the face). */
uniform bool face_camera_swing = false;
/** Swings the hanging end about where it's tied (radians). */
uniform float dangle = 0.0;

vec3 to_camera(vec3 v, mat4 model, vec3 cam) {
	vec2 c = (inverse(model) * vec4(cam, 1.0)).xz;
	c = length(c) > 0.0001 ? normalize(c) : vec2(0.0, -1.0);
	if (face_camera_swing) {
		float a = degrees(atan(c.x, -c.y));   // where the camera is: 0 = in front, + = the model's right
		float turn = PI * (1.0 - smoothstep(-42.0, -20.0, a)) * smoothstep(-122.0, -108.0, a);
		c = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * c;
	}
	return vec3(-c.y * v.x - c.x * v.z, v.y, c.x * v.x - c.y * v.z);
}

void vertex() {
	if (face_camera) {
		vec2 tie = VERTEX.xy - vec2(0.1, 0.1);
		float swing = dangle * clamp(length(tie) * 3.0, 0.0, 1.0);
		if (dangle != 0.0) {
			VERTEX.xy = vec2(0.1) + mat2(vec2(cos(swing), sin(swing)), vec2(-sin(swing), cos(swing))) * tie;
		}
		VERTEX = to_camera(VERTEX, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
		NORMAL = to_camera(NORMAL, MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	}
	float k = clamp(VERTEX.y / bend_height, 0.0, 1.5);
	vec3 v = VERTEX;
	v.xz += bend.xz * k * k;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(v, 1.0);
	vec3 view_normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 dir = (PROJECTION_MATRIX * vec4(view_normal, 0.0)).xy;
	float len = length(dir);
	dir = len > 0.0001 ? dir / len : vec2(0.0);
	float px = width * VIEWPORT_SIZE.y / 1080.0;
	float fade = clamp(12.0 / max(clip.w, 0.01), 0.35, 1.0);
	clip.xy += dir * px * fade * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
