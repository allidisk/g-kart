extends Node3D
## Hop's Library's room: Project Hop's own paper props (tracks/library/art, from
## its first level) blown up to S times their size there, standing about like the
## cut-outs they are, plus the furniture you drive on. As in the level, the
## lamps swing over two beats, the owl and the piles bob, the QUIET PLEASE sign
## jumps every bar, and the clock goes from 9:14 PM to 5:00 AM: here, over your
## race, so the sun's up on the last lap.

const T := preload("res://tracks/library/library_track.gd")
const ART := "res://tracks/library/art/"
const S := 14.0
const INK := Color("2b1d14")
const WOOD := Color("8f5c38")
const WOOD_DARK := Color("6b4026")
const WOOD_LIGHT := Color("b07a4e")
const CLOCK_START := 21.0 + 14.0 / 60.0
const CLOCK_END := 29.0
## The bookcases between the aisles (map rects) and their height. They meet at
## the corners: no way through.
const CASES := [
	[Rect2(46, 60, 9, 148), 26.0], [Rect2(46, 199, 274, 9), 26.0], [Rect2(55, 60, 221, 9), 26.0],
	[Rect2(60, 48, 7, 12), 14.0], [Rect2(102, 135, 220, 11), 26.0], [Rect2(312, 93, 10, 42), 9.0],
]
## Low walls of books laid flat: the last bend's inside, and the table's edge.
const LOW := [[Rect2(320, 200, 46, 7), 0.0, 3.0], [Rect2(276, 19, 92, 2), 10.0, 1.6], [Rect2(366, 21, 2, 72), 10.0, 1.6],
	[Rect2(69, 208, 3, 13), 0.0, 3.0], [Rect2(33, 163, 13, 3), 0.0, 3.0],   # (the first bend's kerb, joined to the bookcase)
	[Rect2(300, 91, 66, 2), 10.0, 1.6], [Rect2(276, 47, 2, 19), 10.0, 1.6]]
const CEILING := 100.0
const COVERS := [Color("d9544a"), Color("4f7fd0"), Color("e0b040"), Color("5a9c5a"), Color("7f5bb0"), Color("3aa6a0")]
## Books stacked along the inside of the big bends: [from, to (m), side].
const BENDS := [[128.0, 218.0, 1.0], [640.0, 704.0, 1.0], [896.0, 1072.0, -1.0], [1222.0, 1318.0, 1.0]]

var race: Node
var track: T
var _batch := {}
var _rng := RandomNumberGenerator.new()
var _bobs: Array = []      # [part, kind, phase, home]
var _lamps: Array = []     # [pivot, phase]
var _hour: Node3D
var _minute: Node3D
var _sign: Node3D
var _moon: Node3D
var _panes: Array[StandardMaterial3D] = []
var _env: Environment
var _sun: DirectionalLight3D
var _progress := 0.0
var _t := 0.0


func build(t: T) -> void:
	track = t
	_rng.seed = 914
	_environment()
	_room()
	_cupboards()
	_table()
	_bookcases()
	_wall_things()
	_dressing()
	for k: Array in _batch:
		Toon.add(self, (_batch[k] as SurfaceTool).commit(), Toon.mat(k[0], k[2], 0.0, k[1]))
	_batch.clear()


# --- Helpers ---------------------------------------------------------------------------

static func tex(file: String) -> Texture2D:
	return load(ART + file + ".png")


## A paper cut-out, `h` metres tall, pinned at `pivot` (share of the picture).
static func paper(parent: Node3D, file: String, h: float, xf: Transform3D, pivot := Vector2(0.5, 1.0)) -> PaperPart:
	var t := tex(file)
	var p := PaperPart.new()
	p.texture = t
	p.pixel_size = h / t.get_height()
	p.pivot_px = pivot * Vector2(t.get_width(), t.get_height())
	p.transform = xf
	parent.add_child(p)
	var r := h * 1.2 + p.width
	p.mesh_instance.custom_aabb = AABB(Vector3.ONE * -r, Vector3.ONE * r * 2.0)
	p.mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return p


## Turned to face map point `to` from map point `from` (+Z forward).
static func facing(from: Vector2, to: Vector2) -> Basis:
	return Basis(Vector3.UP, atan2(to.x - from.x, to.y - from.y))


