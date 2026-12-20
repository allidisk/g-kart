extends Node3D
## Midnight Mansion scenery (see MansionTrack), all giant (the racers are
## toys), in Project Echo's Frutiger Aero look: glossy aqua and white, leaf
## green, glass and bubbles, an aurora outside. The halls (a floor, walls and
## a ceiling round every leg of the route, square cornered, with collision),
## the grand foyer (chandelier, the right-hand staircase, a glass-globe
## fountain), the upstairs gallery's exhibit cases and the library's shelves,
## the ballroom (the grand piano and its keys, party tables, floating
## bubbles), the east wing (portraits, its creaky doors and the vent), and the
## glass conservatory with its pool under the aurora.

const T := preload("res://tracks/mansion/mansion_track.gd")
const H := T.HALL
const CEIL := T.CEIL
const UP := T.UP_H
const WT := 1.5
const SLAB := 1.5
## Railings (foyer, ballroom, planters): this high.
const LOW := 3.5
const DOOR_H := 14.0
## The vent: this wide (x), this high, at x VENT_X.
const VENT_X := 288.0
const VENT_W := 8.0
const VENT_H := 7.0
## The high rooms' ceilings.
const TALL := 41.0
## Each leg: [left, right, left gaps, right gaps, ceiling, full walls' top].
## Sides "full", "low", "glass"; gaps [from, to, lintel height] metres along.
## Ceiling "hall" (CEIL over the floor), "flat" (TALL, level: stairs) or
## "none" (the room's own). Full walls' top: -1 = the ceiling, else a height.
const LEGS := [
	["low", "low", [], [], "none", -1.0],              # 0 foyer (start)
	["low", "low", [], [], "none", -1.0],              # 1 foyer, to the stairs
	["full", "full", [], [], "flat", TALL],            # 2 left grand staircase
	["full", "full", [], [], "hall", -1.0],            # 3 gallery
	["full", "full", [], [], "hall", -1.0],            # 4 library
	["full", "full", [], [], "hall", -1.0],            # 5 library
	["full", "full", [], [], "flat", TALL],            # 6 grand stairs down
	["full", "low", [], [], "none", TALL],             # 7 ballroom: piano keys
	["full", "low", [], [], "none", TALL],             # 8 ballroom: the robot
	["full", "full", [], [[36, 44, VENT_H]], "hall", -1.0],   # 9 east wing
	["full", "full", [], [], "hall", -1.0],            # 10
	["full", "full", [[20, 28, VENT_H]], [[20, 28, VENT_H]], "hall", -1.0],   # 11 (the vent crosses)
	["full", "full", [], [], "hall", -1.0],            # 12
	["full", "full", [[20, 28, VENT_H]], [], "hall", -1.0],   # 13 (the vent comes out)
	["glass", "low", [], [], "none", -1.0],            # 14 conservatory
	["glass", "low", [], [], "none", -1.0],            # 15 conservatory, into the foyer
	["low", "low", [], [], "none", -1.0],              # 16 foyer, round to the start
]
## Looks per zone: [floor, runner (or none: transparent), wall, low wall, ceiling].
const LOOKS := {
	"foyer": [Color("d6eaf0"), Color("3aa7cf"), Color("a9dcf0"), Color("ffffff"), Color("f4fbff")],
	"stairs": [Color("c7e7f0"), Color("2f9fc0"), Color("a9dcf0"), Color("ffffff"), Color("f4fbff")],
	"up": [Color("a9d8b4"), Color("3e8f5a"), Color("bfe6cf"), Color("ffffff"), Color("f4fbff")],
	"down": [Color("c7e7f0"), Color("2f9fc0"), Color("a9dcf0"), Color("ffffff"), Color("f4fbff")],
	"hall": [Color("d2ad72"), Color(0, 0, 0, 0), Color("c4e4f2"), Color("ffffff"), Color("f4fbff")],
	"wing": [Color("a87a4a"), Color("7a5aa8"), Color("bfe3dc"), Color("ffffff"), Color("f4fbff")],
	"glass": [Color("eaf6f1"), Color("7fd0c0"), Color("dff3ff"), Color("5aa860"), Color("f4fbff")],
}
const FOYER := Rect2(96, 130, 128, 110)
const BALL := Rect2(176, 36.5, 59.5, 56.5)
const POOL := Rect2(232, 192, 60, 16)
## The creaky doors in the east wing: [leg, metres along, side (-1 left, 1 right), phase].
const DOORS := [[9, 16.0, -1.0, 0.0], [10, 24.0, 1.0, 1.7], [11, 38.0, -1.0, 3.1], [12, 24.0, -1.0, 0.9], [13, 38.0, 1.0, 2.4]]
const DOOR_LEN := 9.0
const DOOR_CYCLE := 5.0
const AURORA_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
varying vec3 dir;
void vertex() {
	dir = normalize(VERTEX);
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float h = clamp(dir.y, 0.0, 1.0);
	vec3 sky = mix(vec3(0.04, 0.09, 0.2), vec3(0.01, 0.02, 0.08), h);
	float a = atan(dir.x, dir.z);
	float wave = sin(a * 3.0 + TIME * 0.12 + sin(a * 7.0 + TIME * 0.25) * 0.7) * 0.5 + 0.5;
	float curtain = smoothstep(0.05, 0.22, h) * (1.0 - smoothstep(0.3, 0.75, h + wave * 0.15));
	vec3 aur = mix(vec3(0.25, 1.0, 0.6), vec3(0.35, 0.55, 1.0), wave);
	sky += aur * curtain * (0.35 + 0.65 * wave);
	vec2 cell = floor(vec2(a * 60.0, h * 60.0));
	sky += vec3(step(0.995, hash(cell))) * smoothstep(0.2, 0.6, h);
	ALBEDO = sky;
}
"""

var track: T
var robot: Node3D
var _mats := {}
var _geo := {}           # group|colour -> [SurfaceTool, Color, group]
var _group := "Halls"
var _bodies := {}
var _keys: Array[Node3D] = []
var _key_dip: Array[float] = []
var _doors: Array = []   # [pivot Node3D, open yaw, closed yaw, phase, avoid Node3D, centre fn args]
var _bubbles: Array = [] # [Node3D, base Vector3, phase]
var _glass_mat: StandardMaterial3D
var _t := 0.0


func build(t: T) -> void:
	track = t
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glass_mat.albedo_color = Color(0.75, 1.0, 1.0, 0.05)
	_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_environment()
	for i in t.corners.size():
		_hall(i)
	_foyer()
	_upstairs()
	_ballroom()
	_piano()
	_wing()
	_conservatory()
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


func _ball(centre: Vector3, r: float, mat: Material) -> MeshInstance3D:
	return Toon.add(self, Toon.ball(r), mat, Transform3D(Basis(), centre))


## Collision only (a convex shape from these points) on `surface`.
func _collide(pts: Array, surface: String) -> void:
	if not _bodies.has(surface):
		var body := StaticBody3D.new()
		body.name = "Body_" + surface
		body.set_meta("surface", surface)
		add_child(body)
		_bodies[surface] = body
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = PackedVector3Array(pts)
	cs.shape = sh
	(_bodies[surface] as StaticBody3D).add_child(cs)


## A deformed box from 8 corners into the batch for colour `c` (in the
## current group), with convex collision on `surface` ("" = none).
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
		_collide(bot + top, surface)


func _slab(r: Rect2, y0: float, y1: float, c: Color, surface := "") -> void:
	var b := [Vector3(r.position.x, y0, r.position.y), Vector3(r.end.x, y0, r.position.y), Vector3(r.end.x, y0, r.end.y), Vector3(r.position.x, y0, r.end.y)]
	var t := [Vector3(r.position.x, y1, r.position.y), Vector3(r.end.x, y1, r.position.y), Vector3(r.end.x, y1, r.end.y), Vector3(r.position.x, y1, r.end.y)]
	_hexa(b, t, c, surface)


## Batches become meshes: "Ceiling…" ones are hidden in overhead shots;
## "Glass" ones are see-through.
func _commit() -> void:
	for key: String in _geo:
		var st: SurfaceTool = _geo[key][0]
		var c: Color = _geo[key][1]
		var group: String = _geo[key][2]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		if group == "Glass":
			mi.material_override = _glass_mat
			mi.name = "Glass"
		else:
			mi.material_override = _toon(c, 0.0)
			mi.name = group
		add_child(mi)


static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


# --- The halls -------------------------------------------------------------------------

func _hall(i: int) -> void:
	var n := track.corners.size()
	var j := (i + 1) % n
	var zone := track.corner_zones[i]
	var look: Array = LOOKS[zone]
	var ha := track.heights[i]
	var hb := track.heights[j]
	var leg_len := track.corners[i].distance_to(track.corners[j])
	var spec: Array = LEGS[i]
	_group = "Halls"
	# Floor, out under the walls.
	var ow := H + WT
	var fl := [_v(track.mitre(i, -ow), ha - SLAB), _v(track.mitre(i, ow), ha - SLAB), _v(track.mitre(j, ow), hb - SLAB), _v(track.mitre(j, -ow), hb - SLAB)]
	var ft := [_v(track.mitre(i, -ow), ha), _v(track.mitre(i, ow), ha), _v(track.mitre(j, ow), hb), _v(track.mitre(j, -ow), hb)]
	_hexa(fl, ft, look[0], "road")
	# Runner (or stair treads).
	var runner: Color = look[1]
	if runner.a > 0.0:
		var tread := zone in ["stairs", "down"]
		var half := H if tread else 7.0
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
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var kind: String = spec[side]
		var top := LOW if kind == "low" else CEIL
		var top_abs: float = spec[5] if kind == "full" else -1.0
		var gaps: Array = spec[2 + side]
		var spans: Array = []
		var at := 0.0
		for g: Array in gaps:
			spans.append([at, float(g[0])])
			at = float(g[1])
			_wall_piece(i, s, float(g[0]) / leg_len, float(g[1]) / leg_len, ha, hb, float(g[2]), true, top, top_abs, look[2])
		spans.append([at, leg_len])
		var c: Color = look[3] if kind == "low" else look[2]
		if kind == "glass":
			_group = "Glass"
		for sp: Array in spans:
			var t0 := float(sp[0]) / leg_len
			var t1 := float(sp[1]) / leg_len
			if t1 - t0 < 0.001:
				continue
			_wall_piece(i, s, t0, t1, ha, hb, bottom, false, top, top_abs, c, "wall", kind != "glass")
	# Ceiling.
	var cmode: String = spec[4]
	if cmode != "none":
		var cw := H + WT
		var ya := ha + CEIL
		var yb := hb + CEIL
		if cmode == "flat":
			ya = TALL
			yb = TALL
		var cb := [_v(track.mitre(i, -cw), ya), _v(track.mitre(i, cw), ya), _v(track.mitre(j, cw), yb), _v(track.mitre(j, -cw), yb)]
		var ct := [_v(track.mitre(i, -cw), ya + 1.0), _v(track.mitre(i, cw), ya + 1.0), _v(track.mitre(j, cw), yb + 1.0), _v(track.mitre(j, -cw), yb + 1.0)]
		_group = "Ceiling"
		_hexa(cb, ct, look[4])
		_group = "Halls"
		var lamps := int(leg_len / 26.0)
		for q in lamps:
			var t := (q + 0.5) / lamps
			var p := track.corners[i].lerp(track.corners[j], t)
			var y := (lerpf(ha, hb, t) + CEIL if cmode == "hall" else TALL) - 0.3
			Toon.add(self, Toon.box(Vector3(5.0, 0.4, 5.0)), _glow(Color(0.92, 0.98, 1.0), 1.3), Transform3D(Basis(), Vector3(p.x, y, p.y)))
	_group = "Halls"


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
## floor if `rel`, else a height) up to `y1` over the floor (or `y_abs`).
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
		_hexa([_v(k0, h0), _v(k1, h1), _v(a1, h1), _v(a0, h0)], [_v(k0, h0 + tall), _v(k1, h1 + tall), _v(a1, h1 + tall), _v(a0, h0 + tall)], c.darkened(0.35))


# --- The foyer -------------------------------------------------------------------------

func _foyer() -> void:
	var f := FOYER
	# Marble floor in aqua and white squares.
	_slab(f, -SLAB, -0.1, Color("eef3f5"))
	for gx in int(f.size.x / 8.0):
		for gz in int(f.size.y / 8.0):
			if (gx + gz) % 2 == 0:
				_slab(Rect2(f.position.x + gx * 8.0, f.position.y + gz * 8.0, 8.0, 8.0), -0.1, -0.05, Color("a6dcea"))
	var wall := Color("a9dcf0")
	# Its walls, up to its high ceiling (the stairs leave through the north one).
	_slab(Rect2(f.position.x - WT, f.position.y - WT, 106.0 - (f.position.x - WT), WT), -SLAB, TALL, wall, "wall")
	_slab(Rect2(134.0, f.position.y - WT, f.end.x + WT - 134.0, WT), -SLAB, TALL, wall, "wall")
	_slab(Rect2(f.position.x - WT, f.position.y, WT, f.size.y + WT), -SLAB, TALL, wall, "wall")
	_slab(Rect2(f.end.x, f.position.y, WT, 80.0), -SLAB, TALL, wall, "wall")
	_slab(Rect2(f.end.x, 210.0, WT, f.end.y + WT - 210.0), CEIL, TALL, wall)
	_slab(Rect2(f.position.x, f.end.y, 147.5 - f.position.x, WT), -SLAB, TALL, wall, "wall")
	# (Over the stairs' way out, and over the glass front wall: up to the ceiling.)
	_slab(Rect2(106.0, f.position.y - WT, 28.0, WT), CEIL + 1.0, TALL, wall)
	_group = "Glass"
	_slab(Rect2(147.5, 236.5, f.end.x - 147.5, WT), CEIL, TALL, Color.WHITE)
	_group = "Ceiling"
	_slab(Rect2(f.position.x - WT, f.position.y - WT, f.size.x + WT * 2, f.size.y + WT * 2), TALL, TALL + 1.5, Color("f4fbff"))
	_group = "Halls"
	# The right-hand grand staircase (the twin of the one we take), up to a
	# balcony along the north wall.
	var steps := 12
	for k in steps:
		var z0 := 205.0 - (k + 1) * 5.4
		_slab(Rect2(188, z0, 22, 5.4), -0.1, (k + 1) * (UP / steps), Color("c7e7f0"))
		_slab(Rect2(193, z0, 12, 5.4), (k + 1) * (UP / steps), (k + 1) * (UP / steps) + 0.06, Color("2f9fc0"))
	_slab(Rect2(174, 130, 50, 10), UP - 1.5, UP, Color("c7e7f0"))
	_slab(Rect2(174, 139, 14, 0.8), UP, UP + 3.0, Color("ffffff"))
	for x in [187.5, 210.0]:
		var rail := Toon.add(self, Toon.box(Vector3(0.8, 0.8, 68.0)), _toon(Color("ffffff")),
			Transform3D(Basis(Vector3.RIGHT, atan(UP / 64.8)), Vector3(x, UP * 0.5 + 3.0, 172.0)))
		rail.name = "Banister"
	# The chandelier, hanging over the middle.
	_chandelier(Vector3(196, 30, 176), 9.0)
	# A glass-globe fountain in the west half.
	var fc := Vector3(121, 0, 204)
	_cylinder(fc, 11.0, 2.2, _toon(Color("ffffff")))
	_cylinder(fc + Vector3.UP * 1.6, 10.0, 0.4, _glow(Color(0.45, 0.85, 1.0), 1.0))
	_cylinder(fc, 1.8, 8.0, _toon(Color("dff3ff")))
	var globe := _ball(fc + Vector3.UP * 12.0, 4.5, _glass_mat)
	globe.name = "Globe"
	_ball(fc + Vector3.UP * 12.0, 2.0, _glow(Color(0.5, 1.0, 0.8), 1.2))
	for k in 6:
		var b := _ball(fc + Vector3(randf_range(-6, 6), 3.0, randf_range(-6, 6)), randf_range(0.5, 1.1), _glass_mat)
		_bubbles.append([b, b.position, randf() * 6.0])
	# Leafy plants in the corners, and portraits.
	for p: Vector2 in [Vector2(102, 236), Vector2(102, 172), Vector2(218, 206), Vector2(140, 236)]:
		_plant(_v(p, 0.0), 3.0)
	for p: Array in [[Vector3(96.2, 14, 150), PI * 0.5], [Vector3(96.2, 14, 190), PI * 0.5], [Vector3(160, 22, 130.2), 0.0]]:
		_frame(p[0], p[1])


func _chandelier(at: Vector3, r: float) -> void:
	var gold := _toon(Color("e0b84a"))
	_box(at + Vector3.UP * 6.0, Vector3(0.4, 12.0, 0.4), gold)
	var ring := Toon.add(self, Toon.tube(r, r, 0.6, 24), gold, Transform3D(Basis(), at))
	ring.name = "Chandelier"
	for k in 10:
		var a := k * TAU / 10.0
		var p := at + Vector3(cos(a) * r, -1.2, sin(a) * r)
		_ball(p, 0.7, _glow(Color(1.0, 0.95, 0.8), 1.6))
		_ball(p + Vector3.DOWN * 1.6, 0.4, _glass_mat)
	_ball(at + Vector3.DOWN * 2.0, 1.6, _glow(Color(0.85, 1.0, 1.0), 1.3))


func _plant(at: Vector3, s: float) -> void:
	_cylinder(at, 1.4 * s * 0.5, 1.8 * s * 0.5, _toon(Color("ffffff")))
	_ball(at + Vector3.UP * 2.0 * s, 1.3 * s, _toon(Color("4fae55")))
	_ball(at + Vector3(0.8, 2.8, 0.4) * s, 0.9 * s, _toon(Color("6cc86a")))


## A portrait on a wall (facing along yaw).
func _frame(at: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	Toon.add(self, Toon.box(Vector3(9.0, 11.0, 0.4)), _toon(Color("e0b84a")), Transform3D(b, at))
	Toon.add(self, Toon.box(Vector3(7.4, 9.4, 0.5)), _toon(Color("7ec8e8"), 0.0), Transform3D(b, at))
	Toon.add(self, Toon.box(Vector3(7.4, 3.0, 0.55)), _toon(Color("5aa860"), 0.0), Transform3D(b, at + Vector3.DOWN * 3.2))


# --- Upstairs: the gallery and the library ----------------------------------------------

func _upstairs() -> void:
	# The gallery: glass cases on both walls with the exhibits (Echo's heist
	# is coming here next).
	var exhibits := [Color("e0b84a"), Color("7ec8e8"), Color("d85a8a"), Color("5aa860"), Color("ffffff")]
	var k := 0
	for x in range(108, 40, -14):
		for s: float in [-1.0, 1.0]:
			var z := 96.0 + s * (H - 1.2)
			var at := Vector3(x, UP + 5.5, z)
			_box(at + Vector3.DOWN * 2.2, Vector3(4.0, 0.6, 2.2), _toon(Color("ffffff")))
			var case := _box(at, Vector3(4.0, 4.0, 2.2), _glass_mat)
			case.name = "Case"
			var c: Color = exhibits[k % exhibits.size()]
			if k % 2 == 0:
				_ball(at, 1.1, _toon(c))
			else:
				_box(at, Vector3(1.0, 2.6, 1.0), _toon(c))
			Toon.add(self, Toon.box(Vector3(2.0, 0.3, 0.3)), _glow(Color(1.0, 0.97, 0.85), 1.4), Transform3D(Basis(), at + Vector3(0, 3.0, 0)))
			k += 1
	# Spilled marbles.
	var marble := [Color("ffffff"), Color("e74c3c"), Color("3a8ee8"), Color("f1c40f"), Color("2ecc71")]
	for s: Vector3 in T.SLIPS:
		if s.y < 1.0:
			continue
		for m in 14:
			var a := randf() * TAU
			var r := sqrt(randf()) * T.SLIP_R
			_ball(s + Vector3(cos(a) * r, 0.45, sin(a) * r), 0.45, _toon(marble[m % marble.size()], 1.5))
	# The library: shelves of books on the walls of both legs.
	var books := [Color("b8584a"), Color("3f6fa8"), Color("5aa860"), Color("e0b84a"), Color("7a4a8a"), Color("2f9fc0")]
	for leg in [4, 5]:
		var a := track.corners[leg]
		var b := track.corners[leg + 1]
		var d := (b - a).normalized()
		var r := T._right(d)
		var len := a.distance_to(b)
		for s: float in [-1.0, 1.0]:
			var x := H + 7.0
			while x < len - H - 6.0:
				var p := a + d * x + r * s * (H - 0.4)
				var yaw := atan2(d.x, d.y)
				Toon.add(self, Toon.box(Vector3(0.8, 16.0, 10.0)), _toon(Color("8b5a33")), Transform3D(Basis(Vector3.UP, yaw), _v(p, UP + 8.0)))
				for row in 4:
					for col in 6:
						var q := p + d * (-4.0 + col * 1.6) - r * s * 0.5
						var h := 2.4 + float((col * 7 + row * 3) % 4) * 0.25
						Toon.add(self, Toon.box(Vector3(0.6, h, 1.3)), _toon(books[(col + row * 2 + leg) % books.size()], 1.0),
							Transform3D(Basis(Vector3.UP, yaw), _v(q, UP + 2.5 + row * 3.6 + h * 0.5)))
				x += 12.0
	# A rolling ladder against the library shelves, and reading lamps.
	var lad := Vector3(32 - (H - 1.4), UP, 52)
	for dz: float in [-1.6, 1.6]:
		Toon.add(self, Toon.box(Vector3(0.4, 17.0, 0.4)), _toon(Color("c8945a")), Transform3D(Basis(Vector3.BACK, -0.12), lad + Vector3(0.9, 8.5, dz)))
	for k2 in 7:
		_box(lad + Vector3(1.0 - k2 * 0.25, 1.5 + k2 * 2.2, 0), Vector3(0.3, 0.3, 3.6), _toon(Color("c8945a")))
	for p: Vector3 in [Vector3(32 + H - 1.0, UP + 10, 70), Vector3(70, UP + 10, 24 + H - 1.0)]:
		_ball(p, 1.0, _glow(Color(1.0, 0.92, 0.7), 1.5))


# --- The ballroom ----------------------------------------------------------------------

func _ballroom() -> void:
	var r := BALL
	_slab(r, -SLAB, -0.1, Color("c8945a"))
	for k in int(r.size.x / 6.0):
		_slab(Rect2(r.position.x + k * 6.0, r.position.y, 3.0, r.size.y), -0.1, -0.05, Color("b07c48"))
	var wall := Color("c4e4f2")
	_slab(Rect2(r.position.x - WT, r.position.y, WT, r.size.y + WT), -SLAB, TALL, wall, "wall")
	_slab(Rect2(r.position.x - WT, r.end.y, 262.0 - r.position.x, WT), -SLAB, TALL, wall, "wall")
	_group = "Ceiling"
	_slab(Rect2(r.position.x - WT, 10.0, 262.0 - r.position.x, r.end.y + WT - 10.0), TALL, TALL + 1.5, Color("f4fbff"))
	_group = "Halls"
	_chandelier(Vector3(206, 30, 62), 8.0)
	# Party tables (cake and lemonade) and glossy bubbles drifting up.
	for p: Vector2 in [Vector2(222, 82), Vector2(190, 84), Vector2(224, 50)]:
		_cylinder(_v(p, 0.0), 4.2, 5.0, _toon(Color("ffffff")))
		_cylinder(_v(p, 5.0), 1.8, 1.4, _toon(Color("f4b6c8")))
		_ball(_v(p, 6.7), 0.5, _toon(Color("e74c3c")))
		_cylinder(_v(p + Vector2(2.6, 1.0), 5.0), 0.6, 1.6, _toon(Color("fff27a")))
	for k in 9:
		var b := _ball(Vector3(randf_range(182, 232), randf_range(8, 30), randf_range(42, 90)), randf_range(1.2, 2.4), _glass_mat)
		_bubbles.append([b, b.position, randf() * 6.0])


## The grand piano, and its keys laid down the ballroom's north leg as a
## ramp (each one plays its note; see MansionTrack).
func _piano() -> void:
	var x0 := T.KEY_X0
	var w := T.KEY_W
	var n := T.NOTES.size()
	var x1 := x0 + w * n
	var z0 := 24.0 - H
	var z1 := 24.0 + H
	var slope := T.KEY_TOP / (x1 - x0)
	# The black case under the keys, and the ramp you drive on.
	_hexa([Vector3(x0, -0.05, z0), Vector3(x1, -0.05, z0), Vector3(x1, -0.05, z1), Vector3(x0, -0.05, z1)],
		[Vector3(x0, 0.0, z0), Vector3(x1, T.KEY_TOP, z0), Vector3(x1, T.KEY_TOP, z1), Vector3(x0, 0.0, z1)], Color("16161c"))
	_collide([Vector3(x0, -0.05, z0), Vector3(x1, -0.05, z0), Vector3(x1, -0.05, z1), Vector3(x0, -0.05, z1),
		Vector3(x0, 0.0, z0), Vector3(x1, T.KEY_TOP + 0.25, z0), Vector3(x1, T.KEY_TOP + 0.25, z1), Vector3(x0, 0.0, z1)], "road")
	var tilt := Basis(Vector3.BACK, atan(slope))
	for k in n:
		var cx := x0 + (k + 0.5) * w
		var key := Toon.add(self, Toon.box(Vector3(w - 0.18, 0.4, z1 - z0 - 0.6)), _toon(Color("fbfbf6"), 1.5),
			Transform3D(tilt, Vector3(cx, (cx - x0) * slope + 0.05, 24.0)))
		key.name = "Key"
		_keys.append(key)
		_key_dip.append(0.0)
	# The black keys, on the far half (flat: you drive over them).
	for k in [1, 2, 4, 5, 6]:
		var cx := x0 + float(k) * w
		Toon.add(self, Toon.box(Vector3(1.4, 0.3, 9.0)), _toon(Color("16161c"), 1.0),
			Transform3D(tilt, Vector3(cx, (cx - x0) * slope + 0.32, z0 + 5.0)))
	# The piano itself, in the ballroom beside its keys, lid up.
	var p := Vector3(196, 0, 50)
	var black := _toon(Color("16161c"))
	_box(p + Vector3(0, 5.5, 0), Vector3(14.0, 2.6, 8.0), black)
	_box(p + Vector3(4.0, 5.5, 5.0), Vector3(6.0, 2.6, 3.0), black)
	Toon.add(self, Toon.box(Vector3(14.0, 0.3, 8.0)), black, Transform3D(Basis(Vector3.RIGHT, -0.6), p + Vector3(0, 9.5, -2.0)))
	for l: Vector3 in [Vector3(-6, 0, -3), Vector3(6, 0, -3), Vector3(0, 0, 3)]:
		_cylinder(p + l, 0.6, 4.2, black)
	_box(p + Vector3(0, 7.2, -4.2), Vector3(5.0, 2.6, 0.3), _toon(Color("ffffff"), 1.0))


func press_key(k: int) -> void:
	if k >= 0 and k < _key_dip.size():
		_key_dip[k] = 0.25


# --- The east wing ----------------------------------------------------------------

func _wing() -> void:
	# The vent: straight down the middle of the S-bend, low and narrow.
	var x0 := VENT_X - VENT_W * 0.5
	var x1 := VENT_X + VENT_W * 0.5
	var za := 80.0 + H + WT
	var zb := 176.0 - H - WT
	_slab(Rect2(x0 - WT, za - 0.5, VENT_W + WT * 2, zb - za + 1.0), -SLAB, 0.0, Color("9aa6b0"), "road")
	for seg: Vector2 in [Vector2(za, 128.0 - H - WT), Vector2(128.0 + H + WT, zb)]:
		_slab(Rect2(x0 - WT, seg.x, WT, seg.y - seg.x), 0.0, VENT_H + 1.0, Color("b8c4cc"), "wall")
		_slab(Rect2(x1, seg.x, WT, seg.y - seg.x), 0.0, VENT_H + 1.0, Color("b8c4cc"), "wall")
		_slab(Rect2(x0 - WT, seg.x, VENT_W + WT * 2, seg.y - seg.x), VENT_H, VENT_H + 1.0, Color("b8c4cc"))
		var z := seg.x + 2.0
		while z < seg.y - 1.0:
			_slab(Rect2(x0, z, VENT_W, 0.4), VENT_H - 0.6, VENT_H, Color("e0e8ec"))
			z += 4.0
	_group = "Halls"
	# Portraits down the wing's walls.
	for leg in range(9, 14):
		var a := track.corners[leg]
		var e := track.corners[leg + 1]
		var d := (e - a).normalized()
		var r := T._right(d)
		var len := a.distance_to(e)
		for s: float in [-1.0, 1.0]:
			var x := H + 8.0
			while x < len - H - 6.0:
				_frame(_v(a + d * x + r * s * (H - 0.25), 10.0), atan2(-r.x * s, -r.y * s))
				x += 18.0
	# The creaky doors.
	for d: Array in DOORS:
		var i: int = d[0]
		var leg_len := track.corners[i].distance_to(track.corners[(i + 1) % track.corners.size()])
		var t: float = float(d[1]) / leg_len
		var s: float = d[2]
		var hinge := _side(i, s * (H - 0.5), t)
		var dir := (track.corners[(i + 1) % track.corners.size()] - track.corners[i]).normalized()
		var inward := -T._right(dir) * s
		var pivot := Node3D.new()
		pivot.name = "Door"
		pivot.position = _v(hinge, 0.0)
		add_child(pivot)
		var panel := Toon.add(pivot, Toon.box(Vector3(0.8, 14.0, DOOR_LEN)), _toon(Color("9a6a3a")), Transform3D(Basis(), Vector3(0, 7.0, -DOOR_LEN * 0.5)))
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.8, 14.0, DOOR_LEN)
		_solid(panel, sh, "wall")
		Toon.add(pivot, Toon.box(Vector3(0.9, 0.5, 1.2)), _glow(Color(0.9, 0.8, 0.4), 0.8), Transform3D(Basis(), Vector3(0, 6.0, -DOOR_LEN + 1.0)))
		# (Yaw that points the panel's -z along a direction.)
		var closed := atan2(-inward.x, -inward.y)
		var open := atan2(dir.x, dir.y)
		var avoid := Node3D.new()
		avoid.set_meta("half", Vector2(DOOR_LEN * 0.5 + 1.0, 1.2))
		avoid.set_meta("vel", Vector3.ZERO)
		add_child(avoid)
		avoid.position = _v(hinge + inward * DOOR_LEN * 0.5, 0.5)
		_doors.append([pivot, open, closed, float(d[3]), avoid])


# --- The conservatory ------------------------------------------------------------------

func _conservatory() -> void:
	# The glass roof over the conservatory legs, under the aurora.
	_group = "Glass"
	_slab(Rect2(222.5, 186.5, 326.0 - 222.5, 238.0 - 186.5), CEIL, CEIL + 0.4, Color.WHITE)
	_group = "Halls"
	for x in range(228, 326, 12):
		_slab(Rect2(x, 186.5, 0.6, 51.5), CEIL - 0.6, CEIL, Color("ffffff"))
	# Its floor and the pool, with bubbles rising out of it.
	_slab(Rect2(222.5, 188.5, 312.0 - H - 222.5, 224.0 - H - 188.5), -SLAB, -0.1, Color("eaf6f1"))
	_slab(POOL.grow(1.0), -0.1, 0.6, Color("ffffff"))
	_slab(POOL, 0.6, 0.65, Color("63c6e6"))
	for k in 8:
		var b := _ball(Vector3(randf_range(POOL.position.x, POOL.end.x), randf_range(2, 14), randf_range(POOL.position.y, POOL.end.y)), randf_range(0.8, 1.8), _glass_mat)
		_bubbles.append([b, b.position, randf() * 6.0])
	for p: Vector2 in [Vector2(228, 192), Vector2(296, 192), Vector2(228, 208), Vector2(296, 208), Vector2(262, 191)]:
		_plant(_v(p, 0.0), 2.6)
	# Puddles on the floor (Echo's mop spills).
	for s: Vector3 in T.SLIPS:
		if s.y > 1.0:
			continue
		_cylinder(s + Vector3.DOWN * 0.02, T.SLIP_R, 0.1, _glow(Color(0.7, 0.92, 1.0), 0.9), "", 18)


# --- Light and sky ---------------------------------------------------------------------

func _environment() -> void:
	# The aurora, all round outside (seen through the glass).
	var sky := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 230.0
	sm.height = 460.0
	sm.flip_faces = true
	sky.mesh = sm
	var sh := Shader.new()
	sh.code = AURORA_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	sky.material_override = mat
	sky.position = Vector3(180, 0, 125)
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.name = "Aurora"
	add_child(sky)
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color("081028")
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.86, 0.93, 1.0)
			env.ambient_light_energy = 0.55
			env.glow_enabled = true
			env.glow_intensity = 0.25
			env.glow_hdr_threshold = 1.1
		elif n is DirectionalLight3D:
			var sun := n as DirectionalLight3D
			sun.shadow_enabled = false
			sun.light_color = Color(0.9, 0.95, 1.0)
			sun.light_energy = 0.5
			sun.rotation_degrees = Vector3(-62, 30, 0)


func _lights() -> void:
	for c: Array in [[Vector3(160, 22, 180), Color(1.0, 0.95, 0.85)], [Vector3(196, 25, 176), Color(1.0, 0.92, 0.75)],
			[Vector3(76, 36, 96), Color(0.95, 1.0, 0.95)], [Vector3(32, 36, 50), Color(1.0, 0.9, 0.75)], [Vector3(72, 36, 24), Color(1.0, 0.9, 0.75)],
			[Vector3(206, 22, 50), Color(1.0, 0.92, 0.78)], [Vector3(240, 15, 40), Color(1.0, 0.92, 0.78)],
			[Vector3(270, 14, 210), Color(0.6, 0.95, 0.85)], [Vector3(312, 14, 205), Color(0.6, 0.95, 0.85)]]:
		var l := OmniLight3D.new()
		l.position = c[0]
		l.light_color = c[1]
		l.light_energy = 1.1
		l.omni_range = 60.0
		l.omni_attenuation = 0.8
		add_child(l)
	# The robot is set here too (the track moves it).
	robot = Node3D.new()
	robot.name = "Robot"
	robot.position = Vector3(248, 0, 52)
	robot.set_meta("half", Vector2(T.ROBOT_R + 0.5, T.ROBOT_R + 0.5))
	robot.set_meta("vel", Vector3.ZERO)
	robot.add_to_group("cpu_avoid")
	add_child(robot)
	Toon.add(robot, Toon.tube(T.ROBOT_R, T.ROBOT_R, 0.9, 24), _toon(Color("ffffff")), Transform3D(Basis(), Vector3.UP * 0.6))
	Toon.add(robot, Toon.tube(T.ROBOT_R * 0.9, T.ROBOT_R * 0.9, 0.2, 24), _toon(Color("2f80ed")), Transform3D(Basis(), Vector3.UP * 1.15))
	Toon.add(robot, Toon.box(Vector3(1.2, 0.3, 0.4)), _glow(Color(0.4, 1.0, 0.8), 1.4), Transform3D(Basis(), Vector3(0, 1.0, -T.ROBOT_R * 0.85)))
	var brush := Toon.add(robot, Toon.box(Vector3(2.2, 0.15, 0.3)), _toon(Color("5aa860")), Transform3D(Basis(), Vector3(T.ROBOT_R * 0.6, 0.2, -T.ROBOT_R * 0.6)))
	brush.name = "Brush"


# --- Every frame -----------------------------------------------------------------------

func tick(delta: float, karts: Array) -> void:
	_t += delta
	# Piano keys bob back up.
	for k in _keys.size():
		_key_dip[k] = maxf(_key_dip[k] - delta, 0.0)
		var key := _keys[k]
		var cx := T.KEY_X0 + (k + 0.5) * T.KEY_W
		key.position.y = (cx - T.KEY_X0) * T.KEY_TOP / (T.KEY_W * T.NOTES.size()) + 0.05 - (0.25 if _key_dip[k] > 0.0 else 0.0)
	# Doors swing: open (flat to the wall), then creak shut across half the
	# hall, then open again.
	for d: Array in _doors:
		var c := fposmod(_t + float(d[3]), DOOR_CYCLE) / DOOR_CYCLE
		var shut := smoothstep(0.35, 0.5, c) * (1.0 - smoothstep(0.8, 0.95, c))
		var pivot := d[0] as Node3D
		pivot.rotation.y = lerp_angle(float(d[1]), float(d[2]), shut)
		var avoid := d[4] as Node3D
		if shut > 0.4 and not avoid.is_in_group("cpu_avoid"):
			avoid.add_to_group("cpu_avoid")
		elif shut <= 0.4 and avoid.is_in_group("cpu_avoid"):
			avoid.remove_from_group("cpu_avoid")
	# Bubbles drift.
	for b: Array in _bubbles:
		var n := b[0] as Node3D
		var base: Vector3 = b[1]
		n.position = base + Vector3(sin(_t * 0.7 + float(b[2])) * 0.8, sin(_t * 0.5 + float(b[2])) * 1.5, cos(_t * 0.6 + float(b[2])) * 0.8)
	if robot:
		var brush := robot.get_node_or_null("Brush")
		if brush:
			(brush as Node3D).rotation.y = _t * 9.0
