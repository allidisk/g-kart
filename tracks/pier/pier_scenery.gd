extends Node3D
## Neon Boardwalk's pier, sea, rides and sky, after Arlo the Robot 2's own art
## (its scripts/gfx/boardwalk_art.gd and coaster_art.gd: the same wood, neon,
## awnings, lattice, wheel and cars, in its 9-bit colours), built in 3D.

const T := preload("res://tracks/pier/pier_track.gd")
const WOOD := Color("924924")
const WOOD_LIGHT := Color("c8955a")
const WOOD_DARK := Color("4f2a35")
const NAVY := Color("2b2a5c")
const STEEL := Color("5d5fa0")
const STEEL_LIGHT := Color("a6a8dc")
const PINK := Color("ff49db")
const CYAN := Color("49ffff")
const YELLOW := Color("ffdb49")
const CREAM := Color("fff3d6")
const RED := Color("e8302a")
const PURPLE := Color("a04fd0")

var track: T
var signs_font: Font
var _wheel: Node3D
var _gondolas: Array[Node3D] = []
var _batch := {}
var _rng := RandomNumberGenerator.new()
var _t := 0.0


func build(t: T) -> void:
	track = t
	_rng.seed = 22
	signs_font = UIStyle.num_font()
	_environment()
	_sea()
	_far_shore()
	_decks()
	_railings()
	_arcade_row()
	_hall()
	_dodgem_floor()
	_neon_wall()
	_coaster_frame()
	_coaster_rails()
	_ferris_wheel()
	# Queue rails inside the pier's two long bends (no cutting over the deck).
	_queue_rail(Vector2(322, 35), Vector2(370, 136.5))
	_queue_rail(Vector2(100, 169), Vector2(96, 39))
	_big_loop()
	_dressing()
	_flush()


func _process(delta: float) -> void:
	_t += delta
	_wheel.rotation.z = _t * 0.12
	for g in _gondolas:
		g.rotation.z = -_wheel.rotation.z + 0.05 * sin(_t * 1.4 + g.get_index())


# --- Helpers ---------------------------------------------------------------------------

## A fixed piece, merged with everything else of its colour (glow: lit neon).
func piece(mesh: Mesh, color: Color, xf: Transform3D, glow := 0.0, ink := 2.0) -> void:
	var key := [color, glow, ink]
	if not _batch.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batch[key] = st
	(_batch[key] as SurfaceTool).append_from(mesh, 0, xf)


func _flush() -> void:
	for k: Array in _batch:
		Toon.add(self, (_batch[k] as SurfaceTool).commit(), Toon.mat(k[0], k[2], 0.0, k[1]))
	_batch.clear()


static func _to(p: Vector3, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), p)


## A straight bar from a to b.
func bar(a: Vector3, b: Vector3, r: float, color: Color, glow := 0.0, ink := 2.0) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	piece(Toon.tube(r, r, d.length(), 6), color, Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), (a + b) * 0.5), glow, ink)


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


## A sign: glowing letters facing `turn` (0 = +z).
func sign_text(text: String, p: Vector3, turn: float, px: float, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = signs_font
	l.font_size = 128
	l.outline_size = 24
	l.outline_modulate = color.darkened(0.72)
	l.modulate = color
	l.pixel_size = px
	l.double_sided = false
	l.transform = _to(p, turn)
	add_child(l)


## A flat piece of floor over a map rectangle, its top at y.
func floor_patch(r: Rect2, y: float, kind: int, surface: String, thick := 0.6) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://tracks/pier/pier_deck.gdshader")
	mat.set_shader_parameter("floor_kind", kind)
	var c := T.at(r.get_center(), y - thick * 0.5)
	Toon.add(self, Toon.box(Vector3(r.size.x, thick, r.size.y)), mat, Transform3D(Basis(), c))
	solid(Vector3(r.size.x, thick, r.size.y), Transform3D(Basis(), c), surface)


## How far a map spot is from the nearest bit of road, only counting road below `under`.
func road_gap(q: Vector3, under := INF, skip := -1) -> float:
	var best := INF
	var n := track.points.size()
	for i in n:
		if track.is_gap(i) or track.points[i].y > under:
			continue
		if skip >= 0 and absi(i - skip) < 24:
			continue
		var p := track.points[i]
		best = minf(best, Vector2(p.x - q.x, p.z - q.z).length_squared())
	return sqrt(best)


# --- Sky, sea and the far shore ----------------------------------------------------------

func _environment() -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			env.background_mode = Environment.BG_SKY
			if env.sky == null:
				env.sky = Sky.new()
			var sm := ShaderMaterial.new()
			sm.shader = preload("res://tracks/pier/pier_sky.gdshader")
			env.sky.sky_material = sm
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.66, 0.6, 0.9)
			env.ambient_light_energy = 0.85
			env.fog_enabled = false
		elif n is DirectionalLight3D:
			var moon := n as DirectionalLight3D
			moon.light_energy = 0.95
			moon.light_color = Color(0.93, 0.9, 1.0)
			moon.rotation_degrees = Vector3(-50, -42, 0)


