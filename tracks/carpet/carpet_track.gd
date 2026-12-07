class_name CarpetTrack
extends Track
## Red Carpet Runway (Tingot Clicker's world, at night; Claude's design,
## approved by the user): a premiere Tingot was invited to because he's on TV.
## Start on the red carpet, in through the theatre's doors (lobby, down the
## aisle between the seats, up onto the stage past the giant trophy, round
## backstage), out of the stage door into the alley of stars' trailers, round
## the after-party fountain, down the boulevard of billboards (Channel G, and
## the products Tingot is paid to smile at), through the limo drop-off and
## back onto the carpet.
##
## Points are in metres (x east, z south on the layout map), in driving order
## from the start line. Indoors the theatre's halls keep square 90° corners
## (walls and floor mitred off HALL); only the CPUs' guide line is rounded
## there. Outdoors corners are rounded to CORNER_R.

const CORNER_R := 18.0
## Zones (stored in the high bits of each sample's walls flag).
const ZONES := ["carpet", "hall", "alley", "party", "blvd", "limo"]
## [x, z, zone, walls (1 left, 2 right, 3 both)].
const PTS := [
	[70, 0, "carpet", 3], [130, 0, "carpet", 3],
	# The theatre (square halls: see HALL).
	[160, 0, "hall", 3], [220, 0, "hall", 3], [220, -60, "hall", 3], [300, -60, "hall", 3],
	[300, -110, "hall", 3], [180, -110, "hall", 3],
	# Out of the stage door, along the alley of trailers.
	[180, -130, "alley", 3], [180, -185, "alley", 3], [70, -185, "alley", 3],
	# Round the after-party's fountain plaza (open on the inside).
	[25, -205, "party", 2], [-20, -190, "party", 2], [-45, -150, "party", 2],
	# Down the boulevard of billboards.
	[-80, -110, "blvd", 3],
	# The limo drop-off hook, back onto the carpet.
	[-80, 45, "limo", 3], [-40, 45, "limo", 3], [-40, 0, "limo", 3], [10, 0, "carpet", 3],
]
## The theatre's halls as square corridors: [x, z, floor height]. From the
## front doors: lobby, the aisle (climbing to the stage), across the stage,
## backstage (stepping back down) and out of the stage door.
const HALL := [
	[160, 0, 0.0], [220, 0, 0.0], [220, -60, 0.0], [300, -60, STAGE], [300, -110, STAGE],
	[180, -110, 0.0], [180, -130, 0.0],
]
## Hall segments (by first corner): 0-1 lobby, 2 aisle, 3 stage, 4-5 backstage.
const SEG_NAMES := ["lobby", "lobby", "aisle", "stage", "backstage", "backstage"]
## How high the stage is (m).
const STAGE := 1.1
## Extra floor either side of the road indoors (m).
const HALL_SIDE := 2.0
## Ceiling height indoors (m).
const CEILING := 9.0
const HALL_R := 12.0
## The theatre's footprint (x0, z0, x1, z1).
const BUILDING := Rect2(160, -130, 160, 150)
## The fountain at the heart of the after-party plaza.
const FOUNTAIN := Vector2(12, -160)

var zones: PackedStringArray = []
var scenery: Node3D
var _extent: PackedVector2Array = []


func _init() -> void:
	road_width = 16.0
	line_margin = 3.5
	wall_height = 1.0
	var raw: Array = []
	for n: Array in PTS:
		raw.append([Vector3(float(n[0]), 0.0, float(n[1])), str(n[2]), int(n[3])])
	control_points = _densify(_fillet(raw), 4.0)


## Round each corner (indoors to HALL_R for the guide line, outdoors to
## CORNER_R, or as much as its legs allow): the corner becomes an arc.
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
		if turn < 0.1:
			out.append([b.x, b.y, b.z, flag])
			continue
		var radius := HALL_R if zone == "hall" else CORNER_R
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
		for k in 7:
			var q := centre + Vector2.from_angle(a1 + sweep * k / 6.0) * r
			out.append([q.x, b.y, q.y, flag])
	return out


## Fill long straights with points `step` apart (no spline overshoot).
func _densify(pts: Array, step: float) -> Array:
	var out: Array = []
	var n := pts.size()
	for i in n:
		var a: Array = pts[i]
		var b: Array = pts[(i + 1) % n]
		out.append(a)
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
	_build_halls()
	_build_start_line()
	var span := zone_span("alley")
	if span != Vector2.ZERO:
		add_boost_pad(span.x + 75.0, -3.0)
		add_boost_pad(span.x + 75.0, 3.0)
	for r: Array in _ramps:
		_build_ramp(r[0], r[1], r[2], r[3], r[4])
	for p: Array in _pads:
		_build_pad(p[0], p[1])
	var cls: Variant = load("res://tracks/carpet/carpet_scenery.gd")
	scenery = (cls as GDScript).new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)


## Sample as usual, then read each sample's zone and pin its height: the
## floor everywhere, except indoors, where it follows the hall's floor (up
## the aisle to the stage and back down backstage).
func _sample() -> void:
	super._sample()
	zones.resize(points.size())
	for i in points.size():
		var z: String = ZONES[clampi(walls[i] >> 4, 0, ZONES.size() - 1)]
		zones[i] = z
		var p := points[i]
		p.y = hall_floor_at(Vector2(p.x, p.z)) if z == "hall" else 0.0
		points[i] = p
		if z == "hall":
			walls[i] = walls[i] & ~3   # (the square hall walls do it)
	curve = Curve3D.new()
	curve.bake_interval = 0.5
	for p in points:
		curve.add_point(p)
	curve.add_point(points[0])


