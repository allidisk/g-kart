// The sea under the pier: rolling swells with foam crests, and the pier's
// neon and the moon glinting on them.
shader_type spatial;
render_mode diffuse_toon, specular_disabled, shadows_disabled;

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float far = clamp(length(VERTEX) / 260.0, 0.0, 1.0);
	float a = sin(at.x * 0.21 + TIME * 0.9 + sin(at.y * 0.13) * 1.6);
	float b = sin(at.y * 0.34 - TIME * 1.1 + sin(at.x * 0.09 + TIME * 0.2) * 2.0);
	float s = a * 0.45 + b * 0.55;
	vec3 col = mix(vec3(0.04, 0.12, 0.33), vec3(0.09, 0.27, 0.5), smoothstep(-0.05, 0.05, s));
	float crest = smoothstep(0.84, 0.88, s) * (1.0 - far);
	col = mix(col, vec3(0.6, 0.85, 0.95), crest);
	// Glints of pink and cyan, thinning out with distance.
	float g = sin(at.x * 0.6 + TIME * 1.7) * sin(at.y * 0.9 - TIME * 1.3);
	vec3 neon = mix(vec3(0.85, 0.25, 0.65), vec3(0.2, 0.75, 0.85), step(0.0, sin(at.x * 0.05 + at.y * 0.03)));
	float glint = smoothstep(0.9, 0.94, g) * (1.0 - far);
	ALBEDO = pow(mix(col, neon, glint), vec3(2.2));
	EMISSION = pow(mix(col * 0.6, neon, glint), vec3(2.2));
	ROUGHNESS = 1.0;
}
