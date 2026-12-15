class_name GalaxyScenery
extends Node3D
## Galaxy Cruise's look: the cruise liner (a white hull with window strips,
## funnels and engines; inside, square-cornered halls, the promenade under a
## glass roof and the glass pool dome), the glass star bridge and the steel
## spar and corkscrew (railed), the moon, the sails, and space all round.
## Also says where a kart can go indoors (open_at), for the CPUs' road
## measurements.

const DECK := preload("res://tracks/galaxy/galaxy_deck.gdshader")
const WALL := preload("res://tracks/galaxy/galaxy_wall.gdshader")
const SKY := preload("res://tracks/galaxy/galaxy_sky.gdshader")
## The liner's signs: Kenney Future (CC0, kenney.nl), a space-age face for
## this stage instead of the logo font (the user's call).
const SIGN_FONT := preload("res://fonts/kenney_future/KenneyFuture.ttf")
const WALL_H := 9.0
const HULL_TOP := 9.0
const HULL_BOTTOM := -7.0
const HALL_HALF := 10.0
const MOON_C := Vector2(660, 112)
const MOON_R := 128.0
## The promenade (map rect), the kiosk on it, the pool dome (map centre,
## radius), the pool.
const MALL := Rect2(410, 355, 240, 145)
const KIOSK := Rect2(490, 420, 60, 26)
const DOME_C := Vector2(720, 425)
const DOME_R := 92.0
const POOL_R := 30.0
## The halls (map polylines): from the stern door through the cargo bay and
## the hangar into the promenade; and from the dome out to the bow window.
const STERN_HALL := [[100, 300], [100, 400], [160, 400], [160, 470], [300, 470], [300, 400], [370, 400], [370, 470], [425, 470]]
const BOW_HALL := [[770, 468], [830, 468], [870, 458], [905, 450], [945, 414]]
## Craters on the moon: [map x, map y, radius (map units), depth (m)]. The
## big one is the crater cut's.
const CRATERS := [[661, 106, 22, 2.6], [600, 40, 14, 1.5], [722, 38, 12, 1.4], [745, 92, 9, 1.0],
	[578, 122, 12, 1.4], [700, 186, 10, 1.1], [560, 80, 9, 1.0], [640, 200, 13, 1.5], [770, 120, 7, 0.8]]
const CUT_A := Vector2(704, 100)
const CUT_B := Vector2(621, 112)
const CUT_HALF := 4.5

var track: GalaxyTrack
var hull: PackedVector2Array = []
var regions: Array = []   # [kind, data]: "poly" PackedVector2Array, "rect" Rect2, "circle" Vector3(x, z, r) (metres)
var solids: Array = []    # same shapes, metres
var craters: Array = []   # [Vector2 centre (m), radius (m), depth]
var _mats := {}
var _rng := RandomNumberGenerator.new()


func build(t: GalaxyTrack) -> void:
	track = t
	_rng.seed = 2026
	_layout()
	_environment()
	_deck()
	_walls()
	_roof()
	_hull_skin()
	_doors()
	_pool()
	_promenade()
	_dome_garden()
	_hangar()
	_cargo()
	_rails_and_girders()
	_moon()
	_spar()
	_engine_core()
	_backdrop()


# --- Layout ---------------------------------------------------------------------------------

static func mp(x: float, y: float) -> Vector2:
	return GalaxyTrack.m(x, y)


func _layout() -> void:
	hull = _hull_outline()
	regions.append(["poly", _hall_poly(STERN_HALL)])
	regions.append(["poly", _hall_poly(BOW_HALL)])
	var a := mp(MALL.position.x, MALL.position.y)
	var b := mp(MALL.end.x, MALL.end.y)
	regions.append(["rect", Rect2(a, b - a)])
	var dc := mp(DOME_C.x, DOME_C.y)
	regions.append(["circle", Vector3(dc.x, dc.y, DOME_R * GalaxyTrack.U)])
	var ka := mp(KIOSK.position.x, KIOSK.position.y)
	var kb := mp(KIOSK.end.x, KIOSK.end.y)
	solids.append(["rect", Rect2(ka, kb - ka)])
	solids.append(["circle", Vector3(dc.x, dc.y, POOL_R * GalaxyTrack.U + 0.6)])
	# Moon craters away from the road (the big one has the crater cut).
	for c: Array in CRATERS:
		var cc := mp(float(c[0]), float(c[1]))
		var r := float(c[2]) * GalaxyTrack.U
		if c != CRATERS[0] and _near_road(cc, r + track.road_width * 0.5 + 4.0):
			continue
		craters.append([cc, r, float(c[3])])


func _near_road(p: Vector2, d: float) -> bool:
	for q in track.points:
		if Vector2(q.x, q.z).distance_to(p) < d:
			return true
	return false


## The hull outline (metres), sampled from the map's curves.
func _hull_outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	var segs := [[Vector2(70, 322), Vector2(465, 322), Vector2(860, 322)],
		[Vector2(860, 322), Vector2(915, 345), Vector2(930, 425)],
		[Vector2(930, 425), Vector2(915, 505), Vector2(860, 528)],
		[Vector2(860, 528), Vector2(465, 528), Vector2(70, 528)],
		[Vector2(70, 528), Vector2(52, 425), Vector2(70, 322)]]
	for s: Array in segs:
		var a: Vector2 = s[0]
		var c: Vector2 = s[1]
		var b: Vector2 = s[2]
		var n := 40 if a.distance_to(b) > 300.0 else 14
		for k in n:
			var t := float(k) / n
			var q := a.lerp(c, t).lerp(c.lerp(b, t), t)
			out.append(mp(q.x, q.y))
	return out


## A hall round a map polyline: its two sides mitred at every corner (so the
## corners stay square), as one closed outline (metres).
func _hall_poly(line: Array) -> PackedVector2Array:
	var l := _hall_side(line, -HALL_HALF)
	var r := _hall_side(line, HALL_HALF)
	r.reverse()
	l.append_array(r)
	return l


