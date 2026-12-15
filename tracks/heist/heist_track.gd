class_name HeistTrack
extends Track
## Heist Highway (Project Echo's museum, at night; the player's drawing).
## Start in the museum's halls, wind through them (passing under the roof
## road three times), take the ramp up through the roof, lap the rooftop
## (a flat crossroads where the ramp comes up), jump off the roof's edge into
## the parking lot, swing round the lot and back in through the front doors.
##
## NAPKIN points are pixels on the drawing (x right, y down); PX turns them
## into metres. Indoors the halls keep the drawing's square 90° corners (walls
## and floor mitred off HALL, like the TV station); only the CPUs' guide line
## is rounded there. Outdoors (roof) corners are rounded to CORNER_R.

const PX := 0.25
const ORIGIN := Vector2(800, 148)
## Roof height (m): the halls' ceiling and the rooftop road.
const ROOF := 7.0
const CORNER_R := 16.0
## Zones (stored in the high bits of each sample's walls flag).
const ZONES := ["hall", "ramp", "roof", "gap", "lot"]
## [x, y, zone] (+ optional height for ramp/gap points), in driving order
## from the start line (heading west along the top hall).
const NAPKIN := [
	[800, 148, "hall"], [732, 146, "hall"], [720, 302, "hall"], [476, 290, "hall"],
	[468, 234, "hall"], [178, 224, "hall"], [165, 420, "hall"], [146, 600, "hall"],
	[154, 808, "hall"], [398, 818, "hall"], [402, 628, "hall"], [688, 628, "hall"],
	[682, 950, "hall"], [1160, 964, "hall"], [1158, 880, "hall"],
	# Up the ramp to the roof.
	[1157, 815, "ramp", 0.0], [1155, 768, "ramp", 0.5], [1153, 722, "roof"],
	# The rooftop: through the crossroads, round the east wing...
	[1150, 485, "roof"], [1488, 480, "roof"], [1470, 712, "roof"],
	# ...back west through the crossroads, round the west wing...
	[1300, 707, "roof"], [1000, 697, "roof"], [840, 690, "roof"], [850, 492, "roof"],
	[548, 490, "roof"], [540, 818, "roof"], [960, 840, "roof"], [1320, 850, "roof"],
	# ...and off the edge.
	[1352, 851, "gap", 0.55], [1384, 852, "gap", 0.0],
	# The parking lot.
	# (A straight to land on, then the drawing's S-bend, moved east to make room.)
	[1418, 854, "lot"], [1452, 855, "lot"], [1486, 857, "lot"], [1514, 870, "lot"],
	[1524, 900, "lot"], [1508, 935, "lot"],
	[1470, 965, "lot"], [1456, 1005, "lot"], [1490, 1036, "lot"], [1560, 1042, "lot"],
	[1640, 1012, "lot"], [1730, 950, "lot"], [1785, 860, "lot"], [1810, 760, "lot"],
	[1800, 700, "lot"], [1760, 660, "lot"], [1710, 628, "lot"], [1680, 575, "lot"],
	[1662, 500, "lot"], [1665, 420, "lot"], [1700, 360, "lot"], [1745, 295, "lot"],
	[1775, 215, "lot"], [1782, 130, "lot"], [1755, 88, "lot"], [1690, 72, "lot"],
	[1600, 85, "lot"], [1530, 125, "lot"], [1460, 200, "lot"], [1420, 245, "lot"],
	[1370, 260, "lot"], [1310, 240, "lot"], [1240, 185, "lot"], [1190, 158, "lot"],
	# In through the front doors.
	[1120, 152, "hall"], [950, 150, "hall"],
]
## The halls as square corridors (napkin px): from just outside the front
## doors, past the start line, through every hall corner, to the corner at
## the foot of the ramp and straight up the ramp to the roof.
const HALL := [
	[1196, 152], [732, 146], [720, 302], [476, 290], [468, 234], [178, 224], [165, 420],
	[146, 600], [154, 808], [398, 818], [402, 628], [688, 628], [682, 950], [1160, 964],
	[1158, 880], [1153, 722],
]
## Where the ramp starts (napkin px): the hall floor stops here.
const RAMP_FOOT := Vector2(1157, 815)
## Extra floor either side of the road in the halls (m): the walls stand at
## road_width / 2 + HALL_SIDE, with room for the exhibits against them.
const HALL_SIDE := 2.0
## Radius (m) of the CPUs' guide line round a hall corner (the walls stay
## square; less where two corners come close).
const HALL_R := 12.0
## Where the ramp comes up through the rooftop road (napkin px).
const CROSSING := Vector2(1152, 702)
## The museum's footprint (napkin rects: x0, y0, x1, y1).
const BUILDING := [Rect2(88, 92, 1097, 928), Rect2(1120, 455, 390, 310), Rect2(1120, 765, 218, 255)]

