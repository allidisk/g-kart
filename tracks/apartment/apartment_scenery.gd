extends Node3D
## Apartment Antics scenery (see ApartmentTrack), all giant (the racers are
## toys): the halls themselves (a floor, walls and a ceiling round every leg
## of the route, square cornered, with their collision), the rooms you can see
## into or cut through, and what's in them. Share Simulator's building: the
## basement hangout (coffee table, beanbag, armchair, crates, the vending
## machine and the old TV), the ground-floor flats, lobby and laundry room,
## the stairwell, the top floor's TV room and card table, the landlord's
## door, the kitchen and bathroom, and the laundry chute. No rig, no beer, no
## smoking anywhere: it's the building, not the share.

const T := preload("res://tracks/apartment/apartment_track.gd")
const H := T.HALL
const CEIL := T.CEIL
const FH := T.FLOOR_H
## Wall and floor thickness.
const WT := 1.5
const SLAB := 1.5
## Low walls (the hangout's and the TV room's): this high.
const LOW := 3.5
## Doorways: this high.
const DOOR_H := 14.0
## Each leg's sides: [left, right, left gaps, right gaps]. "full", "low" or
## "none"; gaps are [from, to] metres along the leg (doorways).
const LEGS := [
	["full", "low", [], []],              # 0 basement front (start)
	["full", "low", [], []],              # 1 basement back wall
	["full", "low", [], []],              # 2 to the stairs
	["full", "full", [], []],             # 3 the basement stairs
	["full", "full", [], []],             # 4 top of the stairs
	["full", "full", [], []],             # 5 ground-floor hall
	["full", "full", [], [[42, 62]]],     # 6 the lobby (laundry door)
	["full", "full", [], [[22, 44]]],     # 7 west corridor (laundry door)
	["full", "full", [], []],             # 8 to the stairwell
	["full", "full", [], []],             # 9 flight one
	["full", "full", [], []],             # 10 landing
	["full", "full", [], []],             # 11 landing
	["full", "full", [], []],             # 12 flight two
	["full", "full", [], []],             # 13 top of the stairs
	["full", "full", [], []],             # 14 top-floor hall
	["low", "full", [], []],              # 15 past the TV room
	["full", "full", [], []],             # 16 the landlord's hall
	["low", "full", [], [[4, 20]]],       # 17 the card table (bathroom door)
	["full", "full", [[11, 58]], [[31, 51]]],   # 18 the kitchen (bathroom door)
	["full", "full", [], []],             # 19 to the chute
	["full", "full", [], []], ["full", "full", [], []], ["full", "full", [], []], ["full", "full", [], []],
	["full", "full", [], []], ["full", "full", [], []], ["full", "full", [], []], ["full", "full", [], []],
	["full", "low", [], []],              # 28 out of the chute
	["full", "low", [], []],              # 29 round to the start
]
## Looks per zone: [floor, runner (or transparent: none), wall, low wall, ceiling].
const LOOKS := {
	"base": [Color("b9b2a5"), Color(0, 0, 0, 0), Color("d6cdb8"), Color("8a5a33"), Color("6b5a48")],
	"stairs": [Color("a0703f"), Color("7a5230"), Color("d6cdb8"), Color("8a5a33"), Color("6b5a48")],
	"ground": [Color("9c8f7a"), Color("a33b3b"), Color("e8dcc0"), Color("8a5a33"), Color("f0ece0")],
	"flight": [Color("c0b8a8"), Color("9a9284"), Color("e8dcc0"), Color("8a5a33"), Color("f0ece0")],
	"landing": [Color("9c8f7a"), Color("a33b3b"), Color("e8dcc0"), Color("8a5a33"), Color("f0ece0")],
	"top": [Color("c8945a"), Color("3f6fa8"), Color("b8d0c0"), Color("6a4a8a"), Color("f4f0e6")],
	"chute": [Color("a8b0b8"), Color("8a949e"), Color("9aa4ad"), Color("8a5a33"), Color("7a848e")],
}
## Rooms (x, z, size): the laundry room (ground), the bathroom and kitchen (top).
const LAUNDRY := Rect2(32.5, 50, 40.0, 39.5)
const BATH := Rect2(96.5, 52.5, 44.0, 61.0)
const TUB := Rect2(96.5, 64, 44.0, 14.0)
const KITCHEN := Rect2(96.5, 6, 44.0, 21.5)
const SUDS := [Rect2(40, 62, 10, 8), Rect2(52, 72, 9, 9), Rect2(38, 78, 7, 6)]
## The landlord's door (x along the landlord's hall).
const LANDLORD_X := 54.0

var track: T
## The kitchen's rolling cans: [Node3D, x, phase].
var cans: Array = []
var _mats := {}
var _geo := {}           # group|colour -> [SurfaceTool, Color, group]
## Which batch new pieces go in ("Ceiling" ones are hidden in overhead shots).
var _group := "Halls"
var _bodies := {}        # surface -> StaticBody3D
var _beanbag: Node3D
var _bag_squash := 0.0
var _hmm: Label3D
var _door: Node3D
var _hmm_left := 0.0
var _hmm_cool := 0.0
var _paddles: Array[Node3D] = []
var _ball: Node3D
var _t := 0.0


func build(t: T) -> void:
	track = t
	_environment()
	for i in t.corners.size():
		_hall(i)
	_basement()
	_ground()
	_stairwell()
	_top()
	_chute()
	_commit()
	_lights()


# --- Helpers ---------------------------------------------------------------------------

func _toon(c: Color, outline := 3.0) -> Material:
	var key := "%s|%.1f" % [c.to_html(), outline]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline)
	return _mats[key]