func _hall_side(line: Array, lat: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p: Array in line:
		pts.append(mp(float(p[0]), float(p[1])))
	var out := PackedVector2Array()
	var n := pts.size()
	for k in n:
		var d_in := (pts[k] - pts[maxi(k - 1, 0)]).normalized() if k > 0 else (pts[1] - pts[0]).normalized()
		var d_out := (pts[mini(k + 1, n - 1)] - pts[k]).normalized() if k < n - 1 else d_in
		var r_in := Vector2(-d_in.y, d_in.x)
		var r_out := Vector2(-d_out.y, d_out.x)
		var mitre := (r_in + r_out) / (1.0 + r_in.dot(r_out))
		out.append(pts[k] + mitre * lat)
	return out


static func _in_shape(s: Array, p: Vector2, grow := 0.0) -> bool:
	match str(s[0]):
		"poly":
			if grow == 0.0:
				return Geometry2D.is_point_in_polygon(p, s[1])
			return Geometry2D.is_point_in_polygon(p, s[1]) or _poly_dist(s[1], p) < grow
		"rect":
			return (s[1] as Rect2).grow(grow).has_point(p)
		"circle":
			var c: Vector3 = s[1]
			return Vector2(c.x, c.y).distance_to(p) < c.z + grow
	return false


static func _poly_dist(poly: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	for k in poly.size():
		var q := Geometry2D.get_closest_point_to_segment(p, poly[k], poly[(k + 1) % poly.size()])
		best = minf(best, q.distance_to(p))
	return best


## Can a kart be at track-local (x, z), aboard the ship?
func open_at(p: Vector2) -> bool:
	if not Geometry2D.is_point_in_polygon(p, hull):
		return true   # (outdoors: the rails are the road's edge)
	var inside := false
	for s: Array in regions:
		if _in_shape(s, p):
			inside = true
			break
	if not inside:
		return false
	for s: Array in solids:
		if _in_shape(s, p, 0.6):
			return false
	return true


# --- Ship: deck, walls, roof, hull ------------------------------------------------------------

func _deck() -> void:
	var mesh := _flat_poly(hull, -0.06, true)
	var mat := ShaderMaterial.new()
	mat.shader = DECK
	var a := mp(MALL.position.x, MALL.position.y)
	var b := mp(MALL.end.x, MALL.end.y)
	mat.set_shader_parameter("mall", Vector4(a.x, a.y, b.x, b.y))
	var dc := mp(DOME_C.x, DOME_C.y)
	mat.set_shader_parameter("dome", Vector3(dc.x, dc.y, DOME_R * GalaxyTrack.U))
	var mi := Toon.add(self, mesh, mat, Transform3D.IDENTITY, "Deck")
	_trimesh(mi, mesh, "offroad")   # off the road is slow, like grass


## Flat polygon mesh at height y (facing up, or down).
func _flat_poly(poly: PackedVector2Array, y: float, up: bool) -> ArrayMesh:
	var idx := Geometry2D.triangulate_polygon(poly)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := Vector3.UP if up else Vector3.DOWN
	for k in range(0, idx.size(), 3):
		var tri := [poly[idx[k]], poly[idx[k + 1]], poly[idx[k + 2]]]
		# Wind so the face points the right way (Godot: clockwise from the front).
		var t0: Vector2 = tri[0]
		var t1: Vector2 = tri[1]
		var t2: Vector2 = tri[2]
		var cross := (t1 - t0).cross(t2 - t0)
		var flip: bool = (cross > 0.0) != up
		var order := [0, 2, 1] if flip else [0, 1, 2]
		for o: int in order:
			var v: Vector2 = tri[o]
			st.set_normal(n)
			st.set_uv(v)
			st.add_vertex(Vector3(v.x, y, v.y))
	return st.commit()


## Every region's outline becomes wall, except where it runs inside another
## region (the openings between the halls and the rooms) or out of the hull
## (the doors). The kiosk and the pool's rim are always walls.
func _walls() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in regions.size():
		var s: Array = regions[ri]
		for run: PackedVector2Array in _outline_runs(s, ri):
			_wall_strip(st, run, 0.0, WALL_H)
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = WALL
	var mi := Toon.add(self, mesh, mat, Transform3D.IDENTITY, "Walls")
	_trimesh(mi, mesh, "wall")


## Pieces of a region's outline that stand as wall.
func _outline_runs(s: Array, self_i: int) -> Array:
	var outline := _outline(s)
	var keep := PackedByteArray()
	keep.resize(outline.size())
	for k in outline.size():
		var p := outline[k]
		var ok := Geometry2D.is_point_in_polygon(p, hull) or _poly_dist(hull, p) < 0.3
		if ok:
			for j in regions.size():
				if j != self_i and _in_shape(regions[j], p, -0.05 if str(regions[j][0]) != "poly" else 0.0):
					if str(regions[j][0]) == "poly" and _poly_dist(regions[j][1], p) < 0.05:
						continue
					ok = false
					break
		keep[k] = 1 if ok else 0
	var runs: Array = []
	var cur := PackedVector2Array()
	var n := outline.size()
	# Start somewhere that isn't kept, so a closed run isn't split in two.
	var start := 0
	for k in n:
		if keep[k] == 0:
			start = k
			break
	for j in n + 1:
		var k := (start + j) % n
		if keep[k] == 1 and j < n:
			cur.append(outline[k])
		else:
			if cur.size() >= 2:
				runs.append(cur)
			cur = PackedVector2Array()
	if keep.count(0) == 0:
		var all := outline.duplicate()
		all.append(outline[0])
		return [all]
	return runs


## A region's outline sampled every ~0.5 m (corners kept exactly).
func _outline(s: Array) -> PackedVector2Array:
	var corners := PackedVector2Array()
	match str(s[0]):
		"poly":
			corners = s[1]
		"rect":
			var r: Rect2 = s[1]
			corners = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		"circle":
			var c: Vector3 = s[1]
			var out := PackedVector2Array()
			var n := int(TAU * c.z / 0.5)
			for k in n:
				out.append(Vector2(c.x, c.y) + Vector2.from_angle(TAU * k / n) * c.z)
			return out
	var res := PackedVector2Array()
	for k in corners.size():
		var a := corners[k]
		var b := corners[(k + 1) % corners.size()]
		var n2 := maxi(int(a.distance_to(b) / 0.5), 1)
		for j in n2:
			res.append(a.lerp(b, float(j) / n2))
	return res


## A thin double-faced wall along a run of points.
func _wall_strip(st: SurfaceTool, run: PackedVector2Array, y0: float, y1: float) -> void:
	var along := 0.0
	for k in run.size() - 1:
		var a := run[k]
		var b := run[k + 1]
		var l := a.distance_to(b)
		if l < 0.01:
			continue
		var va := Vector3(a.x, y0, a.y)
		var vb := Vector3(b.x, y0, b.y)
		var up := Vector3.UP * (y1 - y0)
		var nrm := Vector3(b.y - a.y, 0, -(b.x - a.x)).normalized()
		for side in 2:
			var quad := [va, vb, vb + up, va + up] if side == 0 else [vb, va, va + up, vb + up]
			var uvs := [Vector2(along, 0), Vector2(along + l, 0), Vector2(along + l, y1 - y0), Vector2(along, y1 - y0)]
			if side == 1:
				uvs = [uvs[1], uvs[0], uvs[3], uvs[2]]
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(nrm if side == 0 else -nrm)
				st.set_uv(uvs[i])
				st.add_vertex(quad[i])
		along += l


## The roof: the hull's top, open over the promenade's glass and the dome.
## Built in 4 m cells clipped to the hull (and round the holes).
func _roof() -> void:
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var under := SurfaceTool.new()
	under.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := Rect2(hull[0], Vector2.ZERO)
	for p in hull:
		box = box.expand(p)
	var ma := mp(MALL.position.x, MALL.position.y)
	var mb := mp(MALL.end.x, MALL.end.y)
	var mall := Rect2(ma, mb - ma).grow(-1.0)
	var dc := mp(DOME_C.x, DOME_C.y)
	var dr := DOME_R * GalaxyTrack.U
	var dome_poly := PackedVector2Array()
	for k in 64:
		dome_poly.append(dc + Vector2.from_angle(TAU * k / 64.0) * dr)
	var mall_poly := PackedVector2Array([mall.position, Vector2(mall.end.x, mall.position.y), mall.end, Vector2(mall.position.x, mall.end.y)])
	const CELL := 4.0
	var y := box.position.y
	while y < box.end.y:
		var x := box.position.x
		while x < box.end.x:
			var cell := PackedVector2Array([Vector2(x, y), Vector2(x + CELL, y), Vector2(x + CELL, y + CELL), Vector2(x, y + CELL)])
			var pieces: Array = [cell]
			var full := true
			for c in cell:
				if not Geometry2D.is_point_in_polygon(c, hull) or mall.grow(0.1).has_point(c) or c.distance_to(dc) < dr + 0.1:
					full = false
			if not full:
				pieces = Geometry2D.intersect_polygons(cell, hull)
				for hole: PackedVector2Array in [mall_poly, dome_poly]:
					var next: Array = []
					for pc: PackedVector2Array in pieces:
						for q: PackedVector2Array in Geometry2D.clip_polygons(pc, hole):
							if not Geometry2D.is_polygon_clockwise(q) or true:
								next.append(q)
					pieces = next
			for pc: PackedVector2Array in pieces:
				_fan(top, pc, HULL_TOP, true)
				_fan(under, pc, HULL_TOP - 0.05, false)
			x += CELL
		y += CELL
	var roof := top.commit()
	Toon.add(self, roof, _mat(Color("eef1f8"), 2.0), Transform3D.IDENTITY, "Roof")
	var ceil := under.commit()
	var cmat := ShaderMaterial.new()
	cmat.shader = preload("res://tracks/galaxy/galaxy_ceiling.gdshader")
	Toon.add(self, ceil, cmat, Transform3D.IDENTITY, "Ceiling")
	# The promenade's glass roof: frames over the hole, and glass.
	var glass := _glass_mat()
	var gm := PlaneMesh.new()
	gm.size = mall.size
	Toon.add(self, gm, glass, Transform3D(Basis(), Vector3(mall.get_center().x, HULL_TOP + 0.2, mall.get_center().y)), "MallGlass")
	var frame := _mat(Color("cfd6e6"), 2.0)
	var fx := mall.position.x
	while fx <= mall.end.x + 0.1:
		Toon.add(self, Toon.box(Vector3(0.5, 0.5, mall.size.y)), frame, Transform3D(Basis(), Vector3(fx, HULL_TOP + 0.3, mall.get_center().y)))
		fx += mall.size.x / 8.0
	for fz: float in [mall.position.y, mall.get_center().y, mall.end.y]:
		Toon.add(self, Toon.box(Vector3(mall.size.x, 0.5, 0.5)), frame, Transform3D(Basis(), Vector3(mall.get_center().x, HULL_TOP + 0.3, fz)))
	# The pool dome: a glass cap with ribs.
	var cap := SphereMesh.new()
	cap.radius = dr
	cap.height = dr * 2.0
	cap.is_hemisphere = true
	cap.radial_segments = 48
	cap.rings = 12
	Toon.add(self, cap, glass, Transform3D(Basis().scaled(Vector3(1, 0.38, 1)), Vector3(dc.x, HULL_TOP, dc.y)), "DomeGlass")
	for k in 12:
		var a := TAU * k / 12.0
		var pts := PackedVector3Array()
		var radii: Array = []
		for j in 13:
			var e := PI * 0.5 * j / 12.0
			pts.append(Vector3(dc.x + cos(a) * cos(e) * dr, HULL_TOP + sin(e) * dr * 0.38, dc.y + sin(a) * cos(e) * dr))
			radii.append(0.35)
		Toon.add(self, Toon.sweep(pts, radii, 6), frame)
	Toon.add(self, Toon.tube(dr + 0.8, dr + 0.8, 0.8, 64), frame, Transform3D(Basis(), Vector3(dc.x, HULL_TOP + 0.4, dc.y)))


func _fan(st: SurfaceTool, poly: PackedVector2Array, y: float, up: bool) -> void:
	if poly.size() < 3:
		return
	var idx := Geometry2D.triangulate_polygon(poly)
	for k in range(0, idx.size(), 3):
		var tri := [poly[idx[k]], poly[idx[k + 1]], poly[idx[k + 2]]]
		var t0: Vector2 = tri[0]
		var t1: Vector2 = tri[1]
		var t2: Vector2 = tri[2]
		var cross := (t1 - t0).cross(t2 - t0)
		var flip: bool = (cross > 0.0) != up
		var order := [0, 2, 1] if flip else [0, 1, 2]
		for o: int in order:
			var v: Vector2 = tri[o]
			st.set_normal(Vector3.UP if up else Vector3.DOWN)
			st.set_uv(v)
			st.add_vertex(Vector3(v.x, y, v.y))


## The hull's sides (white, a blue band, rows of lit windows), its keel, the
## funnels and the engines.
func _hull_skin() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := hull.size()
	var along := 0.0
	var doors := [mp(100, 322), mp(926, 434)]
	for k in n:
		var a := hull[k]
		var b := hull[(k + 1) % n]
		var mid := (a + b) * 0.5
		var l := a.distance_to(b)
		var at_door := false
		for d: Vector2 in doors:
			if mid.distance_to(d) < HALL_HALF * 1.45:
				at_door = true
		# (Outward: the hull is wound one way; push the normal away from its middle.)
		var nrm := Vector3(b.y - a.y, 0, -(b.x - a.x)).normalized()
		var centre := mp(500, 425)
		if Vector2(nrm.x, nrm.z).dot(mid - centre) < 0.0:
			nrm = -nrm
		var y_lo := HULL_BOTTOM
		var y_hi := HULL_TOP
		var spans: Array = [[y_lo, y_hi]] if not at_door else [[y_lo, 0.0], [WALL_H - 1.0, y_hi]]
		for sp: Array in spans:
			var v0 := Vector3(a.x, sp[0], a.y)
			var v1 := Vector3(b.x, sp[0], b.y)
			var up := Vector3.UP * (float(sp[1]) - float(sp[0]))
			var quad := [v0, v1, v1 + up, v0 + up]
			var uv := [Vector2(along, sp[0]), Vector2(along + l, sp[0]), Vector2(along + l, sp[1]), Vector2(along, sp[1])]
			var order := [0, 2, 1, 0, 3, 2]
			# (Face outward: check the winding against the normal.)
			var q0: Vector3 = quad[0]
			var q1: Vector3 = quad[1]
			var q3: Vector3 = quad[3]
			var fn := (q1 - q0).cross(q3 - q0)
			if fn.dot(nrm) > 0.0:
				order = [0, 1, 2, 0, 2, 3]
			for i: int in order:
				st.set_normal(nrm)
				st.set_uv(uv[i])
				st.add_vertex(quad[i])
		along += l
	var side := ShaderMaterial.new()
	side.shader = preload("res://tracks/galaxy/galaxy_hull.gdshader")
	Toon.add(self, st.commit(), side, Transform3D.IDENTITY, "HullSides")
	Toon.add(self, _flat_poly(hull, HULL_BOTTOM, false), _mat(Color("3b4a78"), 0.0), Transform3D.IDENTITY, "Keel")
	# Funnels (the liner's own colours: navy, a gold star band).
	var navy := _mat(Color("27346a"), 3.0)
	var gold := _mat(Color("ffc93c"), 3.0, 0.4)
	for fx: float in [230.0, 330.0]:
		var p := mp(fx, 425)
		Toon.add(self, Toon.tube(6.0, 7.5, 16.0, 24), navy, Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(p.x, HULL_TOP + 8.0, p.y)))
		Toon.add(self, Toon.tube(6.25, 6.6, 2.0, 24), gold, Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(p.x, HULL_TOP + 11.5, p.y - 1.4)))
		var star := _star_mesh(2.2, 0.4)
		Toon.add(self, star, _mat(Color("ffffff"), 2.0, 0.0, 0.6), Transform3D(Basis(), Vector3(p.x, HULL_TOP + 7.0, p.y + 7.6)))
		Toon.add(self, star, _mat(Color("ffffff"), 2.0, 0.0, 0.6), Transform3D(Basis(Vector3.UP, PI), Vector3(p.x, HULL_TOP + 7.0, p.y - 7.6)))
	# Engines at the stern.
	var metal := _mat(Color("5d6683"), 3.0)
	var flame := _mat(Color("7fe2ff"), 0.0, 0.0, 2.5)
	for ez: float in [365.0, 425.0, 485.0]:
		var p := mp(48, ez)
		Toon.add(self, Toon.tube(9.0, 11.0, 20.0, 24), metal, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(p.x, 1.0, p.y)))
		Toon.add(self, Toon.tube(7.5, 9.0, 3.0, 24), flame, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(p.x - 11.0, 1.0, p.y)))
		var plume := Toon.tube(0.5, 8.0, 30.0, 24)
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.5, 0.9, 1.0, 0.35)
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.cull_mode = BaseMaterial3D.CULL_DISABLED
		Toon.add(self, plume, pm, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(p.x - 27.0, 1.0, p.y)))
	# The bridge tower on the bow (where the captain steers).
	var tw := mp(840, 425)
	Toon.add(self, Toon.soft_box(Vector3(26, 8, 34), 5.0), _mat(Color("f4f6fb"), 3.0), Transform3D(Basis(), Vector3(tw.x, HULL_TOP + 4.0, tw.y)))
	Toon.add(self, Toon.box(Vector3(26.4, 2.0, 30)), _mat(Color("223060"), 0.0, 0.6), Transform3D(Basis(), Vector3(tw.x, HULL_TOP + 5.0, tw.y)))
	for k in 3:
		Toon.add(self, Toon.tube(0.25, 0.3, 9.0, 8), metal, Transform3D(Basis(), Vector3(tw.x - 6.0 + k * 6.0, HULL_TOP + 12.5, tw.y)))
		Toon.add(self, Toon.ball(0.7), _mat(Color("ff5a5a"), 0.0, 0.0, 2.0), Transform3D(Basis(), Vector3(tw.x - 6.0 + k * 6.0, HULL_TOP + 17.2, tw.y)))
	# A name on each side, in the logo font.
	for sz: float in [322.0, 528.0]:
		var lb := Label3D.new()
		lb.text = "GALAXY CRUISE"
		lb.font = SIGN_FONT
		lb.font_size = 220
		lb.outline_size = 36
		lb.modulate = Color("ffc93c")
		lb.outline_modulate = Color("1b2550")
		lb.pixel_size = 0.03
		lb.double_sided = false
		var p := mp(600, sz)
		lb.position = Vector3(p.x, 4.0, p.y + (-0.3 if sz < 400.0 else 0.3))
		lb.rotation.y = PI if sz < 400.0 else 0.0
		add_child(lb)


