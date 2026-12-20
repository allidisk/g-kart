class_name MansionTrack
extends Track
## Midnight Mansion (Project Echo: the mansion, the heist game's next map, not
## built there yet; Claude's layout, approved by the user 2026-12-18). The
## racers are toy-sized, so the house is giant. Start in the grand foyer, up
## the left grand staircase to the upstairs gallery (spilled marbles) and
## round the library, down the grand stairs into the ballroom: over the
## piano-key ramp (it plays a scale) into a jump, past the loose cleaning
## robot, into the east wing (creaky doors swing across it), with a vent
## cutting straight down the middle of its S-bend, then through the glass
## conservatory under the aurora (puddles) and back into the foyer.
##
## Every stretch is a corridor (the scenery's), square cornered like Apartment
## Antics; only the CPUs' guide line is rounded. Points in metres: x east,
## z south, y up.

## The upstairs floor's height.
const UP_H := 22.0
## Half the corridor's width (to the walls' inner faces), and its ceiling.
const HALL := 11.0
const CEIL := 19.0
## [x, z, height, zone] in driving order from the start line (heading north
## up the foyer). A leg takes its zone from its first point.
const PTS := [
	[160, 180, 0, "foyer"], [160, 152, 0, "foyer"], [120, 152, 0, "stairs"],
	[120, 96, 22, "up"], [32, 96, 22, "up"], [32, 24, 22, "up"], [112, 24, 22, "down"],
	[176, 24, 0, "hall"], [248, 24, 0, "hall"],
	[248, 80, 0, "wing"], [312, 80, 0, "wing"], [312, 128, 0, "wing"], [264, 128, 0, "wing"],
	[264, 176, 0, "wing"], [312, 176, 0, "glass"], [312, 224, 0, "glass"], [160, 224, 0, "foyer"],
]
const ZONES := ["foyer", "stairs", "up", "down", "hall", "wing", "glass"]
const GUIDE_R := 12.0
## Rooms you can't get into (x0, z0, size; ground floor): over a railing.
const SEALED := [Rect2(174, 130, 50, 80), Rect2(96, 166, 50, 74), Rect2(176, 37, 59, 56), Rect2(224, 189, 75, 22)]
## The piano-key ramp (on the ballroom's north leg, z 24): 8 white keys from
## KEY_X0, KEY_W deep each, rising to KEY_TOP; you leave its top edge in a
## trick jump.
const KEY_X0 := 186.0
const KEY_W := 2.6
const KEY_TOP := 2.4
const NOTES := ["c4", "d4", "e4", "f4", "g4", "a4", "b4", "c5"]
const JUMP_UP := 5.5
const JUMP_FLOAT := 0.3
## The cleaning robot's patch of the ballroom's east leg (x 248).
const ROBOT_R := 2.2
## Slippery spots (x, z, height): spilled marbles upstairs, puddles in the
## conservatory. A spin if you run over one (not boosting).
const SLIPS := [Vector3(96, 101, 22), Vector3(64, 91, 22), Vector3(280, 219, 0), Vector3(206, 229, 0)]
const SLIP_R := 3.0

var zones: PackedStringArray = []
var corners := PackedVector2Array()
var heights := PackedFloat32Array()
var corner_zones := PackedStringArray()
var scenery: Node3D
var _race: Node
var _key := {}         # kart -> last piano key under it (-1 off)
var _jumped := {}
var _slipped := {}
var _robot: Node3D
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


## Round each corner for the CPUs' guide line (the halls stay square).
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
	var cls: Variant = load("res://tracks/mansion/mansion_scenery.gd")
	scenery = (cls as GDScript).new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)
	_robot = scenery.get("robot")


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

## A point `lat` metres right of corner i's centre line, mitred.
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


## Which floor a height is on (0 ground, 1 upstairs).
static func floor_of(y: float) -> int:
	return clampi(roundi(y / UP_H), 0, 1)


func map_floor(offset: float) -> int:
	return floor_of(point_at(offset).y)


func zone_at(offset: float) -> String:
	var i := int(fposmod(offset, length()) / length() * points.size()) % points.size()
	return zones[i]