func _glow(c: Color, energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * energy
	return m


func _box(centre: Vector3, size: Vector3, mat: Material, surface := "", parent: Node3D = null) -> MeshInstance3D:
	var mi := Toon.add(parent if parent else self, Toon.box(size), mat, Transform3D(Basis(), centre))
	if surface != "":
		var b := BoxShape3D.new()
		b.size = size
		_solid(mi, b, surface)
	return mi


func _solid(mi: Node3D, shape: Shape3D, surface: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)
	return body


func _cylinder(base: Vector3, radius: float, height: float, mat: Material, surface := "", segs := 20) -> MeshInstance3D:
	var mi := Toon.add(self, Toon.tube(radius, radius, height, segs), mat, Transform3D(Basis(), base + Vector3.UP * height * 0.5))
	if surface != "":
		var c := CylinderShape3D.new()
		c.radius = radius
		c.height = height
		_solid(mi, c, surface)
	return mi


func _label(text: String, at: Vector3, yaw: float, size := 160, color := Color.WHITE, outline := Color("1b1b40")) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIStyle.FONT
	l.font_size = size
	l.outline_size = 24
	l.modulate = color
	l.outline_modulate = outline
	l.pixel_size = 0.02
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	add_child(l)
	return l


## A deformed box from 8 corners (bottom a, b, c, d round the edge; top the
## same order) into the batch for colour `c`, with convex collision on
## `surface` ("" = none).
func _hexa(bot: Array, top: Array, c: Color, surface := "") -> void:
	var key := _group + "|" + c.to_html()
	if not _geo.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_geo[key] = [st, c, _group]
	var st: SurfaceTool = _geo[key][0]
	var centre := Vector3.ZERO
	for p: Vector3 in bot + top:
		centre += p / 8.0
	var faces := [[bot[0], bot[1], bot[2], bot[3]], [top[0], top[1], top[2], top[3]]]
	for k in 4:
		faces.append([bot[k], bot[(k + 1) % 4], top[(k + 1) % 4], top[k]])
	for f: Array in faces:
		var fc := (f[0] + f[1] + f[2] + f[3]) * 0.25 as Vector3
		var n: Vector3 = (f[1] - f[0]).cross(f[2] - f[0])
		if n.length_squared() < 1e-6:
			n = (f[2] - f[0]).cross(f[3] - f[0])
		if n.length_squared() < 1e-6:
			continue
		if n.dot(fc - centre) < 0.0:
			n = -n
		n = n.normalized()
		for tri: Array in [[f[0], f[1], f[2]], [f[0], f[2], f[3]]]:
			var a: Vector3 = tri[0]
			var b: Vector3 = tri[1]
			var d: Vector3 = tri[2]
			if (b - a).cross(d - a).dot(n) > 0.0:
				var sw := b
				b = d
				d = sw
			for v: Vector3 in [a, b, d]:
				st.set_normal(n)
				st.add_vertex(v)
	if surface != "":
		if not _bodies.has(surface):
			var body := StaticBody3D.new()
			body.name = "Body_" + surface
			body.set_meta("surface", surface)
			add_child(body)
			_bodies[surface] = body
		var cs := CollisionShape3D.new()
		var sh := ConvexPolygonShape3D.new()
		sh.points = PackedVector3Array(bot + top)
		cs.shape = sh
		(_bodies[surface] as StaticBody3D).add_child(cs)


## An axis-aligned box into the batches (x/z rect, y range).
func _slab(r: Rect2, y0: float, y1: float, c: Color, surface := "") -> void:
	var b := [Vector3(r.position.x, y0, r.position.y), Vector3(r.end.x, y0, r.position.y), Vector3(r.end.x, y0, r.end.y), Vector3(r.position.x, y0, r.end.y)]
	var t := [Vector3(r.position.x, y1, r.position.y), Vector3(r.end.x, y1, r.position.y), Vector3(r.end.x, y1, r.end.y), Vector3(r.position.x, y1, r.end.y)]
	_hexa(b, t, c, surface)


func _commit() -> void:
	for key: String in _geo:
		var st: SurfaceTool = _geo[key][0]
		var c: Color = _geo[key][1]
		var mi := MeshInstance3D.new()
		mi.name = str(_geo[key][2])
		mi.mesh = st.commit()
		mi.material_override = _toon(c, 0.0)
		add_child(mi)


static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


# --- The halls -------------------------------------------------------------------------

## Leg i (corner i to i+1): its floor, runner, walls and ceiling.
func _hall(i: int) -> void:
	var n := track.corners.size()
	var j := (i + 1) % n
	var zone := track.corner_zones[i]
	var look: Array = LOOKS[zone]
	var ha := track.heights[i]
	var hb := track.heights[j]
	var leg_len := track.corners[i].distance_to(track.corners[j])
	var chute := zone == "chute"
	# Floor, out under the walls.
	var ow := H + WT
	var fl := [_v(track.mitre(i, -ow), ha - SLAB), _v(track.mitre(i, ow), ha - SLAB), _v(track.mitre(j, ow), hb - SLAB), _v(track.mitre(j, -ow), hb - SLAB)]
	var ft := [_v(track.mitre(i, -ow), ha), _v(track.mitre(i, ow), ha), _v(track.mitre(j, ow), hb), _v(track.mitre(j, -ow), hb)]
	_hexa(fl, ft, look[0], "road")
	# Runner (or stair treads, or the chute's ribs): bands down the middle.
	var runner: Color = look[1]
	if runner.a > 0.0:
		var half := 7.0 if zone in ["ground", "landing", "top"] else H
		var tread := zone in ["stairs", "flight", "chute"]
		var step := 3.0 if tread else leg_len
		var k := 0.0
		while k < leg_len - 0.01:
			var k1 := minf(k + step * (0.5 if tread else 1.0), leg_len)
			var t0 := k / leg_len
			var t1 := k1 / leg_len
			var la := _lerp_mitre(i, -half, t0)
			var ra := _lerp_mitre(i, half, t0)
			var lb := _lerp_mitre(i, -half, t1)
			var rb := _lerp_mitre(i, half, t1)
			var ya := lerpf(ha, hb, t0)
			var yb := lerpf(ha, hb, t1)
			_hexa([_v(la, ya), _v(ra, ya), _v(rb, yb), _v(lb, yb)], [_v(la, ya + 0.05), _v(ra, ya + 0.05), _v(rb, yb + 0.05), _v(lb, yb + 0.05)], runner)
			k += step
	# Walls.
	var bottom := minf(ha, hb) - SLAB
	var spec: Array = LEGS[i]
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var kind: String = spec[side]
		if kind == "none":
			continue
		var top := LOW if kind == "low" else CEIL
		var top_abs := -1.0
		if chute:
			top = FH - SLAB
			if i <= 23:   # (the first turn: up to the roof)
				top_abs = FH * 3.0 - SLAB
		var gaps: Array = spec[2 + side]
		var spans: Array = []
		var at := 0.0
		for g: Array in gaps:
			spans.append([at, float(g[0])])
			at = float(g[1])
			if kind == "full":   # (the lintel over the doorway)
				_wall_piece(i, s, float(g[0]) / leg_len, float(g[1]) / leg_len, ha, hb, DOOR_H, true, top, -1.0, look[2])
		spans.append([at, leg_len])
		if i == 23 and side == 1:
			# (Its outer wall runs across where the top-floor hall comes in:
			# only up to the roof west of that.)
			var cut := 0.653 * leg_len
			_wall_piece(i, s, 0.0, 0.653, ha, hb, bottom, false, top, top_abs, look[2], "wall", true)
			spans = [[cut, leg_len]]
			top_abs = -1.0
		if i == 27 and side == 0:
			# (Its outer wall runs on under the turn above, out where the
			# basement hall leaves: lower there, under that floor.)
			_wall_piece(i, s, 0.0, 0.653, ha, hb, bottom, false, top, -1.0, look[2], "wall", true)
			spans = []
			_wall_piece(i, s, 0.653, 1.0, ha, hb, bottom, false, 19.5, -1.0, look[2], "wall", true)
		for sp: Array in spans:
			var t0 := float(sp[0]) / leg_len
			var t1 := float(sp[1]) / leg_len
			if t1 - t0 < 0.001:
				continue
			_wall_piece(i, s, t0, t1, ha, hb, bottom, false, top, top_abs, look[3] if kind == "low" else look[2], "wall", true)
	# Ceiling (the chute's is the floor above; its top turn has the roof).
	if not chute:
		var cw := H + WT
		var cb := [_v(track.mitre(i, -cw), ha + CEIL), _v(track.mitre(i, cw), ha + CEIL), _v(track.mitre(j, cw), hb + CEIL), _v(track.mitre(j, -cw), hb + CEIL)]
		var ct := [_v(track.mitre(i, -cw), ha + CEIL + 1.0), _v(track.mitre(i, cw), ha + CEIL + 1.0), _v(track.mitre(j, cw), hb + CEIL + 1.0), _v(track.mitre(j, -cw), hb + CEIL + 1.0)]
		_group = "Ceiling"
		_hexa(cb, ct, look[4])
		_group = "Halls"
		# Lamps along it.
		var lamps := int(leg_len / 26.0)
		for q in lamps:
			var t := (q + 0.5) / lamps
			var p := track.corners[i].lerp(track.corners[j], t)
			var y := lerpf(ha, hb, t) + CEIL - 0.3
			Toon.add(self, Toon.box(Vector3(5.0, 0.4, 5.0)), _glow(Color(1.0, 0.95, 0.82), 1.3), Transform3D(Basis(), Vector3(p.x, y, p.y)))


## A point `lat` right of the centre line, `t` of the way along leg i (between
## its two mitred ends).
## The point `lat` right of leg i's centre line, level with `t` of the way
## along the centre line (the ends are the mitred corners): doorways land
## where they're measured from, whichever side of a bend they're on.
func _side(i: int, lat: float, t: float) -> Vector2:
	var j := (i + 1) % track.corners.size()
	if t <= 0.0001:
		return track.mitre(i, lat)
	if t >= 0.9999:
		return track.mitre(j, lat)
	var a := track.corners[i]
	var d := track.corners[j] - a
	return a + d * t + T._right(d) * lat


func _lerp_mitre(i: int, lat: float, t: float) -> Vector2:
	var j := (i + 1) % track.corners.size()
	return track.mitre(i, lat).lerp(track.mitre(j, lat), t)


## A stretch of wall on side s of leg i, t0..t1 along: from `y0` (over the
## floor if `rel`, else a height) up to `y1` over the floor (or `y_abs`, a
## height, if that's set), with its skirting.
func _wall_piece(i: int, s: float, t0: float, t1: float, ha: float, hb: float, y0: float, rel: bool, y1: float, y_abs: float, c: Color, surface := "", skirting := false) -> void:
	var a0 := _side(i, s * H, t0)
	var a1 := _side(i, s * H, t1)
	var b0 := _side(i, s * (H + WT), t0)
	var b1 := _side(i, s * (H + WT), t1)
	var h0 := lerpf(ha, hb, t0)
	var h1 := lerpf(ha, hb, t1)
	var bot0 := h0 + y0 if rel else y0
	var bot1 := h1 + y0 if rel else y0
	var top0 := y_abs if y_abs > 0.0 else h0 + y1
	var top1 := y_abs if y_abs > 0.0 else h1 + y1
	_hexa([_v(a0, bot0), _v(a1, bot1), _v(b1, bot1), _v(b0, bot0)], [_v(a0, top0), _v(a1, top1), _v(b1, top1), _v(b0, top0)], c, surface)
	if skirting:
		var k0 := _side(i, s * (H - 0.35), t0)
		var k1 := _side(i, s * (H - 0.35), t1)
		var tall := 1.2 if y1 > LOW else 0.6
		_hexa([_v(k0, h0), _v(k1, h1), _v(a1, h1), _v(a0, h0)], [_v(k0, h0 + tall), _v(k1, h1 + tall), _v(a1, h1 + tall), _v(a0, h0 + tall)], c.darkened(0.45))


# --- The basement ----------------------------------------------------------------------

func _basement() -> void:
	# The hangout (inside the low walls): its floor, ceiling and the wall
	# closing it off under the ground-floor hall.
	var isl := T.ISLAND
	_slab(isl, -1.0, -0.1, Color("8f877a"))
	_group = "Ceiling"
	_slab(Rect2(isl.position.x, 31.0, isl.size.x, isl.end.y - 31.0), CEIL + 0.2, CEIL + 1.2, Color("6b5a48"))
	_slab(Rect2(100.0, isl.position.y, isl.end.x - 100.0, 31.0 - isl.position.y), CEIL + 0.2, CEIL + 1.2, Color("6b5a48"))
	_group = "Halls"
	_slab(Rect2(100, 31, 42, 1.5), -0.1, LOW, Color("8a5a33"), "wall")
	# Joists over it.
	_group = "Ceiling"
	for x in range(40, 140, 16):
		_slab(Rect2(x, 32.5, 1.5, isl.end.y - 32.5), CEIL - 2.0, CEIL + 0.2, Color("8a6a48"))
	_group = "Halls"
	# The rug and the coffee table (snacks and sodas on it).
	_box(Vector3(86, 0.0, 62), Vector3(70, 0.2, 46), _toon(Color("b8584a"), 0.0))
	var wood := _toon(Color("8a5a33"))
	var dark := _toon(Color("4a2e18"))
	_box(Vector3(86, 5.7, 62), Vector3(40, 1.4, 24), wood)
	for c: Vector2 in [Vector2(67.5, 51.5), Vector2(104.5, 51.5), Vector2(67.5, 72.5), Vector2(104.5, 72.5)]:
		_box(_v(c, 2.5), Vector3(2.6, 5.0, 2.6), dark)
	var bowl := Vector3(78, 6.4, 60)
	Toon.add(self, Toon.tube(3.4, 2.4, 2.2, 18), _toon(Color("3a7ac8")), Transform3D(Basis(), bowl + Vector3.UP * 1.1))
	for k in 14:
		var a := k * 2.4
		Toon.add(self, Toon.ball(0.7, 6, 8), _toon(Color("fff4d0"), 1.5), Transform3D(Basis(), bowl + Vector3(cos(a) * 2.0 * fmod(k * 0.37, 1.0), 2.4 + fmod(k * 0.61, 0.8), sin(a) * 2.0 * fmod(k * 0.53, 1.0))))
	for p: Vector2 in [Vector2(95, 56), Vector2(97, 59), Vector2(91, 68)]:
		_cylinder(_v(p, 6.4), 0.75, 2.4, _toon(Color("2fb36a")))
	_box(Vector3(94, 6.9, 66), Vector3(10, 1.0, 7), _toon(Color("e0b030")))
	# The seats round it: a beanbag, the armchair, two crates (one with the
	# four-in-a-row game).
	var bag := Toon.add(self, Toon.ball(7.5, 12, 20), _toon(Color("e8a43a")), Transform3D(Basis(), Vector3(58, 1.2, 46)))
	bag.scale = Vector3(1.0, 0.62, 1.0)
	var chair := Vector2(114, 46)
	_box(_v(chair, 3.5), Vector3(20, 7, 12), _toon(Color("4f6f9a")))
	_box(_v(chair + Vector2(0, -4.4), 10.0), Vector3(20, 6, 3.2), _toon(Color("4f6f9a")))
	for s: float in [-1.0, 1.0]:
		_box(_v(chair + Vector2(s * 8.4, 0), 8.5), Vector3(3.2, 3.0, 12), _toon(Color("34507a")))
	for p: Vector2 in [Vector2(58, 80), Vector2(114, 80)]:
		_box(_v(p, 5.0), Vector3(10, 10, 10), _toon(Color("c79a5a")))
		for s: float in [-1.0, 1.0]:
			_box(_v(p, 5.0 + s * 2.6), Vector3(10.2, 0.9, 10.2), _toon(Color("a07840")))
	var g := Vector2(114, 80)
	_box(_v(g, 14.2), Vector3(8.4, 8.0, 1.0), _toon(Color("2f5fc8")))
	for d: Array in [[0, 0, 0], [1, 0, 1], [2, 0, 0], [1, 1, 0], [2, 1, 1], [3, 0, 1]]:
		Toon.add(self, Toon.tube(0.6, 0.6, 0.3, 14), _toon(Color("ffd23a") if int(d[2]) == 0 else Color("e0281e"), 1.0),
			Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(g.x - 3.0 + int(d[0]) * 1.5, 10.9 + int(d[1]) * 1.4, g.y + 0.6)))
	# The vending machine and the old TV on its crate (facing the seats).
	var vm := Vector2(40, 60)
	_box(_v(vm, 9.5), Vector3(8, 19, 20), _toon(Color("d23a4a")))
	_box(Vector3(vm.x + 4.1, 11.5, vm.y - 2.0), Vector3(0.3, 12.0, 13.0), _glow(Color(0.8, 0.95, 1.0), 1.1))
	var snack := [Color("ff8c12"), Color("2fb36a"), Color("3356e0"), Color("ffd23a"), Color("a64ae0")]
	for row in 4:
		for col in 4:
			_box(Vector3(vm.x + 4.35, 7.2 + row * 2.8, vm.y - 7.0 + col * 3.3), Vector3(0.4, 1.8, 2.2), _toon(snack[(row + col) % 5], 1.0))
	var tv := Vector2(86, 88)
	_box(_v(tv, 4.0), Vector3(16, 8, 8), _toon(Color("5a4636")))
	_box(_v(tv, 15.0), Vector3(16, 14, 7), _toon(Color("3a3028")))
	_box(Vector3(tv.x - 1.5, 15.5, tv.y - 3.6), Vector3(11, 10, 0.3), _glow(Color(0.45, 0.8, 0.95), 1.2))
	# The back wall: the pile of boxes in the corner, a dartboard and posters.
	for b: Array in [[Vector3(15, 3, 15), 6.0], [Vector3(15, 3, 22), 6.0], [Vector3(22, 3, 14.5), 5.0], [Vector3(15.5, 8.5, 18), 5.0]]:
		_box(b[0], Vector3.ONE * float(b[1]), _toon(Color("c49a62")), "wall")
	var board := Toon.add(self, Toon.tube(4.0, 4.0, 0.6, 24), _toon(Color("2a2a2a")), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(9.1, 11.0, 50)))
	for r: Array in [[3.0, Color("e8d8b0")], [2.0, Color("2f8a4a")], [1.0, Color("d03030")]]:
		Toon.add(board, Toon.tube(float(r[0]), float(r[0]), 0.65, 24), _toon(r[1], 0.0))
	for p: Array in [[Vector3(9.1, 12, 75), Color("3a7ac8"), "CHILL"], [Vector3(9.1, 12, 30), Color("e05a8a"), "GROOVY"], [Vector3(9.1, 12, 95), Color("e8a43a"), "PEACE"]]:
		_box(p[0], Vector3(0.2, 9, 7), _toon(p[1], 2.0))
		_label(str(p[2]), p[0] + Vector3(0.15, 0, 0), PI * 0.5, 120)
	# The water heater in the corner, and the beanbag at the bottom of the chute.
	_cylinder(Vector3(161, 0, 113), 2.5, 16.0, _toon(Color("c9cfd4")), "wall")
	_beanbag_ramp()