## The two doors out of the hull: a frame and a shimmering force field.
func _doors() -> void:
	var frame := _mat(Color("ffc93c"), 3.0, 0.4)
	var field := StandardMaterial3D.new()
	field.albedo_color = Color(0.45, 0.9, 1.0, 0.18)
	field.emission_enabled = true
	field.emission = Color(0.3, 0.8, 1.0)
	field.emission_energy_multiplier = 0.6
	field.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	field.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	field.cull_mode = BaseMaterial3D.CULL_DISABLED
	for d: Array in [[mp(100, 322), Vector2(0, 1)], [mp(926, 434), Vector2(0.74, -0.67)]]:
		var c: Vector2 = d[0]
		var dir: Vector2 = d[1]
		var basis := Basis(Vector3.UP, atan2(-dir.x, -dir.y))
		var root := Node3D.new()
		root.transform = Transform3D(basis, Vector3(c.x, 0, c.y))
		add_child(root)
		for s: float in [-1.0, 1.0]:
			Toon.add(root, Toon.box(Vector3(1.0, WALL_H, 1.6)), frame, Transform3D(Basis(), Vector3(s * (HALL_HALF + 0.5), WALL_H * 0.5, 0)))
		Toon.add(root, Toon.box(Vector3(HALL_HALF * 2.0 + 2.0, 1.2, 1.6)), frame, Transform3D(Basis(), Vector3(0, WALL_H - 0.6, 0)))
		var pl := QuadMesh.new()
		pl.size = Vector2(HALL_HALF * 2.0, WALL_H - 1.2)
		Toon.add(root, pl, field, Transform3D(Basis(), Vector3(0, (WALL_H - 1.2) * 0.5, 0)))


