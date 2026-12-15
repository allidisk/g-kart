class_name StreetTrack
extends Track
## Main Street (Arena Cards' downtown; traced from the user's napkin,
## 2026-12-15, 0.36 m a napkin pixel): down Main Street from the start, north
## round the Town Hall, a jog round the laundromat, square round the diner's
## block, the bus depot hairpin, the long church straight west, the back lots,
## the road works jump (green boost panels fling you over the dug-up street)
## and round the fountain plaza back onto Main Street.
##
## Three back alleys cut corners (the napkin's red dashes). They're open, but
## their ground is "deep" (trash, puddles, potholes): a crawl unless you're
## boosting. Traffic drives the town's streets both ways (StreetTraffic).
##
## Everything's in metres: x east, z south, as on the approved map. The road is
## flat (y 0) except over the pit.

## The road's corners: [x, z, zone], in driving order from the start line. A
## stretch takes its zone from its first corner. Each square corner is rounded
## to R metres (the street's kerb line).
const CORNERS := [
	[164, 56, "main"], [193, 56, "hall"], [193, 8, "hall"], [297, 8, "hall"],
	[297, 107, "laundry"], [346, 107, "laundry"], [346, 145, "laundry"],
	[241, 145, "diner"], [241, 205, "diner"], [188, 205, "diner"],
	[188, 284, "diner"], [274, 284, "depot"], [274, 236, "depot"],
	[306, 236, "depot"], [306, 334, "church"], [97, 334, "lots"],
	[97, 251, "lots"], [47, 251, "works"], [61, 106, "plaza"],
	[9, 106, "plaza"], [9, 56, "main"],
]
const R := 15.0
## The road works: this share of the stretch from corner 17 to 18 is dug up.
const PIT_SEG := 17
const PIT_T := Vector2(0.317, 0.71)
const PIT_DEPTH := 7.0
## Back alleys (the napkin's red dashes): from, to, half width.
const ALLEYS := [
	[Vector2(193, 56), Vector2(297, 56), 5.0],
	[Vector2(297, 107), Vector2(297, 145), 5.0],
	[Vector2(241, 205), Vector2(274, 236), 5.0],
]

var zones: PackedStringArray = []
var scenery: Node3D
var hazards: Node3D
var traffic: Node3D
## The pit's span along the lap (m).
var gap_from := 0.0
var gap_to := 0.0
## Each alley's road offsets at its two ends.
var alley_offs: Array[Vector2] = []
var _corner_v := PackedVector2Array()


func _init() -> void:
	road_width = 18.0
	line_margin = 3.0
	wall_height = 1.6
	fall_limit = 3.0
	round_edges = true
	for c: Array in CORNERS:
		_corner_v.append(Vector2(float(c[0]), float(c[1])))
	control_points = _line()


## The centre line, every 3 m: straight between corners, round them on an arc.
## Walls both sides, except where an alley opens off the road and over the pit.
func _line() -> Array:
	var n := _corner_v.size()
	var path := PackedVector2Array()
	for i in n:
		var a := _corner_v[(i - 1 + n) % n]
		var b := _corner_v[i]
		var c := _corner_v[(i + 1) % n]
		var d1 := (b - a).normalized()
		var d2 := (c - b).normalized()
		var turn := absf(d1.angle_to(d2))
		if turn < 0.2:
			path.append(b)
			continue
		var t := R * tan(turn * 0.5)
		var p1 := b - d1 * t
		var p2 := b + d2 * t
		var nrm := d1.orthogonal()
		if nrm.dot(d2) < 0.0:
			nrm = -nrm
		var centre := p1 + nrm * R
		var a1 := (p1 - centre).angle()
		var sweep := angle_difference(a1, (p2 - centre).angle())
		var steps := maxi(3, int(absf(sweep) * R / 3.0))
		for k in steps + 1:
			path.append(centre + Vector2.from_angle(a1 + sweep * k / steps) * R)
	var out: Array = []
	var m := path.size()
	for i in m:
		var a := path[i]
		var b := path[(i + 1) % m]
		var steps := maxi(1, int(a.distance_to(b) / 3.0))
		for k in steps:
			var q := a.lerp(b, float(k) / steps)
			var fwd := (b - a).normalized()
			out.append([q.x, 0.0, q.y, _wall_flags(q, fwd)])
	return out


## Which sides get a wall at q (1 left, 2 right): none over the pit, and none
## where an alley opens off that side.
func _wall_flags(q: Vector2, fwd: Vector2) -> int:
	if in_pit(q, 6.0):
		return 0
	var right := Vector2(-fwd.y, fwd.x)
	var flags := 0
	for side in [1, 2]:
		var s := -1.0 if side == 1 else 1.0
		var e := q + right * s * (road_width * 0.5 + 0.5)
		var open := false
		for al: Array in ALLEYS:
			var c := Geometry2D.get_closest_point_to_segment(e, al[0], al[1])
			if c.distance_to(e) < float(al[2]) - 0.5:
				open = true
		if not open:
			flags |= side
	return flags