## The giant beanbag across the hall at the bottom of the chute: a soft hump
## you drive up (the track bounces you off it).
func _beanbag_ramp() -> void:
	var z := T.BEANBAG_Z
	var root := Node3D.new()
	root.name = "Beanbag"
	root.position = Vector3(153, 0, z)
	add_child(root)
	var look := Node3D.new()
	root.add_child(look)
	var b := Toon.add(look, Toon.ball(1.0, 12, 24), _toon(Color("ff9a3c")), Transform3D(Basis().scaled(Vector3(H, 2.6, 7.0)), Vector3(0, 0, 0)))
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var seam := Toon.add(look, Toon.ball(1.0, 8, 16), _toon(Color("e07a24"), 0.0), Transform3D(Basis().scaled(Vector3(H * 0.6, 0.4, 3.0)), Vector3(0, 2.3, 0.5)))
	seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beanbag = look
	# Collision: a smooth hump (a ramp up, a ramp down).
	var hull := PackedVector3Array()
	for k in 9:
		var zz := -7.0 + 14.0 * k / 8.0
		var y := 2.4 * sin(PI * k / 8.0) + 0.05
		hull.append_array([Vector3(-H, y, zz), Vector3(H, y, zz), Vector3(-H, 0, zz), Vector3(H, 0, zz)])
	var shape := ConvexPolygonShape3D.new()
	shape.points = hull
	var body := StaticBody3D.new()
	body.set_meta("surface", "road")
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	root.add_child(body)