func _pool() -> void:
	var dc := mp(DOME_C.x, DOME_C.y)
	var r := POOL_R * GalaxyTrack.U
	Toon.add(self, Toon.tube(r + 0.6, r + 0.6, 0.7, 64), _mat(Color("f4f6fb"), 3.0), Transform3D(Basis(), Vector3(dc.x, 0.3, dc.y)), "PoolRim")
	var water := ShaderMaterial.new()
	water.shader = preload("res://tracks/galaxy/galaxy_water.gdshader")
	var disc := CylinderMesh.new()
	disc.top_radius = r
	disc.bottom_radius = r
	disc.height = 0.1
	disc.radial_segments = 64
	Toon.add(self, disc, water, Transform3D(Basis(), Vector3(dc.x, 0.62, dc.y)), "Pool")
	var body := StaticBody3D.new()
	body.set_meta("surface", "wall")
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r + 0.6
	cyl.height = 0.7
	cs.shape = cyl
	body.add_child(cs)
	body.position = Vector3(dc.x, 0.3, dc.y)
	add_child(body)


## The promenade: shopfronts down both long walls, lamps, planters and the
## info kiosk on its island.
func _promenade() -> void:
	var names := ["Stardust Cafe", "Comet Cones", "Moon Gifts", "Nebula Noodles", "Orbit Arcade", "Rocket Rolls",
		"Planet Pets", "Starlight Sweets"]
	var colours := [Color("ff7a59"), Color("5ad1ff"), Color("ffc93c"), Color("b07aff"), Color("5ee08a"), Color("ff5aa8"),
		Color("7a9bff"), Color("ffa63c")]
	var i := 0
	for row: Array in [[MALL.position.y, 1.0], [MALL.end.y, -1.0]]:
		var zy: float = row[0]
		var into: float = row[1]
		for k in 4:
			var mx := MALL.position.x + 30.0 + k * 55.0
			var p := mp(mx, zy)
			var front := Node3D.new()
			front.position = Vector3(p.x, 0, p.y)
			front.rotation.y = 0.0 if into > 0.0 else PI
			add_child(front)
			var c: Color = colours[i % colours.size()]
			Toon.add(front, Toon.box(Vector3(20, 6.5, 0.6)), _mat(Color("f6f3ee"), 2.0), Transform3D(Basis(), Vector3(0, 3.25, 0.35)))
			Toon.add(front, Toon.box(Vector3(14, 3.6, 0.2)), _mat(Color("223060"), 0.0, 0.7), Transform3D(Basis(), Vector3(0, 2.0, 0.72)))
			# Awning.
			Toon.add(front, Toon.box(Vector3(16, 0.3, 2.2)), _mat(c, 2.0), Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 4.3, 1.6)))
			var lb := Label3D.new()
			lb.text = names[i % names.size()]
			lb.font = SIGN_FONT
			lb.font_size = 96
			lb.outline_size = 18
			lb.modulate = c
			lb.outline_modulate = Color("1b2550")
			lb.pixel_size = 0.02
			lb.double_sided = false
			lb.position = Vector3(0, 5.6, 0.7)
			front.add_child(lb)
			i += 1
	# Lamps along the S-bend's outside, clear of the road.
	var lamp := _mat(Color("cfd6e6"), 2.0)
	var glow := _mat(Color("fff2b0"), 0.0, 0.0, 2.0)
	for q: Vector2 in [Vector2(425, 372), Vector2(615, 372), Vector2(520, 485), Vector2(440, 488), Vector2(600, 488)]:
		var p := mp(q.x, q.y)
		if _near_road(p, track.road_width * 0.5 + 1.5):
			continue
		Toon.add(self, Toon.tube(0.18, 0.25, 5.0, 8), lamp, Transform3D(Basis(), Vector3(p.x, 2.5, p.y)))
		Toon.add(self, Toon.ball(0.6), glow, Transform3D(Basis(), Vector3(p.x, 5.2, p.y)))
	# The kiosk.
	var ka := mp(KIOSK.position.x, KIOSK.position.y)
	var kb := mp(KIOSK.end.x, KIOSK.end.y)
	var kc := (ka + kb) * 0.5
	var ks := kb - ka
	var kiosk := Toon.add(self, Toon.soft_box(Vector3(ks.x, 2.6, ks.y), 5.0), _mat(Color("ff9a5a"), 3.0), Transform3D(Basis(), Vector3(kc.x, 1.3, kc.y)), "Kiosk")
	_box_body(kiosk, Vector3(ks.x, 2.6, ks.y), "wall")
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			Toon.add(self, Toon.tube(0.2, 0.2, 2.6, 8), lamp, Transform3D(Basis(), Vector3(kc.x + s * (ks.x * 0.5 - 1.0), 3.9, kc.y + t * (ks.y * 0.5 - 1.0))))
	Toon.add(self, Toon.soft_box(Vector3(ks.x + 2.0, 0.6, ks.y + 2.0), 6.0), _mat(Color("27346a"), 3.0), Transform3D(Basis(), Vector3(kc.x, 5.4, kc.y)))
	for face: float in [1.0, -1.0]:
		var lb := Label3D.new()
		lb.text = "INFO"
		lb.font = SIGN_FONT
		lb.font_size = 120
		lb.outline_size = 20
		lb.modulate = Color("ffc93c")
		lb.outline_modulate = Color("1b2550")
		lb.pixel_size = 0.02
		lb.double_sided = false
		lb.position = Vector3(kc.x, 6.4, kc.y + face * (ks.y * 0.5 + 1.05))
		lb.rotation.y = 0.0 if face > 0.0 else PI
		add_child(lb)
	# Planters on the kiosk's ends.
	for s: float in [-1.0, 1.0]:
		var p := Vector3(kc.x + s * (ks.x * 0.5 - 2.5), 2.6, kc.y)
		Toon.add(self, Toon.ball(1.6), _mat(Color("4fc46a"), 2.0), Transform3D(Basis(), p + Vector3.UP * 1.2))


