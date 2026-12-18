class_name ApartmentTrack
extends Track
## Apartment Antics (Share Simulator's apartment building; Claude's layout,
## approved by the user 2026-12-15): the racers are toy-sized, so the building
## is giant. Start in the basement hangout, round the back wall and up the
## basement stairs; down the ground-floor hall, through the lobby and up the
## west corridor (the laundry room cuts the corner); two flights up the
## stairwell; down the top-floor hall past the TV room, along the landlord's
## hall, round the card table and through the kitchen; then into the laundry
## chute, two turns of a square spiral down past every floor, and out onto a
## giant beanbag that bounces you back into the basement. The bathroom cuts a
## corner on the top floor, through the tub (deep water: take a boost).
##
## Every stretch is a corridor (the scenery's): a floor, walls and a ceiling
## round each leg of the route, square cornered (indoors). The floors are
## stacked FLOOR_H apart. Only the CPUs' guide line is rounded.
##
## Points in metres: x east, z south, y up.

const FLOOR_H := 24.0
## Half the corridor's width (to the walls' inner faces), and how high its
## ceiling is over the floor.
const HALL := 11.0
const CEIL := 21.0
## [x, z, height, zone] in driving order from the start line (heading west
## along the basement's front wall). A leg takes its zone from its first point.
const PTS := [
	[95, 105, 0, "base"], [20, 105, 0, "base"], [20, 20, 0, "base"],
	[36, 20, 0, "stairs"], [100, 20, 24, "ground"],
	[114, 20, 24, "ground"], [114, 102, 24, "ground"], [20, 102, 24, "ground"], [20, 10, 24, "ground"],
	[-8, 10, 24, "flight"], [-8, 56, 36, "landing"], [-8, 66, 36, "landing"], [-32, 66, 36, "flight"],
	[-32, 18, 48, "top"], [-32, 6, 48, "top"], [24, 6, 48, "top"], [24, 104, 48, "top"],
	[84, 104, 48, "top"], [84, 40, 48, "top"], [153, 40, 48, "top"],
	[153, -7, 48, "chute"], [153, -43, 42, "chute"], [117, -43, 36, "chute"], [117, -7, 30, "chute"],
	[153, -7, 24, "chute"], [153, -43, 18, "chute"], [117, -43, 12, "chute"], [117, -7, 6, "chute"],
	[153, -7, 0, "base"], [153, 105, 0, "base"],
]
const ZONES := ["base", "stairs", "ground", "flight", "landing", "top", "chute"]
## The CPUs' guide line round a corner (m).
const GUIDE_R := 12.0
## Rooms you can't get into (x0, z0, size; floor level): a kart that ends up
## in one (bounced over a low wall) is put back.
const ISLAND := Rect2(31, 5.5, 111, 88.5)
const HANGOUT := Rect2(32.5, 32.5, 108, 60)
const TV_ROOM := Rect2(35, 17, 38, 76)
## The beanbag at the bottom of the chute (z along the basement's east leg).
const BEANBAG_Z := 30.0
const JUMP_UP := 8.5
const JUMP_FLOAT := 0.5
## The kitchen's rolling cans: across the kitchen leg at these x (m), north
## to south, every CAN_EVERY seconds (staggered).
const CAN_X := [112.0, 134.0]
const CAN_EVERY := 6.0
const CAN_SPEED := 12.0
const CAN_R := 1.5

var zones: PackedStringArray = []
var corners := PackedVector2Array()
var heights := PackedFloat32Array()
var corner_zones := PackedStringArray()
var scenery: Node3D
var _race: Node
var _jumped := {}
var _prev_z := {}
var _cans: Array = []     # [Node3D, x, phase seconds]
var _hmm_t := 0.0
var _t := 0.0
var _log := OS.get_cmdline_user_args().has("--racelog")


func _init() -> void:
	road_width = 18.0
	line_margin = 3.0
	fall_limit = 6.0
	kill_y = -20.0
	for n: Array in PTS:
		corners.append(Vector2(float(n[0]), float(n[1])))
		heights.append(float(n[2]))
		corner_zones.append(str(n[3]))
	var raw: Array = []
	for i in corners.size():
		raw.append([Vector3(corners[i].x, heights[i], corners[i].y), corner_zones[i]])
	control_points = _densify(_fillet(raw), 3.0)


