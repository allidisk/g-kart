// Heist Highway's road, one look per zone (style):
// 0 hall - Project Echo's polished tiles (aero_floor) with a glowing aqua
//          edge strip, like the museum's skirting.
// 1 ramp - steel plates with yellow/black hazard edges (Echo's metal floor).
// 2 roof - dark rooftop deck, white dashed centre line, white edge lines.
// 3 lot  - parking-lot tarmac, yellow dashed centre line, white edges.
// UV.x 0..1 across, UV.y metres along.
shader_type spatial;

uniform int style = 0;
uniform float road_width = 16.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float x = UV.x * road_width;              // metres from the left edge
	float edge = min(x, road_width - x);      // metres to the nearer edge
	float along = UV.y;
	vec3 color;
	float rough = 0.5;
	float spec = 0.4;
	vec3 glow = vec3(0.0);
	if (style == 0) {
		vec2 tile = world.xz / 1.5;
		vec2 f = abs(fract(tile) - 0.5);
		float grout = smoothstep(0.475, 0.49, max(f.x, f.y));
		float checker = mod(floor(tile.x) + floor(tile.y), 2.0);
		color = mix(vec3(0.12, 0.45, 0.62), vec3(0.2, 0.56, 0.7), checker);
		color = mix(color, vec3(0.88, 0.98, 1.0), grout * 0.7) * 0.75;
		rough = mix(0.1, 0.4, grout);
		spec = 0.6;
		// Glowing strip along each edge, and a gold guide line down the middle.
		float strip = smoothstep(0.42, 0.3, edge) * step(0.12, edge);
		glow = vec3(0.25, 0.85, 0.95) * strip * 1.6 + color * 0.25;   // (polished: lit by the lamps all along)
		color = mix(color, vec3(0.97, 1.0, 1.0), smoothstep(0.12, 0.08, edge));
		float mid = abs(x - road_width * 0.5);
		color = mix(color, vec3(1.0, 0.76, 0.2), smoothstep(0.14, 0.1, mid) * step(1.5, mod(along, 4.0)));
	} else if (style == 1) {
		vec2 plate = vec2(x, along) / 1.2;
		vec2 f = abs(fract(plate) - 0.5);
		float seam = smoothstep(0.47, 0.49, max(f.x, f.y));
		color = mix(vec3(0.4, 0.42, 0.45), vec3(0.47, 0.49, 0.52), hash(floor(plate)));
		color = mix(color, vec3(0.25, 0.26, 0.28), seam);
		rough = 0.35;
		spec = 0.7;
		if (edge < 0.9) {
			float s = mod(along + x, 1.6) < 0.8 ? 1.0 : 0.0;
			color = mix(vec3(0.08, 0.08, 0.1), vec3(0.95, 0.75, 0.1), s);
		}
	} else if (style == 2) {
		float n = hash(floor(world.xz * 4.0));
		color = mix(vec3(0.2, 0.22, 0.27), vec3(0.24, 0.26, 0.31), n);
		rough = 0.8;
		spec = 0.2;
		color = mix(color, vec3(0.92, 0.95, 1.0), smoothstep(0.5, 0.42, edge) * step(0.22, edge));
		float mid = abs(x - road_width * 0.5);
		color = mix(color, vec3(0.92, 0.95, 1.0), smoothstep(0.13, 0.09, mid) * step(2.5, mod(along, 5.0)));
	} else {
		float n = hash(floor(world.xz * 5.0));
		color = mix(vec3(0.17, 0.17, 0.19), vec3(0.21, 0.21, 0.23), n);
		rough = 0.85;
		spec = 0.2;
		color = mix(color, vec3(0.95, 0.95, 0.92), smoothstep(0.45, 0.38, edge) * step(0.2, edge));
		float mid = abs(x - road_width * 0.5);
		color = mix(color, vec3(1.0, 0.8, 0.15), smoothstep(0.14, 0.1, mid) * step(3.0, mod(along, 6.0)));
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = glow;
}