## Round the dome's outside edge, beyond the road: alien palms.
func _dome_garden() -> void:
	var dc := mp(DOME_C.x, DOME_C.y)
	var dr := DOME_R * GalaxyTrack.U
	var trunk := _mat(Color("c98a52"), 2.0)
	var leaf_cols := [Color("5ee08a"), Color("4fd1c5"), Color("b07aff")]
	for k in 26:
		var a := TAU * k / 26.0 + 0.1
		for rr: float in [dr - 3.0, 0.0]:
			var p := dc + Vector2.from_angle(a) * (rr if rr > 0.0 else POOL_R * GalaxyTrack.U + 4.5)
			if _near_road(p, track.road_width * 0.5 + 2.5) or not open_at(p):
				continue
			var h := 4.0 + _rng.randf() * 3.0
			Toon.add(self, Toon.tube(0.3, 0.45, h, 8), trunk, Transform3D(Basis(Vector3.FORWARD, _rng.randf_range(-0.12, 0.12)), Vector3(p.x, h * 0.5, p.y)))
			var lc: Color = leaf_cols[k % leaf_cols.size()]
			for j in 5:
				var la := TAU * j / 5.0 + _rng.randf()
				var leaf := Toon.soft_box(Vector3(0.6, 0.25, 3.0), 4.0)
				var b := Basis(Vector3.UP, la) * Basis(Vector3.RIGHT, -0.5)
				Toon.add(self, leaf, _mat(lc, 2.0), Transform3D(b, Vector3(p.x, h, p.y) + b * Vector3(0, 0, -1.4)))


