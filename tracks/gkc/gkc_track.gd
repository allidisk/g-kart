class_name GkcTrack
extends Track
## G-Kart Circuit (the user's idea; Claude's layout, approved by the user):
## the Star Cup's grand finale. A festival ground with a "land" for every game
## in G-Kart, each lined with its own fans, and the final stretch is a
## celebration of all of them, every fan together.
##
## From the start line: 1 Bingit's ice arena (a lap round the rink on the
## ice), the tunnel into 2 Echo's museum (the laser gallery, the skylight
## atrium, the ramp up to the roof and the jump off it), 3 Hop's concert
## (S-bends in front of the stage: speakers thump, pads pop on the beat), 4
## Seedling's rocket garden (round the Captain's rocket, mushroom bounces), 5
## Share's house (up the street, in through the garage, down into the basement
## hangout and out of the back door into the yard), 6 Tingot's game show
## studio (round the giant prize wheel, buzzer boosts) and 7 Celebration
## Boulevard to the finish.
##
## ROUTE is the approved map's road in map units (x right, y down; U metres
## each): straight runs (L), curves (Q, a quadratic Bezier like the map's
## SVG) and arcs (A: centre, degrees), in driving order from the start line.
## Indoors (the halls) corners are square; only the CPUs' guide is rounded.

const U := 0.66
const ORIGIN := Vector2(520, 650)
## The museum's roof (m) and the street up to the house (m).
const ROOF_H := 7.0
const STREET_H := 6.0
## Indoor corners: the guide's radius (m).
const CORNER_R := 11.0
## Off the museum roof: up-kick (m/s), float (s), and at least this fast.
const JUMP_UP := 3.5
const JUMP_FLOAT := 0.5
const JUMP_SPEED := 21.0
## Ceiling of the halls (m above their floor).
const CEILING := 11.0