func _sea() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1500, 1500)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://tracks/pier/pier_sea.gdshader")
	var mi := Toon.add(self, plane, mat, Transform3D(Basis(), Vector3(0, T.SEA, 0)), "Sea")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The town across the bay: low blocks with lit windows, all the way round.
func _far_shore() -> void:
	var blocks := SurfaceTool.new()
	blocks.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lights := {}
	for c: Color in [YELLOW, PINK, CYAN]:
		lights[c] = SurfaceTool.new()
		(lights[c] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := 0.0
	while a < TAU:
		var w := _rng.randf_range(16.0, 34.0)
		var h := _rng.randf_range(9.0, 34.0)
		var r := 520.0 + _rng.randf_range(-20.0, 30.0)
		var xf := Transform3D(Basis(Vector3.UP, -a - PI * 0.5), Vector3(cos(a) * r, T.SEA + h * 0.5 - 1.0, sin(a) * r))
		blocks.append_from(Toon.box(Vector3(w, h, 14.0)), 0, xf)
		for k in int(w * h / 55.0):
			var spot := Vector3(_rng.randf_range(-0.42, 0.42) * w, _rng.randf_range(-0.35, 0.42) * h, 7.2)
			for s: float in [-1.0, 1.0]:
				(lights[[YELLOW, YELLOW, PINK, CYAN][_rng.randi() % 4]] as SurfaceTool).append_from(Toon.box(Vector3(1.5, 1.5, 0.2)), 0, xf * Transform3D(Basis(), Vector3(spot.x, spot.y, spot.z * s)))
		a += w / r * _rng.randf_range(1.0, 1.25)
	Toon.add(self, blocks.commit(), Toon.mat(Color("241f4e"), 0.0, 0.0, 0.25, 0.0))
	for c: Color in lights:
		Toon.add(self, (lights[c] as SurfaceTool).commit(), Toon.mat(c, 0.0, 0.0, 1.0, 0.0))


# --- The pier ----------------------------------------------------------------------------

func _decks() -> void:
	for r: Rect2 in T.DECKS:
		floor_patch(r, -0.06, 0, "offroad", 1.0)
		# The stringer under the edge, and the pilings.
		var c := r.get_center()
		piece(Toon.box(Vector3(r.size.x - 0.6, 0.9, r.size.y - 0.6)), WOOD_DARK, Transform3D(Basis(), T.at(c, -1.45)))
		var nx := maxi(int(r.size.x / 15.0), 1)
		var nz := maxi(int(r.size.y / 14.0), 1)
		for ix in nx + 1:
			for iz in nz + 1:
				if ix > 0 and ix < nx and iz > 0 and iz < nz:
					continue
				var q := Vector2(lerpf(r.position.x + 1.0, r.end.x - 1.0, float(ix) / nx), lerpf(r.position.y + 1.0, r.end.y - 1.0, float(iz) / nz))
				piece(Toon.tube(0.65, 0.75, 8.0, 10), WOOD, _to(T.at(q, -5.2)))
				piece(Toon.tube(0.8, 0.8, 0.5, 10), STEEL, _to(T.at(q, -4.4)))


## Along the pier's outer edges, open where the road flies off or on.
func _railings() -> void:
	var runs := [
		[Vector2(8, 18), Vector2(396, 18)], [Vector2(396, 18), Vector2(396, 232)], [Vector2(396, 232), Vector2(270, 232)],
		[Vector2(270, 232), Vector2(270, 225)], [Vector2(270, 207), Vector2(270, 198)], [Vector2(270, 198), Vector2(350, 198)],
		[Vector2(350, 198), Vector2(350, 60)], [Vector2(350, 60), Vector2(108, 60)], [Vector2(108, 60), Vector2(108, 156)],
		[Vector2(108, 183), Vector2(108, 184)], [Vector2(108, 184), Vector2(8, 184)], [Vector2(8, 184), Vector2(8, 18)],
	]
	for run: Array in runs:
		var a := T.at(run[0])
		var b := T.at(run[1])
		var d := b - a
		var turn := atan2(-d.z, d.x)
		solid(Vector3(d.length() + 0.4, 5.0, 0.5), Transform3D(Basis(Vector3.UP, turn), (a + b) * 0.5 + Vector3.UP * 2.0))
		piece(Toon.box(Vector3(d.length() + 0.4, 0.22, 0.34)), WOOD_LIGHT, Transform3D(Basis(Vector3.UP, turn), (a + b) * 0.5 + Vector3.UP * 1.35))
		bar(a + Vector3.UP * 0.8, b + Vector3.UP * 0.8, 0.09, CYAN, 1.1, 0.0)
		var posts := maxi(int(d.length() / 6.0), 1)
		for k in posts + 1:
			var p := a.lerp(b, float(k) / posts)
			piece(Toon.box(Vector3(0.36, 1.7, 0.36)), WOOD, Transform3D(Basis(Vector3.UP, turn), p + Vector3.UP * 0.75))


## The arcade halls along the back of the pier, and the shooting gallery's stall.
func _arcade_row() -> void:
	var names := {1: "ARCADE", 3: "PRIZES", 6: "BOARDWALK", 9: "ARCADE", 11: "CANDY FLOSS", 13: "DODGEMS"}
	var x := 14.0
	var k := 0
	while x < 392.0:
		var w := 26.0
		if x > 205.0 and x < 290.0:   # (the gallery's in front of a gap in the row)
			x += w + 1.5
			k += 1
			continue
		var h: float = [9.0, 12.0, 8.0, 14.0, 10.0][k % 5]
		_front(Vector2(x + w * 0.5, 11.0), w, h, 13.0, [PINK, CYAN, YELLOW][k % 3])
		if names.has(k):
			sign_text(names[k], T.at(Vector2(x + w * 0.5, 17.9), h - 1.9), 0.0, 0.02, [PINK, CYAN, YELLOW][(k + 1) % 3])
		x += w + 1.5
		k += 1
	# The shooting gallery (its Gallery Bots are the hazards').
	var mid := Vector2(251, 20.5)
	piece(Toon.box(Vector3(70, 1.9, 3.0)), NAVY, _to(T.at(mid, 0.95)))
	piece(Toon.box(Vector3(70.6, 0.3, 3.6)), WOOD_LIGHT, _to(T.at(mid, 2.0)))
	bar(T.at(Vector2(216, 22.1), 1.3), T.at(Vector2(286, 22.1), 1.3), 0.12, PINK, 1.3, 0.0)
	piece(Toon.box(Vector3(70, 10.0, 1.0)), NAVY.lightened(0.06), _to(T.at(Vector2(251, 14), 5.0)))
	for i in 6:   # painted waves on the back wall
		for j in 12:
			var ring := TorusMesh.new()
			ring.inner_radius = 1.6
			ring.outer_radius = 2.1
			ring.rings = 14
			ring.ring_segments = 6
			if i < 2:
				piece(ring, [CYAN.darkened(0.25), Color("3a6fd0")][i], Transform3D(Basis(Vector3.RIGHT, PI * 0.5), T.at(Vector2(219 + j * 5.8 + i * 2.9, 14.6 + i * 0.3), 2.2 + (1 - i) * 1.6)), 0.3, 0.0)
	awning(Vector2(251, 18.0), 72.0, 6.0, 8.6, 0.0)
	sign_text("SHOOTING GALLERY", T.at(Vector2(251, 21.2), 9.9), 0.0, 0.026, YELLOW)
	for x2: float in [216, 286]:
		bar(T.at(Vector2(x2, 21), 0), T.at(Vector2(x2, 21), 7.6), 0.25, STEEL_LIGHT)


## One hall: navy panels, a neon tube, bulbs along the top.
func _front(mid: Vector2, w: float, h: float, deep: float, neon: Color) -> void:
	piece(Toon.box(Vector3(w, h + 6.0, deep)), NAVY, _to(T.at(mid, h * 0.5 - 3.0)))
	var z := mid.y + deep * 0.5
	piece(Toon.box(Vector3(w + 0.6, 0.7, deep + 0.6)), STEEL, _to(T.at(mid, h + 0.2)))
	for i in 4:
		piece(Toon.box(Vector3(w * 0.2, h * 0.36, 0.3)), Color("3a3a78"), _to(T.at(Vector2(mid.x + (i - 1.5) * w * 0.235, z + 0.05), h * 0.32)))
		piece(Toon.box(Vector3(w * 0.15, h * 0.2, 0.3)), [CYAN, YELLOW, PINK, CYAN][i].darkened(0.1), _to(T.at(Vector2(mid.x + (i - 1.5) * w * 0.235, z + 0.12), h * 0.36)), 0.7, 0.0)
	bar(T.at(Vector2(mid.x - w * 0.48, z + 0.3), h * 0.64), T.at(Vector2(mid.x + w * 0.48, z + 0.3), h * 0.64), 0.16, neon, 1.4, 0.0)
	var n := int(w / 2.2)
	for i in n:
		piece(Toon.ball(0.26, 5, 8), CREAM, _to(T.at(Vector2(mid.x + (i - (n - 1) * 0.5) * 2.2, z + 0.4), h + 0.2)), 1.3, 0.0)


## A striped concession awning: its back edge at `mid`, sloping down toward `turn` (0 = +z).
func awning(mid: Vector2, w: float, deep: float, h: float, turn: float) -> void:
	var n := maxi(int(w / 3.0), 4)
	var base := _to(T.at(mid, h), turn)
	var tilt := 0.35
	for i in n:
		var c := PINK if i % 2 == 0 else CREAM
		var x := (i - (n - 1) * 0.5) * w / n
		piece(Toon.box(Vector3(w / n, 0.2, deep)), c, base * Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(x, -sin(tilt) * deep * 0.5, cos(tilt) * deep * 0.5)), 0.25, 1.5)
		piece(Toon.ball(w / n * 0.5, 6, 10), c, base * Transform3D(Basis().scaled(Vector3(1, 1, 0.12)), Vector3(x, -sin(tilt) * deep, cos(tilt) * deep)), 0.25, 1.5)