## The departure hangar: the departures board over the start, luggage
## trolleys parked in the corners.
func _hangar() -> void:
	var p := mp(270, 470)
	var board := Node3D.new()
	board.position = Vector3(p.x, 0, p.y)
	add_child(board)
	# On the wall at the end of the start straight (the hangar's first corner).
	var w := mp(300 + HALL_HALF / GalaxyTrack.U, 470)
	var bp := Vector3(w.x - 0.4, 5.5, w.y)
	Toon.add(self, Toon.box(Vector3(0.4, 4.6, 16.0)), _mat(Color("1b2550"), 0.0, 0.5), Transform3D(Basis(), bp))
	var lines := ["DEPARTURES", "MOON         ON TIME", "SAIL SPAR    BOARDING", "ENGINE RING  ON TIME", "STAR BRIDGE  NOW"]
	for k in lines.size():
		var lb := Label3D.new()
		lb.text = lines[k]
		lb.font = SIGN_FONT
		lb.font_size = 60 if k == 0 else 28
		lb.modulate = Color("ffc93c") if k == 0 else Color("9be8ff")
		lb.outline_size = 0
		lb.pixel_size = 0.02
		lb.double_sided = false
		lb.position = bp + Vector3(-0.25, 1.6 - k * 0.8 - (0.15 if k > 0 else 0.0), 0)
		lb.rotation.y = -PI * 0.5
		add_child(lb)


## The cargo bay: crate stacks in the square corners' outer corners (clear of
## the guide), solid.
func _cargo() -> void:
	var cols := [Color("c98a52"), Color("a86e3a"), Color("5d7bd6")]
	for c: Array in [[100, 400, -1, 1], [160, 400, 1, -1], [160, 470, -1, 1], [300, 470, 1, 1], [300, 400, -1, -1], [370, 400, 1, -1], [370, 470, -1, 1]]:
		var corner := mp(float(c[0]), float(c[1]))
		var p := corner + Vector2(float(c[2]), float(c[3])) * (HALL_HALF - 2.0)
		if _near_road(p, track.road_width * 0.5 + 2.6):
			continue
		var s := 2.6
		var crate := Toon.add(self, Toon.box(Vector3(s, s, s)), _mat(cols[_rng.randi() % 3], 3.0), Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2)), Vector3(p.x, s * 0.5, p.y)))
		_box_body(crate, Vector3(s, s, s), "wall")
		Toon.add(self, Toon.box(Vector3(s * 0.8, s * 0.8, s * 0.8)), _mat(cols[_rng.randi() % 3], 3.0), Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4)), Vector3(p.x, s + s * 0.4, p.y)))
		solids.append(["circle", Vector3(p.x, p.y, s * 0.75)])


# --- Outdoors ------------------------------------------------------------------------------

