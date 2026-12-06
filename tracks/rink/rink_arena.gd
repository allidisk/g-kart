class_name RinkArena
extends Node3D
## Everything around The Rink's ice: tiered stands full of fans (paper
## cut-outs of characters from the other games who aren't racing), the arena
## walls and roof, steel rafters with banners and pennants hanging from them,
## and a centre-hung jumbotron showing whoever is in the lead.
##
## Fans: Bingit Hockey skins by Flintdisk, Project Seedling sprouts and
## Tingot Clicker's cashier, copied into tracks/rink/crowd.

const CROWD_DIR := "res://tracks/rink/crowd/"
const BINGIT_FANS := ["bingit_greenskater.png", "bingit_pinkskater.png", "bingit_redskater.png",
	"bingit_whiteskater.png", "bingit_WillionSkater.png", "bingit_steve.png", "bingit_specialguy.png",
	"bingit_retroguy.png", "bingit_goldenguy.png", "bingit_robobingit.png", "bingit_turretguy.png"]
const OTHER_FANS := ["tingot_cashier.png"]
const STAND_ROWS := 6
const ROW_DEPTH := 3.0
const ROW_RISE := 1.6
## Stands start this far outside the boards.
const STANDS_START := 6.0
const WALL_GROW := 28.0
const ROOF_Y := 30.0
## Banner text: the games this crossover comes from.
const BANNERS := [["BINGIT HOCKEY", Color("e8423a")], ["PROJECT HOP", Color("2dd99b")],
	["PROJECT ECHO", Color("3a7bff")], ["PROJECT SEEDLING", Color("7cc45a")],
	["SHARE SIMULATOR", Color("f2a23a")], ["TINGOT CLICKER", Color("c87eb0")]]

var rink: RinkTrack
var jumbotron: Jumbotron
## Crowd excitement (0 calm .. 1 on their feet); the race raises it.
var excitement := 0.3

var _fans: Array = []   # [Sprite3D, base y, phase, speed]
var _banners: Array[Node3D] = []
var _t := 0.0


func build(track: RinkTrack) -> void:
	rink = track
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	_build_floor()
	_build_stands()
	_build_crowd(rng)
	_build_walls_and_roof()
	_build_rafters(rng)
	jumbotron = Jumbotron.new()
	jumbotron.position = Vector3(0, 17.0, 0)
	add_child(jumbotron)


func _process(delta: float) -> void:
	_t += delta
	excitement = move_toward(excitement, 0.3, delta * 0.08)
	var amp := lerpf(0.05, 0.55, excitement)
	for f: Array in _fans:
		var s: Sprite3D = f[0]
		s.position.y = f[1] + absf(sin(_t * f[3] + f[2])) * amp
	for i in _banners.size():
		_banners[i].rotation.x = sin(_t * 0.7 + i) * 0.04


## Crowd gets louder (race start, lead changes, finish).
func cheer(amount := 1.0) -> void:
	excitement = clampf(maxf(excitement, amount), 0.0, 1.0)


# --- Helpers -----------------------------------------------------------------------

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _add(mesh: Mesh, mat: Material, xf := Transform3D.IDENTITY, shadows := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)


## A vertical band between outline `g` at heights y0..y1 (faces inward).
func _band(st: SurfaceTool, g: float, y0: float, y1: float) -> void:
	var o := rink.outline(g)
	for i in o.size():
		var j := (i + 1) % o.size()
		_quad(st, Vector3(o[i].x, y0, o[i].y), Vector3(o[j].x, y0, o[j].y), Vector3(o[j].x, y1, o[j].y), Vector3(o[i].x, y1, o[i].y))


## A flat ring between outlines g0 and g1 at height y.
func _ring(st: SurfaceTool, g0: float, g1: float, y: float) -> void:
	var a := rink.outline(g0)
	var b := rink.outline(g1)
	for i in a.size():
		var j := (i + 1) % a.size()
		_quad(st, Vector3(a[i].x, y, a[i].y), Vector3(a[j].x, y, a[j].y), Vector3(b[j].x, y, b[j].y), Vector3(b[i].x, y, b[i].y))