const ROUTE := [
	["L", 375, 650, "plaza"],
	# 1 Bingit: round the rink on the ice, then north into the tunnel.
	["L", 230, 650, "ice"], ["A", 230, 582.5, 180, "ice"], ["L", 280, 515, "ice"],
	["Q", 300, 515, 300, 495, "ice"],
	# 2 Echo: the tunnel, the laser gallery, the atrium, the ramp, the roof.
	["L", 300, 410, "museum"], ["L", 80, 410, "museum"], ["L", 80, 262, "museum"], ["L", 300, 262, "museum"],
	["L", 300, 228, "roof"],
	["L", 300, 200, "gap"],
	# 3 Hop: the concert.
	["L", 300, 184, "concert"], ["Q", 300, 162, 268, 158, "concert"], ["L", 160, 150, "concert"],
	["Q", 110, 145, 110, 115, "concert"], ["Q", 110, 85, 150, 85, "concert"], ["L", 330, 85, "concert"],
	["Q", 380, 85, 395, 120, "concert"], ["Q", 410, 160, 460, 160, "concert"],
	# 4 Seedling: round the rocket.
	["Q", 500, 160, 520, 195, "garden"], ["Q", 560, 245, 620, 225, "garden"], ["Q", 665, 210, 668, 160, "garden"],
	["Q", 672, 100, 666, 72, "garden"], ["Q", 660, 38, 700, 38, "garden"], ["L", 770, 38, "garden"],
	# 5 Share: up the street, the garage, the basement, the yard.
	["L", 910, 38, "street"], ["Q", 950, 38, 950, 70, "street"], ["L", 950, 88, "street"],
	["L", 950, 168, "house"], ["L", 800, 168, "house"], ["L", 800, 262, "house"], ["L", 962, 262, "house"],
	["L", 962, 292, "house"],
	["Q", 962, 340, 910, 340, "yard"], ["L", 800, 340, "yard"], ["Q", 760, 340, 760, 370, "yard"], ["L", 760, 395, "yard"],
	# 6 Tingot: the studio, round the prize wheel.
	["L", 760, 440, "studio"], ["L", 940, 440, "studio"], ["L", 940, 560, "studio"], ["L", 760, 560, "studio"],
	["L", 760, 600, "studio"], ["L", 975, 600, "studio"],
	# 7 Celebration Boulevard.
	["Q", 998, 600, 998, 630, "blvd"], ["Q", 998, 668, 960, 668, "blvd"], ["L", 720, 668, "blvd"],
	["Q", 670, 668, 645, 650, "blvd"], ["Q", 620, 632, 590, 640, "blvd"], ["Q", 560, 650, 520, 650, "blvd"],
]
const ZONES := ["plaza", "ice", "museum", "roof", "gap", "concert", "garden", "street", "house", "yard", "studio", "blvd"]
## Which hall each indoor zone is in.
const HALL_OF := {"museum": "museum", "roof": "museum", "house": "house", "studio": "studio"}
## The halls: square corridors, [x, y (map), floor (m), left wall, right wall]
## per corner; the walls are the heights (m above the floor) of the segment
## from that corner on (left/right as you drive). Low walls are set walls,
## couch backs and parapets you can see over (they still stop you).
const HALLS := {
	"museum": [[300, 495, 0.0, 11.0, 11.0], [300, 410, 0.0, 11.0, 11.0], [80, 410, 0.0, 11.0, 11.0],
		[80, 262, 0.0, 11.0, 11.0], [110, 262, 0.0, 1.5, 1.5], [260, 262, ROOF_H, 1.2, 1.2],
		[300, 262, ROOF_H, 1.2, 1.2], [300, 228, ROOF_H, 1.2, 1.2]],
	"house": [[950, 88, STREET_H, 9.0, 9.0], [950, 112, STREET_H, 9.0, 9.0],
		[950, 152.85, STREET_H * 15.15 / 56.0, 6.0, 6.0], [950, 168, 0.0, 1.3, 6.0], [800, 168, 0.0, 1.3, 6.0],
		[800, 262, 0.0, 1.3, 6.0], [962, 262, 0.0, 1.2, 1.2], [962, 292, 0.0, 1.2, 1.2]],
	"studio": [[760, 395, 0.0, 11.0, 11.0], [760, 440, 0.0, 11.0, 1.2], [940, 440, 0.0, 11.0, 1.2],
		[940, 560, 0.0, 1.2, 1.2], [760, 560, 0.0, 1.2, 11.0], [760, 600, 0.0, 1.2, 11.0], [975, 600, 0.0, 11.0, 11.0]],
}
## Extra floor either side of the road in each hall (m): room for fans.
const HALL_SIDE := {"museum": 4.0, "house": 3.0, "studio": 3.0}

var zones: PackedStringArray = []
var gap_from := 0.0
var gap_to := 0.0
var scenery: Node3D
var hazards: Node3D
var _ext: PackedVector2Array = []
var _race: Node
var _jumped := {}
var _log := OS.get_cmdline_user_args().has("--racelog")


func _init() -> void:
	road_width = 14.0
	line_margin = 3.5
	wall_height = 1.0
	fall_limit = 4.0
	stray_limit = 40.0
	kill_y = -30.0
	control_points = _route()


## Map point -> track-local metres (x, z).
static func m(x: float, y: float) -> Vector2:
	return (Vector2(x, y) - ORIGIN) * U


static func m3(x: float, y: float, h := 0.0) -> Vector3:
	var p := m(x, y)
	return Vector3(p.x, h, p.y)


## The street's hill: up from the garden to the house (m above 0).
static func hill_h(p: Vector2) -> float:
	var a := m(770, 0).x
	var b := m(905, 0).x
	var c := m(0, 120).y
	var d := m(0, 175).y
	return STREET_H * smoothstep(a, b, p.x) * (1.0 - smoothstep(c, d, p.y))


# --- The route -------------------------------------------------------------------------

