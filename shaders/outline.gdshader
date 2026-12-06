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

void vertex() {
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
