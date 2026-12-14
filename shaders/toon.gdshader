// Cartoon cel shading: flat colour with one hard shadow band, a soft rim
// highlight and an optional glossy spot. Used for karts, tracks and the
// hand-drawn-style characters (Bingit Hockey). Pair it with outline.gdshader
// as the Next Pass for the thick ink line.
shader_type spatial;
render_mode cull_back, diffuse_toon, specular_toon;

uniform vec4 albedo : source_color = vec4(1.0);
/** How dark the shadow side gets (0 = black, 1 = no shadow). */
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.62;
/** Colour the shadow side is tinted toward. */
uniform vec4 shadow_tint : source_color = vec4(0.35, 0.3, 0.55, 1.0);
/** Where the light/shadow edge sits (-1..1). */
uniform float band : hint_range(-1.0, 1.0) = 0.05;
uniform float rim_amount : hint_range(0.0, 1.0) = 0.25;
uniform float gloss : hint_range(0.0, 1.0) = 0.0;
uniform float emission_amount : hint_range(0.0, 4.0) = 0.0;
/** Per-object jelly bend: the top of the mesh is pushed by bend.xz (metres),
    fading in with height squared up to bend_height. Set per instance. */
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
	VERTEX.xz += bend.xz * k * k;
}

/** Multiply by the mesh's vertex colours (painted markings like stripes). */
uniform bool use_vertex_color = false;

void fragment() {
	ALBEDO = albedo.rgb * (use_vertex_color ? COLOR.rgb : vec3(1.0));
	EMISSION = ALBEDO * emission_amount;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// The sun: ATTENUATION is its shadow, the light/shadow band. A lamp
	// (omni/spot): ATTENUATION is distance falloff, so the whole light fades
	// with it, shade side too (otherwise its unfaded shade side shows up as
	// hard blocks, the shape of the renderer's light tiles).
	float fall = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	float lit = step(band, ndl) * (LIGHT_IS_DIRECTIONAL ? ATTENUATION : 1.0);
	vec3 shade = mix(ALBEDO * shadow_tint.rgb * 1.4, ALBEDO, shadow_strength);
	vec3 col = mix(shade, ALBEDO, lit) * fall;
	DIFFUSE_LIGHT += col * LIGHT_COLOR / PI * 1.1;
	float rim = step(0.72, 1.0 - dot(NORMAL, VIEW)) * rim_amount * lit * fall;
	DIFFUSE_LIGHT += vec3(rim) * LIGHT_COLOR / PI;
	if (gloss > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		float spec = step(0.97, dot(NORMAL, h)) * gloss * lit * fall;
		SPECULAR_LIGHT += vec3(spec) * LIGHT_COLOR;
	}
}
