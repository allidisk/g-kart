class_name Track
extends Node3D
## Builds a race track from a list of control points: a smooth closed road,
## kerbs, walls, a grass field (off-road, slows you down), raised sections
## with earth sides, a start line, ramps, boost pads and scenery.
##
## Each control point is [x, y, z, walls] in metres. walls: 0 none, 1 left,
## 2 right, 3 both (left/right as you drive). Your track drawings become one
## of these lists.

const ROAD_SHADER := preload("res://shaders/road.gdshader")

@export var road_width := 14.0
@export var wall_height := 0.9
@export var sample_spacing := 1.5
## How far the CPUs' racing line keeps off the walls.
@export var line_margin := 5.0

var control_points: Array = []
## Dense centre line (local space), evenly spaced, not repeating the first point.
var points: PackedVector3Array = []
var rights: PackedVector3Array = []
var walls: PackedInt32Array = []
var curve: Curve3D

## Point-to-point tracks (one run, never loops): the finish line's offset
## (metres from the start line). The laps are gates splitting 0..open_finish
## evenly. The curve still closes, but the stretch from open_end (the end of
## the run-out past the finish) back round to the grid is hidden: no road,
## never driven. -1 = an ordinary loop.
var open_finish := -1.0
var open_end := -1.0
## Out of bounds (see Race._out_of_bounds): landing more than fall_limit
## metres below the road gets you rescued, and so does straying more than
## stray_limit metres from it. -1 = off (most tracks: walls keep you in).
var fall_limit := -1.0
var stray_limit := -1.0
## Beside the road (on the rough) and lower than it by more than this: rescued
## too. For raised roads you can't drive back up onto from the side. -1 = off.
var edge_limit := -1.0
## Tidy the inside of tight bends (see edge): the road's edge and its walls go
## round them in one smooth curve instead of folding over themselves.
var round_edges := false
## Anything that falls below this (local y) is gone: karts go back on the
## track, items vanish. Deep tracks set it lower.
var kill_y := -30.0
var _ramps: Array = []
var _pads: Array = []


## A ramp: [offset along track (m), lane (m right of centre), width, length, height]
func add_ramp(offset: float, lane: float, width: float, length: float, height: float) -> void:
	_ramps.append([offset, lane, width, length, height])


## A boost pad: [offset, lane]
func add_boost_pad(offset: float, lane: float) -> void:
	_pads.append([offset, lane])


func build() -> void:
	_sample()
	_build_road()
	_build_walls()
	_build_ground()
	_build_start_line()
	for r: Array in _ramps:
		_build_ramp(r[0], r[1], r[2], r[3], r[4])
	for p: Array in _pads:
		_build_pad(p[0], p[1])


## Rows of item boxes: [fraction of the lap, [lanes (m right of centre)]].
func item_rows() -> Array:
	return [[0.2, [-8.0, -4.0, 0.0, 4.0, 8.0]], [0.7, [-8.0, -4.0, 0.0, 4.0, 8.0]]]


## Anywhere else this track has no way back onto the road from (see
## Race._out_of_bounds). `here`: the kart, track-local; `off`: the road nearest it.
func cut_off(_here: Vector3, _off: float) -> bool:
	return false


## Somewhere solid well above or below the road that you're meant to be on (a
## shortcut over a roof): Race's "wrong level" rescue leaves you be.
func level_ok(_here: Vector3) -> bool:
	return false


## Called once the race has its karts (for tracks with things going on).
func attach(_race: Node) -> void:
	pass


## Wall outlines in local XZ metres (closed polygons), for the CPUs to measure
## how much road there really is. Empty = assume road_width all the way round.
func wall_outlines() -> Array[PackedVector2Array]:
	return []


## Sample i is over a gap (a jump): no road or walls there. Default: none.
func is_gap(_i: int) -> bool:
	return false


## Measured road either side of sample i (left, right metres), for tracks
## whose walls are not just road_width/2 out (square corners). ZERO = default.
func road_extent(_i: int) -> Vector2:
	return Vector2.ZERO


## Offset of the centre line nearest a track-local point. With a `hint`
## (where it was a moment ago) only the stretch around it is searched, so a
## kart under an overpass or at a crossroads doesn't jump to the other road.
func closest_offset(local: Vector3, hint := -1.0) -> float:
	if hint < 0.0:
		return curve.get_closest_offset(local)
	var total := length()
	var best := hint
	var bd := INF
	var o := -60.0
	while o <= 60.0:
		var off := fposmod(hint + o, total)
		var d := curve.sample_baked(off).distance_squared_to(local)
		if d < bd:
			bd = d
			best = off
		o += 1.0
	return best


