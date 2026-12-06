class_name StationScenery
extends Node3D
## Everything you see (and bump into) at Channel G Studios: the floors of
## each zone, walls, ceilings, the station building, the ballpark, the locker
## room and the Field Report set. Built from StationTrack's centre line.

const FLOOR := preload("res://tracks/station/floor.gdshader")
## Hallway ceiling height (the chase camera rides well below it).
const HALL_H := 6.5
const LOCKER_H := 4.6
const WALL_T := 0.6

const CREAM := Color("efe6d4")
const NAVY := Color("26386a")
const GOLD := Color("f2b632")
const BRICK := Color("c9644a")
const PANEL := Color("3a7bd5")
const PAD_GREEN := Color("1f7a45")
const HOME_A := Color("2f6bd8")   # the home team's colours
const HOME_B := Color("f4f1e8")
## The newsroom (from its pixel art): navy walls, slate checker floor, blue
## monitor light.
const NEWS_WALL := Color("2b3958")
const NEWS_DARK := Color("1c2742")
const NEWS_OUT := Color("26324f")
const MONITOR := Color("3a6ea8")
const MONITOR_LINE := Color("9cc8f0")

var t: StationTrack
var half := 8.0
## Floor material per zone (the weather wets / snows the report's).
var floors := {}

var _solid: SurfaceTool   # walls you hit
var _deco: SurfaceTool    # paint, trims, stripes: looks only
var _vc_mat: StandardMaterial3D
var _rng := RandomNumberGenerator.new()


func build(track: StationTrack) -> void:
	t = track
	half = t.road_width * 0.5
	_rng.seed = 42
	_vc_mat = StandardMaterial3D.new()
	_vc_mat.vertex_color_use_as_albedo = true
	_vc_mat.vertex_color_is_srgb = true
	_vc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_vc_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	_vc_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_solid = SurfaceTool.new()
	_solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_deco = SurfaceTool.new()
	_deco.begin(Mesh.PRIMITIVE_TRIANGLES)
	_build_floors()
	_build_halls()
	_build_path_and_park_walls()
	_build_locker_walls()
	_commit_walls()
	_build_ground()
	StationProps.new().build(self)
	ParkProps.new().build(self)


## Is `p` (track-local, on the ground) at least `margin` metres clear of the
## road's edge?
func clear_of_road(p: Vector3, margin: float) -> bool:
	var c := t.curve.get_closest_point(p)
	return Vector2(p.x - c.x, p.z - c.z).length() > half + margin


## Basis for something mounted on the wall at sample i, side s, facing the road
## (+Z out of the wall, so Label3Ds read from the track).
func face_in(i: int, s: float) -> Basis:
	var z := (-t.rights[i] * s).normalized()
	return Basis(Vector3.UP.cross(z).normalized(), Vector3.UP, z)


## Basis whose +Z points from `from` toward `to` (flat).
func facing(from: Vector3, to: Vector3) -> Basis:
	var z := to - from
	z.y = 0.0
	z = z.normalized()
	return Basis(Vector3.UP.cross(z).normalized(), Vector3.UP, z)


func label(parent: Node3D, text: String, px: float, col: Color, at_xf: Transform3D, outline := Color("1b1b40"), font_size := 160) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIStyle.num_font()
	l.font_size = font_size
	l.pixel_size = px
	l.modulate = col
	l.outline_modulate = outline
	l.outline_size = 24
	l.double_sided = false
	l.transform = at_xf
	parent.add_child(l)
	return l


# --- Helpers -----------------------------------------------------------------------

## Runs of consecutive sample indices in the given zones, each closed onto the
## next sample so neighbouring zones meet without a gap.
func runs(names: Array) -> Array:
	var idx := t.samples_in(names)
	var out: Array = []
	if idx.is_empty():
		return out
	var m := t.points.size()
	var cur := PackedInt32Array([idx[0]])
	for k in range(1, idx.size()):
		if idx[k] == idx[k - 1] + 1:
			cur.append(idx[k])
		else:
			out.append(cur)
			cur = PackedInt32Array([idx[k]])
	out.append(cur)
	if out.size() > 1 and (out[0] as PackedInt32Array)[0] == 0 and (out[-1] as PackedInt32Array)[-1] == m - 1:
		var last: PackedInt32Array = out.pop_back()
		last.append_array(out[0] as PackedInt32Array)
		out[0] = last
	for j in out.size():
		var r: PackedInt32Array = out[j]
		r.append((r[-1] + 1) % m)
		out[j] = r
	return out