# --- The arcade hall you drive through ---------------------------------------------------

func _hall() -> void:
	var r := T.HALL
	var d := T.HALL_DOOR
	var top := T.ROOF
	# The way to the awning, the carpet inside, and the boards beyond.
	floor_patch(Rect2(368, 104, 26, 34), -0.01, 0, "road", 0.5)
	floor_patch(Rect2(d.x, r.position.y, d.y - d.x, r.size.y), -0.01, 2, "road", 0.5)
	floor_patch(Rect2(353, 180, 42, 21.5), -0.01, 0, "road", 0.5)
	# Walls, thick as the machines along them; the roof's a road too.
	for w: Array in [[r.position.x, d.x], [d.y, r.end.x]]:
		var c := Vector2((w[0] + w[1]) * 0.5, r.get_center().y)
		var wide: float = w[1] - w[0]
		piece(Toon.box(Vector3(wide, top - 0.6, r.size.y)), NAVY, _to(T.at(c, (top - 0.6) * 0.5)))
		solid(Vector3(wide, top - 0.6, r.size.y), _to(T.at(c, (top - 0.6) * 0.5)))
	var slab := Vector3(r.size.x + 1.0, 0.8, r.size.y + 1.0)
	piece(Toon.box(slab), STEEL, _to(T.at(r.get_center(), top - 0.4)))
	solid(slab, _to(T.at(r.get_center(), top - 0.4)), "road")
	for x: float in [r.position.x, r.end.x]:   # parapets
		piece(Toon.box(Vector3(0.6, 1.2, r.size.y)), NAVY, _to(T.at(Vector2(x, r.get_center().y), top + 0.5)))
		solid(Vector3(0.6, 3.0, r.size.y), _to(T.at(Vector2(x, r.get_center().y), top + 1.4)))
		bar(T.at(Vector2(x, r.position.y), top + 1.2), T.at(Vector2(x, r.end.y), top + 1.2), 0.14, PINK, 1.3, 0.0)
	# (The carpet's own glow, on the roof: chevrons pointing off it.)
	for k in 4:
		for s: float in [-1.0, 1.0]:
			piece(Toon.box(Vector3(2.6, 0.08, 0.6)), YELLOW, Transform3D(Basis(Vector3.UP, s * 0.6), T.at(Vector2(386.0 + s * 1.0, 150.0 + k * 7.0), top + 0.06)), 1.0, 0.0)
	# Its front and back: a neon door frame, bulbs and the name.
	for side: float in [-1.0, 1.0]:
		var z := r.position.y - 0.4 if side < 0.0 else r.end.y + 0.4
		var mx := (d.x + d.y) * 0.5
		piece(Toon.box(Vector3(r.size.x, 1.5, 0.7)), NAVY, _to(T.at(Vector2(r.get_center().x, z), top - 1.15)))
		bar(T.at(Vector2(d.x, z), 0), T.at(Vector2(d.x, z), top - 1.9), 0.22, CYAN, 1.4, 0.0)
		bar(T.at(Vector2(d.y, z), 0), T.at(Vector2(d.y, z), top - 1.9), 0.22, CYAN, 1.4, 0.0)
		bar(T.at(Vector2(d.x, z), top - 1.9), T.at(Vector2(d.y, z), top - 1.9), 0.22, CYAN, 1.4, 0.0)
		for i in 19:
			piece(Toon.ball(0.24, 5, 8), CREAM, _to(T.at(Vector2(r.position.x + 1.2 + i * 2.15, z + side * 0.4), top - 0.4)), 1.3, 0.0)
		sign_text("ARCADE", T.at(Vector2(mx - (0.0 if side > 0.0 else 2.0), z + side * 0.5), top + 1.7), PI if side < 0.0 else 0.0, 0.028, PINK)
	# Machines, screens lit, down both sides.
	for s: float in [-1.0, 1.0]:
		var x := d.x if s < 0.0 else d.y
		for k in 8:
			var z := r.position.y + 3.0 + k * 5.0
			piece(Toon.box(Vector3(1.0, 4.4, 3.2)), [PURPLE, RED, Color("2f6fd8")][k % 3], _to(T.at(Vector2(x + s * 0.1, z), 2.2)))
			piece(Toon.box(Vector3(0.3, 1.6, 2.3)), [CYAN, YELLOW, PINK][k % 3], _to(T.at(Vector2(x - s * 0.45, z), 2.9)), 1.1, 0.0)
		bar(T.at(Vector2(x - s * 0.5, r.position.y), 5.5), T.at(Vector2(x - s * 0.5, r.end.y), 5.5), 0.14, PINK, 1.4, 0.0)
	for k in 3:
		var lamp := OmniLight3D.new()
		lamp.position = T.at(Vector2(370, r.position.y + 7.0 + k * 14.0), 5.6)
		lamp.light_color = [Color("ff9ae0"), Color("a8f4ff"), Color("ffe6a0")][k]
		lamp.light_energy = 1.6
		lamp.omni_range = 17.0
		add_child(lamp)
	# The awning you bounce off, on its posts in front of the hall.
	awning(Vector2(387.5, 134.5), 11.0, 7.0, 3.0, PI)
	for x: float in [382.3, 392.7]:
		bar(T.at(Vector2(x, 134.3), 0), T.at(Vector2(x, 134.3), 3.0), 0.2, STEEL_LIGHT)


