class_name MountainTrack
extends Track
## Mount Bingit (Bingit Hockey's world, a bright winter day; Claude's design,
## approved by the user): one run down the mountain, never looping. The
## "laps" are gates along the way, so three laps is the whole descent:
## lap 1 from the summit down the ridge's sweepers and across the frozen lake
## (pond hockey going on), lap 2 down the forest switchbacks to the ski jump
## over the creek gully, the final lap through the avalanche shed and the
## village streets to the finish at the lodge plaza.
##
## Points are [x, z, height, zone, walls] in metres (x east, z south), in
## driving order from the start line. The curve still closes (the engine is
## built round loops): past the plaza's run-out it climbs away into the sky
## and back to the summit's run-in behind the grid, a stretch with no road
## that nobody ever drives (see Track.open_finish).

const CORNER_R := 26.0
const HAIRPIN_R := 30.0
const ZONES := ["ridge", "lake", "forest", "jump", "gap", "shed", "village", "plaza", "hidden"]
const PTS := [
	# The summit start, then the ridge's long sweepers.
	[520, 0, 170, "ridge", 3], [400, 0, 167, "ridge", 3], [330, -14, 163, "ridge", 3],
	[255, 18, 157, "ridge", 3], [205, 85, 151, "ridge", 3], [150, 124, 146, "ridge", 3],
	# Across the frozen lake (open ice either side).
	[110, 150, 142, "lake", 0], [-20, 168, 142, "lake", 0], [-150, 180, 142, "lake", 0],
	# Off the shore into the trees, then the switchbacks.
	[-230, 196, 140, "forest", 3], [-440, 240, 136, "forest", 3],
	[-515, 240, 134, "forest", 3], [-515, 316, 128, "forest", 3],
	[-10, 316, 120, "forest", 3], [-10, 396, 114, "forest", 3],
	[-515, 396, 106, "forest", 3], [-515, 476, 100, "forest", 3],
	# The ski jump: run-up, the lip, over the creek gully, the landing.
	[-330, 476, 92, "jump", 3], [-196, 476, 85, "jump", 3],
	[-180, 476, 85.6, "gap", 0], [-162, 476, 81.5, "gap", 0],
	[-150, 476, 79.0, "forest", 3], [-135, 476, 76.5, "forest", 3], [-60, 478, 72, "forest", 3],
	# The avalanche shed, then down into the village to the lodge plaza.
	[40, 482, 67, "shed", 3], [200, 488, 58, "shed", 3],
	[290, 500, 54, "village", 3], [400, 548, 48, "village", 3], [440, 610, 45, "village", 3],
	[470, 660, 43, "plaza", 3], [478, 720, 43, "plaza", 3], [482, 770, 43, "plaza", 3],
	# (Hidden: up and away, back round behind the summit.)
	[486, 860, 60, "hidden", 0], [700, 1000, 300, "hidden", 0], [1100, 600, 420, "hidden", 0],
	[1100, 0, 400, "hidden", 0], [800, 0, 230, "hidden", 0],
	# The summit's run-in, behind the grid.
	[690, 0, 170, "ridge", 3], [620, 0, 170, "ridge", 3],
]
## The frozen lake (an ellipse: centre, radii) and its ice height.
const LAKE_C := Vector2(-20, 168)
const LAKE_R := Vector2(165, 62)
const LAKE_Y := 142.0
## The ski jump's kick off the lip: up (m/s) and float time.
const JUMP_UP := 8.0
const JUMP_FLOAT := 0.55

var zones: PackedStringArray = []
var scenery: Node3D
var gap_from := 0.0
var gap_to := 0.0
var _race: Node
var _jumped := {}
var _log := OS.get_cmdline_user_args().has("--racelog")


func _init() -> void:
	road_width = 16.0
	line_margin = 3.5
	wall_height = 1.6   # (taller than the fences you see: no hopping over them)
	fall_limit = 4.0   # (short of the ski jump, down in the gully)
	var raw: Array = []
	for n: Array in PTS:
		raw.append([Vector3(float(n[0]), float(n[2]), float(n[1])), str(n[3]), int(n[4])])
	control_points = _densify(_fillet(raw), 5.0)