func _commit(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()


# --- Floor, stands, crowd ----------------------------------------------------------

func _build_floor() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(320, 240)
	_add(plane, _mat(Color("c4c4c4")), Transform3D(Basis(), Vector3(0, -0.01, 0)), false)


func _build_stands() -> void:
	var seat_colors := [Color("2f5fd0"), Color("d83a34"), Color("2f5fd0"), Color("d83a34"), Color("2f5fd0"), Color("d83a34")]
	for row in STAND_ROWS:
		var g0 := STANDS_START + row * ROW_DEPTH
		var y := 1.0 + row * ROW_RISE
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_ring(st, g0, g0 + ROW_DEPTH, y)
		_band(st, g0, 0.0 if row == 0 else y - ROW_RISE, y)
		_add(_commit(st), _mat(seat_colors[row]), Transform3D.IDENTITY, true)
	# Concourse wall at the back of the top row, and a walkway in front.
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var back := STANDS_START + STAND_ROWS * ROW_DEPTH
	_band(st2, back, 0.0, 1.0 + STAND_ROWS * ROW_RISE + 1.2)
	_ring(st2, board_out(), STANDS_START, 0.02)
	_add(_commit(st2), _mat(Color("39405e")))
	# Glass above the boards (Bingit's rink has it too, in spirit).
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.9, 1.0, 0.18)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var st3 := SurfaceTool.new()
	st3.begin(Mesh.PRIMITIVE_TRIANGLES)
	_band(st3, rink.board_thick * 0.5, rink.board_height, rink.board_height + 2.2)
	_add(_commit(st3), glass)


func board_out() -> float:
	return rink.board_thick


func _build_crowd(rng: RandomNumberGenerator) -> void:
	var bingit: Array[Texture2D] = []
	for n: String in BINGIT_FANS:
		bingit.append(load(CROWD_DIR + n))
	var others: Array[Texture2D] = []
	for n: String in OTHER_FANS:
		others.append(load(CROWD_DIR + n))
	var sprouts: Array[Texture2D] = []
	for f: String in ResourceLoader.list_directory(CROWD_DIR):
		if f.begins_with("sprout_") and f.ends_with(".svg"):
			sprouts.append(load(CROWD_DIR + f))
	for row in STAND_ROWS:
		var g := STANDS_START + row * ROW_DEPTH + ROW_DEPTH * 0.45
		var y := 1.0 + row * ROW_RISE
		var o := rink.outline(g)
		# Walk the row's outline, dropping a fan every couple of metres.
		var carry := 0.0
		for i in o.size():
			var a := Vector3(o[i].x, y, o[i].y)
			var b := Vector3(o[(i + 1) % o.size()].x, y, o[(i + 1) % o.size()].y)
			var len := a.distance_to(b)
			var d := carry
			while d < len:
				if rng.randf() < 0.62:
					var roll := rng.randf()
					var tex: Texture2D
					var h := 1.9
					if roll < 0.55 or sprouts.is_empty():
						tex = bingit[rng.randi() % bingit.size()]
					elif roll < 0.92:
						tex = sprouts[rng.randi() % sprouts.size()]
						h = 1.5
					else:
						tex = others[rng.randi() % others.size()]
						h = 2.0
					_add_fan(tex, a.lerp(b, d / len), h * rng.randf_range(0.9, 1.1), rng)
				d += rng.randf_range(1.7, 2.4)
			carry = d - len


func _add_fan(tex: Texture2D, at: Vector3, h: float, rng: RandomNumberGenerator) -> void:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = h / float(tex.get_height())
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.double_sided = true
	s.flip_h = rng.randf() < 0.5
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pixel := tex.get_width() <= 64
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST if pixel else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.position = at + Vector3.UP * h * 0.5
	add_child(s)
	_fans.append([s, s.position.y, rng.randf() * TAU, rng.randf_range(4.0, 8.0)])


# --- Walls, roof, rafters ----------------------------------------------------------

func _build_walls_and_roof() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_band(st, WALL_GROW, 0.0, ROOF_Y)
	_add(_commit(st), _mat(Color("252b45")))
	# A lit ribbon board running round the arena above the stands.
	var rb := SurfaceTool.new()
	rb.begin(Mesh.PRIMITIVE_TRIANGLES)
	_band(rb, WALL_GROW - 0.2, 12.0, 13.6)
	var ribbon := _mat(Color("ffd23f"))
	ribbon.emission_enabled = true
	ribbon.emission = Color("ffb300")
	ribbon.emission_energy_multiplier = 0.6
	_add(_commit(rb), ribbon)
	var roof := PlaneMesh.new()
	roof.size = Vector2(rink.half.x * 2.0 + WALL_GROW * 2.0 + 4.0, rink.half.y * 2.0 + WALL_GROW * 2.0 + 4.0)
	_add(roof, _mat(Color("1b2036")), Transform3D(Basis(), Vector3(0, ROOF_Y, 0)))