func _dodgem_floor() -> void:
	var r := T.FLOOR
	floor_patch(r, 0.11, 1, "road", 0.5)
	# A rubber bumper round it, open where the road runs in and out.
	for run: Array in [[Vector2(300, 230), Vector2(360, 230)], [Vector2(360, 230), Vector2(360, 212)], [Vector2(300, 201), Vector2(334, 201)],
			[Vector2(300, 201), Vector2(300, 206)], [Vector2(300, 226), Vector2(300, 230)]]:
		var a := T.at(run[0])
		var b := T.at(run[1])
		bar(a + Vector3.UP * 0.6, b + Vector3.UP * 0.6, 0.5, YELLOW)
		bar(a + Vector3.UP * 1.25, b + Vector3.UP * 1.25, 0.12, PINK, 1.3, 0.0)
		var d := b - a
		solid(Vector3(d.length(), 3.0, 0.9), Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), (a + b) * 0.5 + Vector3.UP * 1.2))
	for c: Vector2 in [Vector2(300, 201), Vector2(300, 230), Vector2(360, 230), Vector2(334, 201)]:
		bar(T.at(c), T.at(c, 8.0), 0.32, STEEL_LIGHT)
		piece(Toon.ball(0.7), YELLOW, _to(T.at(c, 8.3)), 1.0)
	# The live mesh overhead, on wires.
	for k in 7:
		bar(T.at(Vector2(300 + k * 10.0, 201), 8.0), T.at(Vector2(300 + k * 10.0, 230), 8.0), 0.05, STEEL, 0.0, 0.0)
	for z: float in [201, 230]:
		bar(T.at(Vector2(300, z), 8.0), T.at(Vector2(360, z), 8.0), 0.12, CYAN, 1.2, 0.0)
	sign_text("DODGEMS", T.at(Vector2(331, 200.5), 9.6), PI, 0.03, YELLOW)
	sign_text("DODGEMS", T.at(Vector2(360.6, 221), 9.6), -PI * 0.5, 0.03, YELLOW)