## Offset of the centre-line point nearest `local`, with no idea where it was
## before (items). Stacked tracks keep it to the same floor.
func nearest_offset(local: Vector3) -> float:
	return curve.get_closest_offset(local)


func length() -> float:
	return curve.get_baked_length()


func is_open() -> bool:
	return open_finish > 0.0


## Open tracks: where lap gate `g` (1..laps-1) is, metres down the run. Evenly
## spaced unless a track has its own (the dungeon's laps end at its trapdoors).
func lap_gate(g: int, laps: int) -> float:
	return open_finish * g / laps


## Stacked tracks: which floor the road is on at `offset` (the minimap shows
## only the floor you're on). 0 everywhere for ordinary tracks.
func map_floor(_offset: float) -> int:
	return 0


## Open tracks: an offset as metres down the run (the grid, behind the start
## line on the far end of the closed curve, comes out negative).
func open_unwrap(off: float) -> float:
	return off - length() if off > open_end else off


## Open tracks: where the n-th finisher parks (track-local), three across in
## rows down the run-out past the finish line (winners furthest in, so later
## finishers never have to squeeze past anyone parked).
func park_spot(n: int) -> Vector3:
	var off := open_finish + 45.0 + maxf(3.0 - floorf(n / 3.0), 0.0) * 9.0
	return point_at(off, (n % 3 - 1) * 5.5)


## Sample i belongs on the minimap (open tracks hide their return stretch).
func on_map(i: int) -> bool:
	if not is_open():
		return true
	var o := float(i) / points.size() * length()
	return o <= open_end or o >= length() - 120.0


## Point on the centre line `offset` metres from the start, moved `lane` metres right.
func point_at(offset: float, lane := 0.0) -> Vector3:
	var o := fposmod(offset, length())
	var p := curve.sample_baked(o)
	var q := curve.sample_baked(fposmod(o + 1.0, length()))
	var fwd := (q - p)
	fwd.y = 0.0
	var right := fwd.normalized().cross(Vector3.UP)
	return p + right * lane


## Transform at `offset` (looking along the track), for spawning karts.
func transform_at(offset: float, lane := 0.0) -> Transform3D:
	var p := point_at(offset, lane)
	var q := point_at(offset + 2.0, lane)
	var t := Transform3D.IDENTITY.looking_at(Vector3(q.x - p.x, 0.0, q.z - p.z), Vector3.UP)
	t.origin = p + Vector3.UP * 0.3
	return global_transform * t


# --- Sampling ----------------------------------------------------------------------

func _sample() -> void:
	var cps: Array[Vector3] = []
	var cw: Array[int] = []
	for c: Array in control_points:
		cps.append(Vector3(c[0], c[1], c[2]))
		cw.append(int(c[3]) if c.size() > 3 else 0)
	var n := cps.size()
	# Dense Catmull-Rom, closed.
	var dense: Array[Vector3] = []
	var dense_w: Array[int] = []
	for i in n:
		var p0 := cps[(i - 1 + n) % n]
		var p1 := cps[i]
		var p2 := cps[(i + 1) % n]
		var p3 := cps[(i + 2) % n]
		for k in 24:
			var t := k / 24.0
			dense.append(_catmull(p0, p1, p2, p3, t))
			dense_w.append(cw[i] if t < 0.5 else cw[(i + 1) % n])
	# Even spacing.
	points.clear()
	walls.clear()
	var total := 0.0
	var lens: Array[float] = [0.0]
	for i in dense.size():
		total += dense[i].distance_to(dense[(i + 1) % dense.size()])
		lens.append(total)
	var count := int(total / sample_spacing)
	var j := 0
	for s in count:
		var d := total * s / count
		while lens[j + 1] < d:
			j += 1
		var seg := lens[j + 1] - lens[j]
		var f := (d - lens[j]) / seg if seg > 0.0 else 0.0
		points.append(dense[j].lerp(dense[(j + 1) % dense.size()], f))
		walls.append(dense_w[j])
	rights.clear()
	var m := points.size()
	for i in m:
		var t := points[(i + 1) % m] - points[(i - 1 + m) % m]
		t.y = 0.0
		rights.append(t.normalized().cross(Vector3.UP))
	curve = Curve3D.new()
	curve.bake_interval = 0.5
	for p in points:
		curve.add_point(p)
	curve.add_point(points[0])