## Is (x, z) over the dug-up street (`grow` m wider all round)?
func in_pit(q: Vector2, grow := 0.0) -> bool:
	var a := _corner_v[PIT_SEG]
	var b := _corner_v[PIT_SEG + 1]
	var ab := b - a
	var t := (q - a).dot(ab) / ab.length_squared()
	var lat := absf((q - a).dot(ab.normalized().orthogonal()))
	var slack := grow / ab.length()
	return t > PIT_T.x - slack and t < PIT_T.y + slack and lat < road_width * 0.5 + 4.0 + grow


func build() -> void:
	_sample()
	_build_road()
	_build_walls()
	var w := get_node_or_null("Walls") as MeshInstance3D
	if w:
		w.visible = false   # (the scenery draws the barriers; this is what stops you)
	_build_start_line()
	scenery = (load("res://tracks/street/street_scenery.gd") as GDScript).new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)
	hazards = (load("res://tracks/street/street_hazards.gd") as GDScript).new()
	hazards.name = "Hazards"
	add_child(hazards)
	hazards.call("build", self)
	traffic = (load("res://tracks/street/street_traffic.gd") as GDScript).new()
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.call("build", self)


func _sample() -> void:
	super._sample()
	var cnt := points.size()
	zones.resize(cnt)
	for i in cnt:
		var q := Vector2(points[i].x, points[i].z)
		zones[i] = "gap" if in_pit(q) else str(CORNERS[_segment(q)][2])
	var step := length() / cnt
	for i in cnt:
		var prev := zones[(i - 1 + cnt) % cnt]
		if zones[i] == "gap" and prev != "gap":
			gap_from = i * step
		if zones[i] != "gap" and prev == "gap":
			gap_to = i * step
	alley_offs.clear()
	for al: Array in ALLEYS:
		var a: Vector2 = al[0]
		var b: Vector2 = al[1]
		alley_offs.append(Vector2(curve.get_closest_offset(Vector3(a.x, 0, a.y)), curve.get_closest_offset(Vector3(b.x, 0, b.y))))


func _build_road() -> void:
	super._build_road()
	var road := get_node_or_null("Road") as MeshInstance3D
	if road:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://tracks/street/street_road.gdshader")
		mat.set_shader_parameter("asphalt", load("res://tracks/street/tex/road.png"))
		mat.set_shader_parameter("road_width", road_width)
		road.material_override = mat


## The stretch of road (its first corner) nearest a point.
func _segment(p: Vector2) -> int:
	var best := INF
	var bi := 0
	var n := _corner_v.size()
	for i in n:
		var d := p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, _corner_v[i], _corner_v[(i + 1) % n]))
		if d < best:
			best = d
			bi = i
	return bi


func zone_at(offset: float) -> String:
	return zones[int(fposmod(offset, length()) / length() * points.size()) % points.size()]


func is_gap(i: int) -> bool:
	return zones.size() > i and zones[i] == "gap"


## In an alley: how far along it (0..1), or -1 if not in one. Which one in `which`.
func alley_at(local: Vector3, which: Array = []) -> float:
	var q := Vector2(local.x, local.z)
	for n in ALLEYS.size():
		var al: Array = ALLEYS[n]
		var a: Vector2 = al[0]
		var b: Vector2 = al[1]
		var ab := b - a
		var t := (q - a).dot(ab) / ab.length_squared()
		if t < 0.0 or t > 1.0:
			continue
		if q.distance_to(a + ab * t) > float(al[2]) + 1.5:
			continue
		var near := curve.get_closest_point(Vector3(q.x, 0, q.y))
		if Vector2(near.x - q.x, near.z - q.y).length() < road_width * 0.5:
			continue   # (still on the road at the alley's mouth)
		which.append(n)
		return t
	return -1.0


## Down an alley, your place on the lap moves smoothly from the road you left
## to the road you'll come out on (the nearest road is somewhere else
## entirely). Over the pit: the far side (a kart in the pit is put back there).
func closest_offset(local: Vector3, hint := -1.0) -> float:
	var which: Array = []
	var t := alley_at(local, which)
	if t >= 0.0:
		var o := alley_offs[which[0]]
		return lerpf(o.x, o.y, t)
	var off := super.closest_offset(local, hint)
	if off > gap_from - 1.0 and off < gap_to:
		return gap_to + 3.0 if local.y < -1.0 or off > gap_from + 2.0 else off
	return off


func attach(race: Node) -> void:
	hazards.set("race", race)
	traffic.set("race", race)
	scenery.call("attach", race)


## Off-road (outside the barriers) is the town: no way out but the alleys.
func cut_off(here: Vector3, off: float) -> bool:
	if alley_at(here) >= 0.0:
		return false
	var road := point_at(off)
	return Vector2(here.x - road.x, here.z - road.z).length() > road_width * 0.5 + 2.5 and not is_gap(int(fposmod(off, length()) / length() * points.size()))


## Track offset of the centre line nearest (x, z).
func off_near(x: float, z: float) -> float:
	return curve.get_closest_offset(Vector3(x, 0, z))


func item_rows() -> Array:
	var lanes := [-6.0, -3.0, 0.0, 3.0, 6.0]
	var rows: Array = []
	for p: Vector2 in [Vector2(110, 56), Vector2(245, 8), Vector2(188, 245), Vector2(185, 334), Vector2(57, 130)]:
		rows.append([off_near(p.x, p.y) / length(), lanes])
	return rows