## The tall neon wall the flippers throw you over.
func _neon_wall() -> void:
	var a := Vector2(T.WALL_X, 199.0)
	var b := Vector2(T.WALL_X, 232.0)
	var c := (a + b) * 0.5
	piece(Toon.box(Vector3(1.6, T.WALL_H + 6.0, 33.0)), NAVY, _to(T.at(c, T.WALL_H * 0.5 - 3.0)))
	solid(Vector3(1.6, T.WALL_H + 6.0, 33.0), _to(T.at(c, T.WALL_H * 0.5 - 3.0)))
	for k in 5:
		var col: Color = [PINK, CYAN][k % 2]
		for s: float in [-1.0, 1.0]:
			bar(T.at(Vector2(T.WALL_X + s * 0.95, 200), 0.8 + k * 1.15), T.at(Vector2(T.WALL_X + s * 0.95, 231), 0.8 + k * 1.15), 0.16, col, 1.5, 0.0)
	for k in 15:
		piece(Toon.ball(0.32, 5, 8), CREAM, _to(T.at(Vector2(T.WALL_X, 200.0 + k * 2.2), T.WALL_H + 0.2)), 1.3, 0.0)


# --- The coaster -------------------------------------------------------------------------

## White painted lattice down to the sea, clear of any track underneath.
func _coaster_frame() -> void:
	var n := track.points.size()
	var half := track.road_width * 0.5 - 1.0
	var last: Array[Vector3] = []
	for i in range(0, n, 5):
		if track.zones[i] != "coaster":
			last = []
			continue
		var p := track.points[i]
		var feet: Array[Vector3] = []
		var clear := road_gap(p, p.y - 4.0, i) > 14.5
		if clear:
			for s: float in [-1.0, 1.0]:
				feet.append(p + track.rights[i] * half * s + Vector3.DOWN * 0.9)
			for f in feet:
				bar(Vector3(f.x, T.SEA - 1.0, f.z), f, 0.3, CREAM, 0.12)
			var y := T.SEA + 1.0
			while y < feet[0].y - 1.0:
				var y2 := minf(y + 8.0, feet[0].y)
				bar(Vector3(feet[0].x, y, feet[0].z), Vector3(feet[1].x, y2, feet[1].z), 0.16, CREAM, 0.12, 1.5)
				bar(Vector3(feet[1].x, y, feet[1].z), Vector3(feet[0].x, y2, feet[0].z), 0.16, CREAM, 0.12, 1.5)
				bar(Vector3(feet[0].x, y2, feet[0].z), Vector3(feet[1].x, y2, feet[1].z), 0.16, CREAM, 0.12, 1.5)
				if not last.is_empty():
					for k in 2:
						bar(Vector3(last[k].x, y, last[k].z), Vector3(feet[k].x, y2 if y2 < last[k].y else y, feet[k].z), 0.16, CREAM, 0.12, 1.5)
				y += 8.0
		last = feet