static func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


# --- Edges -----------------------------------------------------------------------

## Where the inside of a bend is tighter than this share of its middle, it's
## cut off and rounded: an arc of about EDGE_ROUND m radius, starting at most
## EDGE_LEG metres either side of the corner.
const EDGE_TIGHT := 0.35
const EDGE_ROUND := 3.8
const EDGE_LEG := 24.0
var _edges := {}


## Sample i's point on the line `out` metres from the middle of the road, side
## s (-1 left, 1 right). On a bend tighter than `out`, points straight out
## from the middle cross over each other, and a fence through them doubles
## back in spikes sticking out into the road. With round_edges the crossed part
## is cut off and a curve put in its place (which opens the corner up a little).
func edge(i: int, s: float, out: float) -> Vector3:
	if not round_edges:
		return points[i] + rights[i] * out * s
	var key := "%d %.3f" % [int(s), out]
	if not _edges.has(key):
		_edges[key] = _tidy_edge(s, out)
	return (_edges[key] as PackedVector3Array)[i]


func _tidy_edge(s: float, out: float) -> PackedVector3Array:
	var m := points.size()
	var line := PackedVector3Array()
	for i in m:
		line.append(points[i] + rights[i] * out * s)
	# Which points are no good: bunched up or running backwards, or nearer to
	# another bit of this bend than the edge should be.
	var bad := PackedByteArray()
	bad.resize(m)
	var step := length() / m
	var reach := int(out * 3.5 / step)
	for i in m:
		var k := (i + 1) % m
		var along := points[k] - points[i]
		if (line[k] - line[i]).dot(along) < EDGE_TIGHT * along.length_squared():
			bad[i] = 1
			bad[k] = 1
			continue
		for j in range(-reach, reach + 1):
			var p := points[posmod(i + j, m)]
			if Vector2(p.x - line[i].x, p.z - line[i].z).length() < out - 0.1:
				bad[i] = 1
				break
	var start := bad.find(0)
	if start < 0:
		return line
	# Runs of bad points (a few good ones between two runs don't count).
	var runs := []
	var i := 0
	while i < m:
		if bad[(start + i) % m]:
			var from := i
			var to := i
			var gap := 0
			while i < m and gap < int(4.0 / step) + 1:
				if bad[(start + i) % m]:
					to = i
					gap = 0
				else:
					gap += 1
				i += 1
			runs.append([from, to])
		i += 1
	var tidy := line.duplicate()
	for n in runs.size():
		# Back along both sides of the corner, not into the next one.
		var before: int = runs[n - 1][1] - (m if n == 0 else 0)
		var after: int = runs[(n + 1) % runs.size()][0] + (m if n == runs.size() - 1 else 0)
		var a: int = runs[n][0] - 1
		var b: int = runs[n][1] + 1
		var corner := (line[posmod(start + a, m)] + line[posmod(start + b, m)]) * 0.5
		var pa := Vector3.ZERO
		var pb := Vector3.ZERO
		var ta := Vector3.ZERO   # which way the edge runs into the corner, and out of it
		var tb := Vector3.ZERO
		var turn := 0.0
		while true:
			pa = line[posmod(start + a, m)]
			pb = line[posmod(start + b, m)]
			ta = (pa - line[posmod(start + a - 1, m)]).normalized()
			tb = (line[posmod(start + b + 1, m)] - pb).normalized()
			turn = ta.angle_to(tb)
			if pa.distance_to(pb) >= 2.0 * EDGE_ROUND * sin(turn * 0.5):
				break
			# Out a little further, whichever side is nearer the corner.
			var da := pa.distance_to(corner) if a - 2 > (a + before) / 2 else INF
			var db := pb.distance_to(corner) if b + 2 < (b + after) / 2 else INF
			if minf(da, db) > EDGE_LEG:
				break
			if da <= db:
				a -= 1
			else:
				b += 1
		# A round curve from one to the other.
		var pull := pa.distance_to(pb) / (2.0 * maxf(sin(turn * 0.5), 0.1)) * 4.0 / 3.0 * tan(turn * 0.25)
		for k in range(a, b + 1):
			var t := float(k - a) / (b - a)
			var q := pa.bezier_interpolate(pa + ta * pull, pb - tb * pull, pb, t)
			q.y = points[posmod(start + k, m)].y
			tidy[posmod(start + k, m)] = q
	return tidy


# --- Road --------------------------------------------------------------------------