func piece(mesh: Mesh, color: Color, xf: Transform3D, glow := 0.0, ink := 3.0) -> void:
	var key := [color, glow, ink]
	if not _batch.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batch[key] = st
	(_batch[key] as SurfaceTool).append_from(mesh, 0, xf)


func block(r: Rect2, y0: float, y1: float, color: Color, glow := 0.0, ink := 3.0) -> void:
	piece(Toon.box(Vector3(r.size.x, y1 - y0, r.size.y)), color, Transform3D(Basis(), T.at(r.get_center(), (y0 + y1) * 0.5)), glow, ink)


func solid(size: Vector3, xf: Transform3D, surface := "wall") -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	body.transform = xf
	add_child(body)


func solid_rect(r: Rect2, y0: float, y1: float, surface := "wall") -> void:
	solid(Vector3(r.size.x, y1 - y0, r.size.y), Transform3D(Basis(), T.at(r.get_center(), (y0 + y1) * 0.5)), surface)


## A flat printed panel, w x h, facing +Z of xf, the art repeated `times` across.
func panel(file: String, w: float, h: float, xf: Transform3D, times := 1.0, glow := 0.25) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Array in [[-1, 0, 0, 1], [-1, 1, 0, 0], [1, 1, 1, 0], [-1, 0, 0, 1], [1, 1, 1, 0], [1, 0, 1, 1]]:
		st.set_normal(Vector3.BACK)
		st.set_uv(Vector2(c[2] * times, c[3]))
		st.add_vertex(Vector3(c[0] * w * 0.5, c[1] * h, 0))
	var m := ShaderMaterial.new()
	m.shader = preload("res://tracks/library/library_paper.gdshader")
	m.set_shader_parameter("art", tex(file))
	m.set_shader_parameter("glow", glow)
	Toon.add(self, st.commit(), m, xf)


# --- The room --------------------------------------------------------------------------

func _environment() -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			_env = (n as WorldEnvironment).environment
			_env.background_mode = Environment.BG_COLOR
			_env.background_color = Color("141b38")
			_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_env.fog_enabled = false
		elif n is DirectionalLight3D:
			_sun = n as DirectionalLight3D
			_sun.rotation_degrees = Vector3(-52, 158, 0)
	_light(0.0)


## How the room's lit: 0 = night, 1 = sunrise.
func _light(day: float) -> void:
	if _env:
		_env.ambient_light_color = Color(0.72, 0.7, 0.98).lerp(Color(1.0, 0.86, 0.76), day)
		_env.ambient_light_energy = lerpf(0.68, 0.9, day)
		_env.background_color = Color("141b38").lerp(Color("7a5068"), day)
	if _sun:
		_sun.light_color = Color(0.86, 0.86, 1.0).lerp(Color(1.0, 0.78, 0.5), day)
		_sun.light_energy = lerpf(0.65, 1.1, day)
	for m in _panes:
		m.albedo_color.a = day


func _room() -> void:
	var r := T.ROOM
	var m := ShaderMaterial.new()
	m.shader = preload("res://tracks/library/library_paper.gdshader")
	m.set_shader_parameter("art", tex("floor"))
	m.set_shader_parameter("tile", 1.6 * S)
	var a := T.at(T.WAX.position)
	var b := T.at(T.WAX.end)
	m.set_shader_parameter("wax", Vector4(a.x, a.z, b.x, b.z))
	Toon.add(self, Toon.box(Vector3(r.size.x, 1.0, r.size.y)), m, Transform3D(Basis(), T.at(r.get_center(), -0.55)), "Floor")
	solid_rect(r, -1.05, -0.05, "offroad")
	for w: Array in [[Vector2(200, 2), r.size.x, 0.0], [Vector2(200, 246), r.size.x, PI], [Vector2(4, 124), r.size.y, PI * 0.5], [Vector2(396, 124), r.size.y, -PI * 0.5]]:
		var xf := Transform3D(Basis(Vector3.UP, w[2]), T.at(w[0], 0.0))
		panel("wall", w[1], 7.2 * S, xf, float(w[1]) / (24.0 * S), 0.12)
		solid(Vector3(w[1], 60.0, 2.0), xf * Transform3D(Basis(), Vector3(0, 28, -1.0)))


