class_name DungeonTrack
extends Track
## Bingit Quest (Bingit Hockey's hidden dungeon crawler; Claude's layout,
## approved by the user with the bosses taken out): a run down three floors
## of the dungeon, never looping. Each floor is a grid of rink rooms joined
## by stone halls, like Bingit Quest's floor map; each lap is one floor, and
## it ends by dropping through the trapdoor to the floor below (the lap
## gates are the trapdoors). The finish is in the secret room behind the
## purple door on floor 3.
##
## The floors are stacked (floor 2 right under floor 1), FLOOR_H apart. A
## kart going into a trapdoor falls almost straight down, turns in the air
## to face the way on, and lands on a boost.
##
## Map points are units on the approved overhead maps (x right, y down; 1
## unit = M metres): the room grid's cells are 44 x 40 units, each room
## 34 x 30. ROUTE is the guide line in driving order.

const M := 2.0
const FLOOR_H := 16.0
## Room grid (metres): cell centres, room half size, hall half width.
const CELL_X := [-132.0, -44.0, 44.0, 132.0]
const CELL_Z := [-80.0, 0.0, 80.0]
const ROOM_HALF := Vector2(34, 30)
const HALL_HALF := 11.0
## How high the walls go (the next floor's slab sits on them).
const WALL_H := 12.0
## Trapdoor holes: radius (m).
const HOLE_R := 8.0
const CORNER_R := 14.0

## [map x, map y, floor, zone] in driving order from the start line. "drop"
## points are the fall from a trapdoor to the landing below; "hidden" is the
## curve closing back up to the dungeon gate (no road, never driven); "entry"
## is the gate hall behind the grid.
const ROUTE := [
	# Floor 1: start, hunters, the turret gallery, the shop, pinball, the
	# builder room, treasure, goalies, the trapdoor room.
	[-56, -40, 0, "f1"], [-39, -40, 0, "f1"], [-32, -44, 0, "f1"], [-22, -36, 0, "f1"], [-12, -44, 0, "f1"],
	[-5, -40, 0, "f1"], [49, -40, 0, "f1"], [56, -47, 0, "f1"], [70, -47, 0, "f1"], [75, -41, 0, "f1"],
	[66, -29, 0, "f1"], [66, -15, 0, "f1"], [76, -7, 0, "f1"], [76, 7, 0, "f1"], [66, 12, 0, "f1"],
	[55, 7, 0, "f1"], [50, 0, 0, "f1"], [39, 0, 0, "f1"], [32, 5, 0, "f1"], [22, 5, 0, "f1"],
	[20, -6, 0, "f1"], [10, -6, 0, "f1"], [5, 0, 0, "f1"], [-5, 0, 0, "f1"], [-12, -6, 0, "f1"],
	[-20, -10, 0, "f1"], [-30, -7, 0, "f1"], [-33, 2, 0, "f1"], [-27, 9, 0, "f1"], [-22, 12, 0, "f1"],
	[-22, 36, 0, "f1"], [-27, 40, 0, "f1"], [-46, 40, 0, "f1"], [-62, 40, 0, "f1"],
	# Down the trapdoor.
	[-64, 40, 0, "drop1"], [-65, 41.5, 1, "drop1"],
	# Floor 2: landing, the incinerator, the hunter pack, the maze, the
	# spring, the vault, the goalie gaggle, the trapdoor room.
	[-66, 38, 1, "f2"], [-66, 12, 1, "f2"], [-76, 4, 1, "f2"], [-76, -4, 1, "f2"], [-66, -12, 1, "f2"],
	[-66, -34, 1, "f2"], [-60, -40, 1, "f2"], [-39, -40, 1, "f2"], [-20, -40, 1, "f2"], [-20, -28, 1, "f2"],
	[4, -28, 1, "f2"], [4, -14, 1, "f2"], [24, -14, 1, "f2"], [24, 0, 1, "f2"], [39, 0, 1, "f2"],
	[58, 0, 1, "f2"], [64, 6, 1, "f2"], [66, 15, 1, "f2"], [66, 40, 1, "f2"], [49, 40, 1, "f2"],
	[39, 40, 1, "f2"], [30, 36, 1, "f2"], [22, 44, 1, "f2"], [14, 36, 1, "f2"], [5, 40, 1, "f2"],
	[-5, 40, 1, "f2"], [-22, 41, 1, "f2"],
	[-24, 41, 1, "drop2"], [-22.5, 40, 2, "drop2"],
	# Floor 3: landing, turret gallery 2, pinball 2, builder room 2,
	# treasure, the shop, goalies, the spring, and the secret room.
	[-19, 40, 2, "f3"], [49, 40, 2, "f3"], [60, 40, 2, "f3"], [66, 34, 2, "f3"], [66, 15, 2, "f3"],
	[60, 10, 2, "f3"], [60, 2, 2, "f3"], [72, 0, 2, "f3"], [68, -12, 2, "f3"],
	[66, -25, 2, "f3"], [74, -32, 2, "f3"], [76, -42, 2, "f3"], [68, -50, 2, "f3"], [58, -46, 2, "f3"],
	[54, -40, 2, "f3"], [-12, -40, 2, "f3"], [-22, -40, 2, "f3"], [-22, -14, 2, "f3"], [-22, -4, 2, "f3"],
	[-28, 2, 2, "f3"], [-39, 0, 2, "f3"], [-66, 0, 2, "f3"], [-66, -14, 2, "finish"], [-66, -50, 2, "finish"],
	# (Hidden: up and out, back round to the dungeon gate.)
	[-66, -62, 1, "hidden"], [-90, -70, -2, "hidden"], [-120, -50, -2, "hidden"], [-112, -40, 0, "hidden"],
	# The gate hall behind the grid.
	[-99, -40, 0, "entry"], [-88, -40, 0, "entry"], [-76, -40, 0, "entry"], [-66, -40, 0, "entry"],
]
const ZONES := ["f1", "drop1", "f2", "drop2", "f3", "finish", "hidden", "entry"]
## The trapdoors (map units) on floors 1 and 2, and where they land.
const HOLES := [Vector2(-64, 40), Vector2(-24, 41)]
## Which way the road leaves each landing (radians, Kart heading: 0 = -Z).
const LAND_HEADING := [0.0, -PI * 0.5]