## Glass rails either side of the railed roads (not inside the hull), and a
## girder under every outdoor road (the bridge's glows).
func _rails_and_girders() -> void:
	var rails := SurfaceTool.new()
	rails.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tops := SurfaceTool.new()
	tops.begin(Mesh.PRIMITIVE_TRIANGLES)
	var under := SurfaceTool.new()
	under.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := track.points
	var n := pts.size()
	var half := track.road_width * 0.5
	for i in n:
		var j := (i + 1) % n
		var zi := track.zone_of(i)
		var zj := track.zone_of(j)
		var outdoors := zi in ["bridge", "spar", "helix", "moon"] and zj == zi
		if not outdoors:
			continue
		var pi_ := pts[i]
		var pj := pts[j]
		var inside := Geometry2D.is_point_in_polygon(Vector2(pi_.x, pi_.z), hull) or Geometry2D.is_point_in_polygon(Vector2(pj.x, pj.z), hull)
		if inside:
			continue
		var ri := track.rights[i]
		var rj := track.rights[j]
		if zi in GalaxyTrack.RAILED:
			for s: float in [-1.0, 1.0]:
				var a := pi_ + ri * (half + 0.15) * s
				var b := pj + rj * (half + 0.15) * s
				var up := Vector3.UP * 1.1
				_quad2(rails, a, b, b + up, a + up)
				var t := Vector3.UP * 0.12
				var w := ri * 0.18 * s
				_quad2(tops, a + up, b + up, b + up + t, a + up + t)
				_quad2(tops, a + up - w * 0.0 + t, b + up + t, b + up + t + rj * 0.18 * s, a + up + t + w)
		# The girder: underside and sides, 1.2 m deep.
		if zi != "moon":
			var d := Vector3.DOWN * 1.2
			var l0 := pi_ - ri * (half + 0.3)
			var l1 := pj - rj * (half + 0.3)
			var r0 := pi_ + ri * (half + 0.3)
			var r1 := pj + rj * (half + 0.3)
			_quad2(under, l0 + d, l1 + d, r1 + d, r0 + d)
			_quad2(under, l0, l1, l1 + d, l0 + d)
			_quad2(under, r0, r1, r1 + d, r0 + d)
			_quad2(under, l0, r0, r1, l1)   # (top, under the road: seen from below through gaps)
	var glass := _glass_mat()
	var rm := rails.commit()
	if rm.get_surface_count() > 0:
		var mi := Toon.add(self, rm, glass, Transform3D.IDENTITY, "Rails")
		_trimesh(mi, rm, "wall")
	var tm := tops.commit()
	if tm.get_surface_count() > 0:
		Toon.add(self, tm, _mat(Color("7fe2ff"), 0.0, 0.0, 1.8), Transform3D.IDENTITY, "RailTops")
	var um := under.commit()
	if um.get_surface_count() > 0:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("4a5578")
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		Toon.add(self, um, m, Transform3D.IDENTITY, "Girders")


func _quad2(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var nrm := (b - a).cross(d - a).normalized()
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_normal(nrm)
		st.add_vertex(v)


## The moon: a disc of grey dust (craters, the big one with the crater cut
## across it) on a round rocky underside, a little base on it.
func _moon() -> void:
	var c := mp(MOON_C.x, MOON_C.y)
	var r := MOON_R * GalaxyTrack.U
	var y0 := GalaxyTrack.MOON_Y - 0.05
	const STEP := 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cells := int(r * 2.0 / STEP) + 1
	var grid := {}
	for gz in cells + 1:
		for gx in cells + 1:
			var p := c + Vector2(-r + gx * STEP, -r + gz * STEP)
			grid[Vector2i(gx, gz)] = Vector3(p.x, y0 + _moon_h(p), p.y)
	for gz in cells:
		for gx in cells:
			var q := [grid[Vector2i(gx, gz)], grid[Vector2i(gx + 1, gz)], grid[Vector2i(gx + 1, gz + 1)], grid[Vector2i(gx, gz + 1)]]
			var mid := Vector2((q[0].x + q[2].x) * 0.5, (q[0].z + q[2].z) * 0.5)
			if mid.distance_to(c) > r:
				continue
			for v: Vector3 in [q[0], q[1], q[2], q[0], q[2], q[3]]:
				st.set_uv(Vector2(v.x, v.z))
				st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://tracks/galaxy/galaxy_moon.gdshader")
	var mi := Toon.add(self, mesh, mat, Transform3D.IDENTITY, "MoonSurface")
	_trimesh(mi, mesh, "offroad")
	# Underside: a squashed half-ball.
	var ball := SphereMesh.new()
	ball.radius = r
	ball.height = r * 2.0
	ball.is_hemisphere = true
	ball.radial_segments = 48
	ball.rings = 16
	Toon.add(self, ball, _mat(Color("8f8aa3"), 4.0), Transform3D(Basis().scaled(Vector3(1, -0.65, 1)), Vector3(c.x, y0 - 0.1, c.y)), "MoonRock")
	# The crater cut: a strip of firm ground (road) across the big crater.
	var a := mp(CUT_A.x, CUT_A.y)
	var b := mp(CUT_B.x, CUT_B.y)
	var cut := SurfaceTool.new()
	cut.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x)
	var len := a.distance_to(b)
	var steps := int(len / 1.0)
	for k in steps:
		var p0 := a + dir * (len * k / steps)
		var p1 := a + dir * (len * (k + 1) / steps)
		var v := []
		for pp: Vector2 in [p0 - side * CUT_HALF, p1 - side * CUT_HALF, p1 + side * CUT_HALF, p0 + side * CUT_HALF]:
			v.append(Vector3(pp.x, y0 + _moon_h(pp) + 0.07, pp.y))
		for idx: int in [0, 2, 1, 0, 3, 2]:
			cut.set_uv(Vector2(0, 0))
			cut.add_vertex(v[idx])
	cut.generate_normals()
	var cm := cut.commit()
	var cmat := _mat(Color("b9b4c9"), 0.0)
	var cmi := Toon.add(self, cm, cmat, Transform3D.IDENTITY, "CraterCut")
	_trimesh(cmi, cm, "road")
	# Little base: habitat domes and an antenna, out of the way.
	var white := _mat(Color("f4f6fb"), 3.0)
	for q: Vector2 in [Vector2(590, 60), Vector2(612, 48), Vector2(735, 150), Vector2(560, 120)]:
		var p := mp(q.x, q.y)
		if _near_road(p, track.road_width * 0.5 + 5.0):
			continue
		var dm := SphereMesh.new()
		dm.radius = 4.0
		dm.height = 8.0
		dm.is_hemisphere = true
		var dome := Toon.add(self, dm, white, Transform3D(Basis(), Vector3(p.x, GalaxyTrack.MOON_Y + _moon_h(p), p.y)))
		_box_body(dome, Vector3(6, 4, 6), "wall")
		solids.append(["circle", Vector3(p.x, p.y, 4.2)])
		Toon.add(self, Toon.ball(0.6), _mat(Color("5ad1ff"), 0.0, 0.0, 2.0), Transform3D(Basis(), Vector3(p.x, GalaxyTrack.MOON_Y + 4.2, p.y)))
	var ant := mp(705, 40)
	Toon.add(self, Toon.tube(0.2, 0.4, 14.0, 8), white, Transform3D(Basis(), Vector3(ant.x, GalaxyTrack.MOON_Y + 7.0, ant.y)))
	var dish := SphereMesh.new()
	dish.radius = 3.0
	dish.height = 2.0
	dish.is_hemisphere = true
	Toon.add(self, dish, white, Transform3D(Basis(Vector3.RIGHT, 2.4), Vector3(ant.x, GalaxyTrack.MOON_Y + 14.0, ant.y)))