func squash_beanbag() -> void:
	_bag_squash = 1.0


# --- The ground floor ------------------------------------------------------------------

func _ground() -> void:
	var y := FH
	# The flats' doors down the hall (numbers, doormats, the odd parcel).
	var doors := [[Vector2(103, 36), -1.0, "1A"], [Vector2(103, 62), -1.0, "1B"], [Vector2(103, 88), -1.0, "1C"],
		[Vector2(125, 44), 1.0, "1D"], [Vector2(125, 76), 1.0, "1E"]]
	for d: Array in doors:
		var p: Vector2 = d[0]
		var s: float = d[1]
		var face := p.x - s * 0.1
		_box(Vector3(face, y + 7.0, p.y), Vector3(0.3, 14.0, 9.0), _toon(Color("7a4a2a"), 2.0))
		_box(Vector3(face - s * 0.2, y + 7.5, p.y + 3.0), Vector3(0.3, 0.8, 0.8), _toon(Color("e8c040"), 1.0))
		_label(str(d[2]), Vector3(face - s * 0.25, y + 11.5, p.y), PI * 0.5 if s < 0.0 else -PI * 0.5, 110, Color("e8c040"), Color("3a2410"))
		_box(Vector3(p.x - s * 3.2, y + 0.06, p.y), Vector3(5.0, 0.12, 8.0), _toon(Color("6a8a4a"), 0.0))
	for pc: Array in [[Vector3(104.1, y + 1.0, 46), Vector3(2.0, 2.0, 3.0)], [Vector3(123.9, y + 0.9, 60), Vector3(2.0, 1.8, 2.6)], [Vector3(104.1, y + 0.8, 72), Vector3(2.0, 1.6, 2.2)]]:
		_box(pc[0], pc[1], _toon(Color("c49a62"), 2.0), "wall")
	# The lobby: front doors (daylight), mailboxes, potted plants.
	for x: float in [70.0, 82.0]:
		_box(Vector3(x, y + 7.5, 112.85), Vector3(11.0, 15.0, 0.2), _glow(Color(0.8, 0.93, 1.0), 1.2))
		_box(Vector3(x, y + 7.5, 113.0), Vector3(11.8, 15.8, 0.2), _toon(Color("4a3020")))
	_label("FRONT DOOR", Vector3(76, y + 17.0, 112.7), PI, 110, Color.WHITE)
	for r in 3:
		for c in 6:
			_box(Vector3(36 + c * 3.2, y + 5 + r * 3.0, 112.9), Vector3(2.8, 2.6, 0.4), _toon(Color("b0a890"), 1.0))
	for p: Vector2 in [Vector2(94, 111), Vector2(56, 111), Vector2(30, 111)]:
		_cylinder(_v(p, y), 1.2, 2.4, _toon(Color("b5583a")), "wall")
		Toon.add(self, Toon.ball(2.2, 8, 12), _toon(Color("3f9a4a")), Transform3D(Basis(), _v(p, y + 4.0)))
	# The laundry room: washers, a basket, soap suds (slow).
	var lr := LAUNDRY
	_slab(Rect2(lr.position.x, lr.position.y, lr.size.x, lr.size.y), y - SLAB, y, Color("c9d4d8"), "road")
	_slab(Rect2(lr.position.x - WT, lr.position.y - WT, lr.size.x + WT * 2, WT), y - SLAB, y + CEIL, Color("bcd8e0"), "wall")
	_slab(Rect2(lr.end.x, lr.position.y, WT, lr.size.y), y - SLAB, y + CEIL, Color("bcd8e0"), "wall")
	_group = "Ceiling"
	_slab(Rect2(lr.position.x - WT, lr.position.y - WT, lr.size.x + WT * 2, lr.size.y + WT * 2), y + CEIL, y + CEIL + 1.0, Color("f0ece0"))
	_group = "Halls"
	for k in 3:
		var wx := 47.0 + k * 9.0
		_box(Vector3(wx, y + 4.5, lr.position.y + 4.2), Vector3(8.0, 9.0, 8.0), _toon(Color("f4f4f0")), "wall")
		Toon.add(self, Toon.tube(2.6, 2.6, 0.3, 20), _toon(Color("6ab0e0"), 1.5), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(wx, y + 4.5, lr.position.y + 8.3)))
	_cylinder(Vector3(37, y, 55), 3.0, 4.0, _toon(Color("e8c070")), "wall")
	for r: Rect2 in SUDS:
		_slab(r, y + 0.01, y + 0.12, Color("f4f8ff"), "offroad")
		for k in 4:
			var bp := r.position + r.size * Vector2(fmod(k * 0.37 + 0.2, 1.0), fmod(k * 0.61 + 0.15, 1.0))
			Toon.add(self, Toon.ball(1.1, 6, 10), _toon(Color("ffffff"), 1.0), Transform3D(Basis(), _v(bp, y + 0.4)))
	_label("LAUNDRY", Vector3(62, y + 17.0, 89.4), PI, 110, Color("bcd8e0"))


