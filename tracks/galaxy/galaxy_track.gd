class_name GalaxyTrack
extends Track
## Galaxy Cruise (G-Kart's own: no home game; Claude's layout, approved by
## the user for the final cup, big and grand on purpose): a lap of a space
## cruise liner and the moon it's passing.
##
## From the start in the departure hangar, a square zig-zag; the promenade's
## S-bend over the kiosk (or the flat lower lane, where luggage carts roll
## across); round the pool dome; out of the bow window onto the glass star
## bridge's switchbacks; across the moon (low gravity, meteors, a cut
## through the big crater); the comet jump onto the sail spar; a slalom
## round the masts in the solar wind; down the two-storey engine corkscrew;
## and the cargo bay's square chicane back into the hangar.
##
## ROUTE is the approved map's road, in map units (x right, y down; U metres
## each), as straight runs (L) and curves (Q, a quadratic Bezier like the
## map's SVG), in driving order from the start line.

const U := 0.7
const ORIGIN := Vector2(240, 470)
## The hull's deck is y 0; the moon's surface; the spar.
const MOON_Y := 14.0
const SPAR_Y := 10.0
## The corkscrew: centre (map), radius (map units), turns.
const HELIX_C := Vector2(150, 230)
const HELIX_R := 50.0
const HELIX_TURNS := 1.25
## Indoor corners: the guide's radius (m). The walls stay square.
const CORNER_R := 11.0
## Off the moon's lip: up-kick (m/s) and float (s).
const JUMP_UP := 6.0
const JUMP_FLOAT := 1.2
## The comet jump always carries you across: at least this fast off the lip.
const JUMP_SPEED := 21.0
## [op, ...map numbers, zone]. "H" = the corkscrew (generated).
const ROUTE := [
	["L", 300, 470, "hangar"], ["L", 300, 400, "hangar"], ["L", 370, 400, "hangar"], ["L", 370, 470, "hangar"],
	["L", 410, 470, "hangar"],
	["Q", 445, 470, 465, 430, "promenade"], ["Q", 485, 385, 520, 385, "promenade"],
	["Q", 555, 385, 575, 430, "promenade"], ["Q", 590, 470, 630, 470, "promenade"],
	["Q", 665, 470, 665, 425, "dome"], ["Q", 665, 352, 720, 352, "dome"], ["Q", 790, 352, 790, 420, "dome"],
	["Q", 790, 468, 830, 468, "bow"], ["L", 870, 458, "bow"],
	["Q", 945, 450, 945, 390, "bridge"], ["L", 945, 330, "bridge"], ["Q", 945, 290, 905, 290, "bridge"],
	["L", 800, 290, "bridge"], ["Q", 760, 290, 760, 255, "bridge"], ["Q", 760, 220, 800, 220, "bridge"],
	["L", 915, 220, "bridge"], ["Q", 955, 220, 955, 185, "bridge"], ["Q", 955, 150, 915, 150, "bridge"],
	["L", 765, 150, "bridge"],
	["Q", 715, 152, 705, 105, "moon"], ["Q", 695, 58, 652, 62, "moon"], ["Q", 612, 66, 620, 108, "moon"],
	["Q", 628, 150, 600, 166, "moon"], ["L", 546, 168, "moon"],
	["L", 512, 158, "gap"],
	["Q", 455, 150, 440, 115, "spar"], ["Q", 425, 75, 390, 75, "spar"], ["Q", 355, 75, 345, 112, "spar"],
	["Q", 335, 150, 300, 150, "spar"], ["Q", 265, 150, 255, 115, "spar"], ["Q", 245, 80, 215, 80, "spar"],
	["Q", 180, 80, 180, 118, "spar"], ["Q", 180, 180, 150, 180, "spar"],
	["H", "helix"],
	["L", 100, 322, "helix"],
	["L", 100, 400, "cargo"], ["L", 160, 400, "cargo"], ["L", 160, 470, "cargo"], ["L", 240, 470, "cargo"],
]
const ZONES := ["hangar", "promenade", "dome", "bow", "bridge", "moon", "gap", "spar", "helix", "cargo"]
## Indoor zones: square corners, the hull's walls.
const INDOOR := ["hangar", "cargo", "promenade", "dome", "bow"]
## Outdoor roads with glass rails either side.
const RAILED := ["bridge", "spar", "helix"]

var zones: PackedStringArray = []
var gap_from := 0.0
var gap_to := 0.0
var scenery: GalaxyScenery
var hazards: GalaxyHazards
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
	kill_y = -45.0
	control_points = _route()