func _route() -> Array:
	var pts: Array = []   # [Vector2 (m), zone]
	var cur := m(ORIGIN.x, ORIGIN.y)
	pts.append([cur, "plaza"])
	var i := 0
	while i < ROUTE.size():
		var op: Array = ROUTE[i]
		var zone: String = op[-1]
		match str(op[0]):
			"L":
				if HALL_OF.has(zone):
					var corners: Array = [cur]
					var zs: Array = [zone]
					while i < ROUTE.size() and str(ROUTE[i][0]) == "L" and HALL_OF.has(str(ROUTE[i][-1])):
						corners.append(m(float(ROUTE[i][1]), float(ROUTE[i][2])))
						zs.append(str(ROUTE[i][-1]))
						i += 1
					i -= 1
					_fillet_run(pts, corners, zs)
					cur = corners[-1]
				else:
					var to := m(float(op[1]), float(op[2]))
					_line(pts, cur, to, zone)
					cur = to
			"Q":
				var c := m(float(op[1]), float(op[2]))
				var to := m(float(op[3]), float(op[4]))
				var n := maxi(int(_qlen(cur, c, to) / 3.0), 2)
				for k in range(1, n + 1):
					var t := float(k) / n
					pts.append([cur.lerp(c, t).lerp(c.lerp(to, t), t), zone])
				cur = to
			"A":
				var centre := m(float(op[1]), float(op[2]))
				var r := cur.distance_to(centre)
				var a0 := (cur - centre).angle()
				var sweep := deg_to_rad(float(op[3]))
				var n := int(absf(sweep) * r / 3.0)
				for k in range(1, n + 1):
					pts.append([centre + Vector2.from_angle(a0 + sweep * k / n) * r, zone])
				cur = pts[-1][0]
		i += 1
	pts.pop_back()   # (the last point is the start line again)
	var heights := _heights(pts)
	var out: Array = []
	for k in pts.size():
		var p: Vector2 = pts[k][0]
		out.append([p.x, heights[k], p.y, ZONES.find(str(pts[k][1])) << 4])
	return out


static func _qlen(a: Vector2, c: Vector2, b: Vector2) -> float:
	var l := 0.0
	var prev := a
	for k in range(1, 17):
		var t := k / 16.0
		var q := a.lerp(c, t).lerp(c.lerp(b, t), t)
		l += prev.distance_to(q)
		prev = q
	return l


func _line(pts: Array, a: Vector2, b: Vector2, zone: String) -> void:
	var n := maxi(int(a.distance_to(b) / 3.0), 1)
	for k in range(1, n + 1):
		pts.append([a.lerp(b, float(k) / n), zone])


## Straight runs through square corners: the guide rounds each corner with
## an arc of CORNER_R (less if the legs are short).
func _fillet_run(pts: Array, c: Array, zs: Array) -> void:
	var n := c.size()
	var prev: Vector2 = c[0]
	for k in range(1, n):
		var b: Vector2 = c[k]
		if k == n - 1:
			_line(pts, prev, b, str(zs[k]))
			break
		var nxt: Vector2 = c[k + 1]
		var back: Vector2 = c[k - 1]
		var d1 := (b - back).normalized()
		var d2 := (nxt - b).normalized()
		var turn := absf(d1.angle_to(d2))
		if turn < 0.05:
			_line(pts, prev, b, str(zs[k]))
			prev = b
			continue
		var t := minf(CORNER_R * tan(turn * 0.5), 0.45 * minf(b.distance_to(back), b.distance_to(nxt)))
		var p1 := b - d1 * t
		var p2 := b + d2 * t
		_line(pts, prev, p1, str(zs[k]))
		var r := t / tan(turn * 0.5)
		var nrm := d1.orthogonal()
		if nrm.dot(d2) < 0.0:
			nrm = -nrm
		var centre := p1 + nrm * r
		var a1 := (p1 - centre).angle()
		var sweep := angle_difference(a1, (p2 - centre).angle())
		var steps := maxi(int(absf(sweep) * r / 2.0), 3)
		for s in range(1, steps + 1):
			pts.append([centre + Vector2.from_angle(a1 + sweep * s / steps) * r, str(zs[k])])
		prev = p2