# --- The stairwell ---------------------------------------------------------------------

func _stairwell() -> void:
	# A window on the landing, and handrails up both flights.
	_box(Vector3(-8, 36 + 9.0, 76.8), Vector3(12, 9, 0.2), _glow(Color(0.75, 0.9, 1.0), 1.3))
	_box(Vector3(-8, 36 + 9.0, 76.95), Vector3(13, 10, 0.2), _toon(Color("f0f0ea")))
	var rail := Color("6a4a2a")
	for leg in [9, 12]:
		for s: float in [-1.0, 1.0]:
			var a := _lerp_mitre(leg, s * (H - 0.6), 0.0)
			var b := _lerp_mitre(leg, s * (H - 0.6), 1.0)
			var ha := track.heights[leg] + 5.0
			var hb := track.heights[leg + 1] + 5.0
			var n := Vector2(0.3, 0.3)
			_hexa([_v(a - n, ha), _v(a + n, ha), _v(b + n, hb), _v(b - n, hb)], [_v(a - n, ha + 0.6), _v(a + n, ha + 0.6), _v(b + n, hb + 0.6), _v(b - n, hb + 0.6)], rail)
	_label("2", Vector3(-8, 36 + 16.0, 76.7), PI, 200, Color("e8c040"), Color("3a2410"))