func _build_road() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m := points.size()
	var half := road_width * 0.5
	var along := 0.0
	for i in m + 1:
		var k := i % m
		if i > 0:
			along += points[k].distance_to(points[i - 1])
		var lift := Vector3.UP * 0.03
		# (UV2.x: how wide the road really is here, a rounded corner's more.)
		var wide := Vector2(edge(k, -1.0, half).distance_to(edge(k, 1.0, half)), 0.0)
		st.set_uv2(wide)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, along))
		st.add_vertex(edge(k, -1.0, half) + lift)
		st.set_normal(Vector3.UP)
		st.set_uv2(wide)
		st.set_uv(Vector2(1.0, along))
		st.add_vertex(edge(k, 1.0, half) + lift)
	for i in m:
		if is_gap(i) or is_gap((i + 1) % m):
			continue
		var a := i * 2
		st.add_index(a)
		st.add_index(a + 2)
		st.add_index(a + 3)
		st.add_index(a)
		st.add_index(a + 3)
		st.add_index(a + 1)
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = ROAD_SHADER
	mat.set_shader_parameter("road_width", road_width)
	var mi := Toon.add(self, mesh, mat, Transform3D.IDENTITY, "Road")
	_static_body(mi, mesh, "road")

	# Earth sides under raised road.
	var sides := SurfaceTool.new()
	sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in m:
		var k2 := (i + 1) % m
		if points[i].y < 0.2 and points[k2].y < 0.2:
			continue
		for s: float in [-1.0, 1.0]:
			var a := points[i] + rights[i] * half * s + Vector3.UP * 0.03
			var b := points[k2] + rights[k2] * half * s + Vector3.UP * 0.03
			var a2 := Vector3(a.x, -0.5, a.z)
			var b2 := Vector3(b.x, -0.5, b.z)
			_quad(sides, a, b, b2, a2)
	sides.generate_normals()
	var side_mesh := sides.commit()
	if side_mesh.get_surface_count() > 0:
		var smat := Toon.mat(Color("b07a4a"), 2.0)
		var sm := Toon.add(self, side_mesh, smat, Transform3D.IDENTITY, "RoadSides")
		sm.material_override = _double_sided(Color("b07a4a"))


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)


func _double_sided(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


func _static_body(mi: MeshInstance3D, mesh: Mesh, surface: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape() as ConcavePolygonShape3D
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)
	return body


# --- Walls -------------------------------------------------------------------------

func _build_walls() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m := points.size()
	var half := road_width * 0.5 + 0.25
	var thick := 0.5
	var red := Color("e8423a")
	var white := Color("f4f1e8")
	for i in m:
		var k := (i + 1) % m
		if is_gap(i) or is_gap(k):
			continue
		for side in [1, 2]:
			if not (walls[i] & side) or not (walls[k] & side):
				continue
			var s := -1.0 if side == 1 else 1.0
			var col := red if (i / 2) % 2 == 0 else white
			st.set_color(col)
			var a := edge(i, s, half)
			var b := edge(k, s, half)
			var ao := edge(i, s, half + thick)
			var bo := edge(k, s, half + thick)
			var up := Vector3.UP * wall_height
			var down := Vector3.DOWN * 0.6
			_quad(st, a + down, b + down, b + up, a + up)        # inner face
			_quad(st, a + up, b + up, bo + up, ao + up)          # top
			_quad(st, ao + up, bo + up, bo + down, ao + down)    # outer face
	st.generate_normals()
	var mesh := st.commit()
	if mesh.get_surface_count() == 0:
		return
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mi := Toon.add(self, mesh, mat, Transform3D.IDENTITY, "Walls")
	_static_body(mi, mesh, "wall")


# --- Ground ------------------------------------------------------------------------

func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("6cc04a")
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mi := Toon.add(self, plane, mat, Transform3D(Basis(), Vector3(0, -0.02, 0)), "Grass")
	var body := StaticBody3D.new()
	body.set_meta("surface", "offroad")
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	mi.add_child(body)


# --- Start line, ramps, pads -------------------------------------------------------

func _build_start_line() -> void:
	var t := transform_at(0.0)
	t.origin.y = point_at(0.0).y + 0.05
	var root := Node3D.new()
	root.name = "StartLine"
	root.transform = global_transform.affine_inverse() * t
	add_child(root)
	var black := Toon.mat(Color("1c1c22"), 0.0)
	var whitem := Toon.mat(Color("fafafa"), 0.0)
	var cells := 14
	var cw := road_width / cells
	for row in 2:
		for i in cells:
			var m := black if (i + row) % 2 == 0 else whitem
			Toon.add(root, Toon.box(Vector3(cw, 0.02, cw)), m,
				Transform3D(Basis(), Vector3(-road_width * 0.5 + cw * (i + 0.5), 0, (row - 0.5) * cw)))
	# Arch.
	var post := Toon.mat(Color("ffd23f"), 3.0, 0.5)
	var banner := Toon.mat(Color("3a7bff"), 3.0)
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.tube(0.3, 0.35, 7.0, 12), post, Transform3D(Basis(), Vector3(s * (road_width * 0.5 + 1.0), 3.5, 0)))
		Toon.add(root, Toon.ball(0.5), post, Transform3D(Basis(), Vector3(s * (road_width * 0.5 + 1.0), 7.2, 0)))
	Toon.add(root, Toon.soft_box(Vector3(road_width + 2.0, 1.6, 0.4), 6.0), banner, Transform3D(Basis(), Vector3(0, 6.2, 0)))
	var label := Label3D.new()
	label.text = "G-Kart"
	label.font = UIStyle.LOGO_FONT
	label.font_size = 190
	label.double_sided = false   # each face gets its own label; never show one mirrored
	label.outline_size = 32
	label.modulate = Color("ffd23f")
	label.outline_modulate = Color("1b1b40")
	label.pixel_size = 0.008
	label.position = Vector3(0, 6.2, 0.25)   # +Z face (Label3D reads from +Z)
	root.add_child(label)
	var label2 := label.duplicate() as Label3D
	label2.position = Vector3(0, 6.2, -0.25)
	label2.rotation.y = PI
	root.add_child(label2)


