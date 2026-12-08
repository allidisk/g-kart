class_name GkcCrowd
extends MultiMeshInstance3D
## A crowd of flat fans for G-Kart Circuit, one MultiMesh: every fan is a card
## that turns to face the camera (upright), cut from one shared atlas of fan
## pictures, bobbing and cheering (some swap to a second, arms-up frame).
##
## Fans, by home game (all copied into g-kart):
##   bingit   Bingit Hockey skater skins drawn by Flintdisk (tracks/rink/crowd)
##   sprout   Project Seedling's sprouts (tracks/rink/crowd)
##   aero     Aero Guards, share, contestant: the drivers' own 3D
##            models rendered flat by tools/gen_fan_sprites.gd (tracks/gkc/fans),
##            sitting and at the top of their victory pose, in colour variants.

const CROWD_DIR := "res://tracks/rink/crowd/"
const FAN_DIR := "res://tracks/gkc/fans/"
const BINGIT := ["bingit_greenskater.png", "bingit_pinkskater.png", "bingit_redskater.png",
	"bingit_whiteskater.png", "bingit_WillionSkater.png", "bingit_steve.png", "bingit_specialguy.png",
	"bingit_retroguy.png", "bingit_goldenguy.png", "bingit_robobingit.png", "bingit_turretguy.png"]
## Rendered fans: id, variants.
const RENDERED := {"aero": ["aero_guard", 5], "share": ["share_dude", 5], "contestant": ["contestant", 4]}
## How tall each kind shows (m), the whole card.
const HEIGHT := {"bingit": 1.9, "sprout": 1.3, "aero": 1.7, "share": 2.1, "contestant": 1.45}
const CELL := 128
const COLS := 8

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, depth_draw_opaque;
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform float cols = 8.0;
uniform float rows = 8.0;
uniform float excite = 0.5;
uniform float bright = 1.0;
void vertex() {
	float ph = INSTANCE_CUSTOM.z;
	float speed = 2.4 + fract(ph * 7.31) * 2.6;
	float wave = sin(TIME * speed + ph * 6.2832);
	float up = max(wave, 0.0);
	bool cheer = wave > 0.55 - excite * 0.5;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float s = length(MODEL_MATRIX[1].xyz);
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 dir = cam - origin;
	dir.y = 0.0;
	dir = normalize(dir + vec3(0.0001, 0.0, 0.0));
	vec3 right = vec3(dir.z, 0.0, -dir.x);
	float lean = sin(TIME * speed * 0.5 + ph * 3.0) * 0.06 * excite;
	vec3 w = origin + right * (VERTEX.x * s + VERTEX.y * s * lean) + vec3(0.0, VERTEX.y * s + up * 0.22 * s * excite, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(dir, 0.0)).xyz);
	float cell = cheer ? INSTANCE_CUSTOM.y : INSTANCE_CUSTOM.x;
	vec2 cr = vec2(mod(cell, cols), floor(cell / cols));
	vec2 uv = UV;
	if (INSTANCE_CUSTOM.w > 0.5) { uv.x = 1.0 - uv.x; }
	UV = (cr + uv) / vec2(cols, rows);
}
void fragment() {
	vec4 t = texture(atlas, UV);
	if (t.a < 0.5) { discard; }
	ALBEDO = t.rgb * bright;
}
"""

## kind -> Array of [cell a, cell b]
static var _cells := {}
static var _atlas: Texture2D
static var _rows := 1
static var _shader: Shader


## The shared atlas (built once).
static func ensure_atlas() -> void:
	if _atlas != null:
		return
	var imgs: Array = []   # [kind, Image a, Image b or null]
	for n: String in BINGIT:
		imgs.append(["bingit", _img(CROWD_DIR + n), null])
	for f: String in ResourceLoader.list_directory(CROWD_DIR):
		if f.begins_with("sprout_") and f.ends_with(".svg"):
			imgs.append(["sprout", _img(CROWD_DIR + f), null])
	for kind: String in RENDERED:
		var r: Array = RENDERED[kind]
		for v in int(r[1]):
			imgs.append([kind, _img(FAN_DIR + "%s_%d_a.png" % [r[0], v]), _img(FAN_DIR + "%s_%d_b.png" % [r[0], v])])
	var count := 0
	for e: Array in imgs:
		count += 1 if e[2] == null else 2
	_rows = int(ceil(float(count) / COLS))
	var big := Image.create(CELL * COLS, CELL * _rows, false, Image.FORMAT_RGBA8)
	var at := 0
	_cells.clear()
	for e: Array in imgs:
		var ca := at
		_blit(big, e[1], at)
		at += 1
		var cb := ca
		if e[2] != null:
			cb = at
			_blit(big, e[2], at)
			at += 1
		if not _cells.has(e[0]):
			_cells[e[0]] = []
		(_cells[e[0]] as Array).append([ca, cb])
	big.generate_mipmaps()
	_atlas = ImageTexture.create_from_image(big)
	_shader = Shader.new()
	_shader.code = SHADER


static func _img(path: String) -> Image:
	var tex := load(path) as Texture2D
	if tex == null:
		return Image.create(4, 4, false, Image.FORMAT_RGBA8)
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Into cell n: fitted, bottom-centred, a transparent margin round it.
static func _blit(big: Image, img: Image, n: int) -> void:
	var used := img.get_used_rect()
	if used.size.x > 0 and used.size.y > 0:
		img = img.get_region(used)
	var room := CELL - 6
	var k := minf(float(room) / img.get_width(), float(room) / img.get_height())
	var w := maxi(int(img.get_width() * k), 1)
	var h := maxi(int(img.get_height() * k), 1)
	img.resize(w, h, Image.INTERPOLATE_LANCZOS)
	var x0 := (n % COLS) * CELL + (CELL - w) / 2
	var y0 := (n / COLS) * CELL + (CELL - 2 - h)
	big.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(x0, y0))


## How many pictures a kind has.
static func variants(kind: String) -> int:
	ensure_atlas()
	return (_cells.get(kind, []) as Array).size()


## A crowd: fans = Array of [Vector3 spot (feet / seat), kind]; excite 0..1.
static func make(fans: Array, excite := 0.5, bright := 1.0, seed_n := 1) -> GkcCrowd:
	ensure_atlas()
	var c := GkcCrowd.new()
	c.name = "Crowd"
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.center_offset = Vector3(0, 0.5, 0)
	q.custom_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 3, 3))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = fans.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	for k in fans.size():
		var kind: String = fans[k][1]
		var list: Array = _cells.get(kind, _cells["bingit"])
		var cell: Array = list[rng.randi() % list.size()]
		var h := float(HEIGHT.get(kind, 1.7)) * rng.randf_range(0.92, 1.08)
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3(h, h, h)), fans[k][0]))
		mm.set_instance_custom_data(k, Color(cell[0], cell[1], rng.randf(), 1.0 if rng.randf() < 0.5 else 0.0))
	c.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("atlas", _atlas)
	m.set_shader_parameter("cols", float(COLS))
	m.set_shader_parameter("rows", float(_rows))
	m.set_shader_parameter("excite", excite)
	m.set_shader_parameter("bright", bright)
	c.material_override = m
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return c