# --- The top floor ---------------------------------------------------------------------

func _top() -> void:
	var y := FH * 2.0
	# The TV room (seen over the low walls): the big TV playing a paddle game,
	# the couch, and the card table by the other hall.
	var tvr := T.TV_ROOM
	_slab(tvr, y - SLAB, y - 0.05, Color("8a6a4a"))
	_slab(Rect2(tvr.position.x, tvr.position.y - WT, tvr.size.x, WT), y - SLAB, y + CEIL, Color("b8d0c0"), "wall")
	_group = "Ceiling"
	_slab(tvr.grow(1.5), y + CEIL + 0.2, y + CEIL + 1.2, Color("f4f0e6"))
	_group = "Halls"
	_box(Vector3(54, y + 0.05, 66), Vector3(30, 0.1, 30), _toon(Color("c04a6a"), 0.0))
	var tv := Vector3(54, y, 86)
	_box(tv + Vector3(0, 3, 0), Vector3(26, 6, 6), _toon(Color("3a2a20")))
	_box(tv + Vector3(0, 13, 0), Vector3(30, 15, 2.0), _toon(Color("4a4a5a")))
	var screen := Node3D.new()
	screen.position = tv + Vector3(0, 13, -1.05)
	screen.rotation.y = PI
	add_child(screen)
	_box(Vector3.ZERO, Vector3(27, 12.5, 0.1), _glow(Color(0.08, 0.1, 0.16)), "", screen)
	for s: float in [-1.0, 1.0]:
		_paddles.append(_box(Vector3(s * 11.5, 0, 0.1), Vector3(0.8, 3.2, 0.1), _glow(Color.WHITE, 1.3), "", screen))
	_box(Vector3(0, 0, 0.08), Vector3(0.3, 12, 0.05), _glow(Color(0.5, 0.5, 0.6)), "", screen)
	_ball = _box(Vector3.ZERO, Vector3(0.9, 0.9, 0.1), _glow(Color(1.0, 0.95, 0.6), 1.4), "", screen)
	var couch := Vector2(54, 56)
	_box(_v(couch, y + 3.5), Vector3(32, 7, 10), _toon(Color("5f7a4a")))
	_box(_v(couch + Vector2(0, -4), y + 9.0), Vector3(32, 8, 3), _toon(Color("5f7a4a")))
	for s: float in [-1.0, 1.0]:
		_box(_v(couch + Vector2(s * 15, 0), y + 6.5), Vector3(3, 6, 10), _toon(Color("3f5530")))
	var ct := Vector2(56, 34)
	_cylinder(_v(ct, y), 1.0, 7.0, _toon(Color("3a2a20")))
	_cylinder(_v(ct, y + 7.0), 8.0, 0.8, _toon(Color("2f7a4f")))
	for k in 5:
		var card := Toon.add(self, Toon.box(Vector3(1.6, 0.05, 2.3)), _toon(Color.WHITE, 1.0), Transform3D(Basis(Vector3.UP, k * 1.3), _v(ct + Vector2.from_angle(k * 1.26) * 4.0, y + 7.9)))
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 4:
		var a := k * PI * 0.5 + 0.4
		_box(_v(ct + Vector2.from_angle(a) * 11.0, y + 2.5), Vector3(5, 5, 5), _toon(Color("8a5a33")))
	# Playing cards on the floor of the card table's hall: boost pads.
	for c: Array in [[Vector2(80, 90), 0.3], [Vector2(88, 72), -0.25], [Vector2(83, 55), 0.15]]:
		_card_pad(c[0], float(c[1]))
	# The landlord's door (he hears you go by).
	_landlord_door()
	# The kitchen (open to the hall): counters, the stove, the fridge.
	var kr := KITCHEN
	_slab(kr, y - SLAB, y, Color("e8e0d0"), "road")
	_slab(Rect2(kr.position.x - WT, kr.position.y - WT, kr.size.x + WT * 2, WT), y - SLAB, y + CEIL, Color("f0d890"), "wall")
	_slab(Rect2(kr.position.x - WT, kr.position.y, WT, kr.size.y), y - SLAB, y + CEIL, Color("f0d890"), "wall")
	_slab(Rect2(kr.end.x, kr.position.y, WT, kr.size.y), y - SLAB, y + CEIL, Color("f0d890"), "wall")
	_group = "Ceiling"
	_slab(Rect2(kr.position.x - WT, kr.position.y - WT, kr.size.x + WT * 2, kr.size.y + WT), y + CEIL, y + CEIL + 1.0, Color("f4f0e6"))
	_group = "Halls"
	_box(Vector3(108, y + 6.0, kr.position.y + 4.0), Vector3(23, 12, 8), _toon(Color("8a5a33")), "wall")
	_box(Vector3(108, y + 12.3, kr.position.y + 4.0), Vector3(24, 0.8, 8.6), _toon(Color("e8e4dc")))
	for k in 4:
		_cylinder(Vector3(102 + (k % 2) * 6, y + 12.7, kr.position.y + 2.5 + (k / 2) * 3.5), 1.3, 0.3, _toon(Color("303030"), 1.0))
	_box(Vector3(133, y + 19.0, kr.position.y + 5.0), Vector3(12, 38, 10), _toon(Color("f4f6f8")), "wall")
	_box(Vector3(128.6, y + 26.0, kr.position.y + 10.1), Vector3(0.6, 8, 0.6), _toon(Color("9aa4ad"), 1.0))
	_box(Vector3(128.6, y + 12.0, kr.position.y + 10.1), Vector3(0.6, 8, 0.6), _toon(Color("9aa4ad"), 1.0))
	_label("FRIDGE", Vector3(133, y + 33.0, kr.position.y + 10.1), 0.0, 90, Color("3f6fa8"), Color.WHITE)
	# The energy-drink cans (they roll across the hall; the track moves them).
	for k in 2:
		var can := Node3D.new()
		can.name = "Can"
		can.set_meta("half", Vector2(T.CAN_R + 0.5, 3.0))
		add_child(can)
		Toon.add(can, Toon.tube(T.CAN_R, T.CAN_R, 4.6, 16), _toon(Color("2fd0a0") if k == 0 else Color("ff5a8a")), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO))
		Toon.add(can, Toon.tube(T.CAN_R + 0.05, T.CAN_R + 0.05, 1.2, 16), _toon(Color("f4f4f4"), 0.0), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO))
		cans.append([can, T.CAN_X[k], k * T.CAN_EVERY * 0.5])
	# The bathroom: the tub (deep water: crawl, unless you've got a boost),
	# the sink, the bath mat, a rubber duck.
	var br := BATH
	_slab(Rect2(br.position.x, br.position.y, br.size.x, TUB.position.y - br.position.y), y - SLAB, y, Color("e8f0f4"), "road")
	_slab(Rect2(br.position.x, TUB.end.y, br.size.x, br.end.y - TUB.end.y), y - SLAB, y, Color("e8f0f4"), "road")
	_slab(TUB, y - SLAB - 1.0, y - 0.4, Color("ffffff"), "deep")
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = TUB.size
	water.mesh = plane
	water.position = _v(TUB.get_center(), y - 0.15)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.45, 0.8, 1.0, 0.65)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water.material_override = wm
	add_child(water)
	_slab(Rect2(br.end.x, br.position.y, WT, br.size.y), y - SLAB, y + CEIL, Color("8fc4d4"), "wall")
	_slab(Rect2(br.position.x - WT, br.end.y, br.size.x + WT * 2, WT), y - SLAB, y + CEIL, Color("8fc4d4"), "wall")
	_group = "Ceiling"
	_slab(Rect2(br.position.x - WT, br.position.y - WT, br.size.x + WT * 2, br.size.y + WT * 2), y + CEIL, y + CEIL + 1.0, Color("f4f8fb"))
	_group = "Halls"
	_box(Vector3(132, y + 6.0, 108), Vector3(10, 12, 9), _toon(Color("f4f8fb")), "wall")
	_box(Vector3(132, y + 13.0, 108), Vector3(11, 2, 10), _toon(Color("dde6ea")))
	_box(Vector3(112, y + 0.06, 92), Vector3(14, 0.12, 9), _toon(Color("5a9ad0"), 0.0))
	var duck := Toon.add(self, Toon.ball(1.6, 8, 12), _toon(Color("ffd23a"), 2.0), Transform3D(Basis(), Vector3(120, y + 0.6, 70)))
	Toon.add(duck, Toon.ball(1.0, 8, 12), _toon(Color("ffd23a"), 2.0), Transform3D(Basis(), Vector3(0.9, 1.4, 0)))
	Toon.add(duck, Toon.box(Vector3(0.9, 0.3, 0.6)), _toon(Color("ff8c12"), 1.0), Transform3D(Basis(), Vector3(2.0, 1.3, 0)))
	_label("BATH", Vector3(104.5, y + 17.0, 95.1), -PI * 0.5, 110, Color("8fc4d4"))