func _build_ramp(offset: float, lane: float, width: float, length: float, height: float) -> void:
	var t := global_transform.affine_inverse() * transform_at(offset, lane)
	t.origin.y = point_at(offset, lane).y + 0.03
	# A wedge: rises toward -Z (the driving direction).
	var hw := width * 0.5
	var verts := PackedVector3Array([
		Vector3(-hw, 0, 0), Vector3(hw, 0, 0), Vector3(hw, 0, -length), Vector3(-hw, 0, -length),
		Vector3(-hw, height, -length), Vector3(hw, height, -length)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st, verts[0], verts[4], verts[5], verts[1])  # slope
	_quad(st, verts[3], verts[2], verts[5], verts[4])  # back face
	for tri in [[verts[0], verts[3], verts[4]], [verts[1], verts[5], verts[2]]]:
		for v: Vector3 in tri:
			st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	var mat := _double_sided(Color("ffb12b"))
	var mi := Toon.add(self, mesh, mat, t, "Ramp")
	var body := StaticBody3D.new()
	body.set_meta("surface", "road")
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = verts
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)
	# Chevrons on the slope.
	var chev := Toon.mat(Color("ffffff"), 0.0)
	for i in 3:
		var z := -length * (0.25 + i * 0.25)
		var y := height * (0.25 + i * 0.25) + 0.03
		Toon.add(mi, Toon.box(Vector3(width * 0.6, 0.02, 0.35)), chev,
			Transform3D(Basis(Vector3.RIGHT, atan2(height, length)), Vector3(0, y, z)))


func _build_pad(offset: float, lane: float) -> void:
	var t := global_transform.affine_inverse() * transform_at(offset, lane)
	t.origin.y = point_at(offset, lane).y + 0.05
	var root := Node3D.new()
	root.name = "BoostPad"
	root.transform = t
	add_child(root)
	var base := Toon.mat(Color("2a2140"), 2.0)
	var glow := Toon.mat(Color("ffcf3a"), 0.0, 0.0, 1.2)
	Toon.add(root, Toon.soft_box(Vector3(3.2, 0.06, 4.2), 6.0), base)
	for i in 3:
		var arrow := Node3D.new()
		arrow.position = Vector3(0, 0.05, 1.2 - i * 1.2)
		root.add_child(arrow)
		for s: float in [-1.0, 1.0]:
			Toon.add(arrow, Toon.box(Vector3(1.4, 0.03, 0.3)), glow,
				Transform3D(Basis(Vector3.UP, -s * 0.6), Vector3(s * 0.5, 0, 0)))   # (tip forward, -Z)
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.2, 1.5, 4.2)
	cs.shape = box
	cs.position.y = 0.6
	area.add_child(cs)
	root.add_child(area)
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is Kart:
			(b as Kart).give_boost(1.2))
