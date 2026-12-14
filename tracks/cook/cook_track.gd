class_name CookTrack
extends Track
## The Cooking Show (Tingot Clicker's first world; Claude's design, approved by
## the user): toy-sized karts on Tingot's giant kitchen set. Along the checkered
## studio floor past the audience, up a giant spatula onto the worktop, over the
## chopping board (knives: CHOP!), through the spilled sauce, tossed over the
## lit burner by the frying pan (FLIP!), round the stock pot, through the oven
## (BAKE!) and down its open door to the floor, along the tomato lane and round
## the kitchen island.
##
## Everything's in metres, as on the approved map: x east, z south. Square
## corners (indoors; mitred off PTS), only round the stock pot does the road
## curve; the CPUs' guide line is rounded everywhere.
##
## Anyone who falls off the worktops is rescued back onto them (fall_limit).

## The worktops' height.
const H := 9.0
## [x, z, height, zone], in driving order from just before the start line. A
## segment takes its zone from its first point. ("pot" is replaced by the bend.)
const PTS := [
	[98, 205, 0, "floor"], [327, 205, 0, "floor"],
	[327, 182, 0, "spatula"], [327, 148, H, "board"], [327, 78, H, "counter"],
	[327, 34, H, "counter"], [243, 34, H, "stove"], [167, 34, H, "counter"],
	[70, 34, H, "pot"],
	[38, 66, H, "oven"], [38, 84, H, "door"], [38, 111, 0, "floor"],
	[38, 125, 0, "tomato"], [250, 125, 0, "floor"], [250, 165, 0, "floor"],
	[38, 165, 0, "floor"], [38, 205, 0, "floor"],
]
## The bend round the stock pot: its centre, radius and how many pieces.
const BEND := Vector2(70, 66)
const BEND_R := 32.0
const BEND_N := 10
## The CPUs' guide line round a square corner.
const GUIDE_R := 14.0

var zones: PackedStringArray = []
var scenery: Node3D
var hazards: Node3D
## The road's corners (x/z) and heights, and per-corner zone.
var corners := PackedVector2Array()
var heights := PackedFloat32Array()
var corner_zones := PackedStringArray()


func _init() -> void:
	road_width = 16.0
	line_margin = 3.0
	wall_height = 1.2
	fall_limit = 3.0
	stray_limit = 46.0
	edge_limit = 0.5   # (the worktops, the spatula, the oven door: no way up from the side)
	for n: Array in PTS:
		corners.append(Vector2(float(n[0]), float(n[1])))
		heights.append(float(n[2]))
		corner_zones.append(str(n[3]))
		if str(n[3]) == "pot":
			for k in range(1, BEND_N):
				corners.append(BEND + Vector2.from_angle(-PI * 0.5 - PI * 0.5 * k / BEND_N) * BEND_R)
				heights.append(H)
				corner_zones.append("pot")
	control_points = _guide()


## The CPUs' line: the corners, rounded off where they're square.
func _guide() -> Array:
	var n := corners.size()
	var line := PackedVector2Array()
	for i in n:
		var a := corners[(i - 1 + n) % n]
		var b := corners[i]
		var c := corners[(i + 1) % n]
		var d1 := (b - a).normalized()
		var d2 := (c - b).normalized()
		var turn := absf(d1.angle_to(d2))
		if turn < 0.5:
			line.append(b)
			continue
		var t := GUIDE_R * tan(turn * 0.5)
		var p1 := b - d1 * t
		var p2 := b + d2 * t
		var nrm := d1.orthogonal()
		if nrm.dot(d2) < 0.0:
			nrm = -nrm
		var centre := p1 + nrm * GUIDE_R
		var a1 := (p1 - centre).angle()
		var sweep := angle_difference(a1, (p2 - centre).angle())
		for k in 7:
			line.append(centre + Vector2.from_angle(a1 + sweep * k / 6.0) * GUIDE_R)
	var out: Array = []
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		var steps := maxi(1, int(a.distance_to(b) / 4.0))
		for k in steps:
			var q := a.lerp(b, float(k) / steps)
			out.append([q.x, lane_height(q), q.y, 0])
	return out


func build() -> void:
	_sample()
	_build_ground()
	_build_start_line()
	for p: Array in [[178.0, 205.0, -3.5], [178.0, 205.0, 3.5], [110.0, 165.0, 0.0]]:
		add_boost_pad(off_near(p[0], p[1]), p[2])
	for p: Array in _pads:
		_build_pad(p[0], p[1])
	scenery = (load("res://tracks/cook/cook_scenery.gd") as GDScript).new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)
	hazards = (load("res://tracks/cook/cook_hazards.gd") as GDScript).new()
	hazards.name = "Hazards"
	add_child(hazards)
	hazards.call("build", self)


## Sample, then pin every point to the road's height and zone.
func _sample() -> void:
	super._sample()
	zones.resize(points.size())
	curve = Curve3D.new()
	curve.bake_interval = 0.5
	curve.up_vector_enabled = false
	for i in points.size():
		var p := points[i]
		var q := Vector2(p.x, p.z)
		p.y = lane_height(q)
		points[i] = p
		zones[i] = corner_zones[_segment(q)]
		curve.add_point(p)
	curve.add_point(points[0])


## The stretch of road (its first corner) nearest a point.
func _segment(p: Vector2) -> int:
	var best := INF
	var bi := 0
	var n := corners.size()
	for i in n:
		var d := p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, corners[i], corners[(i + 1) % n]))
		if d < best:
			best = d
			bi = i
	return bi


func lane_height(p: Vector2) -> float:
	var i := _segment(p)
	var j := (i + 1) % corners.size()
	var ab := corners[j] - corners[i]
	return lerpf(heights[i], heights[j], clampf((p - corners[i]).dot(ab) / ab.length_squared(), 0.0, 1.0))


## A point `lat` metres right of corner i, mitred (the two edges meet in a
## sharp corner).
func mitre(i: int, lat: float) -> Vector2:
	var n := corners.size()
	var r0 := _right(corners[i] - corners[(i - 1 + n) % n])
	var r1 := _right(corners[(i + 1) % n] - corners[i])
	return corners[i] + (r0 + r1) * (lat / (1.0 + r0.dot(r1)))


static func _right(d: Vector2) -> Vector2:
	var f := d.normalized()
	return Vector2(-f.y, f.x)


func zone_at(offset: float) -> String:
	return zones[int(fposmod(offset, length()) / length() * points.size()) % points.size()]


## In the oven, its sides are between you and the road.
func cut_off(here: Vector3, off: float) -> bool:
	if zone_at(off) != "oven":
		return false
	var road := point_at(off)
	return Vector2(here.x - road.x, here.z - road.z).length() > 12.0


## Track offset of the guide point nearest (x, z).
func off_near(x: float, z: float) -> float:
	var q := Vector2(x, z)
	var best := INF
	var bi := 0
	for i in points.size():
		var d := Vector2(points[i].x, points[i].z).distance_squared_to(q)
		if d < best:
			best = d
			bi = i
	return bi * length() / points.size()


## The studio floor is drawn by the scenery; this is what you drive on off the road.
func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.set_meta("surface", "offroad")
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)


func attach(race: Node) -> void:
	hazards.set("race", race)
	scenery.call("attach", race)


func item_rows() -> Array:
	var lanes := [-6.0, -3.0, 0.0, 3.0, 6.0]
	var rows: Array = []
	for p: Vector2 in [Vector2(225, 205), Vector2(327, 62), Vector2(130, 34), Vector2(225, 125), Vector2(170, 165)]:
		rows.append([off_near(p.x, p.y) / length(), lanes])
	return rows