## Map point -> track-local metres (x, z).
static func m(x: float, y: float) -> Vector2:
	return (Vector2(x, y) - ORIGIN) * U


static func m3(x: float, y: float, h := 0.0) -> Vector3:
	var p := m(x, y)
	return Vector3(p.x, h, p.y)


## The route as dense control points [x, y, z, zone << 4], heights filled in
## per zone afterwards.
func _route() -> Array:
	var pts: Array = []   # [Vector2 (m), zone]
	var cur := m(ORIGIN.x, ORIGIN.y)
	pts.append([cur, "hangar"])
	# Indoor straight runs: collect corners, then fillet.
	var i := 0
	while i < ROUTE.size():
		var op: Array = ROUTE[i]
		var zone: String = op[-1]
		match str(op[0]):
			"L":
				if zone in INDOOR:
					# A run of indoor L corners: fillet them together.
					var corners: Array = [cur]
					var zs: Array = [zone]
					while i < ROUTE.size() and str(ROUTE[i][0]) == "L" and str(ROUTE[i][-1]) in INDOOR:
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
			"H":
				var hc := m(HELIX_C.x, HELIX_C.y)
				var r := HELIX_R * U
				var a0 := -PI * 0.5   # (top of the circle on the map: -z)
				var sweep := -TAU * HELIX_TURNS   # (west first: anticlockwise on the map)
				var n := int(absf(sweep) * r / 3.0)
				for k in range(1, n + 1):
					var a := a0 + sweep * k / n
					pts.append([hc + Vector2(cos(a), sin(a)) * r, zone])
				cur = pts[-1][0]
		i += 1
	pts.pop_back()   # (the last point is the start line again)
	# Heights.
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


## Height of every route point: the ship's deck is 0; the star bridge climbs
## to the moon; the gap drops to the spar; the corkscrew winds down to the
## deck at the stern door.
func _heights(pts: Array) -> PackedFloat32Array:
	var n := pts.size()
	var along := PackedFloat32Array()
	along.resize(n)
	var d := 0.0
	for k in n:
		if k > 0:
			d += (pts[k][0] as Vector2).distance_to(pts[k - 1][0])
		along[k] = d
	var span := {}
	for k in n:
		var z: String = pts[k][1]
		if not span.has(z):
			span[z] = Vector2(along[k], along[k])
		span[z].y = along[k]
	var out := PackedFloat32Array()
	out.resize(n)
	for k in n:
		var z: String = pts[k][1]
		var s: Vector2 = span[z]
		var f := (along[k] - s.x) / maxf(s.y - s.x, 1.0)
		match z:
			"bridge":
				out[k] = MOON_Y * smoothstep(0.0, 1.0, f)
			"moon":
				out[k] = MOON_Y
			"gap":
				out[k] = lerpf(MOON_Y, SPAR_Y, f)
			"spar":
				out[k] = SPAR_Y
			"helix":
				out[k] = SPAR_Y * (1.0 - smoothstep(0.0, 1.0, f))
			_:
				out[k] = 0.0
	return out


func build() -> void:
	_sample()
	_find_gap()
	_flatten_landing()
	if _log:
		print("GALAXY len=%.0f gap=%.0f..%.0f samples=%d" % [length(), gap_from, gap_to, points.size()])
	_build_road()
	_build_start_line()
	scenery = GalaxyScenery.new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.build(self)
	hazards = GalaxyHazards.new()
	hazards.name = "Hazards"
	add_child(hazards)
	hazards.build(self)
	_measure()
	for p: Array in _pads:
		_build_pad(p[0], p[1])


func _sample() -> void:
	super._sample()
	var cnt := points.size()
	zones.resize(cnt)
	for i in cnt:
		zones[i] = ZONES[clampi(walls[i] >> 4, 0, ZONES.size() - 1)]
		walls[i] = 0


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


## The road you land on is level with the spar (no lip to catch the wheels).
func _flatten_landing() -> void:
	var n := points.size()
	var step := length() / n
	for i in range(int(gap_to / step), int((gap_to + 25.0) / step)):
		var p := points[i % n]
		p.y = SPAR_Y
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
	return zones[i % zones.size()]


func is_gap(i: int) -> bool:
	return zones.size() > i and zones[i] == "gap"


## The road, in Galaxy Cruise's own materials (by zone, from UV.y along).
func _build_road() -> void:
	super._build_road()
	var road := get_node_or_null("Road") as MeshInstance3D
	if road:
		road.material_override = _road_material()
	var sides := get_node_or_null("RoadSides")
	if sides:
		sides.queue_free()   # (the scenery builds the girders under the roads)