var zones: PackedStringArray = []
var gap_from := 0.0
var gap_to := 0.0
## Where the ramp meets the roof (track offset): the lip that launches you.
var ramp_top := -1.0
var scenery: Node3D


func _init() -> void:
	road_width = 16.0
	line_margin = 3.5
	wall_height = 1.0
	fall_limit = 4.0   # (off the roof or the ramp, down on the ground: put back up)
	var raw: Array = []
	for n: Array in NAPKIN:
		var p := (Vector2(n[0], n[1]) - ORIGIN) * PX
		var h := 0.0
		if n[2] == "roof":
			h = ROOF
		elif n.size() > 3:
			h = float(n[3]) * ROOF
		raw.append([Vector3(p.x, h, p.y), str(n[2])])
	control_points = _densify(_fillet(raw), 4.0)


## Fill long straights with points `step` apart, so the spline doesn't
## overshoot (and loop) where a long straight meets a tightly-pointed arc.
## (The lot's curvy points are left alone: they're evenly spaced already.)
func _densify(pts: Array, step: float) -> Array:
	var out: Array = []
	var n := pts.size()
	for i in n:
		var a: Array = pts[i]
		var b: Array = pts[(i + 1) % n]
		out.append(a)
		var pa := Vector3(a[0], a[1], a[2])
		var pb := Vector3(b[0], b[1], b[2])
		var lot := ZONES.find("lot")
		if (int(a[3]) >> 4) == lot and (int(b[3]) >> 4) == lot:
			continue
		var count := int(floor(Vector2(pb.x - pa.x, pb.z - pa.z).length() / step))
		for k in range(1, count):
			var q := pa.lerp(pb, float(k) / count)
			out.append([q.x, q.y, q.z, a[3]])
	return out


## Round each square corner (indoors and on the roof) to CORNER_R (or as
## much as its legs allow): the corner point becomes an arc.
func _fillet(raw: Array) -> Array:
	var out: Array = []
	var n := raw.size()
	for i in n:
		var a: Vector3 = raw[(i - 1 + n) % n][0]
		var b: Vector3 = raw[i][0]
		var c: Vector3 = raw[(i + 1) % n][0]
		var zone: String = raw[i][1]
		var flag := 3 | (ZONES.find(zone) << 4)
		if zone == "gap":
			flag = ZONES.find(zone) << 4
		var d1 := Vector2(b.x - a.x, b.z - a.z)
		var d2 := Vector2(c.x - b.x, c.z - b.z)
		var turn := absf(d1.angle_to(d2))
		if zone == "lot" or zone == "gap" or turn < 0.45:
			out.append([b.x, b.y, b.z, flag])
			continue
		var radius := HALL_R if zone == "hall" else CORNER_R
		var t := minf(radius * tan(turn * 0.5), 0.48 * minf(d1.length(), d2.length()))
		var p1 := Vector2(b.x, b.z) - d1.normalized() * t
		var p2 := Vector2(b.x, b.z) + d2.normalized() * t
		# A true circular arc (even curvature: the walls' offsets stay clean).
		var r := t / tan(turn * 0.5)
		var nrm := d1.normalized().orthogonal()
		if nrm.dot(d2) < 0.0:
			nrm = -nrm
		var centre := p1 + nrm * r
		var a1 := (p1 - centre).angle()
		var sweep := angle_difference(a1, (p2 - centre).angle())
		for k in 7:
			var q := centre + Vector2.from_angle(a1 + sweep * k / 6.0) * r
			out.append([q.x, b.y, q.y, flag])
	return out


func build() -> void:
	_sample()
	_build_road()
	_build_walls()
	_build_ground()
	_build_halls()
	_build_start_line()
	# The arch is a little lower indoors (under the ceiling).
	var sl := get_node_or_null("StartLine") as Node3D
	if sl:
		sl.scale = Vector3(1, 0.8, 1)
	var cls: Variant = load("res://tracks/heist/heist_scenery.gd")
	scenery = (cls as GDScript).new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)