## Point at sample i, `lat` metres right of centre, `y` up. On the inside of
## a corner tighter than `lat`, the offset line would fold back on itself
## (a spike of wall sticking into the road); those points collapse into one
## clean corner instead.
func at(i: int, lat: float, y := 0.0) -> Vector3:
	return _edge(lat)[i] + Vector3.UP * y


var _edges := {}


func _edge(lat: float) -> PackedVector3Array:
	var key := snappedf(lat, 0.001)
	if _edges.has(key):
		return _edges[key]
	var m := t.points.size()
	var raw := PackedVector3Array()
	raw.resize(m)
	for i in m:
		raw[i] = t.points[i] + t.rights[i] * lat
	var out := raw.duplicate()
	if absf(lat) > 0.5:
		# Two passes round the loop so the wrap at the start line settles too.
		var last := raw[0]
		for pass_i in 2:
			for i in m:
				var tan := t.points[(i + 1) % m] - t.points[(i - 1 + m) % m]
				tan.y = 0.0
				tan = tan.normalized()
				if (raw[i] - last).dot(tan) < 0.05 and raw[i].distance_to(last) < absf(lat) * 2.5:
					out[i] = last   # still behind the corner: hold it there
				else:
					out[i] = raw[i]
					last = raw[i]
	_edges[key] = out
	return out


func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	st.set_color(col)
	for v: Vector3 in [a, b, c, a, c, d]:
		st.add_vertex(v)


## A band along a run between (lat_a, y_a) and (lat_b, y_b).
func band(st: SurfaceTool, run: PackedInt32Array, lat_a: float, y_a: float, lat_b: float, y_b: float, col: Color) -> void:
	for k in run.size() - 1:
		var i := run[k]
		var j := run[k + 1]
		quad(st, at(i, lat_a, y_a), at(j, lat_a, y_a), at(j, lat_b, y_b), at(i, lat_b, y_b), col)


## A solid wall on one side (s = -1 left, +1 right): inner face at lateral
## s*lat, `thick` outward, `h` tall. Faces you can bump into.
func wall(run: PackedInt32Array, s: float, h: float, inner: Color, outer: Color, top: Color, lat := -1.0, thick := WALL_T) -> void:
	var l := (half if lat < 0.0 else lat) * s
	var lo := l + thick * s
	band(_solid, run, l, -0.5, l, h, inner)
	band(_solid, run, l, h, lo, h, top)
	band(_solid, run, lo, h, lo, -0.5, outer)


## Paint on a wall's inner face (just proud of it), from y0 to y1.
func paint(run: PackedInt32Array, s: float, y0: float, y1: float, col: Color, lat := -1.0) -> void:
	var l := ((half if lat < 0.0 else lat) - 0.02) * s
	band(_deco, run, l, y0, l, y1, col)


## A flat ribbon (floor, ceiling) with UV.x 0..1 across and UV.y metres along.
func ribbon(run: PackedInt32Array, l0: float, l1: float, y: float, mat: Material, node_name: String, facing_up := true) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	for k in run.size():
		var i := run[k]
		if k > 0:
			along += t.points[i].distance_to(t.points[run[k - 1]])
		var n := Vector3.UP if facing_up else Vector3.DOWN
		st.set_normal(n)
		st.set_uv(Vector2(0.0, along))
		st.add_vertex(at(i, l0, y))
		st.set_normal(n)
		st.set_uv(Vector2(1.0, along))
		st.add_vertex(at(i, l1, y))
	for k in run.size() - 1:
		var a := k * 2
		if facing_up:
			for v: int in [a, a + 2, a + 3, a, a + 3, a + 1]:
				st.add_index(v)
		else:
			for v: int in [a, a + 3, a + 2, a, a + 1, a + 3]:
				st.add_index(v)
	var mesh := st.commit()
	return Toon.add(self, mesh, mat, Transform3D.IDENTITY, node_name)


func body_for(mi: MeshInstance3D, surface: String) -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var shape := mi.mesh.create_trimesh_shape() as ConcavePolygonShape3D
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)


func vc_mat() -> StandardMaterial3D:
	return _vc_mat


