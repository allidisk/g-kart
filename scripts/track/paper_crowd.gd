class_name PaperCrowd
extends MultiMeshInstance3D
## A crowd of flat paper fans (cut-out cards with a white paper edge, in the
## paper look of Hop's world), one MultiMesh. Every fan jumps on the beat
## (set `beat` each frame), each a little out of step with its neighbours.
## Fans are cards standing on their spots, facing the transform's +Z.

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
uniform sampler2D tex : filter_linear_mipmap;
uniform float beat = 0.0;
uniform float hop = 0.35;
varying vec3 col;
varying vec3 skin;
void vertex() {
	float ph = fract(float(INSTANCE_ID) * 0.6180339) * 0.35;
	float b = fract(beat + ph);
	float up = pow(1.0 - abs(b * 2.0 - 1.0), 2.0) * hop * (0.6 + 0.8 * fract(float(INSTANCE_ID) * 0.37));
	VERTEX.y += up;
	int s = int(fract(float(INSTANCE_ID) * 0.7548777) * 4.0);
	skin = s == 0 ? vec3(1.0, 0.72, 0.52) : s == 1 ? vec3(0.62, 0.38, 0.22) : s == 2 ? vec3(0.85, 0.56, 0.36) : vec3(0.38, 0.22, 0.13);
	col = COLOR.rgb;
}
void fragment() {
	vec4 t = texture(tex, UV);
	if (t.a < 0.5) { discard; }
	ALBEDO = mix(mix(vec3(1.0), col, t.r), skin, t.g) * mix(1.0, 0.82, t.b);
}
"""




## A crowd of fans at `spots` (each a transform: origin on the floor), each
## `height` tall, shirts from `cols`.
static func make(spots: Array[Transform3D], cols: Array[Color], tex: Texture2D, height := 1.7, seed_n := 1) -> PaperCrowd:
	var pc := PaperCrowd.new()
	pc.name = "PaperCrowd"
	var q := QuadMesh.new()
	q.size = Vector2(height * 0.5, height)
	q.center_offset = Vector3(0, height * 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = spots.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	for k in spots.size():
		var s := rng.randf_range(0.85, 1.12)
		mm.set_instance_transform(k, Transform3D(spots[k].basis.scaled(Vector3(s * (1.0 if rng.randf() < 0.5 else -1.0), s, 1.0)), spots[k].origin))
		mm.set_instance_color(k, (cols[rng.randi() % cols.size()] as Color).srgb_to_linear())
	pc.multimesh = mm
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	m.shader = sh
	m.set_shader_parameter("tex", tex)
	pc.material_override = m
	pc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return pc


func set_beat(b: float) -> void:
	(material_override as ShaderMaterial).set_shader_parameter("beat", b)


func set_hop(h: float) -> void:
	(material_override as ShaderMaterial).set_shader_parameter("hop", h)


## (tinted per fan), green = the head (a skin tone), blue = shading down one side,
## (shirt tinted per fan, head a skin tone), blue = shading down one side,
## black = the white paper edge all round.
static func texture() -> Texture2D:
	var w := 64
	var h := 128
	var inside := PackedByteArray()
	inside.resize(w * h)
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var on := false
			on = on or p.distance_to(Vector2(32, 30)) < 11.0                         # head
			on = on or (Rect2(19, 43, 26, 82).has_point(p))                         # body
			on = on or _seg(p, Vector2(21, 50), Vector2(9, 14), 4.5)                 # arms up
			on = on or _seg(p, Vector2(43, 50), Vector2(55, 14), 4.5)
			inside[y * w + x] = 1 if on else 0
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var edge := 3
	for y in h:
		for x in w:
			var near := false
			var core := inside[y * w + x] == 1
			if not core:
				for dy in range(-edge, edge + 1):
					for dx in range(-edge, edge + 1):
						var xx := x + dx
						var yy := y + dy
						if dx * dx + dy * dy <= edge * edge and xx >= 0 and yy >= 0 and xx < w and yy < h and inside[yy * w + xx] == 1:
							near = true
							break
					if near:
						break
			if core:
				var head := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(32, 30)) < 11.0
				# (green = the head, in skin colour; blue = a soft shade down one side)
				img.set_pixel(x, y, Color(0.0 if head else 1.0, 1.0 if head else 0.0, 0.25 if x > 40 else 0.0, 1.0))
			elif near:
				img.set_pixel(x, y, Color(0, 0, 0, 1))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _seg(p: Vector2, a: Vector2, b: Vector2, r: float) -> bool:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t) < r