## Sample as usual, then pin heights (floor 0, roof ROOF, the ramp in
## between), read off each sample's zone, and open the walls where the ramp
## crosses the rooftop road.
func _sample() -> void:
	super._sample()
	zones.resize(points.size())
	var cross := napkin(CROSSING.x, CROSSING.y)
	for i in points.size():
		var z: String = ZONES[clampi(walls[i] >> 4, 0, ZONES.size() - 1)]
		zones[i] = z
		var p := points[i]
		match z:
			"hall", "lot":
				p.y = 0.0
			"roof":
				p.y = ROOF
			"ramp", "gap":
				p.y = clampf(p.y, 0.0, ROOF)
		points[i] = p
		if z == "hall":
			walls[i] = walls[i] & ~3   # (the square hall walls do it)
		if (z == "roof" or z == "ramp") and Vector2(p.x - cross.x, p.z - cross.z).length() < road_width * 0.5 + 3.0:
			walls[i] = walls[i] & ~3
	# The ramp: eases off the floor, then climbs steeper and steeper to a lip
	# at the roof, which launches you (see the jumps below).
	var r0 := -1
	var r1 := -1
	for i in points.size():
		if zones[i] == "ramp":
			if r0 < 0:
				r0 = i
			r1 = i
	if r0 >= 0:
		for i in range(r0, r1 + 2):
			var f := float(i - r0) / float(r1 + 1 - r0)
			var p := points[i]
			p.y = ROOF * f * (0.5 + 0.5 * f)
			points[i] = p
	var step := length_of(points) / points.size()
	ramp_top = (r1 + 1) * step if r0 >= 0 else -1.0
	for i in points.size():
		if zones[i] == "gap" and zones[i - 1] != "gap":
			gap_from = i * step
		if zones[i] != "gap" and i > 0 and zones[i - 1] == "gap":
			gap_to = i * step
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


func is_gap(i: int) -> bool:
	return zones.size() > i and zones[i] == "gap"


func zone_at(offset: float) -> String:
	var i := int(fposmod(offset, length()) / length() * points.size()) % points.size()
	return zones[i]


## [from, to] offsets of the first run of zone `z`.
func zone_span(z: String) -> Vector2:
	var step := length() / points.size()
	var from := -1.0
	for i in points.size():
		if zones[i] == z and from < 0.0:
			from = i * step
		elif zones[i] != z and from >= 0.0:
			return Vector2(from, i * step)
	return Vector2(from, length()) if from >= 0.0 else Vector2.ZERO


## Road surfaces per zone: polished museum floor indoors, the roof's deck,
## parking-lot tarmac. One collision for all of it.
func _build_road() -> void:
	super._build_road()
	var road := get_node_or_null("Road") as MeshInstance3D
	if road:
		road.visible = false   # (kept for its collision; the zones draw themselves)
	var sides := get_node_or_null("RoadSides")
	if sides:
		sides.queue_free()   # (raised-road skirts: the roof has a building under it)


## Walls stay for the karts to bump into; the scenery draws hall walls,
## roof railings and lot barriers in their place.
func _build_walls() -> void:
	super._build_walls()
	var w := get_node_or_null("Walls") as MeshInstance3D
	if w:
		w.visible = false


## The ground is the scenery's (museum floor inside, tarmac outside); this
## is just the floor you drive on off the road.
func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.set_meta("surface", "offroad")
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)


func item_rows() -> Array:
	var lanes := [-6.0, -3.0, 0.0, 3.0, 6.0]
	var rows: Array = []
	for z: Array in [["hall", 120.0], ["hall", 420.0], ["roof", 90.0], ["lot", 110.0]]:
		var span := zone_span(str(z[0]))
		if span != Vector2.ZERO:
			rows.append([(span.x + float(z[1])) / length(), lanes])
	return rows


## A drawing pixel as a track-local point (y metres up).
static func napkin(px: float, py: float, y := 0.0) -> Vector3:
	var p := (Vector2(px, py) - ORIGIN) * PX
	return Vector3(p.x, y, p.y)


static func to_napkin(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z) / PX + ORIGIN


static func in_building(n: Vector2) -> bool:
	for r: Rect2 in BUILDING:
		if r.has_point(n):
			return true
	return false


# --- The jumps: off the ramp's lip, and off the roof's edge -------------------------

## Upward kick (m/s) and float time as a kart leaves the roof's edge: a
## proper jump out over the parking lot, not a drop.
const JUMP_UP := 9.0
const JUMP_FLOAT := 0.5
## Off the top of the ramp: up and over the roof's crossroads (it's 5 m past
## the lip), so you fly over the traffic crossing it.
const RAMP_UP := 7.5
const RAMP_FLOAT := 0.5
var _race: Node
var _jumped := {}   # Kart -> time it last jumped
var _log := OS.get_cmdline_user_args().has("--racelog")


func attach(race: Node) -> void:
	_race = race