## Rails along the coaster's sides: posts, a neon tube, and a steel top rail.
func _coaster_rails() -> void:
	var n := track.points.size()
	var out := track.road_width * 0.5 + 0.15
	for s: float in [-1.0, 1.0]:
		var run := PackedVector3Array()
		for i in n + 1:
			var k := i % n
			var there := i < n and track.zones[k] == "coaster" and not (s > 0.0 and track.open_side(k))
			if there:
				run.append(track.edge(k, s, out))
				if i % 3 == 0:
					bar(run[-1] - Vector3.UP * 0.5, run[-1] + Vector3.UP * 1.25, 0.13, CREAM, 0.1, 1.5)
			elif run.size() > 1:
				_rail(run, 1.25, 0.16, STEEL_LIGHT, 0.2)
				_rail(run, 0.7, 0.12, PINK if s < 0.0 else CYAN, 1.4)
				run = PackedVector3Array()
			else:
				run = PackedVector3Array()


func _rail(run: PackedVector3Array, up: float, r: float, color: Color, glow: float) -> void:
	var line := PackedVector3Array()
	var radii := []
	for p in run:
		line.append(p + Vector3.UP * up)
		radii.append(r)
	Toon.add(self, Toon.sweep(line, radii, 6), Toon.mat(color, 0.0, 0.0, glow))


## A big loop off to the side, against the stars (nobody rides it: scenery).
func _big_loop() -> void:
	var c := T.at(Vector2(212, 312), 24.0)
	for s: float in [-1.0, 1.0]:
		var line := PackedVector3Array()
		var radii := []
		for k in 73:
			var a := -PI * 0.5 + TAU * k / 72.0
			line.append(c + Vector3(cos(a) * 27.0, sin(a) * 27.0, s * 2.2 + (k / 72.0 - 0.5) * 9.0))
			radii.append(0.45)
		line.insert(0, line[0] + Vector3(-60, 0, 0))
		line.append(line[-1] + Vector3(60, 0, 0))
		radii.append_array([0.45, 0.45])
		Toon.add(self, Toon.sweep(line, radii, 6), Toon.mat(PINK if s < 0.0 else CYAN, 0.0, 0.0, 0.9))
	for k in 24:
		var a := TAU * k / 24.0
		piece(Toon.box(Vector3(0.6, 0.5, 5.4)), CREAM, Transform3D(Basis(Vector3.BACK, a), c + Vector3(cos(a) * 27.5, sin(a) * 27.5, (fposmod(k / 24.0 + 0.25, 1.0) - 0.5) * 9.0)), 0.1)
	for x: float in [-30.0, -14.0, 14.0, 30.0]:
		bar(c + Vector3(x, -33, 0), c + Vector3(x, -4 if absf(x) > 20.0 else -24, 0), 0.5, CREAM, 0.1)


## A queue rail along the road's right side, between two map points on it.
func _queue_rail(from: Vector2, to: Vector2) -> void:
	var a := track.sample_at(track.off_near(from))
	var b := track.sample_at(track.off_near(to))
	var out := track.road_width * 0.5 + 2.2
	var run := PackedVector3Array()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(a, b + 1):
		run.append(track.edge(i, 1.0, out))
		if (i - a) % 4 == 0 or i == b:
			var p := run[-1]
			bar(p, p + Vector3.UP * 1.7, 0.2, YELLOW)
			piece(Toon.ball(0.32, 6, 10), CREAM, _to(p + Vector3.UP * 1.85), 1.1, 0.0)
		if i > a:
			var p0 := run[-2] - Vector3.UP * 0.5
			var p1 := run[-1] - Vector3.UP * 0.5
			var up := Vector3.UP * 4.5
			for q: Array in [[p0, p1, p1 + up, p0 + up], [p1, p0, p0 + up, p1 + up]]:
				for k: int in [0, 1, 2, 0, 2, 3]:
					st.add_vertex(q[k])
	_rail(run, 1.45, 0.14, PINK, 1.2)
	_rail(run, 0.8, 0.1, STEEL_LIGHT, 0.2)
	st.generate_normals()
	var body := StaticBody3D.new()
	body.set_meta("surface", "wall")
	var cs := CollisionShape3D.new()
	cs.shape = st.commit().create_trimesh_shape()
	body.add_child(cs)
	add_child(body)


# --- The Ferris wheel --------------------------------------------------------------------