## Round each corner for the CPUs' guide line (the halls stay square). The
## heights follow the legs (the chute and the stairs turn while climbing).
func _fillet(raw: Array) -> Array:
	var out: Array = []
	var n := raw.size()
	for i in n:
		var a: Vector3 = raw[(i - 1 + n) % n][0]
		var b: Vector3 = raw[i][0]
		var c: Vector3 = raw[(i + 1) % n][0]
		var flag := ZONES.find(str(raw[i][1])) << 4
		var prev_flag := ZONES.find(str(raw[(i - 1 + n) % n][1])) << 4
		var d1 := Vector2(b.x - a.x, b.z - a.z)
		var d2 := Vector2(c.x - b.x, c.z - b.z)
		var turn := absf(d1.angle_to(d2))
		if turn < 0.1:
			out.append([b.x, b.y, b.z, flag])
			continue
		var t := minf(GUIDE_R * tan(turn * 0.5), 0.48 * minf(d1.length(), d2.length()))
		var p1 := Vector2(b.x, b.z) - d1.normalized() * t
		var p2 := Vector2(b.x, b.z) + d2.normalized() * t
		var y1 := lerpf(a.y, b.y, 1.0 - t / d1.length())
		var y2 := lerpf(b.y, c.y, t / d2.length())
		var r := t / tan(turn * 0.5)
		var nrm := d1.normalized().orthogonal()
		if nrm.dot(d2) < 0.0:
			nrm = -nrm
		var centre := p1 + nrm * r
		var a1 := (p1 - centre).angle()
		var sweep := angle_difference(a1, (p2 - centre).angle())
		for k in 7:
			var q := centre + Vector2.from_angle(a1 + sweep * k / 6.0) * r
			var y := lerpf(y1, b.y, k / 3.0) if k <= 3 else lerpf(b.y, y2, (k - 3) / 3.0)
			out.append([q.x, y, q.y, prev_flag if k < 3 else flag])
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
	_build_ground()
	_build_start_line()
	var cls: Variant = load("res://tracks/apartment/apartment_scenery.gd")
	scenery = (cls as GDScript).new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)
	_cans = scenery.get("cans")


func _sample() -> void:
	super._sample()
	var cnt := points.size()
	zones.resize(cnt)
	for i in cnt:
		zones[i] = ZONES[clampi(walls[i] >> 4, 0, ZONES.size() - 1)]
		walls[i] = 0


## The halls are the scenery's (floors, walls, ceilings, with collision).
func _build_road() -> void:
	pass


func _build_walls() -> void:
	pass


## Something under everything (nothing should get down there).
func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.set_meta("surface", "offroad")
	body.position.y = -3.0
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)


# --- Geometry the scenery shares --------------------------------------------------------

## A point `lat` metres right of corner i's centre line, mitred (the two
## legs' edges meet in a sharp corner).
func mitre(i: int, lat: float) -> Vector2:
	var n := corners.size()
	var a := corners[(i - 1 + n) % n]
	var b := corners[i]
	var c := corners[(i + 1) % n]
	var r0 := _right(b - a)
	var r1 := _right(c - b)
	var k := 1.0 + r0.dot(r1)
	if k < 0.05:
		return b + r1 * lat
	return b + (r0 + r1) * (lat / k)


static func _right(d: Vector2) -> Vector2:
	var f := d.normalized()
	return Vector2(-f.y, f.x)


## Which floor a height is on (0 basement, 1 ground, 2 top).
static func floor_of(y: float) -> int:
	return clampi(roundi(y / FLOOR_H), 0, 2)


func map_floor(offset: float) -> int:
	return floor_of(point_at(offset).y)


func zone_at(offset: float) -> String:
	var i := int(fposmod(offset, length()) / length() * points.size()) % points.size()
	return zones[i]


## Nearest guide point on the same floor (the floors are stacked).
func nearest_offset(local: Vector3) -> float:
	var best := INF
	var bi := 0
	for i in points.size():
		var q := points[i]
		if absf(q.y - local.y) > FLOOR_H * 0.45:
			continue
		var d := q.distance_squared_to(local)
		if d < best:
			best = d
			bi = i
	if best == INF:
		return super.nearest_offset(local)
	return bi * length() / points.size()


