// The burrow's round room: packed earth, dusky up top, cut away exactly where
// the tunnels join it (points along each tunnel; w = its radius there, 0 = unused).
shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;

uniform sampler2D pattern : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 earth : source_color = vec4(0.52, 0.36, 0.27, 1.0);
uniform vec4 dusk : source_color = vec4(0.30, 0.20, 0.30, 1.0);
uniform float floor_y = 2.0;
uniform vec4 tunnel[32];
uniform vec4 ends[2];   // each tunnel's end in the room: point
uniform vec4 outward[2];   // and the way out

varying vec3 at;
varying vec3 face;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = abs(NORMAL);
}

void fragment() {
	for (int i = 0; i < 32; i++) {
		int e = i / 16;
		if (tunnel[i].w > 0.0 && distance(at, tunnel[i].xyz) < tunnel[i].w && dot(at - ends[e].xyz, outward[e].xyz) > 0.0) {
			discard;
		}
	}
	vec3 w = pow(face, vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 tex = texture(pattern, at.yz / 9.0).rgb * w.x + texture(pattern, at.xz / 9.0).rgb * w.y + texture(pattern, at.xy / 9.0).rgb * w.z;
	ALBEDO = tex * mix(earth.rgb, dusk.rgb, smoothstep(5.0, 15.0, at.y - floor_y));
}