var zones: PackedStringArray = []
var drop_from: Array[float] = []
var scenery: DungeonScenery
var hazards: DungeonHazards
var _race: Node
var _ext: PackedVector2Array = []
var _falling := {}       # Kart -> [speed before the drop, floor it dropped from]
var _log := OS.get_cmdline_user_args().has("--racelog")


func _init() -> void:
	road_width = 16.0
	line_margin = 3.5
	fall_limit = 5.0
	kill_y = -60.0
	var raw: Array = []
	for n: Array in ROUTE:
		raw.append([Vector3(float(n[0]) * M, floor_y(int(n[2])), float(n[1]) * M), str(n[3])])
	control_points = _densify(_fillet(raw), 3.0)


static func floor_y(f: int) -> float:
	return -FLOOR_H * f


## Round each corner to an arc (except the drops and the hidden stretch).
func _fillet(raw: Array) -> Array:
	var out: Array = []
	var n := raw.size()
	for i in n:
		var a: Vector3 = raw[(i - 1 + n) % n][0]
		var b: Vector3 = raw[i][0]
		var c: Vector3 = raw[(i + 1) % n][0]
		var zone: String = raw[i][1]
		var flag := ZONES.find(zone) << 4
		var d1 := Vector2(b.x - a.x, b.z - a.z)
		var d2 := Vector2(c.x - b.x, c.z - b.z)
		var turn := absf(d1.angle_to(d2))
		var flat := absf(a.y - b.y) < 0.1 and absf(c.y - b.y) < 0.1
		if turn < 0.1 or not flat or zone in ["hidden", "drop1", "drop2"] or d1.length() < 1.0 or d2.length() < 1.0:
			out.append([b.x, b.y, b.z, flag])
			continue
		var t := minf(CORNER_R * tan(turn * 0.5), 0.48 * minf(d1.length(), d2.length()))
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


## Fill the legs with points `step` apart (no spline overshoot); drops get a
## few points straight down.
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
		var count := int(floor(pa.distance_to(pb) / step))
		for k in range(1, count):
			var q := pa.lerp(pb, float(k) / count)
			out.append([q.x, q.y, q.z, a[3]])
	return out


func build() -> void:
	_sample()
	_build_start_line()
	scenery = DungeonScenery.new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.build(self)
	hazards = DungeonHazards.new()
	hazards.name = "Hazards"
	add_child(hazards)
	hazards.build(self)
	_measure()
	for p: Array in _pads:
		_build_pad(p[0], p[1])


func _sample() -> void:
	super._sample()
	var m := points.size()
	zones.resize(m)
	for i in m:
		zones[i] = ZONES[clampi(walls[i] >> 4, 0, ZONES.size() - 1)]
		walls[i] = 0
	var step := length() / m
	drop_from.clear()
	for i in m:
		var z := zones[i]
		var prev := zones[(i - 1 + m) % m]
		if z != prev and z in ["drop1", "drop2"]:
			drop_from.append(i * step)
		if z == "hidden" and prev != "hidden":
			open_end = i * step
		if z == "finish" and prev != "finish":
			open_finish = i * step


func lap_gate(g: int, laps: int) -> float:
	if laps == 3 and g >= 1 and g <= drop_from.size():
		return drop_from[g - 1]
	return super.lap_gate(g, laps)


func map_floor(offset: float) -> int:
	var o := fposmod(offset, length())
	if open_end > 0.0 and o > open_end:
		return 0   # (the grid)
	var f := 0
	for d in drop_from:
		if o >= d + 6.0:
			f += 1
	return f


func zone_at(offset: float) -> String:
	var i := int(fposmod(offset, length()) / length() * points.size()) % points.size()
	return zones[i]


func is_gap(i: int) -> bool:
	return zones.size() > i and zones[i] in ["drop1", "drop2", "hidden"]