## Offset of the guide point nearest (x, z) at height y.
func off_near(x: float, z: float, y := 0.0) -> float:
	var best := INF
	var bi := 0
	for i in points.size():
		if absf(points[i].y - y) > 3.0:
			continue
		var d := Vector2(points[i].x - x, points[i].z - z).length_squared()
		if d < best:
			best = d
			bi = i
	return bi * length() / points.size()


## In the hangout or the TV room (over a low wall): no way back out.
func cut_off(here: Vector3, _off: float) -> bool:
	var p := Vector2(here.x, here.z)
	if absf(here.y) < 8.0 and HANGOUT.has_point(p):
		return true
	return absf(here.y - FLOOR_H * 2.0) < 8.0 and TV_ROOM.grow(-1.0).has_point(p)


func item_rows() -> Array:
	var lanes := [-6.0, -3.0, 0.0, 3.0, 6.0]
	var rows: Array = []
	for p: Vector3 in [Vector3(62, 105, 0), Vector3(20, 60, 0), Vector3(114, 62, 24), Vector3(64, 102, 24),
			Vector3(24, 62, 48), Vector3(118, 40, 48), Vector3(153, 70, 0)]:
		rows.append([off_near(p.x, p.y, p.z) / length(), lanes])
	return rows


func attach(race: Node) -> void:
	_race = race


# --- Things going on ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	_roll_cans()
	if scenery:
		scenery.call("tick", delta)
	if _race == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var bag := Vector2(153.0, BEANBAG_Z)
	for k: Kart in _race.karts:
		if k.remote:
			continue
		var lp := to_local(k.global_position)
		# The beanbag: bounces you up and on (a trick jump), as you go over
		# its top.
		var pz := float(_prev_z.get(k, lp.z))
		_prev_z[k] = lp.z
		if pz < bag.y and lp.z >= bag.y and lp.y < 6.0 and absf(lp.x - bag.x) < HALL \
				and k.speed > 4.0 and now - float(_jumped.get(k, -99.0)) > 3.0:
			_jumped[k] = now
			k.launch(JUMP_UP, JUMP_FLOAT)
			scenery.call("squash_beanbag")
			if _log:
				print("BOUNCE %6.2f %s v=%.1f" % [_race.race_time, k.name, k.speed])
		# The cans.
		if absf(lp.y - FLOOR_H * 2.0) < 3.0:
			for c: Array in _cans:
				var n := c[0] as Node3D
				if not n.visible:
					continue
				if Vector2(lp.x - n.position.x, lp.z - n.position.z).length() < CAN_R + 1.4 and k.spin_time <= 0.0 and k.boost_time <= 0.0:
					k.spin_out(0.7)
					if _log:
						print("CAN %6.2f %s" % [_race.race_time, k.name])
		# The landlord hears you go by.
		if absf(lp.y - FLOOR_H * 2.0) < 3.0 and absf(lp.z - 104.0) < 10.0 and absf(lp.x - 54.0) < 12.0:
			scenery.call("landlord_hmm")


## Energy-drink cans roll out of the kitchen and across the hall, one at a
## time each, then off under the bathroom door.
func _roll_cans() -> void:
	var z0 := 12.0
	var z1 := 50.0
	for c: Array in _cans:
		var n := c[0] as Node3D
		var cycle := fposmod(_t + float(c[2]), CAN_EVERY)
		var roll := (z1 - z0) / CAN_SPEED
		n.visible = cycle < roll
		n.position = Vector3(float(c[1]), 48.0 + CAN_R, z0 + cycle * CAN_SPEED)
		n.rotation.x = cycle * CAN_SPEED / CAN_R
		n.set_meta("vel", Vector3(0, 0, CAN_SPEED) if n.visible else Vector3.ZERO)
		if n.visible and not n.is_in_group("cpu_avoid"):
			n.add_to_group("cpu_avoid")
		elif not n.visible and n.is_in_group("cpu_avoid"):
			n.remove_from_group("cpu_avoid")