func _ferris_wheel() -> void:
	const R := 25.0
	var base := Node3D.new()
	base.transform = _to(T.at(Vector2(70, 112), 0.0), 0.55)
	add_child(base)
	_wheel = Node3D.new()
	_wheel.position = Vector3(0, R + 4.5, 0)
	base.add_child(_wheel)
	var steel := SurfaceTool.new()
	steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bulbs := {}
	for c: Color in [PINK, YELLOW, CYAN]:
		bulbs[c] = SurfaceTool.new()
		(bulbs[c] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: float in [-2.0, 2.0]:
		for r: float in [R, R - 3.0]:
			var ring := TorusMesh.new()
			ring.inner_radius = r - 0.25
			ring.outer_radius = r + 0.25
			ring.rings = 64
			ring.ring_segments = 6
			steel.append_from(ring, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, z)))
		for k in 12:
			var a := TAU * k / 12.0
			var d := Vector3(cos(a), sin(a), 0)
			steel.append_from(Toon.tube(0.16, 0.16, R, 6), 0, Transform3D(Basis(Quaternion(Vector3.UP, d)), d * R * 0.5 + Vector3(0, 0, z)))
		for k in 48:
			var a := TAU * k / 48.0
			(bulbs[[PINK, YELLOW, CYAN][k % 3]] as SurfaceTool).append_from(Toon.ball(0.42, 6, 10), 0, Transform3D(Basis(), Vector3(cos(a) * R, sin(a) * R, z * 1.2)))
	steel.append_from(Toon.tube(1.6, 1.6, 6.0, 16), 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	Toon.add(_wheel, steel.commit(), Toon.mat(STEEL_LIGHT, 2.0, 0.0, 0.15))
	for c: Color in bulbs:
		Toon.add(_wheel, (bulbs[c] as SurfaceTool).commit(), Toon.mat(c, 0.0, 0.0, 1.4))
	Toon.add(_wheel, Toon.ball(1.5), Toon.mat(PINK, 0.0, 0.0, 1.4), Transform3D(Basis().scaled(Vector3(1, 1, 0.4)), Vector3(0, 0, 3.2)))
	Toon.add(_wheel, Toon.ball(1.5), Toon.mat(PINK, 0.0, 0.0, 1.4), Transform3D(Basis().scaled(Vector3(1, 1, 0.4)), Vector3(0, 0, -3.2)))
	for k in 8:
		var a := TAU * k / 8.0 + 0.2
		var g := Node3D.new()
		g.position = Vector3(cos(a) * R, sin(a) * R, 0)
		_wheel.add_child(g)
		_gondolas.append(g)
		var col: Color = [RED, PURPLE, Color("2f8fe0"), YELLOW][k % 4]
		Toon.add(g, Toon.soft_box(Vector3(3.6, 1.9, 3.0), 5.0), Toon.mat(col, 2.5), Transform3D(Basis(), Vector3(0, -2.9, 0)))
		Toon.add(g, Toon.tube(0.2, 2.3, 1.0, 16), Toon.mat(CREAM, 2.5), Transform3D(Basis(), Vector3(0, -0.4, 0)))
		for x: float in [-1.4, 1.4]:
			Toon.add(g, Toon.tube(0.1, 0.1, 1.8, 6), Toon.mat(STEEL_LIGHT, 1.5), Transform3D(Basis(), Vector3(x, -1.5, 0)))
	# A-frame legs.
	for z: float in [-4.2, 4.2]:
		for x: float in [-13.0, 13.0]:
			var a := base.transform * Vector3(x, 0, z)
			bar(a, base.transform * Vector3(0, R + 4.5, z * 0.9), 0.6, STEEL)
			piece(Toon.box(Vector3(3.0, 1.0, 3.0)), WOOD_LIGHT, _to(a + Vector3.UP * 0.4, 0.55))
			solid(Vector3(3.0, 4.0, 3.0), _to(a + Vector3.UP * 1.6, 0.55))


# --- Dressing ----------------------------------------------------------------------------

func _dressing() -> void:
	# Strings of bulbs over the pier, post to post, either side of the road.
	for run: Array in [[Vector2(24, 48), Vector2(336, 48)], [Vector2(24, 22), Vector2(206, 22)], [Vector2(296, 22), Vector2(388, 22)], [Vector2(392, 40), Vector2(392, 100)], [Vector2(354, 66), Vector2(354, 132)], [Vector2(100, 70), Vector2(100, 150)]]:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var n := maxi(int(a.distance_to(b) / 20.0), 1)
		for k in n + 1:
			var q := a.lerp(b, float(k) / n)
			if road_gap(T.at(q)) < 12.0:
				continue
			bar(T.at(q), T.at(q, 6.0), 0.16, STEEL)
			piece(Toon.ball(0.55), CREAM, _to(T.at(q, 6.4)), 1.2)
			solid(Vector3(0.6, 6.0, 0.6), _to(T.at(q, 3.0)))
			if k == n:
				continue
			var q2 := a.lerp(b, float(k + 1) / n)
			for j in range(1, 10):
				var f := j / 10.0
				piece(Toon.ball(0.2, 5, 8), [PINK, YELLOW, CYAN][j % 3], _to(T.at(q.lerp(q2, f), 6.0 - 1.4 * 4.0 * f * (1.0 - f))), 1.4, 0.0)
	# The checkpoint lamp at the start.
	for z: float in [25.5, 46.5]:
		var p := T.at(Vector2(150, z))
		piece(Toon.box(Vector3(2.4, 0.5, 2.4)), STEEL, _to(p + Vector3.UP * 0.2))
		bar(p, p + Vector3.UP * 5.0, 0.28, STEEL_LIGHT)
		piece(Toon.ball(1.0), Color("49e060"), _to(p + Vector3.UP * 5.8), 1.1)
	# Concession stands, clear of the road.
	for s: Array in [[Vector2(210, 54), "POPCORN", YELLOW, PI], [Vector2(290, 54), "ICE CREAM", CYAN, PI], [Vector2(96, 90), "TICKETS", PINK, -PI * 0.5]]:
		var at: Vector2 = s[0]
		var turn: float = s[3]
		var xf := _to(T.at(at), turn)
		piece(Toon.box(Vector3(9, 3.0, 4)), NAVY, xf * Transform3D(Basis(), Vector3(0, 1.5, 0)))
		piece(Toon.box(Vector3(9.4, 0.3, 4.6)), WOOD_LIGHT, xf * Transform3D(Basis(), Vector3(0, 3.0, 0)))
		for x: float in [-4.2, 4.2]:
			bar(xf * Vector3(x, 3, -1.6), xf * Vector3(x, 6.4, -1.6), 0.15, STEEL_LIGHT)
		awning(at + Vector2(sin(turn), cos(turn)) * -2.0, 9.6, 5.0, 6.6, turn)
		sign_text(s[1], xf * Vector3(0, 1.6, 2.1), turn, 0.012, s[2])
		solid(Vector3(9, 5, 4), xf * Transform3D(Basis(), Vector3(0, 2.5, 0)))
	# The runaway car, parked on its siding by the start of the coaster.
	var i := track.sample_at(track.flip_land + 14.0)
	var way := Vector3.UP.cross(track.rights[i])
	var spot := track.points[i] - track.rights[i] * 12.5
	var siding := Transform3D(Basis.looking_at(Vector3(way.x, 0, way.z).normalized()), spot)
	piece(Toon.box(Vector3(6.0, 0.8, 18.0)), PURPLE.darkened(0.2), siding * Transform3D(Basis(), Vector3(0, -0.5, 0)))
	for x: float in [-1.3, 1.3]:
		piece(Toon.box(Vector3(0.3, 0.3, 18.0)), STEEL_LIGHT, siding * Transform3D(Basis(), Vector3(x, 0.05, 0)))
		for z: float in [-7.0, 0.0, 7.0]:
			bar(siding * Vector3(x * 1.8, -0.8, z), siding * Vector3(x * 1.8, -14.0, z), 0.3, CREAM, 0.1)
	var car := runaway_car()
	car.transform = siding * Transform3D(Basis(), Vector3(0, 0.25, 0))
	add_child(car)


## The runaway car: a red tub with a rounded nose, chrome trim, a headlight,
## seat backs and safety bars. Front is -Z.
static func runaway_car() -> Node3D:
	var c := Node3D.new()
	var red := Toon.mat(RED, 3.0, 0.4)
	var chrome := Toon.mat(CREAM, 0.0, 0.0, 0.4)
	var dark := Toon.mat(WOOD_DARK, 2.5)
	Toon.add(c, Toon.soft_box(Vector3(3.2, 1.7, 7.6), 6.0), red, Transform3D(Basis(), Vector3(0, 1.3, 0.4)))
	Toon.add(c, Toon.soft_box(Vector3(3.1, 1.6, 4.0), 2.6), red, Transform3D(Basis(), Vector3(0, 1.25, -3.6)))
	Toon.add(c, Toon.box(Vector3(3.3, 0.22, 7.2)), chrome, Transform3D(Basis(), Vector3(0, 1.35, 0.3)))
	Toon.add(c, Toon.box(Vector3(3.34, 0.12, 7.2)), Toon.mat(PURPLE, 0.0, 0.0, 0.5), Transform3D(Basis(), Vector3(0, 1.15, 0.3)))
	Toon.add(c, Toon.box(Vector3(2.6, 0.5, 7.4)), dark, Transform3D(Basis(), Vector3(0, 0.4, 0)))
	Toon.add(c, Toon.ball(0.55), Toon.mat(YELLOW, 2.0, 0.0, 1.0), Transform3D(Basis(), Vector3(0, 1.3, -5.3)))
	for z: float in [0.6, 3.6]:
		Toon.add(c, Toon.soft_box(Vector3(2.6, 1.7, 0.6), 5.0), dark, Transform3D(Basis(), Vector3(0, 2.4, z)))
		Toon.add(c, Toon.tube(0.12, 0.12, 2.8, 8), Toon.mat(STEEL_LIGHT, 2.0), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 2.5, z - 1.7)))
	for x: float in [-1.35, 1.35]:
		for z: float in [-2.4, 2.4]:
			Toon.add(c, Toon.tube(0.45, 0.45, 0.3, 14), dark, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 0.35, z)))
	return c