func road_extent(i: int) -> Vector2:
	return _ext[i] if i < _ext.size() else Vector2.ZERO


## Road either side of each sample: out to the room's boards or the hall's
## walls, or anything solid in the way (bumpers, wall pieces, the chest),
## capped so the racing line stays near the designed road.
func _measure() -> void:
	const CAP := 15.0
	var half := road_width * 0.5
	_ext.resize(points.size())
	for i in points.size():
		if is_gap(i):
			_ext[i] = Vector2(half, half)
			continue
		var p := points[i]
		var r := rights[i]
		var f := floor_of_y(p.y)
		var e := Vector2(CAP, CAP)
		for side in 2:
			var s := -1.0 if side == 0 else 1.0
			var d := 0.5
			while d < CAP:
				var q := p + r * (d * s)
				if not scenery.open_at(f, Vector2(q.x, q.z)):
					break
				d += 0.5
			e[side] = maxf(d - 1.6, 2.0)   # (the kart's centre: its half width off the wall)
		_ext[i] = e
	# Taper into narrow places (doorways, nets): the racing line lines up
	# for a doorway well before it, instead of arriving wide and missing it.
	const TAPER := 0.35   # (m of width per m along)
	var n := points.size()
	var step := length() / n
	for pass_ in 2:
		for k in n:
			var i := k if pass_ == 0 else n - 1 - k
			var j := (i - 1 + n) % n if pass_ == 0 else (i + 1) % n
			if is_gap(i) or is_gap(j):
				continue
			_ext[i] = Vector2(minf(_ext[i].x, _ext[j].x + step * TAPER), minf(_ext[i].y, _ext[j].y + step * TAPER))


static func floor_of_y(y: float) -> int:
	return clampi(roundi(-y / FLOOR_H), 0, 2)


## The rows of item boxes: map points on the road (map units).
func item_rows() -> Array:
	var lanes := [-6.0, -3.0, 0.0, 3.0, 6.0]
	var rows: Array = []
	for m: Array in [[63, -47, 0], [-20, -10, 0], [-27, 9, 0], [-50, -40, 1], [24, -7, 1], [10, 40, 1],
			[10, 40, 2], [74, -32, 2], [62, -48, 2], [-22, -25, 2]]:
		rows.append([off_near(Vector2(m[0], m[1]) * M, int(m[2])) / length(), lanes])
	return rows


## Nearest road point on the same floor (the floors are stacked: the plain
## 3D search can pick the road on the floor above or below).
func nearest_offset(local: Vector3) -> float:
	var best := INF
	var bi := 0
	for i in points.size():
		var q := points[i]
		if absf(q.y - local.y) > FLOOR_H * 0.5:
			continue
		var d := q.distance_squared_to(local)
		if d < best:
			best = d
			bi = i
	if best == INF:
		return super.nearest_offset(local)
	return bi * length() / points.size()


## Offset of the road point nearest track-local (x, z) on floor `f`.
func off_near(at: Vector2, f: int) -> float:
	var best := INF
	var bi := 0
	var y := floor_y(f)
	for i in points.size():
		if is_gap(i) or absf(points[i].y - y) > 0.5:
			continue
		var d := Vector2(points[i].x - at.x, points[i].z - at.y).length_squared()
		if d < best:
			best = d
			bi = i
	return bi * length() / points.size()


func attach(race: Node) -> void:
	_race = race
	hazards.race = race
	scenery.finish_line(open_finish)


# --- Trapdoors ---------------------------------------------------------------------------

## A kart that drops into a trapdoor falls nearly straight down (most of its
## speed held back), swings round to face the way on, and lands on a boost
## with its speed back.
func _physics_process(delta: float) -> void:
	if _race == null:
		return
	for k: Kart in _race.get("karts"):
		if k.remote:
			continue
		var lp := to_local(k.global_position)
		if _falling.has(k):
			var st: Array = _falling[k]
			var f: int = st[1]
			k.speed = minf(k.speed, 3.0)
			k.heading = lerp_angle(k.heading, LAND_HEADING[f], minf(delta * 7.0, 1.0))
			if not k.airborne and lp.y < floor_y(f + 1) + 1.5:
				_falling.erase(k)
				k.heading = LAND_HEADING[f]
				k.speed = maxf(float(st[0]) * 0.9, 18.0)
				k.give_boost(0.9)
				scenery.landing_puff(f + 1)
				if _log:
					print("LAND %6.2f %s floor %d" % [float(_race.get("race_time")), k.name, f + 2])
			elif k.rescue_time > 0.0 or lp.y < floor_y(f + 1) - 4.0:
				_falling.erase(k)
			continue
		for f in HOLES.size():
			var h: Vector2 = HOLES[f] * M
			if k.airborne and absf(lp.y - floor_y(f)) < 3.0 and lp.y < floor_y(f) - 0.3 \
					and Vector2(lp.x - h.x, lp.z - h.y).length() < HOLE_R - 0.5:
				_falling[k] = [k.speed, f]
				if _log:
					print("DROP %6.2f %s floor %d v=%.1f" % [float(_race.get("race_time")), k.name, f + 1, k.speed])