## The cupboards under the big bookcase (their tops are the road), and the
## bookcase itself standing on the back of them.
func _cupboards() -> void:
	var edges := [90.0, T.CRACKS[0] - T.CRACK, T.CRACKS[0] + T.CRACK, T.CRACKS[1] - T.CRACK, T.CRACKS[1] + T.CRACK, 237.5]
	for k in 3:
		var x0: float = edges[k * 2]
		var x1: float = edges[k * 2 + 1]
		var r := Rect2(x0, 13, x1 - x0, 25.9)
		block(r, -0.05, T.SHELF_H - 0.02, WOOD)
		solid_rect(r, -0.05, T.SHELF_H - 0.02, "offroad")
		for d in 3:   # doors and their knobs
			var w := (x1 - x0) / 3.0
			var c := x0 + (d + 0.5) * w
			piece(Toon.box(Vector3(w - 1.6, T.SHELF_H - 2.4, 0.5)), WOOD_LIGHT, Transform3D(Basis(), T.at(Vector2(c, 39.0), T.SHELF_H * 0.5)))
			piece(Toon.ball(0.55), Color("e0b040"), Transform3D(Basis(), T.at(Vector2(c + w * 0.32, 39.6), T.SHELF_H * 0.55)))
		var h := 24.0
		piece(Toon.box(Vector3(x1 - x0, h, 9.0)), WOOD_DARK, Transform3D(Basis(), T.at(Vector2((x0 + x1) * 0.5, 17.5), T.SHELF_H + h * 0.5)))
		solid(Vector3(x1 - x0, h, 9.0), Transform3D(Basis(), T.at(Vector2((x0 + x1) * 0.5, 17.5), T.SHELF_H + h * 0.5)))
		panel("bookshelf", x1 - x0, h, Transform3D(Basis(), T.at(Vector2((x0 + x1) * 0.5, 22.06), T.SHELF_H)), maxf(roundf((x1 - x0) / (h * 400.0 / 560.0)), 1.0))
	_bob(paper(self, "owl", 9.0, Transform3D(Basis(), T.at(Vector2(166, 21), T.SHELF_H + 23.9))), "nod", 0.0)


func _table() -> void:
	var r := T.TABLE
	block(r, T.TABLE_H - 2.2, T.TABLE_H - 0.02, WOOD_LIGHT)
	block(r.grow(-1.5), -0.05, T.TABLE_H - 2.2, WOOD_DARK)
	solid_rect(r, -0.05, T.TABLE_H - 0.02, "offroad")
	# The desk lamp you drive round.
	var c := Vector2(322, 62)
	_bob(paper(self, "desk_lamp", 17.0, Transform3D(Basis(Vector3.UP, -0.9), T.at(c, T.TABLE_H - 0.1))), "nod", 0.5, 0.35)
	paper(self, "desk_lamp", 17.0, Transform3D(Basis(Vector3.UP, 0.67), T.at(c, T.TABLE_H - 0.1)))
	solid(Vector3(6, 14, 6), Transform3D(Basis(), T.at(c, T.TABLE_H + 7.0)))
	_lamp_light(T.at(c, T.TABLE_H + 7.5), 34.0, 2.2)
	for p: Array in [[Vector2(300, 60), 0.4], [Vector2(338, 28), -0.5], [Vector2(357, 86), -2.4]]:
		_bob(paper(self, "book_pile", 6.0, Transform3D(Basis(Vector3.UP, p[1]), T.at(p[0], T.TABLE_H))), "squash", 0.0)