## Nearest guide point on the same floor (upstairs is over nothing, but the
## stairs pass close to the foyer).
func nearest_offset(local: Vector3) -> float:
	var best := INF
	var bi := 0
	for i in points.size():
		var q := points[i]
		if absf(q.y - local.y) > UP_H * 0.45:
			continue
		var d := q.distance_squared_to(local)
		if d < best:
			best = d
			bi = i
	if best == INF:
		return super.nearest_offset(local)
	return bi * length() / points.size()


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


## Over a railing into the foyer, the ballroom or the conservatory's pool:
## no way back out.
func cut_off(here: Vector3, _off: float) -> bool:
	if absf(here.y) > 8.0:
		return false
	var p := Vector2(here.x, here.z)
	for r: Rect2 in SEALED:
		if r.has_point(p):
			return true
	return false


func item_rows() -> Array:
	var lanes := [-6.0, -3.0, 0.0, 3.0, 6.0]
	var rows: Array = []
	for p: Vector3 in [Vector3(160, 166, 0), Vector3(80, 96, 22), Vector3(32, 60, 22), Vector3(232, 24, 0),
			Vector3(312, 104, 0), Vector3(264, 152, 0), Vector3(250, 224, 0)]:
		rows.append([off_near(p.x, p.y, p.z) / length(), lanes])
	return rows


func attach(race: Node) -> void:
	_race = race


# --- Things going on ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	_move_robot()
	var karts: Array = _race.karts if _race else []
	if scenery:
		scenery.call("tick", delta, karts)
	if _race == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	for k: Kart in karts:
		var lp := to_local(k.global_position)
		if k.remote:
			continue
		# The piano keys: each one you roll onto plays its note; off the top
		# key, a jump.
		var key := -1
		if lp.y < 6.0 and absf(lp.z - 24.0) < HALL and lp.x >= KEY_X0 - 0.5 and lp.x < KEY_X0 + KEY_W * NOTES.size() + 0.5:
			key = clampi(int((lp.x - KEY_X0) / KEY_W), 0, NOTES.size() - 1)
		var was := int(_key.get(k, -1))
		_key[k] = key
		if key != was and key >= 0 and not k.airborne:
			Sfx.at(k, "piano_" + NOTES[key])
			scenery.call("press_key", key)
		if was == NOTES.size() - 1 and lp.x >= KEY_X0 + KEY_W * NOTES.size() and k.speed > 4.0 \
				and now - float(_jumped.get(k, -99.0)) > 3.0:
			_jumped[k] = now
			k.launch(JUMP_UP, JUMP_FLOAT)
			if _log:
				print("PIANO %6.2f %s v=%.1f" % [_race.race_time, k.name, k.speed])
		# The robot and the slippery spots spin you (unless you're boosting).
		if k.spin_time > 0.0 or k.boost_time > 0.0 or k.airborne:
			continue
		var hit := ""
		if _robot and absf(lp.y) < 3.0 and Vector2(lp.x - _robot.position.x, lp.z - _robot.position.z).length() < ROBOT_R + 1.4:
			hit = "ROBOT"
		for s: Vector3 in SLIPS:
			if absf(lp.y - s.y) < 3.0 and Vector2(lp.x - s.x, lp.z - s.z).length() < SLIP_R:
				hit = "SLIP"
		if hit != "" and now - float(_slipped.get(k, -99.0)) > 2.0:
			_slipped[k] = now
			k.spin_out(0.7 if hit == "ROBOT" else 0.5)
			if _log:
				print("%s %6.2f %s" % [hit, _race.race_time, k.name])


## The cleaning robot wanders up and down the ballroom's east leg, side to
## side (a slow figure of eight).
func _move_robot() -> void:
	if _robot == null:
		return
	var s := _t * 0.32
	var p := Vector3(248.0 + sin(s * 2.0) * 7.0, 0.0, 52.0 + sin(s) * 16.0)
	var v := (p - _robot.position) / maxf(get_physics_process_delta_time(), 0.001)
	if v.length_squared() > 0.01:
		_robot.rotation.y = atan2(-v.x, -v.z)
	_robot.position = p
	_robot.set_meta("vel", v)