## Round each corner to an arc (hairpins tighter, as much as the legs allow).
func _fillet(raw: Array) -> Array:
	var out: Array = []
	var n := raw.size()
	for i in n:
		var a: Vector3 = raw[(i - 1 + n) % n][0]
		var b: Vector3 = raw[i][0]
		var c: Vector3 = raw[(i + 1) % n][0]
		var zone: String = raw[i][1]
		var flag := int(raw[i][2]) | (ZONES.find(zone) << 4)
		var d1 := Vector2(b.x - a.x, b.z - a.z)
		var d2 := Vector2(c.x - b.x, c.z - b.z)
		var turn := absf(d1.angle_to(d2))
		if turn < 0.1 or zone == "hidden" or zone == "gap":
			out.append([b.x, b.y, b.z, flag])
			continue
		var radius := HAIRPIN_R if zone == "forest" and turn > 1.2 else CORNER_R
		var t := minf(radius * tan(turn * 0.5), 0.48 * minf(d1.length(), d2.length()))
		var p1 := Vector2(b.x, b.z) - d1.normalized() * t
		var p2 := Vector2(b.x, b.z) + d2.normalized() * t
		var r := t / tan(turn * 0.5)
		var nrm := d1.normalized().orthogonal()
		if nrm.dot(d2) < 0.0:
			nrm = -nrm
		var centre := p1 + nrm * r
		var a1 := (p1 - centre).angle()
		var sweep := angle_difference(a1, (p2 - centre).angle())
		# Heights: ease from the leg before into the leg after.
		var ya := lerpf(b.y, a.y, t / maxf(d1.length(), 0.01))
		var yc := lerpf(b.y, c.y, t / maxf(d2.length(), 0.01))
		for k in 7:
			var q := centre + Vector2.from_angle(a1 + sweep * k / 6.0) * r
			out.append([q.x, lerpf(ya, yc, k / 6.0), q.y, flag])
	return out


## Fill long straights with points `step` apart (no spline overshoot).
func _densify(pts: Array, step: float) -> Array:
	var out: Array = []
	var n := pts.size()
	for i in n:
		var a: Array = pts[i]
		var b: Array = pts[(i + 1) % n]
		out.append(a)
		if (int(a[3]) >> 4) == ZONES.find("hidden"):
			continue
		var pa := Vector3(a[0], a[1], a[2])
		var pb := Vector3(b[0], b[1], b[2])
		var count := int(floor(Vector2(pb.x - pa.x, pb.z - pa.z).length() / step))
		for k in range(1, count):
			var q := pa.lerp(pb, float(k) / count)
			out.append([q.x, q.y, q.z, a[3]])
	return out


func build() -> void:
	_sample()
	_build_road()
	_build_walls()
	_build_ground()
	_build_start_line()
	# Things on the long straights (all drive-over-able: the CPUs don't
	# steer round solid things in the road).
	# The ridge: a mogul field after the first straight.
	for k in 4:
		_mogul(off_near(440.0, 0.0) + k * 15.0)
	# The lake: a pair of kicker ramps mid-ice.
	_kicker(off_near(-10.0, 168.0), -4.5)
	_kicker(off_near(-60.0, 172.0), 4.5)
	# Into the trees: pads.
	add_boost_pad(off_near(-330.0, 218.0), -3.5)
	add_boost_pad(off_near(-330.0, 218.0), 3.5)
	# Switchback leg B (east, under the ski lift): ramps either side, pads.
	_kicker(off_near(-400.0, 316.0), -4.5)
	_kicker(off_near(-160.0, 316.0), 4.5)
	add_boost_pad(off_near(-70.0, 316.0), -3.5)
	add_boost_pad(off_near(-70.0, 316.0), 3.5)
	# Leg C (west): moguls, then pads.
	for k in 5:
		_mogul(off_near(-150.0, 396.0) + k * 15.0)
	add_boost_pad(off_near(-420.0, 396.0), 0.0)
	# The village: a last kicker on the way into town.
	_kicker(off_near(345.0, 520.0), 0.0)
	# Two pads on the run-up, so everyone clears the gully.
	add_boost_pad(gap_from - 70.0, -3.5)
	add_boost_pad(gap_from - 70.0, 3.5)
	for p: Array in _pads:
		_build_pad(p[0], p[1])
	var cls: Variant = load("res://tracks/mountain/mountain_scenery.gd")
	scenery = (cls as GDScript).new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)