## Floor height indoors at a point: from the nearest hall segment.
static func hall_floor_at(p: Vector2) -> float:
	var best := INF
	var h := 0.0
	for k in HALL.size() - 1:
		var a := Vector2(HALL[k][0], HALL[k][1])
		var b := Vector2(HALL[k + 1][0], HALL[k + 1][1])
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := p.distance_to(q)
		if d < best - 0.01:
			best = d
			var f := a.distance_to(q) / maxf(a.distance_to(b), 0.001)
			h = lerpf(float(HALL[k][2]), float(HALL[k + 1][2]), f)
	return h


## Which hall segment a point is in ("lobby", "aisle", "stage", "backstage").
static func room_at(p: Vector2) -> String:
	var best := INF
	var out := "lobby"
	for k in HALL.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, Vector2(HALL[k][0], HALL[k][1]), Vector2(HALL[k + 1][0], HALL[k + 1][1]))
		if p.distance_to(q) < best:
			best = p.distance_to(q)
			out = SEG_NAMES[k]
	return out


func is_gap(_i: int) -> bool:
	return false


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


## The scenery draws every road surface (carpet, theatre floors, the
## street); this one stays for its collision.
func _build_road() -> void:
	super._build_road()
	var road := get_node_or_null("Road") as MeshInstance3D
	if road:
		road.visible = false
	var sides := get_node_or_null("RoadSides")
	if sides:
		sides.queue_free()


## Walls stay for the karts to bump into; the scenery draws velvet ropes,
## kerbs and barriers in their place.
func _build_walls() -> void:
	super._build_walls()
	var w := get_node_or_null("Walls") as MeshInstance3D
	if w:
		w.visible = false


## The ground is the scenery's (pavement, plaza); this is just something to
## drive on off the road.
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
	for z: Array in [["carpet", 40.0], ["hall", 150.0], ["party", 40.0], ["blvd", 90.0]]:
		var span := zone_span(str(z[0]))
		if span != Vector2.ZERO:
			rows.append([fposmod(span.x + float(z[1]), length()) / length(), lanes])
	return rows


# --- The halls: square corridors ---------------------------------------------------------

## The hall corners (x, z).
static func hall_line() -> PackedVector2Array:
	var out := PackedVector2Array()
	for h: Array in HALL:
		out.append(Vector2(h[0], h[1]))
	return out


## A hall wall line: the corners offset `lat` metres to the right (as you
## drive), mitred so every corner stays square.
static func hall_side(lat: float) -> PackedVector2Array:
	var hall := hall_line()
	var out := PackedVector2Array()
	var n := hall.size()
	for k in n:
		var d_in := (hall[k] - hall[k - 1]).normalized() if k > 0 else (hall[1] - hall[0]).normalized()
		var d_out := (hall[k + 1] - hall[k]).normalized() if k < n - 1 else d_in
		var r_in := Vector2(-d_in.y, d_in.x)
		var r_out := Vector2(-d_out.y, d_out.x)
		out.append(hall[k] + (r_in + r_out) / (1.0 + r_in.dot(r_out)) * lat)
	return out


## Collision for the halls: the square floor (road, sloping with the aisle
## and backstage) and walls up to the ceiling. (The scenery draws them.)
func _build_halls() -> void:
	var wall_lat := road_width * 0.5 + HALL_SIDE
	var l := hall_side(-wall_lat - 0.5)
	var r := hall_side(wall_lat + 0.5)
	var faces := PackedVector3Array()
	for k in HALL.size() - 1:
		var h0 := float(HALL[k][2])
		var h1 := float(HALL[k + 1][2])
		var a := Vector3(l[k].x, h0, l[k].y)
		var b := Vector3(l[k + 1].x, h1, l[k + 1].y)
		var c := Vector3(r[k + 1].x, h1, r[k + 1].y)
		var d := Vector3(r[k].x, h0, r[k].y)
		faces.append_array([a, b, c, a, c, d])
	_collider(faces, "road", "HallFloor")
	faces = PackedVector3Array()
	for s: float in [-1.0, 1.0]:
		var line := hall_side(wall_lat * s)
		for k in line.size() - 1:
			var a := Vector3(line[k].x, -0.5, line[k].y)
			var b := Vector3(line[k + 1].x, -0.5, line[k + 1].y)
			var up := Vector3.UP * CEILING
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


## Outside, the walls are the usual road_width/2; inside, how far the square
## walls really are (round a corner there's far more road).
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
		var rr := Vector2(rights[i].x, rights[i].z)
		var ext := Vector2(40.0, 40.0)
		for side: PackedVector2Array in sides:
			for k in side.size() - 1:
				var hr: Variant = Geometry2D.segment_intersects_segment(c, c + rr * 40.0, side[k], side[k + 1])
				if hr != null:
					ext.y = minf(ext.y, c.distance_to(hr))
				var hl: Variant = Geometry2D.segment_intersects_segment(c, c - rr * 40.0, side[k], side[k + 1])
				if hl != null:
					ext.x = minf(ext.x, c.distance_to(hl))
		var half := road_width * 0.5
		_extent[i] = Vector2(ext.x if ext.x < 40.0 else half, ext.y if ext.y < 40.0 else half)