func _road_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://tracks/galaxy/galaxy_road.gdshader")
	mat.set_shader_parameter("road_width", road_width)
	# Along-metre ranges of each look (the road's UV.y is metres from the start).
	var span := {}
	var step := length() / points.size()
	for i in points.size():
		var z := zones[i]
		if not span.has(z):
			span[z] = Vector2(i * step, i * step)
		span[z].y = (i + 1) * step
	mat.set_shader_parameter("glass", span.get("bridge", Vector2.ZERO))
	mat.set_shader_parameter("moon", span.get("moon", Vector2.ZERO))
	mat.set_shader_parameter("spar", Vector2(span.get("spar", Vector2.ZERO).x, span.get("helix", Vector2.ZERO).y))
	return mat


func road_extent(i: int) -> Vector2:
	return _ext[i] if i < _ext.size() else Vector2.ZERO


## Road either side of each sample: the road's edge (the deck off it is slow,
## like grass), or nearer indoors where something solid is in the way.
func _measure() -> void:
	var half := road_width * 0.5
	var cap := half + 1.6
	_ext.resize(points.size())
	for i in points.size():
		var z := zones[i]
		if z not in INDOOR:
			_ext[i] = Vector2(half, half)
			continue
		var p := points[i]
		var r := rights[i]
		var e := Vector2(half, half)
		for side in 2:
			var s := -1.0 if side == 0 else 1.0
			var d := 0.5
			while d < cap:
				var q := p + r * (d * s)
				if not scenery.open_at(Vector2(q.x, q.z)):
					break
				d += 0.5
			e[side] = minf(maxf(d - 1.6, 2.0), half)
		_ext[i] = e
	const TAPER := 0.35
	var n := points.size()
	var step := length() / n
	for pass_ in 2:
		for k in n:
			var i := k if pass_ == 0 else n - 1 - k
			var j := (i - 1 + n) % n if pass_ == 0 else (i + 1) % n
			if is_gap(i) or is_gap(j):
				continue
			_ext[i] = Vector2(minf(_ext[i].x, _ext[j].x + step * TAPER), minf(_ext[i].y, _ext[j].y + step * TAPER))


## The rows of item boxes (map points on the road).
func item_rows() -> Array:
	var lanes := [-6.0, -3.0, 0.0, 3.0, 6.0]
	var rows: Array = []
	for p: Vector2 in [Vector2(335, 400), Vector2(720, 352), Vector2(945, 340), Vector2(652, 62),
			Vector2(345, 112), Vector2(130, 400)]:
		rows.append([off_near(p.x, p.y) / length(), lanes])
	return rows


## Offset of the road sample nearest a map point (not on the corkscrew's
## lower pass: the first one found nearest in plan).
func off_near(x: float, y: float) -> float:
	var q := m(x, y)
	var best := INF
	var bi := 0
	for i in points.size():
		if is_gap(i):
			continue
		var d := Vector2(points[i].x - q.x, points[i].z - q.y).length_squared()
		if d < best - 0.01:
			best = d
			bi = i
	return bi * length() / points.size()


## Nearest road point at about the same height (the corkscrew stacks the
## road over itself).
func nearest_offset(local: Vector3) -> float:
	var best := INF
	var bi := -1
	for i in points.size():
		var q := points[i]
		if absf(q.y - local.y) > 4.0:
			continue
		var d := q.distance_squared_to(local)
		if d < best:
			best = d
			bi = i
	if bi < 0:
		return super.nearest_offset(local)
	return bi * length() / points.size()


func attach(race: Node) -> void:
	_race = race
	hazards.race = race


## Off the moon's lip: a big floaty launch across to the spar. On the moon,
## anything in the air floats (low gravity).
func _physics_process(_delta: float) -> void:
	if _race == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	for k: Kart in _race.get("karts"):
		if k.remote:
			continue
		var info: Dictionary = _race.get("info")
		var off: float = info[k].offset if info.has(k) else -1.0
		if off < 0.0:
			continue
		var z := zone_at(off)
		if z == "moon" and k.airborne:
			k.float_time = maxf(k.float_time, 0.12)
		if k.airborne or now - float(_jumped.get(k, -99.0)) < 3.0:
			continue
		if off > gap_from - 5.0 and off < gap_from + 1.0 and k.speed > 4.0 and to_local(k.global_position).y > MOON_Y - 2.0:
			_jumped[k] = now
			k.speed = maxf(k.speed, JUMP_SPEED)
			k.launch(JUMP_UP, JUMP_FLOAT)
			if _log:
				print("JUMP %6.2f %s v=%.1f" % [_race.get("race_time"), k.name, k.speed])
