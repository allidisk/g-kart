// Flipnote-style sketch shading for one element: a base colour, plus a shadow
// colour drawn as pixel hatching. The outline (third colour) is a separate
// pass: see sketch_outline.gdshader, set as this material's Next Pass.
//
// Faces always look flat and faceted: the shader works out each face's
// direction itself, so meshes can be exported with smooth normals (which
// keep the outlines crack-free) without looking smooth.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

// Shared by every sketch material; set by the SketchClock autoload.
global uniform float sketch_frame;
global uniform vec3 sketch_light_dir;
global uniform float sketch_hatch_jitter;
global uniform float sketch_pixel_scale;
/** 1 = the pixel/sketch filter (hatching, jitter). 0 = steady flat shading
    (Settings > PIXEL FILTER off, for photosensitive players). */
global uniform float sketch_filter_on;

group_uniforms colors;
/** Colour 1: the main colour, used where the surface faces the light. */
uniform vec4 base_color : source_color = vec4(1.0);
/** Colour 2: the shadow colour, drawn as hatch lines (or solid if hatching is off). */
uniform vec4 shadow_color : source_color = vec4(0.48, 0.25, 0.89, 1.0);

group_uniforms shading;
/** How lit a surface must be (0-1) to show only the base colour. Lower = less shadow. */
uniform float light_threshold : hint_range(0.0, 1.0) = 0.55;
/** Below this light level (0-1), single hatching becomes cross-hatching. */
uniform float dark_threshold : hint_range(0.0, 1.0) = 0.25;
/** Pixels between hatch lines. Smaller = denser shadow. */
uniform int hatch_spacing : hint_range(2, 8) = 3;
/** Off = shadows are a solid block of the shadow colour instead of hatching. */
uniform bool use_hatching = true;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	// Flat face direction from the screen-space slope of the surface.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, -VERTEX) < 0.0) {
		n = -n;
	}
	vec3 l = normalize((VIEW_MATRIX * vec4(sketch_light_dir, 0.0)).xyz);
	float lit = clamp(dot(n, l) * 0.5 + 0.5, 0.0, 1.0);

	// Hatching sits on a chunky pixel grid (sketch_pixel_scale screen pixels per
	// hatch pixel), so it keeps its size whatever the render resolution. It
	// shifts and the band edges jitter every "drawing" (every 2nd frame).
	vec2 px = floor(FRAGCOORD.xy / max(sketch_pixel_scale, 1.0));
	float spacing = float(hatch_spacing);
	float shift = floor(hash(vec2(sketch_frame, 1.7)) * spacing);
	bool filter_on = sketch_filter_on > 0.5;
	float t = lit + (filter_on ? (hash(px + sketch_frame) - 0.5) * sketch_hatch_jitter : 0.0);
	bool line_a = mod(px.x + px.y + shift, spacing) < 1.0;
	bool line_b = mod(px.x - px.y + shift, spacing) < 1.0;

	vec3 col = base_color.rgb;
	if (use_hatching && filter_on) {
		if (t < dark_threshold) {
			if (line_a || line_b) col = shadow_color.rgb;
		} else if (t < light_threshold) {
			if (line_a) col = shadow_color.rgb;
		}
	} else if (t < light_threshold) {
		col = shadow_color.rgb;
	}
	ALBEDO = col;
}