func _physics_process(_delta: float) -> void:
	if _race == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	for k: Kart in _race.karts:
		if k.airborne or now - float(_jumped.get(k, -99.0)) < 3.0:
			continue
		var local := to_local(k.global_position)
		if local.y < ROOF - 2.0:
			continue
		var off: float = _race.info[k].offset if _race.info.has(k) else -1.0
		var edge := off > gap_from - 3.0 and off < gap_from + 1.0
		var lip := ramp_top > 0.0 and off > ramp_top - 3.0 and off < ramp_top + 1.0 and k.speed > 4.0
		if edge or lip:
			_jumped[k] = now
			if edge:
				k.launch(JUMP_UP, JUMP_FLOAT)
			else:
				k.launch(RAMP_UP, RAMP_FLOAT)
			if _log:
				print("JUMP %6.2f %s %s v=%.1f" % [_race.race_time, k.name, "edge" if edge else "ramp", k.speed])


# --- The halls: square corridors -------------------------------------------------------

var _extent: PackedVector2Array = []


## The hall corners in track-local metres; `floor_only` stops at the foot of
## the ramp (where the hall floor ends).
static func hall_line(floor_only := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	for h: Array in HALL:
		var p := (Vector2(h[0], h[1]) - ORIGIN) * PX
		if floor_only and h == HALL[-1]:
			p = (RAMP_FOOT - ORIGIN) * PX
		out.append(p)
	return out


## A hall wall line: the corners offset `lat` metres to the right (as you
## drive), mitred so every corner stays square.
static func hall_side(lat: float, floor_only := false) -> PackedVector2Array:
	var hall := hall_line(floor_only)
	var out := PackedVector2Array()
	var n := hall.size()
	for k in n:
		var d_in := (hall[k] - hall[k - 1]).normalized() if k > 0 else (hall[1] - hall[0]).normalized()
		var d_out := (hall[k + 1] - hall[k]).normalized() if k < n - 1 else d_in
		var r_in := Vector2(-d_in.y, d_in.x)
		var r_out := Vector2(-d_out.y, d_out.x)
		out.append(hall[k] + (r_in + r_out) / (1.0 + r_in.dot(r_out)) * lat)
	return out


## The hall outline `lat` metres either side (left line out, right line back).
static func hall_poly(lat: float, floor_only := true) -> PackedVector2Array:
	var poly := hall_side(-lat, floor_only)
	var right := hall_side(lat, floor_only)
	right.reverse()
	poly.append_array(right)
	return poly


## Collision for the halls: the square floor (road) and walls up to the
## ceiling. (The scenery draws them.)
func _build_halls() -> void:
	var wall_lat := road_width * 0.5 + HALL_SIDE
	# Floor.
	var poly := hall_poly(wall_lat + 0.5)
	var tris := Geometry2D.triangulate_polygon(poly)
	var faces := PackedVector3Array()
	for k in tris.size():
		var p := poly[tris[k]]
		faces.append(Vector3(p.x, 0.0, p.y))
	_collider(faces, "road", "HallFloor")
	# Walls (0.4 m thick boxes would do; two faces are enough).
	faces = PackedVector3Array()
	for s: float in [-1.0, 1.0]:
		var line := hall_side(wall_lat * s)
		for k in line.size() - 1:
			var a := Vector3(line[k].x, -0.5, line[k].y)
			var b := Vector3(line[k + 1].x, -0.5, line[k + 1].y)
			var up := Vector3.UP * (ROOF - 0.45 + 0.5)
			faces.append_array([a, b, b + up, a, b + up, a + up])
	_collider(faces, "wall", "HallWalls")
	_measure_halls(wall_lat)


func _collider(faces: PackedVector3Array, surface: String, node_name: String) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.set_meta("surface", surface)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


## Outside the halls, the walls are the usual road_width/2; inside, how far the
## square walls really are (round a corner there's far more road).
func road_extent(i: int) -> Vector2:
	return _extent[i] if i < _extent.size() else Vector2.ZERO


func _measure_halls(wall_lat: float) -> void:
	var sides := [hall_side(-wall_lat), hall_side(wall_lat)]
	_extent.resize(points.size())
	for i in points.size():
		_extent[i] = Vector2.ZERO
		if zones[i] != "hall":
			continue
		var c := Vector2(points[i].x, points[i].z)
		var r := Vector2(rights[i].x, rights[i].z)
		var ext := Vector2(40.0, 40.0)
		for side: PackedVector2Array in sides:
			for k in side.size() - 1:
				var hr: Variant = Geometry2D.segment_intersects_segment(c, c + r * 40.0, side[k], side[k + 1])
				if hr != null:
					ext.y = minf(ext.y, c.distance_to(hr))
				var hl: Variant = Geometry2D.segment_intersects_segment(c, c - r * 40.0, side[k], side[k + 1])
				if hl != null:
					ext.x = minf(ext.x, c.distance_to(hl))
		var half := road_width * 0.5
		_extent[i] = Vector2(ext.x if ext.x < 40.0 else half, ext.y if ext.y < 40.0 else half)