## A giant playing card flat on the floor: drive over it for a boost.
func _card_pad(at: Vector2, yaw: float) -> void:
	var y := FH * 2.0
	var mi := Toon.add(self, Toon.box(Vector3(6.0, 0.16, 8.4)), _toon(Color("fbfbf6"), 2.0), Transform3D(Basis(Vector3.UP, yaw), _v(at, y + 0.08)))
	for k in 3:
		var pip := Toon.add(mi, Toon.box(Vector3(1.1, 0.04, 1.1)), _toon(Color("d63030"), 0.0), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 0.1, -2.4 + k * 2.4)))
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := _solid(mi, _card_shape(), "road")
	body.set_meta("boost", 1.0)


func _card_shape() -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = Vector3(6.0, 0.16, 8.4)
	return b


func _landlord_door() -> void:
	var y := FH * 2.0
	var z := 104.0 + H - 0.1
	_box(Vector3(LANDLORD_X, y + 7.5, z + 0.05), Vector3(11, 15, 0.3), _toon(Color("1a1410"), 0.0))
	_door = Node3D.new()
	_door.position = Vector3(LANDLORD_X - 5.0, y, z - 0.2)
	add_child(_door)
	_box(Vector3(5.0, 7.5, 0), Vector3(10, 15, 0.5), _toon(Color("6a2a1a"), 2.0), "", _door)
	_box(Vector3(8.5, 7.5, -0.4), Vector3(0.7, 0.7, 0.7), _toon(Color("e8c040"), 1.0), "", _door)
	_label("NO NOISE!", Vector3(LANDLORD_X, y + 17.0, z - 0.2), PI, 100, Color("e8423a"), Color.WHITE)
	_hmm = _label("Hmmm?", Vector3(LANDLORD_X, y + 11.0, z - 4.0), PI, 170, Color("ffd23f"))
	_hmm.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hmm.double_sided = true
	_hmm.visible = false


