class_name HouseTrack
extends Track
## Hop's House (Project Hop's world, at night; Claude's design, approved by
## the user): the racers are toy-sized, so the house is giant. Hop has taped a
## cardboard race track across his floors. Start in the bedroom, climb the
## stack of library books onto Hop's bed, over the pillow and along the
## blanket, jump off the foot of the bed into the laundry pile, through the
## kitchen under the table and round the chairs, through the tunnel under the
## living room couch past the TV, and down the hallway past Hop's janitor gear
## (the mop bucket, and a dustpan to jump the broom with) back to the bedroom.
##
## Lots of height: anyone who falls off the books or the bed, or wanders far
## off the cardboard, is rescued back onto it (fall_limit, stray_limit).
##
## Points are in "house units" (x east, z south), scaled by S into metres. The
## cardboard keeps square corners (indoors; mitred off PTS); only the CPUs'
## guide line is rounded.

## House units to metres.
const S := 1.4
## [x, z, height, zone], in driving order from the start line (heading north
## out of the hallway into the bedroom). A segment takes its zone from its
## first point.
const PTS := [
	[16, 66, 0, "floor"], [16, 30, 0, "floor"],
	# Up the library books onto the bed, over the pillow, along the blanket.
	[30, 30, 0, "books"], [58, 30, 11, "bed"],
	# Off the foot of the bed, into the laundry pile.
	[112, 30, 11, "gap"], [128, 30, 5, "laundry"], [142, 30, 0, "floor"],
	# The kitchen: under the table, round the chairs.
	[232, 30, 0, "floor"], [252, 54, 0, "floor"], [276, 34, 0, "floor"],
	# The living room: under the couch, past the TV.
	[276, 122, 0, "floor"], [252, 122, 0, "couch"], [188, 122, 0, "floor"],
	[172, 122, 0, "floor"], [172, 150, 0, "floor"],
	# The hallway, and back north into the bedroom.
	[16, 150, 0, "floor"],
]
const ZONES := ["floor", "books", "bed", "gap", "laundry", "couch"]
## The CPUs' guide line round a corner (house units).
const GUIDE_R := 12.0
## Rooms (house units): x0, z0, x1, z1.
const BEDROOM := Rect2(0, 0, 150, 80)
const KITCHEN := Rect2(150, 0, 140, 80)
const LIVING := Rect2(150, 80, 140, 90)
const HALLWAY := Rect2(0, 80, 150, 90)
## The bed (house units) and its height; the kitchen table; the couch.
const BED := Rect2(58, 19, 54, 22)
const BED_H := 11.0
const TABLE := Rect2(186, 14, 40, 34)
const TABLE_H := 15.0
const COUCH := Rect2(190, 112, 60, 20)
const COUCH_GAP := 4.5
## Off the foot of the bed: up-kick (m/s) and float.
const JUMP_UP := 6.0
const JUMP_FLOAT := 0.45

var zones: PackedStringArray = []
var scenery: Node3D
var gap_from := 0.0
var gap_to := 0.0
## The cardboard's corners (metres, x/z) and heights, and per-corner zone.
var corners := PackedVector2Array()
var heights := PackedFloat32Array()
var corner_zones := PackedStringArray()
var _race: Node
var _jumped := {}
var _log := OS.get_cmdline_user_args().has("--racelog")


func _init() -> void:
	road_width = 16.0
	line_margin = 3.0
	wall_height = 1.2
	fall_limit = 3.0
	stray_limit = 42.0
	edge_limit = 0.5   # (the books, the bed, the laundry slope: no way up from the side)
	for n: Array in PTS:
		corners.append(Vector2(float(n[0]), float(n[1])) * S)
		heights.append(float(n[2]) * S)
		corner_zones.append(str(n[3]))
	var raw: Array = []
	for i in corners.size():
		raw.append([Vector3(corners[i].x, heights[i], corners[i].y), corner_zones[i]])
	control_points = _densify(_fillet(raw), 4.0)



## Round each corner for the CPUs' guide line (the cardboard stays square).
func _fillet(raw: Array) -> Array:
	var out: Array = []
	var n := raw.size()
	for i in n:
		var a: Vector3 = raw[(i - 1 + n) % n][0]
		var b: Vector3 = raw[i][0]
		var c: Vector3 = raw[(i + 1) % n][0]
		var zone: String = raw[i][1]
		var flag := (3 if zone == "couch" else 0) | (ZONES.find(zone) << 4)
		var d1 := Vector2(b.x - a.x, b.z - a.z)
		var d2 := Vector2(c.x - b.x, c.z - b.z)
		var turn := absf(d1.angle_to(d2))
		if turn < 0.1:
			out.append([b.x, b.y, b.z, flag])
			continue
		var t := minf(GUIDE_R * S * tan(turn * 0.5), 0.48 * minf(d1.length(), d2.length()))
		var p1 := Vector2(b.x, b.z) - d1.normalized() * t
		var p2 := Vector2(b.x, b.z) + d2.normalized() * t
		var r := t / tan(turn * 0.5)
		var nrm := d1.normalized().orthogonal()
		if nrm.dot(d2) < 0.0:
			nrm = -nrm
		var centre := p1 + nrm * r
		var a1 := (p1 - centre).angle()
		var sweep := angle_difference(a1, (p2 - centre).angle())
		var prev_flag := (3 if str(raw[(i - 1 + n) % n][1]) == "couch" else 0) | (ZONES.find(str(raw[(i - 1 + n) % n][1])) << 4)
		for k in 7:
			var q := centre + Vector2.from_angle(a1 + sweep * k / 6.0) * r
			out.append([q.x, b.y, q.y, prev_flag if k < 3 else flag])
	return out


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
	_build_start_line()
	var sl := get_node_or_null("StartLine") as Node3D
	if sl:
		sl.scale = Vector3(1, 0.9, 1)
	# Pads: down the hallway, and into the living room.
	add_boost_pad(off_near(110.0, 150.0), -3.5)
	add_boost_pad(off_near(110.0, 150.0), 3.5)
	add_boost_pad(off_near(276.0, 92.0), 0.0)
	for p: Array in _pads:
		_build_pad(p[0], p[1])
	var cls: Variant = load("res://tracks/house/house_scenery.gd")
	scenery = (cls as GDScript).new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)