func _build_rafters(rng: RandomNumberGenerator) -> void:
	var steel := _mat(Color("8a93a8"))
	var span_x := rink.half.x + WALL_GROW
	var span_z := rink.half.y + WALL_GROW
	var y := ROOF_Y - 2.5
	# Trusses across the arena, and two long ones down it.
	var xs: Array[float] = []
	var x := -span_x + 12.0
	while x < span_x - 6.0:
		xs.append(x)
		_beam(steel, Vector3(x, y, -span_z), Vector3(x, y, span_z))
		_beam(steel, Vector3(x, y - 1.6, -span_z), Vector3(x, y - 1.6, span_z), 0.18)
		x += 16.0
	for z: float in [-rink.half.y * 0.6, rink.half.y * 0.6]:
		_beam(steel, Vector3(-span_x, y - 0.8, z), Vector3(span_x, y - 0.8, z))
	# Light boxes on the trusses.
	var lamp := _mat(Color("fffbe8"))
	lamp.emission_enabled = true
	lamp.emission = Color("fff3c4")
	lamp.emission_energy_multiplier = 2.0
	for bx in xs:
		for z: float in [-30.0, -10.0, 10.0, 30.0]:
			var box := BoxMesh.new()
			box.size = Vector3(2.0, 0.6, 1.2)
			_add(box, lamp, Transform3D(Basis(), Vector3(bx, y - 2.4, z)))

	# Championship-style banners for each game, hanging over the stands on
	# both long sides.
	var i := 0
	for side: float in [-1.0, 1.0]:
		for k in BANNERS.size():
			var b: Array = BANNERS[(k + i) % BANNERS.size()]
			var bx := lerpf(-rink.half.x + 20.0, rink.half.x - 20.0, k / float(BANNERS.size() - 1))
			_banner(b[0], b[1], Vector3(bx, y - 1.0, side * (rink.half.y + 16.0)), side)
		i += 3
	# Pennant strings zig-zagging between the trusses.
	var colors := [Color("e8423a"), Color("ffd23f"), Color("3a7bff"), Color("2dd99b"), Color("c87eb0"), Color("ffffff")]
	for j in range(xs.size() - 1):
		for z: float in [-rink.half.y * 0.6, 0.0, rink.half.y * 0.6]:
			_pennants(Vector3(xs[j], y - 1.7, z), Vector3(xs[j + 1], y - 1.7, z + (8.0 if j % 2 == 0 else -8.0)), colors, rng)


func _beam(mat: Material, a: Vector3, b: Vector3, r := 0.35) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(r * 2.0, r * 2.0, a.distance_to(b))
	var z := (b - a).normalized()
	var x := Vector3.UP.cross(z).normalized()
	if x.length() < 0.5:
		x = Vector3.RIGHT
	_add(box, mat, Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5))


func _banner(text: String, color: Color, top: Vector3, side: float) -> void:
	var pivot := Node3D.new()
	pivot.position = top
	add_child(pivot)
	_banners.append(pivot)
	var cloth := QuadMesh.new()
	cloth.size = Vector2(5.0, 8.0)
	var m := _mat(color)
	var mi := MeshInstance3D.new()
	mi.mesh = cloth
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, -4.4, 0)
	pivot.add_child(mi)
	# Pointed tail.
	var tail := PrismMesh.new()
	tail.size = Vector3(5.0, 1.4, 0.02)
	var tm := MeshInstance3D.new()
	tm.mesh = tail
	tm.material_override = m
	tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tm.position = Vector3(0, -9.1, 0)
	tm.rotation.z = PI
	pivot.add_child(tm)
	# Gold trim and the rod it hangs from.
	var rod := CylinderMesh.new()
	rod.top_radius = 0.12
	rod.bottom_radius = 0.12
	rod.height = 5.8
	var rm := MeshInstance3D.new()
	rm.mesh = rod
	rm.material_override = _mat(Color("ffd23f"))
	rm.rotation.z = PI * 0.5
	rm.position = Vector3(0, -0.35, 0)
	pivot.add_child(rm)
	# Faces the ice.
	pivot.rotation.y = 0.0 if side > 0.0 else PI
	for face: float in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = text.replace(" ", "\n")
		l.font_size = 96
		l.outline_size = 18
		l.modulate = Color.WHITE
		l.outline_modulate = color.darkened(0.5)
		l.pixel_size = 0.012
		l.position = Vector3(0, -4.2, 0.03 * face)
		l.rotation.y = 0.0 if face > 0.0 else PI
		l.width = 380
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		pivot.add_child(l)
	var star := Label3D.new()
	star.text = "★"
	star.font_size = 120
	star.modulate = Color("ffd23f")
	star.pixel_size = 0.012
	star.position = Vector3(0, -7.4, 0.03)
	pivot.add_child(star)


func _pennants(a: Vector3, b: Vector3, colors: Array, rng: RandomNumberGenerator) -> void:
	var n := int(a.distance_to(b) / 1.4)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in n:
		var t0 := k / float(n)
		var t1 := (k + 0.8) / float(n)
		var p0 := a.lerp(b, t0) + Vector3.DOWN * sin(t0 * PI) * 2.5
		var p1 := a.lerp(b, t1) + Vector3.DOWN * sin(t1 * PI) * 2.5
		var tip := (p0 + p1) * 0.5 + Vector3.DOWN * 1.0
		st.set_color(colors[(k + rng.randi()) % colors.size()])
		st.add_vertex(p0)
		st.add_vertex(p1)
		st.add_vertex(tip)
	var m := _mat(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	_add(st.commit(), m)
