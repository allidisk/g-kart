// Colour 3 of an element: a wobbly hand-drawn outline. Used as the Next Pass
// of a sketch_toon material. It draws a slightly inflated, inside-out copy
// of the mesh behind it, a fixed number of screen pixels thick.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

global uniform float sketch_frame;
global uniform float sketch_line_wobble;
global uniform float sketch_pixel_scale;
/** Your own Diminishment: outlines slip out of register (sketch pixels, set by the room). */
global uniform vec2 sketch_outline_shift;

/** Colour 3: the outline colour. */
uniform vec4 outline_color : source_color = vec4(0.14, 0.07, 0.31, 1.0);
/** Outline thickness in sketch pixels (each is sketch_pixel_scale screen pixels). 0 = no outline. */
uniform float outline_width : hint_range(0.0, 4.0) = 1.0;
/** Set per object by the room: 1 = you are looking at it and can interact. */
instance uniform float highlight = 0.0;
/** Outline colour while highlighted (the room sets it from room_settings). */
instance uniform vec4 highlight_color : source_color = vec4(1.0, 0.95, 0.3, 1.0);

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 view_normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 dir = (PROJECTION_MATRIX * vec4(view_normal, 0.0)).xy;
	float len = length(dir);
	dir = len > 0.0001 ? dir / len : vec2(0.0);
	// Each vertex gets a new random thickness every drawing: the line boil.
	float wobble = 1.0 + (hash(float(VERTEX_ID) * 1.31 + sketch_frame * 7.7) - 0.5) * 2.0 * sketch_line_wobble;
	clip.xy += dir * outline_width * (1.0 + highlight) * max(sketch_pixel_scale, 1.0) * wobble * 2.0 / VIEWPORT_SIZE * clip.w;
	clip.xy += sketch_outline_shift * max(sketch_pixel_scale, 1.0) * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = mix(outline_color.rgb, highlight_color.rgb, highlight);
}