func landlord_hmm() -> void:
	if _hmm_cool > 0.0:
		return
	_hmm_left = 2.2
	_hmm_cool = 6.0


# --- The laundry chute -----------------------------------------------------------------

func _chute() -> void:
	# The column in the middle, the roof, a sign over the way in, socks and
	# towels stuck to the walls on the way down.
	var col := Rect2(128.0 + WT, -32.0 + WT, 14.0 - WT * 2, 14.0 - WT * 2)
	_slab(col, -SLAB, FH * 2.0 + CEIL, Color("8a949e"))
	_group = "Ceiling"
	_slab(Rect2(106 - WT, -54 - WT, 58 + WT * 2, 58 + WT * 2), FH * 2.0 + FH - SLAB, FH * 2.0 + FH, Color("6a737c"))
	_group = "Halls"
	_box(Vector3(153, FH * 2.0 + 17.5, 3.5), Vector3(22, 3.0, 0.4), _toon(Color("3f6fa8"), 2.0))
	_label("LAUNDRY CHUTE", Vector3(153, FH * 2.0 + 17.5, 3.8), 0.0, 120, Color.WHITE)
	var cloth := [Color("e85a5a"), Color("5ab0e8"), Color("f4f1e8"), Color("ffd23a"), Color("7ed957")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	for k in 16:
		var leg := 20 + k % 8
		var t := rng.randf_range(0.2, 0.8)
		var s := -1.0 if k % 2 == 0 else 1.0
		var p := _lerp_mitre(leg, s * (H - 0.2), t)
		var hy := lerpf(track.heights[leg], track.heights[leg + 1], t) + rng.randf_range(5.0, 14.0)
		var d := track.corners[leg + 1] - track.corners[leg]
		var yaw := atan2(d.x, d.y)
		var mi := Toon.add(self, Toon.box(Vector3(rng.randf_range(3, 6), rng.randf_range(2, 4), 0.2)), _toon(cloth[k % cloth.size()], 1.5),
			Transform3D(Basis(Vector3.UP, yaw + PI * 0.5).rotated(Vector3.UP, 0.0), _v(p, hy)))
		mi.rotate_object_local(Vector3.FORWARD, rng.randf_range(-0.6, 0.6))


# --- Light -----------------------------------------------------------------------------

func _environment() -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color("1d1a17")
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.92, 0.86, 0.78)
			env.ambient_light_energy = 0.75
			env.glow_enabled = true
			env.glow_intensity = 0.3
			env.glow_hdr_threshold = 1.1
		elif n is DirectionalLight3D:
			# (No shadows: everything's under a ceiling.)
			var sun := n as DirectionalLight3D
			sun.shadow_enabled = false
			sun.light_color = Color(1.0, 0.94, 0.84)
			sun.light_energy = 0.5
			sun.rotation_degrees = Vector3(-62, 30, 0)


func _lights() -> void:
	for c: Array in [[Vector3(86, 15, 62), Color(1.0, 0.86, 0.62)], [Vector3(153, 15, 70), Color(1.0, 0.9, 0.7)], [Vector3(20, 15, 60), Color(1.0, 0.9, 0.7)],
			[Vector3(114, 40, 60), Color(1.0, 0.92, 0.78)], [Vector3(52, 40, 80), Color(0.85, 0.95, 1.0)],
			[Vector3(54, 63, 40), Color(0.7, 0.85, 1.0)], [Vector3(118, 63, 30), Color(1.0, 0.95, 0.85)], [Vector3(118, 63, 85), Color(0.85, 0.95, 1.0)],
			[Vector3(135, 50, -25), Color(1.0, 0.95, 0.9)], [Vector3(135, 20, -25), Color(1.0, 0.95, 0.9)], [Vector3(-20, 45, 40), Color(1.0, 0.92, 0.8)]]:
		var l := OmniLight3D.new()
		l.position = c[0]
		l.light_color = c[1]
		l.light_energy = 1.1
		l.omni_range = 60.0
		l.omni_attenuation = 0.8
		add_child(l)


# --- Every frame -----------------------------------------------------------------------

func tick(delta: float) -> void:
	_t += delta
	# The paddle game on the TV.
	if _ball:
		var bx := pingpong(_t * 9.0, 22.0) - 11.0
		var by := pingpong(_t * 5.3, 10.0) - 5.0
		_ball.position = Vector3(bx, by, 0.12)
		for k in _paddles.size():
			var p := _paddles[k]
			p.position.y = move_toward(p.position.y, clampf(by, -4.4, 4.4), delta * (7.0 if (k == 0) == (bx < 0.0) else 2.5))
	# The beanbag squashes when someone bounces off it.
	if _beanbag:
		_bag_squash = maxf(_bag_squash - delta * 3.0, 0.0)
		var sq := sin(_bag_squash * PI) * 0.25
		_beanbag.scale = Vector3(1.0 + sq * 0.3, 1.0 - sq, 1.0 + sq * 0.3)
	# The landlord's door creaks open, "Hmmm?", and shut again.
	_hmm_cool = maxf(_hmm_cool - delta, 0.0)
	_hmm_left = maxf(_hmm_left - delta, 0.0)
	if _door:
		_door.rotation.y = move_toward(_door.rotation.y, 0.7 if _hmm_left > 0.0 else 0.0, delta * 3.0)
		_hmm.visible = _hmm_left > 0.0 and _hmm_left < 2.0