## Height of every route point: the halls' floors (up the museum's ramp to
## the roof, down the garage ramp into the basement), the jump off the roof,
## the street's hill; 0 elsewhere.
func _heights(pts: Array) -> PackedFloat32Array:
	var n := pts.size()
	var along := PackedFloat32Array()
	along.resize(n)
	var d := 0.0
	for k in n:
		if k > 0:
			d += (pts[k][0] as Vector2).distance_to(pts[k - 1][0])
		along[k] = d
	var gap := Vector2(-1, -1)
	for k in n:
		if str(pts[k][1]) == "gap":
			if gap.x < 0.0:
				gap.x = along[k]
			gap.y = along[k]
	var out := PackedFloat32Array()
	out.resize(n)
	for k in n:
		var z: String = pts[k][1]
		var p: Vector2 = pts[k][0]
		if HALL_OF.has(z):
			out[k] = hall_floor_at(str(HALL_OF[z]), p)
		elif z == "gap":
			out[k] = lerpf(ROOF_H, 0.0, (along[k] - gap.x) / maxf(gap.y - gap.x, 1.0))
		elif z == "street":
			out[k] = hill_h(p)
		else:
			out[k] = 0.0
	return out


# --- Halls -----------------------------------------------------------------------------

## A hall's corners in metres (x, z).
static func hall_line(hall: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	for h: Array in HALLS[hall]:
		out.append(m(float(h[0]), float(h[1])))
	return out


## Floor height in a hall at a point: from its nearest segment.
static func hall_floor_at(hall: String, p: Vector2) -> float:
	var hs: Array = HALLS[hall]
	var line := hall_line(hall)
	var best := INF
	var h := 0.0
	for k in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[k], line[k + 1])
		var dd := p.distance_to(q)
		if dd < best - 0.01:
			best = dd
			var f := line[k].distance_to(q) / maxf(line[k].distance_to(line[k + 1]), 0.001)
			h = lerpf(float(hs[k][2]), float(hs[k + 1][2]), f)
	return h


## A hall wall line: the corners offset `lat` metres right (as you drive),
## mitred so every corner stays square.
static func hall_side(hall: String, lat: float) -> PackedVector2Array:
	var line := hall_line(hall)
	var out := PackedVector2Array()
	var n := line.size()
	for k in n:
		var d_in := (line[k] - line[k - 1]).normalized() if k > 0 else (line[1] - line[0]).normalized()
		var d_out := (line[k + 1] - line[k]).normalized() if k < n - 1 else d_in
		var r_in := Vector2(-d_in.y, d_in.x)
		var r_out := Vector2(-d_out.y, d_out.x)
		out.append(line[k] + (r_in + r_out) / (1.0 + r_in.dot(r_out)) * lat)
	return out


static func wall_lat(hall: String) -> float:
	return 7.0 + float(HALL_SIDE[hall])


## Collision for the halls: the square floors (sloping with the ramps) and
## the walls.
func _build_halls() -> void:
	for hall: String in HALLS:
		var hs: Array = HALLS[hall]
		var lat := wall_lat(hall)
		var l := hall_side(hall, -lat - 0.5)
		var r := hall_side(hall, lat + 0.5)
		var faces := PackedVector3Array()
		for k in hs.size() - 1:
			var h0 := float(hs[k][2])
			var h1 := float(hs[k + 1][2])
			var a := Vector3(l[k].x, h0, l[k].y)
			var b := Vector3(l[k + 1].x, h1, l[k + 1].y)
			var c := Vector3(r[k + 1].x, h1, r[k + 1].y)
			var dd := Vector3(r[k].x, h0, r[k].y)
			faces.append_array([a, b, c, a, c, dd])
		_collider(faces, "road", "HallFloor_" + hall)
		faces = PackedVector3Array()
		for side in 2:
			var s := -1.0 if side == 0 else 1.0
			var line := hall_side(hall, lat * s)
			for k in line.size() - 1:
				var h0 := float(hs[k][2])
				var h1 := float(hs[k + 1][2])
				var top := maxf(float(hs[k][3 + side]), 2.5) + maxf(h0, h1)
				var a := Vector3(line[k].x, minf(h0, h1) - 0.5, line[k].y)
				var b := Vector3(line[k + 1].x, minf(h0, h1) - 0.5, line[k + 1].y)
				var a2 := Vector3(line[k].x, top, line[k].y)
				var b2 := Vector3(line[k + 1].x, top, line[k + 1].y)
				faces.append_array([a, b, b2, a, b2, a2])
		# Caps at both ends: from the outdoor road's walls out to the hall's.
		var line0 := hall_line(hall)
		for e in 2:
			var k := 0 if e == 0 else line0.size() - 1
			var d := (line0[1] - line0[0]).normalized() if e == 0 else (line0[k] - line0[k - 1]).normalized()
			var rt := Vector2(-d.y, d.x)
			var h := float(hs[k][2])
			for s: float in [-1.0, 1.0]:
				var a2 := line0[k] + rt * s * (road_width * 0.5 + 0.25)
				var b2 := line0[k] + rt * s * (lat + 0.5)
				var a := Vector3(a2.x, h - 0.5, a2.y)
				var b := Vector3(b2.x, h - 0.5, b2.y)
				faces.append_array([a, b, b + Vector3.UP * 3.5, a, b + Vector3.UP * 3.5, a + Vector3.UP * 3.5])
		_collider(faces, "wall", "HallWalls_" + hall)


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