## Height of the moon's surface above its base at track-local p (craters).
func _moon_h(p: Vector2) -> float:
	var h := 0.0
	for cr: Array in craters:
		var cc: Vector2 = cr[0]
		var r: float = cr[1]
		var depth: float = cr[2]
		var d := p.distance_to(cc)
		if d < r:
			h -= depth * (1.0 - (d / r) * (d / r))
		var rim := (d - r) / (r * 0.22)
		h += depth * 0.42 * exp(-rim * rim)
	# The edge drops away a little.
	var e := p.distance_to(mp(MOON_C.x, MOON_C.y)) / (MOON_R * GalaxyTrack.U)
	h -= maxf(e - 0.9, 0.0) * 12.0
	return h


## The sail spar: a long truss under the slalom, masts with the golden
## solar sails high above.
func _spar() -> void:
	var steel := _mat(Color("7b86a6"), 3.0)
	var a := mp(170, 118)
	var b := mp(500, 118)
	var mid := (a + b) * 0.5
	Toon.add(self, Toon.box(Vector3(b.x - a.x, 2.0, 3.0)), steel, Transform3D(Basis(), Vector3(mid.x, GalaxyTrack.SPAR_Y - 9.0, mid.y)), "Truss")
	for k in 9:
		var x := lerpf(a.x, b.x, k / 8.0)
		Toon.add(self, Toon.box(Vector3(0.8, 0.8, 3.2)), steel, Transform3D(Basis(Vector3.FORWARD, 0.7), Vector3(x, GalaxyTrack.SPAR_Y - 7.0, mid.y)))
	for q: Vector2 in [Vector2(215, 120), Vector2(300, 108), Vector2(390, 118)]:
		var p := mp(q.x, q.y)
		Toon.add(self, Toon.tube(0.9, 1.2, 62.0, 12), steel, Transform3D(Basis(), Vector3(p.x, GalaxyTrack.SPAR_Y + 20.0, p.y)), "Mast")
		var body := StaticBody3D.new()
		body.set_meta("surface", "wall")
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 1.3
		cyl.height = 30.0
		cs.shape = cyl
		body.add_child(cs)
		body.position = Vector3(p.x, GalaxyTrack.SPAR_Y + 10.0, p.y)
		add_child(body)


## The engine core in the corkscrew's middle: a glowing column.
func _engine_core() -> void:
	var c := mp(GalaxyTrack.HELIX_C.x, GalaxyTrack.HELIX_C.y)
	Toon.add(self, Toon.tube(8.0, 9.0, 34.0, 32), _mat(Color("4a5578"), 3.0), Transform3D(Basis(), Vector3(c.x, 2.0, c.y)), "Core")
	for k in 5:
		Toon.add(self, Toon.tube(8.4, 8.4, 0.8, 32), _mat(Color("ff6fd0"), 0.0, 0.0, 2.2), Transform3D(Basis(), Vector3(c.x, -10.0 + k * 6.0, c.y)))
	Toon.add(self, Toon.ball(6.0), _mat(Color("ffb3ec"), 0.0, 0.0, 2.5), Transform3D(Basis(), Vector3(c.x, 19.0, c.y)))


## Space: a ringed planet, a far star, passing rocks.
func _backdrop() -> void:
	var planet := Toon.add(self, Toon.ball(260.0, 32, 64), _mat(Color("ff9a6a"), 0.0), Transform3D(Basis(), Vector3(-900, -120, -1500)), "Planet")
	planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := TorusMesh.new()
	ring.inner_radius = 330.0
	ring.outer_radius = 470.0
	ring.rings = 64
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(1.0, 0.85, 0.6, 0.55)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	Toon.add(self, ring, rm, Transform3D(Basis().scaled(Vector3(1, 0.04, 1)).rotated(Vector3.RIGHT, 0.35), Vector3(-900, -120, -1500)), "PlanetRing")
	var moon2 := Toon.add(self, Toon.ball(70.0, 16, 32), _mat(Color("9be8ff"), 0.0), Transform3D(Basis(), Vector3(1300, 260, -900)))
	moon2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rock := _mat(Color("6d6880"), 3.0)
	for k in 26:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(420.0, 700.0)
		var p := Vector3(cos(a) * d, _rng.randf_range(-120.0, 90.0), sin(a) * d) + Vector3(0, 0, -100)
		var s := _rng.randf_range(4.0, 16.0)
		Toon.add(self, Toon.ball(s, 6, 10), rock, Transform3D(Basis().scaled(Vector3(1.0, 0.7, 0.85)).rotated(Vector3.UP, a), p))


# --- Environment and helpers -----------------------------------------------------------------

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
			sm.shader = SKY
			env.sky.sky_material = sm
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.82, 0.84, 1.0)
			env.ambient_light_energy = 0.62
			env.glow_enabled = true
			env.glow_intensity = 0.45
			env.glow_hdr_threshold = 1.1
			env.fog_enabled = false
		elif n is DirectionalLight3D:
			var sun := n as DirectionalLight3D
			sun.shadow_enabled = false
			sun.light_energy = 0.85
			sun.light_color = Color(1.0, 0.96, 0.9)
			sun.rotation_degrees = Vector3(-55, 40, 0)


func _glass_mat() -> StandardMaterial3D:
	if _mats.has("glass"):
		return _mats["glass"]
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.6, 0.92, 1.0, 0.16)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats["glass"] = g
	return g


func _mat(c: Color, outline := 3.0, gloss := 0.0, emission := 0.0) -> Material:
	var key := "%s|%.1f|%.1f|%.1f" % [c.to_html(), outline, gloss, emission]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline, gloss, emission)
	return _mats[key]


## A flat five-point star (the liner's emblem), facing +z.
static func _star_mesh(r: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for k in 10:
		var a := PI * 0.5 + TAU * k / 10.0
		var rr := r if k % 2 == 0 else r * 0.45
		pts.append(Vector3(cos(a) * rr, sin(a) * rr, 0))
	var f := Vector3(0, 0, depth * 0.5)
	for k in 10:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[(k + 1) % 10]
		for v: Vector3 in [f, b + f, a + f, -f, a - f, b - f]:
			st.add_vertex(v)
		for v: Vector3 in [a + f, b + f, b - f, a + f, b - f, a - f]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _box_body(mi: Node3D, size: Vector3, surface: String) -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	body.add_child(cs)
	mi.add_child(body)


func _trimesh(mi: MeshInstance3D, mesh: Mesh, surface: String) -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape() as ConcavePolygonShape3D
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)