## Sample, read zones, pin heights to the cardboard (the guide line sits on
## it), and find the gap off the bed.
func _sample() -> void:
	super._sample()
	var cnt := points.size()
	zones.resize(cnt)
	for i in cnt:
		zones[i] = ZONES[clampi(walls[i] >> 4, 0, ZONES.size() - 1)]
		var p := points[i]
		p.y = lane_height(Vector2(p.x, p.z))
		points[i] = p
	var step := HeistTrack.length_of(points) / cnt
	for i in cnt:
		var z := zones[i]
		var prev := zones[(i - 1 + cnt) % cnt]
		if z == "gap" and prev != "gap":
			gap_from = i * step
		if z != "gap" and prev == "gap":
			gap_to = i * step
	curve = Curve3D.new()
	curve.bake_interval = 0.5
	curve.up_vector_enabled = false
	for p in points:
		curve.add_point(p)
	curve.add_point(points[0])


## Height of the cardboard (or the books, the bed...) under a point: from the
## nearest stretch between two corners.
func lane_height(p: Vector2) -> float:
	var best := INF
	var y := 0.0
	var n := corners.size()
	for i in n:
		var a := corners[i]
		var b := corners[(i + 1) % n]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_squared_to(a + ab * t)
		if d < best:
			best = d
			y = lerpf(heights[i], heights[(i + 1) % n], t)
	return y


## A point `lat` metres right of corner i's cardboard edge line, mitred (the
## two edges meet in a sharp corner).
func mitre(i: int, lat: float) -> Vector2:
	var n := corners.size()
	var a := corners[(i - 1 + n) % n]
	var b := corners[i]
	var c := corners[(i + 1) % n]
	var r0 := _right(b - a)
	var r1 := _right(c - b)
	var sum := r0 + r1
	var k := 1.0 + r0.dot(r1)
	if k < 0.05:
		return b + r1 * lat
	return b + sum * (lat / k)


static func _right(d: Vector2) -> Vector2:
	var f := d.normalized()
	return Vector2(-f.y, f.x)


## Beside the couch: its skirts are between you and the road.
func cut_off(here: Vector3, off: float) -> bool:
	if zone_at(off) != "couch":
		return false
	var road := point_at(off)
	return Vector2(here.x - road.x, here.z - road.z).length() > road_width * 0.5 + 0.8


func zone_at(offset: float) -> String:
	var i := int(fposmod(offset, length()) / length() * points.size()) % points.size()
	return zones[i]


func is_gap(i: int) -> bool:
	return zones.size() > i and zones[i] == "gap"


## Track offset of the guide point nearest (x, z) in house units.
func off_near(x: float, z: float) -> float:
	var q := Vector2(x, z) * S
	var best := INF
	var bi := 0
	for i in points.size():
		var d := Vector2(points[i].x - q.x, points[i].z - q.y).length_squared()
		if d < best:
			best = d
			bi = i
	return bi * length() / points.size()


## The cardboard (and books, blanket, laundry) is the scenery's, square
## cornered, with its own collision; the smooth guide road isn't built.
func _build_road() -> void:
	pass


func _build_walls() -> void:
	super._build_walls()
	var w := get_node_or_null("Walls") as MeshInstance3D
	if w:
		w.visible = false   # (the couch's skirts are drawn by the scenery)


## The floors are the scenery's (carpet, tiles, boards: off the cardboard is
## the rough); this is just something under everything.
func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.set_meta("surface", "offroad")
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)


func attach(race: Node) -> void:
	_race = race


func item_rows() -> Array:
	var lanes := [-6.0, -3.0, 0.0, 3.0, 6.0]
	var rows: Array = []
	for p: Vector2 in [Vector2(16, 48), Vector2(90, 30), Vector2(205, 30), Vector2(276, 70), Vector2(150, 122), Vector2(60, 150)]:
		rows.append([off_near(p.x, p.y) / length(), lanes])
	return rows


func _physics_process(_delta: float) -> void:
	if _race == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	for k: Kart in _race.karts:
		if k.airborne or now - float(_jumped.get(k, -99.0)) < 3.0:
			continue
		var off: float = _race.info[k].offset if _race.info.has(k) else -1.0
		if off > gap_from - 3.0 and off < gap_from + 1.0 and k.speed > 4.0 and to_local(k.global_position).y > BED_H * S - 2.0:
			_jumped[k] = now
			k.launch(JUMP_UP, JUMP_FLOAT)
			if _log:
				print("JUMP %6.2f %s v=%.1f" % [_race.race_time, k.name, k.speed])