# --- Build -----------------------------------------------------------------------------

func build() -> void:
	_sample()
	_find_gap()
	_flatten_landing()
	if _log:
		print("GKC len=%.0f gap=%.0f..%.0f samples=%d" % [length(), gap_from, gap_to, points.size()])
		for z in ZONES:
			var s := zone_span(z)
			print("  %-8s %6.0f .. %6.0f  (%4.0f m)" % [z, s.x, s.y, s.y - s.x])
	_build_road()
	_build_walls()
	_build_ground()
	_build_halls()
	_build_start_line()
	_measure()
	var cls: GDScript = load("res://tracks/gkc/gkc_scenery.gd")
	scenery = cls.new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)
	var hcls: GDScript = load("res://tracks/gkc/gkc_hazards.gd")
	hazards = hcls.new()
	hazards.name = "Hazards"
	add_child(hazards)
	hazards.call("build", self)
	for p: Array in _pads:
		_build_pad(p[0], p[1])


func _sample() -> void:
	super._sample()
	var cnt := points.size()
	zones.resize(cnt)
	for i in cnt:
		var z: String = ZONES[clampi(walls[i] >> 4, 0, ZONES.size() - 1)]
		zones[i] = z
		walls[i] = 0 if (HALL_OF.has(z) or z == "gap") else 3


func _find_gap() -> void:
	var cnt := points.size()
	var step := length() / cnt
	for i in cnt:
		var z := zones[i]
		var prev := zones[(i - 1 + cnt) % cnt]
		if z == "gap" and prev != "gap":
			gap_from = i * step
		if z != "gap" and prev == "gap":
			gap_to = i * step


## The road you land on is flat ground (no lip to catch the wheels).
func _flatten_landing() -> void:
	var n := points.size()
	var step := length() / n
	for i in range(int(gap_to / step), int((gap_to + 15.0) / step)):
		var p := points[i % n]
		p.y = 0.0
		points[i % n] = p
	curve = Curve3D.new()
	curve.bake_interval = 0.5
	for p in points:
		curve.add_point(p)
	curve.add_point(points[0])


func zone_at(offset: float) -> String:
	var i := int(fposmod(offset, length()) / length() * points.size()) % points.size()
	return zones[i]


func zone_of(i: int) -> String:
	return zones[posmod(i, zones.size())]


## [from, to] offsets of zone `z` (its first run).
func zone_span(z: String) -> Vector2:
	var step := length() / points.size()
	var from := -1.0
	for i in points.size():
		if zones[i] == z and from < 0.0:
			from = i * step
		elif zones[i] != z and from >= 0.0:
			return Vector2(from, i * step)
	return Vector2(from, length()) if from >= 0.0 else Vector2.ZERO


func is_gap(i: int) -> bool:
	return zones.size() > i and zones[i] == "gap"


## The scenery draws every road surface; this one stays for its collision.
func _build_road() -> void:
	super._build_road()
	var road := get_node_or_null("Road") as MeshInstance3D
	if road:
		road.visible = false
	var sides := get_node_or_null("RoadSides")
	if sides:
		sides.queue_free()