## Sample, read zones, smooth the heights a touch, and find the finish (the
## start of the plaza's last straight) and the end of the run-out.
func _sample() -> void:
	super._sample()
	var m := points.size()
	zones.resize(m)
	for i in m:
		zones[i] = ZONES[clampi(walls[i] >> 4, 0, ZONES.size() - 1)]
		if zones[i] == "lake":
			var p := points[i]
			p.y = LAKE_Y
			points[i] = p
	var step := length_of(points) / m
	for i in m:
		var z := zones[i]
		var prev := zones[(i - 1 + m) % m]
		if z == "gap" and prev != "gap":
			gap_from = i * step
		if z != "gap" and prev == "gap":
			gap_to = i * step
		if z == "hidden" and prev != "hidden":
			open_end = i * step
	# The finish: 50 m into the plaza; past it, the rest is run-out.
	open_finish = zone_span_in("plaza", step).x + 50.0
	curve = Curve3D.new()
	curve.bake_interval = 0.5
	for p in points:
		curve.add_point(p)
	curve.add_point(points[0])


static func length_of(pts: PackedVector3Array) -> float:
	var t := 0.0
	for i in pts.size():
		t += pts[i].distance_to(pts[(i + 1) % pts.size()])
	return t


func zone_span_in(z: String, step: float) -> Vector2:
	var from := -1.0
	for i in points.size():
		if zones[i] == z and from < 0.0:
			from = i * step
		elif zones[i] != z and from >= 0.0:
			return Vector2(from, i * step)
	return Vector2(from, points.size() * step) if from >= 0.0 else Vector2.ZERO


## [from, to] offsets of the first run of zone `z`.
func zone_span(z: String) -> Vector2:
	return zone_span_in(z, length() / points.size())


func zone_at(offset: float) -> String:
	var i := int(fposmod(offset, length()) / length() * points.size()) % points.size()
	return zones[i]


func is_gap(i: int) -> bool:
	return zones.size() > i and (zones[i] == "gap" or zones[i] == "hidden")


## The scenery draws the road (packed snow, the shed's concrete, cobbles);
## this one stays for its collision.
func _build_road() -> void:
	super._build_road()
	var road := get_node_or_null("Road") as MeshInstance3D
	if road:
		road.visible = false
	var sides := get_node_or_null("RoadSides")
	if sides:
		sides.queue_free()


## Walls stay to bump into; the scenery draws snowbanks and fences there.
func _build_walls() -> void:
	super._build_walls()
	var w := get_node_or_null("Walls") as MeshInstance3D
	if w:
		w.visible = false


## The mountainside is the scenery's (a height field round the road).
func _build_ground() -> void:
	pass


## The summit's arch is the usual G-Kart one; the lap gates and the finish
## go up once the race says how many laps there are (attach()).
func attach(race: Node) -> void:
	_race = race
	var laps: int = race.get("laps")
	for g in range(1, laps + 1):
		var off := open_finish * g / laps
		var text := "FINISH" if g == laps else ("FINAL LAP" if g == laps - 1 else "LAP %d" % (g + 1))
		scenery.call("gate", off, text, g == laps)


func item_rows() -> Array:
	var lanes := [-6.0, -3.0, 0.0, 3.0, 6.0]
	var rows: Array = []
	for off: float in [140.0, 520.0, 950.0, 1350.0, 1800.0, 2250.0]:
		rows.append([off / length(), lanes])
	var shed := zone_span("shed")
	if shed != Vector2.ZERO:
		rows.append([(shed.y + 60.0) / length(), lanes])
	return rows


func _physics_process(_delta: float) -> void:
	if _race == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	for k: Kart in _race.karts:
		if k.airborne or now - float(_jumped.get(k, -99.0)) < 3.0:
			continue
		var off: float = _race.info[k].offset if _race.info.has(k) else -1.0
		if off > gap_from - 3.0 and off < gap_from + 1.0 and k.speed > 4.0:
			_jumped[k] = now
			k.launch(JUMP_UP, JUMP_FLOAT)
			if _log:
				print("JUMP %6.2f %s v=%.1f" % [_race.race_time, k.name, k.speed])