func _lamp_light(p: Vector3, reach: float, power: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = Color(1.0, 0.85, 0.55)
	l.light_energy = power
	l.omni_range = reach
	add_child(l)


func _bookcases() -> void:
	for c: Array in CASES:
		var r: Rect2 = c[0]
		var h: float = c[1]
		block(r, -0.05, h, WOOD)
		solid_rect(r, -0.05, h + 6.0)
		var one := h * 400.0 / 560.0
		var m := r.get_center()
		var tx := maxf(roundf(r.size.x / one), 1.0)
		var tz := maxf(roundf(r.size.y / one), 1.0)
		if r.size.x > 12.0:
			panel("bookshelf", r.size.x, h, Transform3D(Basis(), T.at(Vector2(m.x, r.end.y + 0.08))), tx)
			panel("bookshelf", r.size.x, h, Transform3D(Basis(Vector3.UP, PI), T.at(Vector2(m.x, r.position.y - 0.08))), tx)
		if r.size.y > 11.5:
			panel("bookshelf", r.size.y, h, Transform3D(Basis(Vector3.UP, PI * 0.5), T.at(Vector2(r.end.x + 0.08, m.y))), tz)
			panel("bookshelf", r.size.y, h, Transform3D(Basis(Vector3.UP, -PI * 0.5), T.at(Vector2(r.position.x - 0.08, m.y))), tz)
	for b: Array in BENDS:
		_book_kerb(b[0], b[1], b[2])
	var covers := COVERS
	for w: Array in LOW:
		var r: Rect2 = w[0]
		var y0: float = w[1]
		var h: float = w[2]
		solid_rect(r, y0 - 0.1, y0 + h + 2.0)
		var along := r.size.x > r.size.y
		var long := r.size.x if along else r.size.y
		var n := maxi(int(long / 6.5), 1)
		var layers := 2
		for k in n:
			for j in layers:
				var mid := (k + 0.5) * long / n
				var c := r.position + (Vector2(mid, r.size.y * 0.5) if along else Vector2(r.size.x * 0.5, mid))
				var size := Vector3(long / n - 0.2, h / layers, (r.size.y if along else r.size.x))
				piece(Toon.box(size), covers[_rng.randi() % 6], Transform3D(Basis(Vector3.UP, (0.0 if along else PI * 0.5) + _rng.randf_range(-0.05, 0.05)), T.at(c, y0 + (j + 0.5) * h / layers)), 0.0, 2.5)


## A low wall of books laid flat, following the road's edge.
func _book_kerb(from: float, to: float, side: float) -> void:
	const LONG := 5.0
	var n := int((to - from) / LONG)
	var last := Vector3.ZERO
	for k in n + 1:
		var p := track.edge(track.sample_at(from + k * LONG), side, track.road_width * 0.5 + 1.9)
		if k > 0:
			var d := p - last
			var b := Basis(Vector3.UP, atan2(-d.z, d.x))
			var mid := (p + last) * 0.5
			for j in 2:
				piece(Toon.box(Vector3(d.length() - 0.15, 1.1, 2.4)), COVERS[_rng.randi() % 6], Transform3D(b * Basis(Vector3.UP, _rng.randf_range(-0.04, 0.04)), mid + Vector3.UP * (0.5 + j * 1.1)), 0.0, 2.5)
			solid(Vector3(d.length() + 0.4, 5.0, 2.2), Transform3D(b, mid + Vector3.UP * 2.4))
		last = p


# --- On the walls ----------------------------------------------------------------------

func _wall_things() -> void:
	var z := 2.4
	for x: float in [66, 200, 334]:
		_window(Transform3D(Basis(), T.at(Vector2(x, z), 43.0)), 46.0)
	_moon = paper(self, "moon", 13.0, Transform3D(Basis(), T.at(Vector2(200, z + 0.6), 74.0)), Vector2(0.5, 0.5))
	var clock := T.at(Vector2(133, z), 66.0)
	paper(self, "clock", 22.0, Transform3D(Basis(), clock), Vector2(0.5, 0.5))
	_hour = paper(self, "clock_hour", 6.4, Transform3D(Basis(), clock + Vector3(0, 0, 0.3)), Vector2(0.5, 0.95))
	_minute = paper(self, "clock_minute", 8.8, Transform3D(Basis(), clock + Vector3(0, 0, 0.5)), Vector2(0.5, 0.95))
	_sign = paper(self, "sign_quiet", 15.0, Transform3D(Basis(), T.at(Vector2(262, z), 32.0)))
	paper(self, "poster_read", 26.0, Transform3D(Basis(), T.at(Vector2(30, z), 28.0)))
	paper(self, "poster_overdue", 26.0, Transform3D(Basis(), T.at(Vector2(378, z), 28.0)))
	# Copies round the other walls, where you're looking most of the lap.
	paper(self, "poster_overdue", 24.0, Transform3D(Basis(Vector3.UP, PI * 0.5), T.at(Vector2(4.4, 150), 26.0)))
	paper(self, "poster_read", 24.0, Transform3D(Basis(Vector3.UP, -PI * 0.5), T.at(Vector2(395.6, 160), 26.0)))
	for x: float in [96, 300]:
		_window(Transform3D(Basis(Vector3.UP, PI), T.at(Vector2(x, 245.6), 28.0)), 44.0)
	# The front door, by the start.
	var d := T.at(Vector2(200, 245.4))
	piece(Toon.box(Vector3(34, 46, 1.2)), WOOD_DARK, Transform3D(Basis(), d + Vector3.UP * 23.0))
	for s: float in [-1.0, 1.0]:
		piece(Toon.box(Vector3(14.6, 42, 1.0)), WOOD, Transform3D(Basis(), d + Vector3(s * 7.6, 21, -0.7)))
		piece(Toon.box(Vector3(10, 14, 0.6)), Color("1c2450"), Transform3D(Basis(), d + Vector3(s * 7.6, 30, -1.3)))
		piece(Toon.box(Vector3(10, 12, 0.6)), WOOD_LIGHT, Transform3D(Basis(), d + Vector3(s * 7.6, 10, -1.3)))
		piece(Toon.ball(0.9), Color("e0b040"), Transform3D(Basis(), d + Vector3(s * 1.7, 19, -1.6)))


## A window `h` tall, with the sunrise behind its bars (it fades up over the
## night sky: see _light).
func _window(xf: Transform3D, h: float) -> void:
	paper(self, "window", h, xf)
	var g := Gradient.new()
	g.set_color(0, Color("ffcf6b"))
	g.set_color(1, Color("e8804e"))
	g.add_point(0.45, Color("ffb050"))
	var sky := GradientTexture2D.new()
	sky.gradient = g
	sky.fill_from = Vector2(0.5, 1.0)
	sky.fill_to = Vector2(0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = sky
	m.albedo_color = Color(1, 1, 1, 0)
	_panes.append(m)
	var k := h / 46.0
	for sx: float in [-1.0, 1.0]:
		for sy: float in [0.0, 1.0]:
			var q := QuadMesh.new()
			q.size = Vector2(8.6, 16.5) * k
			Toon.add(self, q, m, xf * Transform3D(Basis(), Vector3(sx * 4.75 * k, (13.6 + sy * 17.8) * k, 0.35)))


# --- Standing about --------------------------------------------------------------------

func _dressing() -> void:
	# [art, height (m), map spot, turn, how it moves]
	var things := [
		["sign_wet", 10.5, Vector2(166, 218), PI * 0.5, ""], ["sign_wet", 10.5, Vector2(76, 241), PI * 0.35, ""],
		["bucket", 9.5, Vector2(92, 141), -PI * 0.25, ""], ["bucket", 9.5, Vector2(12, 212), PI * 0.2, ""],
		["mop", 23.0, Vector2(12.5, 224), 0.9, ""], ["broom", 23.0, Vector2(11, 60), 0.6, ""], ["broom", 23.0, Vector2(388, 132), -0.9, ""],
		["book_pile", 7.0, Vector2(226, 217), PI * 0.5, "squash"], ["book_pile", 7.0, Vector2(120, 217), PI * 0.5, "squash"],
		["book_pile", 7.0, Vector2(38, 128), PI, "squash"], ["book_pile", 7.0, Vector2(150, 120), -PI * 0.5, "squash"],
		["book_pile", 7.0, Vector2(230, 153), PI * 0.5, "squash"], ["book_pile", 7.0, Vector2(388, 214), -2.0, "squash"],
		["trash_pile", 6.5, Vector2(270, 218), PI * 0.5, "squash"], ["trash_pile", 6.5, Vector2(196, 92), -PI * 0.5, "squash"],
		["trash_pile", 6.5, Vector2(12, 104), 0.7, "squash"], ["trash_pile", 6.5, Vector2(300, 152), -PI * 0.5, "squash"],
		["dust", 5.0, Vector2(12, 140), PI * 0.5, "hop"], ["dust", 5.0, Vector2(38, 100), PI * 0.8, "hop"], ["dust", 5.0, Vector2(385, 190), -PI * 0.5, "hop"],
		["dust", 5.0, Vector2(140, 154), -PI * 0.5, "hop"], ["dust", 5.0, Vector2(250, 86), PI * 0.4, "hop"], ["dust", 5.0, Vector2(310, 218), PI * 0.6, "hop"],
		["dust", 5.0, Vector2(110, 120), PI * 0.5, "hop"], ["dust", 5.0, Vector2(340, 120), PI, "hop"],
		["buffer", 21.0, Vector2(334, 104), 0.3, ""], ["bucket", 9.5, Vector2(370, 112), 0.0, ""],
	]
	for k in things.size():
		var d: Array = things[k]
		var p := paper(self, d[0], d[1], Transform3D(Basis(Vector3.UP, d[3]), T.at(d[2], -0.05)))
		if d[4] != "":
			_bob(p, d[4], 0.5 * (k % 2))
	solid(Vector3(8, 9, 8), Transform3D(Basis(), T.at(Vector2(92, 141), 4.4)))
	paper(self, "bucket", 9.5, Transform3D(Basis(Vector3.UP, PI * 0.25), T.at(Vector2(92, 141), -0.05)))
	# Hanging lamps over the aisles, on long cords (the two that swing at the
	# road are the hazards').
	for l: Array in [[Vector2(200, 214), 0.0], [Vector2(100, 214), 1.3], [Vector2(38, 150), 2.6], [Vector2(150, 90), 0.7], [Vector2(262, 122), 2.0], [Vector2(150, 156), 1.0], [Vector2(382, 150), 3.0]]:
		var pivot := Node3D.new()
		pivot.position = T.at(l[0], 50.0)
		add_child(pivot)
		for turn: float in [0.0, PI * 0.5]:
			paper(pivot, "lamp", 24.0, Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO), Vector2(0.5, 0.0))
		piece(Toon.tube(0.3, 0.3, CEILING - 49.0, 6), INK, Transform3D(Basis(), T.at(l[0], (CEILING + 49.0) * 0.5)), 0.0, 0.0)
		_lamps.append([pivot, l[1]])
		_lamp_light(T.at(l[0], 24.0), 52.0, 1.5)


func _bob(p: Node3D, kind: String, phase: float, amount := 1.0) -> void:
	_bobs.append([p, kind, phase, p.transform, amount])


# --- On the beat -------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	var now := _t
	if race and str(race.get("state")) != "countdown":
		now = race.get("race_time")
	var b := T.beat_at(now)
	var pulse := pow(1.0 - fposmod(b, 1.0), 2.0)
	track.road_mat.set_shader_parameter("pulse", pulse)
	for e: Array in _bobs:
		var home: Transform3D = e[3]
		var f := fposmod(b + float(e[2]), 1.0)
		var much: float = e[4]
		var add := Transform3D.IDENTITY
		match e[1]:
			"squash":
				add.basis = Basis.from_scale(Vector3(1.0 + 0.1 * pow(1.0 - f, 2.0), 1.0 - 0.12 * pow(1.0 - f, 2.0), 1.0))
			"hop":
				add = Transform3D(Basis.from_scale(Vector3(1.0 + 0.15 * (1.0 - f), 1.0 - 0.12 * (1.0 - f), 1.0)), Vector3(0, sin(f * PI) * 2.2, 0))
			"nod":
				add.basis = Basis(Vector3.BACK, sin(b * PI) * 0.16 * much) * Basis.from_scale(Vector3(1.0, 1.0 - 0.06 * much * pow(1.0 - f, 2.0), 1.0))
		(e[0] as Node3D).transform = home * add
	for l: Array in _lamps:
		(l[0] as Node3D).rotation.z = sin(b * PI * 0.5 + float(l[1])) * 0.13
	# QUIET PLEASE jumps every bar.
	var bar := fposmod(b, 4.0)
	_sign.position.y = 32.0 + 4.0 * sin(clampf(bar / 0.6, 0.0, 1.0) * PI)
	_sign.rotation.z = sin(b * PI) * 0.05
	_moon.rotation.z = sin(b * PI * 0.5) * 0.14
	# How far through the race you are: the night goes with it.
	var want := 0.0
	if race:
		var you: Node = race.get("player")
		var info: Dictionary = race.get("info")
		if you and info.has(you):
			var laps := maxf(float(race.get("laps")), 1.0)
			want = clampf((float(info[you].progress) / track.length() - 1.0) / laps, 0.0, 1.0)   # (laps count from 1)
			if float(info[you].finish) >= 0.0:
				want = 1.0
	_progress = move_toward(_progress, want, delta * 0.05) if _t > 1.0 else want
	var hours := lerpf(CLOCK_START, CLOCK_END, _progress)
	_hour.rotation.z = -fmod(hours, 12.0) / 12.0 * TAU
	_minute.rotation.z = -fmod(hours, 1.0) * TAU
	var day := smoothstep(0.6, 0.86, _progress)
	_light(day)
	_moon.position.y = 74.0 - 40.0 * day
	_moon.visible = day < 0.95