func two_sided(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


# --- Floors ------------------------------------------------------------------------

func _build_floors() -> void:
	var styles := {"station": 5, "studio": 5, "path": 1, "park": 2, "locker": 3, "report": 4}
	for zone: String in styles:
		var mat := ShaderMaterial.new()
		mat.shader = FLOOR
		mat.set_shader_parameter("style", styles[zone])
		mat.set_shader_parameter("road_width", t.road_width)
		if zone == "locker":
			mat.set_shader_parameter("stripe_a", HOME_A)
		floors[zone] = mat
		if zone == "station" or zone == "studio":
			continue   # the halls build their own square-cornered floor
		for run: PackedInt32Array in runs([zone]):
			var mi := ribbon(run, -half, half, 0.03, mat, "Floor_" + zone)
			body_for(mi, "road")


# --- Walls -------------------------------------------------------------------------

## Station halls, traced straight off the napkin: corridors with square 90°
## corners (walls, floor and ceiling all mitred from StationTrack.HALL), in
## the newsroom's navy with a row of blue monitor-light trim. Past the news
## studio (the inside of the U) the right-hand wall is a low rail with glass
## above, so you can see the set as you go round.
func _build_halls() -> void:
	var n := t.hall.size()
	var studio_right := func(k: int, s: float) -> bool: return s > 0.0 and k in StationTrack.STUDIO_SEGS
	for s: float in [-1.0, 1.0]:
		var inner := t.hall_side(half * s)
		var outer := t.hall_side((half + WALL_T) * s)
		var face := t.hall_side((half - 0.02) * s)
		for k in n - 1:
			if studio_right.call(k, s):
				var lo_out := t.hall_side((half + 0.3) * s)
				_hall_wall(k, inner, lo_out, 1.2, NEWS_DARK, NEWS_DARK, MONITOR)
				continue
			_hall_wall(k, inner, outer, HALL_H, NEWS_WALL, NEWS_OUT, Color("39445e"))
			_hall_paint(k, face, 0.0, 0.3, Color("10172a"))
			_hall_paint(k, face, 0.3, 1.25, NEWS_DARK)
			_hall_paint(k, face, 1.25, 1.4, MONITOR)
			_hall_paint(k, face, HALL_H - 0.5, HALL_H - 0.35, MONITOR)
	# Glass above the studio rail.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.9, 1.0, 0.18)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.roughness = 0.05
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gl := t.hall_side(half + 0.15)
	for k: int in StationTrack.STUDIO_SEGS:
		quad(gst, _v(gl[k], 1.2), _v(gl[k + 1], 1.2), _v(gl[k + 1], HALL_H), _v(gl[k], HALL_H), Color.WHITE)
	gst.generate_normals()
	var g := Toon.add(self, gst.commit(), glass, Transform3D.IDENTITY, "StudioGlass")
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Floor: one polygon between the two wall lines, the newsroom checker in
	# world space, with guide stripes that turn square at the corners too.
	var poly := _hall_poly(half)
	var fl := _flat(poly, 0.03, floors["station"], "Floor_station", true)
	body_for(fl, "road")
	for s: float in [-1.0, 1.0]:
		var a := t.hall_side((half - 0.9) * s)
		var b := t.hall_side((half - 1.3) * s)
		for k in n - 1:
			quad(_deco, _v(a[k], 0.045), _v(a[k + 1], 0.045), _v(b[k + 1], 0.045), _v(b[k], 0.045), MONITOR if s < 0.0 else Color("e2433b"))
	# Ceiling, and the roof seen from outside.
	var c := _flat(_hall_poly(half + WALL_T), HALL_H, two_sided(Color("1b2440")), "Ceiling", false)
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var roof := _flat(_hall_poly(half + WALL_T + 0.4), HALL_H + 0.05, Toon.mat(Color("4a5470"), 2.0), "Roof", true)
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Light panels down each straight, and a square one in every corner.
	var glow := Toon.mat(Color("eaf4ff"), 0.0, 0.0, 0.9)
	for k in n - 1:
		var a2 := t.hall[k]
		var b2 := t.hall[k + 1]
		var d := (b2 - a2).normalized()
		var length := a2.distance_to(b2)
		var basis := Basis.looking_at(Vector3(d.x, 0, d.y), Vector3.UP)
		var along := 4.0
		while along < length - 3.0:
			var p := a2 + d * along
			var lp := Toon.add(self, Toon.box(Vector3(1.4, 0.04, 3.2)), glow, Transform3D(basis, _v(p, HALL_H - 0.03)), "LightPanel")
			lp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			along += 6.0
	for k in range(1, n - 1):
		var sq := Toon.add(self, Toon.box(Vector3(3.0, 0.04, 3.0)), glow, Transform3D(Basis.looking_at(Vector3(1, 0, 0), Vector3.UP), _v(t.hall[k], HALL_H - 0.03)), "LightPanel")
		sq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _v(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## One hall wall segment k between two mitred lines.
func _hall_wall(k: int, inner: PackedVector2Array, outer: PackedVector2Array, h: float, in_col: Color, out_col: Color, top: Color) -> void:
	var a := inner[k]
	var b := inner[k + 1]
	var c := outer[k]
	var d := outer[k + 1]
	quad(_solid, _v(a, -0.5), _v(b, -0.5), _v(b, h), _v(a, h), in_col)
	quad(_solid, _v(a, h), _v(b, h), _v(d, h), _v(c, h), top)
	quad(_solid, _v(c, h), _v(d, h), _v(d, -0.5), _v(c, -0.5), out_col)


func _hall_paint(k: int, face: PackedVector2Array, y0: float, y1: float, col: Color) -> void:
	quad(_deco, _v(face[k], y0), _v(face[k + 1], y0), _v(face[k + 1], y1), _v(face[k], y1), col)


## The hall outline `lat` metres either side: left line out, right line back.
func _hall_poly(lat: float) -> PackedVector2Array:
	var poly := t.hall_side(-lat)
	var right := t.hall_side(lat)
	right.reverse()
	poly.append_array(right)
	return poly


## A flat polygon at height y, UV = world x/z metres.
func _flat(poly: PackedVector2Array, y: float, mat: Material, node_name: String, facing_up: bool) -> MeshInstance3D:
	var tris := Geometry2D.triangulate_polygon(poly)
	if tris.is_empty():
		push_warning("%s outline would not triangulate" % node_name)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := Vector3.UP if facing_up else Vector3.DOWN
	for k in range(0, tris.size(), 3):
		var a := poly[tris[k]]
		var b := poly[tris[k + 1]]
		var c := poly[tris[k + 2]]
		# Wind each triangle so it faces the way asked, whichever way the
		# triangulator returned it.
		if ((b - a).cross(c - a) > 0.0) != facing_up:
			var sw := b
			b = c
			c = sw
		for q: Vector2 in [a, b, c]:
			st.set_normal(n)
			st.set_uv(q)
			st.add_vertex(_v(q, y))
	return Toon.add(self, st.commit(), mat, Transform3D.IDENTITY, node_name)


## Path and ballpark: the green padded outfield fence on the left (with a
## yellow home-run line), a rail on the right of the path, bleacher fronts on
## the right round the warning track.
func _build_path_and_park_walls() -> void:
	for run: PackedInt32Array in runs(["path", "park"]):
		wall(run, -1.0, 2.4, PAD_GREEN, PAD_GREEN.darkened(0.2), GOLD, -1.0, 0.5)
		paint(run, -1.0, 2.2, 2.4, GOLD)
	for run: PackedInt32Array in runs(["path"]):
		wall(run, 1.0, 1.0, Color("9aa3b5"), Color("9aa3b5"), Color("d6dde8"), -1.0, 0.25)
	for run: PackedInt32Array in runs(["park"]):
		wall(run, 1.0, 1.3, NAVY, NAVY, Color("e9ecf2"), -1.0, 0.4)
		paint(run, 1.0, 0.95, 1.1, GOLD)


## Locker room: a low tunnel in the home team's colours.
func _build_locker_walls() -> void:
	for run: PackedInt32Array in runs(["locker"]):
		for s: float in [-1.0, 1.0]:
			wall(run, s, LOCKER_H, Color("d7dbe4"), Color("9aa0ad"), Color("9aa0ad"))
			paint(run, s, 0.0, 0.3, Color("2a2a32"))
			paint(run, s, LOCKER_H - 0.5, LOCKER_H - 0.3, HOME_A)
		var c := ribbon(run, -half - WALL_T, half + WALL_T, LOCKER_H, two_sided(Color("c3c8d2")), "LockerCeiling", false)
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _commit_walls() -> void:
	_solid.generate_normals()
	var mesh := _solid.commit()
	var mi := Toon.add(self, mesh, _vc_mat, Transform3D.IDENTITY, "Walls")
	body_for(mi, "wall")
	_deco.generate_normals()
	Toon.add(self, _deco.commit(), _vc_mat, Transform3D.IDENTITY, "WallPaint")


# --- Ground ------------------------------------------------------------------------

func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("62b548")
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mi := Toon.add(self, plane, mat, Transform3D(Basis(), Vector3(0, -0.02, 0)), "Grass")
	var body := StaticBody3D.new()
	body.set_meta("surface", "offroad")
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	mi.add_child(body)