# --- Moguls and kickers ----------------------------------------------------------------

## Track offset of the centre-line point nearest (x, z) on the layout.
func off_near(x: float, z: float) -> float:
	var best := INF
	var bi := 0
	for i in points.size():
		if zones[i] == "hidden":
			continue
		var d := Vector2(points[i].x - x, points[i].z - z).length_squared()
		if d < best:
			best = d
			bi = i
	return bi * length() / points.size()


## A frame on the road at `offset`, `lane` right, tilted with the road's grade
## (-Z along the track).
func slope_xf(offset: float, lane: float) -> Transform3D:
	var a := point_at(offset - 2.0, lane)
	var b := point_at(offset + 2.0, lane)
	var fwd := (b - a).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	return Transform3D(Basis(right, up, -fwd), point_at(offset, lane))


## A mogul: a smooth hump of packed snow right across the road (pops you up
## at speed: a chance for a trick).
func _mogul(offset: float) -> void:
	var length := 5.0
	var height := 0.55
	var w := road_width * 0.5 + 0.2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull := PackedVector3Array()
	var steps := 8
	for s in steps:
		var z0 := -length * 0.5 + length * s / steps
		var z1 := -length * 0.5 + length * (s + 1) / steps
		var y0 := height * sin(PI * s / steps) + 0.02
		var y1 := height * sin(PI * (s + 1) / steps) + 0.02
		for v: Vector3 in [Vector3(-w, y0, z0), Vector3(w, y0, z0), Vector3(w, y1, z1), Vector3(-w, y0, z0), Vector3(w, y1, z1), Vector3(-w, y1, z1)]:
			st.add_vertex(v)
		hull.append_array([Vector3(-w, y0, z0), Vector3(w, y0, z0), Vector3(-w, 0.0, z0), Vector3(w, 0.0, z0)])
	hull.append_array([Vector3(-w, 0.0, length * 0.5), Vector3(w, 0.0, length * 0.5), Vector3(-w, 0.02, length * 0.5), Vector3(w, 0.02, length * 0.5)])
	st.generate_normals()
	var mi := Toon.add(self, st.commit(), Toon.mat(Color("e4ecf8"), 2.0), slope_xf(offset, 0.0), "Mogul")
	var body := StaticBody3D.new()
	body.set_meta("surface", "road")
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = hull
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)


## A timber kicker ramp, 5 m wide, `lane` metres right of centre: launches
## you for a trick.
func _kicker(offset: float, lane: float) -> void:
	var w := 2.5
	var length := 7.0
	var height := 1.2
	var verts := PackedVector3Array([
		Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(w, 0, -length), Vector3(-w, 0, -length),
		Vector3(-w, height, -length), Vector3(w, height, -length)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads := [[verts[0], verts[4], verts[5], verts[1]], [verts[3], verts[2], verts[5], verts[4]]]
	for q: Array in quads:
		for v: Vector3 in [q[0], q[1], q[2], q[0], q[2], q[3]]:
			st.add_vertex(v)
	for tri: Array in [[verts[0], verts[3], verts[4]], [verts[1], verts[5], verts[2]]]:
		for v: Vector3 in tri:
			st.add_vertex(v)
	st.generate_normals()
	var xf := slope_xf(offset, lane)
	xf.origin += xf.basis.y * 0.03
	var mi := Toon.add(self, st.commit(), Toon.mat(Color("b07a4a"), 2.0), xf, "Kicker")
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("b07a4a")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mi.material_override = m
	# Snowy lip and yellow chevrons.
	Toon.add(mi, Toon.box(Vector3(w * 2.0 + 0.1, 0.12, 0.6)), Toon.mat(Color("f4f8ff"), 1.5), Transform3D(Basis(), Vector3(0, height + 0.02, -length + 0.3)))
	for i in 3:
		var f := 0.25 + i * 0.25
		Toon.add(mi, Toon.box(Vector3(w * 1.2, 0.02, 0.35)), Toon.mat(Color("ffd23f"), 0.0),
			Transform3D(Basis(Vector3.RIGHT, atan2(height, length)), Vector3(0, height * f + 0.03, -length * f)))
	var body := StaticBody3D.new()
	body.set_meta("surface", "road")
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = verts
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)