## Walls stay for the karts to bump into; the scenery draws each land's own
## barriers (hockey boards, crowd barriers, fences, hedges) in their place.
func _build_walls() -> void:
	super._build_walls()
	var w := get_node_or_null("Walls") as MeshInstance3D
	if w:
		w.visible = false


## Off the road: the scenery's ground (grass, pavement, the hill); this is the
## flat floor to drive on.
func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.set_meta("surface", "offroad")
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)


## Just the chequered line (the scenery builds the big finish arch over it).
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
			var mm := black if (i + row) % 2 == 0 else whitem
			Toon.add(root, Toon.box(Vector3(cw, 0.02, cw)), mm,
				Transform3D(Basis(), Vector3(-road_width * 0.5 + cw * (i + 0.5), 0, (row - 0.5) * cw)))


func road_extent(i: int) -> Vector2:
	return _ext[i] if i < _ext.size() else Vector2.ZERO


## Road either side of each sample: in the halls out to the square walls
## (round a corner there's far more road), elsewhere the usual half width.
func _measure() -> void:
	var half := road_width * 0.5
	_ext.resize(points.size())
	var sides := {}
	for hall: String in HALLS:
		sides[hall] = [hall_side(hall, -wall_lat(hall)), hall_side(hall, wall_lat(hall))]
	for i in points.size():
		var z := zones[i]
		if not HALL_OF.has(z):
			_ext[i] = Vector2(half, half)
			continue
		var c := Vector2(points[i].x, points[i].z)
		var rr := Vector2(rights[i].x, rights[i].z)
		var ext := Vector2(40.0, 40.0)
		for side: PackedVector2Array in sides[HALL_OF[z]]:
			for k in side.size() - 1:
				var hr: Variant = Geometry2D.segment_intersects_segment(c, c + rr * 40.0, side[k], side[k + 1])
				if hr != null:
					ext.y = minf(ext.y, c.distance_to(hr))
				var hl: Variant = Geometry2D.segment_intersects_segment(c, c - rr * 40.0, side[k], side[k + 1])
				if hl != null:
					ext.x = minf(ext.x, c.distance_to(hl))
		_ext[i] = Vector2(maxf(ext.x - 1.0, 2.0) if ext.x < 40.0 else half, maxf(ext.y - 1.0, 2.0) if ext.y < 40.0 else half)


## The rows of item boxes (map points on the road).
func item_rows() -> Array:
	var lanes := [-6.0, -3.0, 0.0, 3.0, 6.0]
	var rows: Array = []
	for p: Vector2 in [Vector2(420, 650), Vector2(200, 410), Vector2(230, 152), Vector2(560, 236),
			Vector2(870, 38), Vector2(800, 215), Vector2(850, 440), Vector2(820, 668)]:
		rows.append([off_near(p.x, p.y) / length(), lanes])
	return rows


## Offset of the road sample nearest a map point.
func off_near(x: float, y: float) -> float:
	var q := m(x, y)
	var best := INF
	var bi := 0
	for i in points.size():
		if is_gap(i):
			continue
		var dd := Vector2(points[i].x - q.x, points[i].z - q.y).length_squared()
		if dd < best - 0.01:
			best = dd
			bi = i
	return bi * length() / points.size()


func attach(race: Node) -> void:
	_race = race
	hazards.set("race", race)


## Off the museum roof's edge: a launch across to the concert field.
func _physics_process(_delta: float) -> void:
	if _race == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var info: Dictionary = _race.get("info")
	for k: Kart in _race.get("karts"):
		if k.remote or k.airborne or now - float(_jumped.get(k, -99.0)) < 3.0:
			continue
		var off: float = info[k].offset if info.has(k) else -1.0
		if off < 0.0:
			continue
		if off > gap_from - 5.0 and off < gap_from + 1.0 and k.speed > 4.0 and to_local(k.global_position).y > ROOF_H - 2.0:
			_jumped[k] = now
			k.speed = maxf(k.speed, JUMP_SPEED)
			k.launch(JUMP_UP, JUMP_FLOAT)
			if _log:
				print("JUMP %6.2f %s v=%.1f" % [_race.get("race_time"), k.name, k.speed])
