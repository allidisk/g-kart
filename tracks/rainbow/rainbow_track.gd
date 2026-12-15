class_name RainbowTrack
extends Track
## Rainbow Downhill (designed by a friend of the user; drawn by hand, traced
## by Claude and approved): one run down a tiny planet in space, never
## looping. Each colour of the drawing is its own stretch of the planet, in
## driving order: purple crystal peaks (the start chute), the green jungle,
## the gray moon rocks, the cyan ice, the red lava canyon (glass bridges), the
## blue lagoon, the lavender fields, the yellow dunes and back into the
## purple crystals to the finish, at the foot of the start chute.
##
## A circle drawn next to the line is a spiral: the road turns right round
## and drops under itself. A circle the line runs through is a boost hoop.
## The breaks in the line are jumps. The road falls all the way, so wherever
## it crosses itself the earlier road goes over on a bridge (the heights are
## solved for that: at least CLEAR metres at every crossing).
##
## ROUTE is the drawing's road in its own pixels (x right, y down; U metres
## each), in driving order: "P" = a smooth run through points, "H" = a spiral
## arc (centre, radius, start angle and sweep in degrees, as on the drawing).
## The curve closes (the engine is built round loops): past the finish's
## run-out it climbs away into the sky and back behind the grid, a stretch
## with no road that nobody drives (see Track.open_finish).

const U := 0.5
const ORIGIN := Vector2(1118, 185)   # (the start line, top of the start chute)
## Clearance at crossings (m), the gentlest and steepest grades.
const CLEAR := 9.5
const G_MIN := 0.012
const G_MAX := 0.15
## The finish line (a drawing point on the last purple straight).
const FINISH_AT := Vector2(1082, 150)
## Off a jump's lip: up-kick (m/s), float (s), and always at least this fast.
const JUMP_UP := 4.5
const JUMP_FLOAT := 0.9
const JUMP_SPEED := 21.0
## Boost hoops (drawing points: the cyan beads, the red ring).
const HOOPS := [Vector2(438, 705), Vector2(482, 752), Vector2(663, 850)]
const ROUTE := [
	["P", "purple", [[1118, 185], [1118, 260], [1119, 330], [1124, 375], [1133, 420], [1126, 452], [1100, 466], [1040, 467], [960, 467], [880, 467], [800, 467], [755, 466], [730, 452], [710, 432], [697, 416]]],
	["P", "green", [[697, 416], [686, 401], [660, 397], [637, 386], [623, 364], [612, 343], [590, 326], [562, 311], [541, 299], [529, 312], [527, 370], [527, 450], [527, 530], [528, 600], [529, 640]]],
	["H", "green", [497, 640, 32, 0, 515]],
	["P", "gray", [[445, 590], [432, 556], [418, 522], [408, 512]]],
	["H", "gray", [350, 512, 58, 0, -506]],
	["P", "gray", [[270, 530], [240, 583], [205, 630], [166, 680], [133, 722], [106, 760], [84, 777], [66, 762], [60, 732], [60, 706]]],
	["P", "gap", [[60, 706], [64, 666]]],
	["P", "gray", [[64, 666], [63, 638], [75, 612], [100, 597], [112, 580], [104, 559], [76, 546], [44, 531], [27, 511], [37, 488], [61, 482], [91, 495], [116, 519], [141, 543], [178, 556], [206, 569], [234, 589], [262, 598], [300, 595], [336, 603], [366, 621], [386, 642]]],
	["P", "cyan", [[386, 642], [410, 668], [438, 705], [460, 730], [482, 752], [505, 772], [517, 795], [527, 814], [551, 820], [580, 810], [601, 822], [606, 846], [590, 869], [562, 880], [480, 882], [380, 883], [280, 883], [200, 882], [178, 872], [163, 845], [143, 830], [118, 822], [98, 816], [85, 824], [80, 845], [86, 878], [100, 905], [112, 918]]],
	["H", "cyan", [98, 938, 28, -17, 360]],
	["P", "cyan", [[124, 955], [122, 970], [134, 990], [150, 1010], [160, 1022]]],
	["P", "gap", [[160, 1022], [166, 1050]]],
	["P", "cyan", [[166, 1050], [172, 1090], [188, 1128], [218, 1145], [250, 1132], [266, 1100], [256, 1058], [240, 1028], [234, 1005]]],
	["P", "red", [[234, 1005], [238, 980], [262, 967], [320, 966]]],
	["P", "glass", [[320, 966], [400, 968], [480, 972], [535, 978]]],
	["H", "glass", [535, 1018, 40, -90, 360]],
	["P", "red", [[535, 978], [575, 980], [615, 966], [645, 940], [660, 908], [663, 880], [663, 850], [662, 820]]],
	["P", "glass", [[662, 820], [662, 760], [662, 700], [662, 650], [662, 620]]],
	["P", "blue", [[662, 620], [662, 565], [640, 527], [608, 495], [612, 468], [650, 468], [678, 450], [668, 415], [636, 398], [630, 365], [652, 342], [662, 312], [652, 282], [645, 276]]],
	["H", "blue", [617, 276, 28, 0, -360]],
	["P", "blue", [[645, 276], [650, 240], [652, 200]]],
	["P", "lavender", [[652, 200], [652, 150], [652, 101]]],
	["H", "lavender", [678, 101, 26, 180, 90]],
	["P", "lavender", [[678, 75], [720, 75], [756, 75]]],
	["H", "lavender", [756, 101, 26, 270, 180]],
	["P", "lavender", [[756, 127], [736, 127], [716, 127]]],
	["H", "lavender", [716, 153, 26, 270, -180]],
	["P", "lavender", [[716, 179], [750, 179], [785, 179]]],
	["H", "lavender", [785, 205, 26, 270, 90]],
	["P", "lavender", [[811, 205], [811, 218], [811, 230]]],
	["P", "yellow", [[811, 230], [811, 256], [811, 282]]],
	["H", "yellow", [865, 282, 54, 180, -360]],
	["P", "yellow", [[811, 282], [810, 320], [806, 365], [790, 392], [755, 412], [722, 440], [704, 478], [711, 505], [741, 516], [781, 510], [811, 490], [833, 465], [852, 450], [882, 441], [932, 439], [990, 441], [1040, 442], [1076, 452], [1099, 479], [1094, 511], [1068, 530], [1036, 534], [1006, 518], [978, 500], [945, 489], [906, 487], [874, 503], [853, 546], [866, 590], [906, 610], [952, 601], [980, 574], [990, 538], [988, 496], [983, 445], [973, 380], [966, 305], [961, 246]]],
	["P", "purple", [[961, 246], [958, 214], [943, 200], [915, 195], [896, 174], [893, 136], [906, 111], [935, 106], [956, 113], [981, 108], [996, 90], [999, 66], [1016, 52], [1060, 50], [1081, 63], [1085, 100], [1082, 160], [1079, 230], [1078, 300], [1077, 360], [1076, 400]]],
	# (Hidden: up and away into the sky, back round behind the grid.)
	["P", "hidden", [[1076, 400], [1060, 470], [1180, 620], [1330, 420], [1330, 60], [1200, -120], [1118, -100]]],
	# The start chute's run-in, behind the grid.
	["P", "purple", [[1118, -100], [1118, -20], [1118, 60], [1118, 120]]],
]
const ZONES := ["purple", "green", "gray", "cyan", "red", "glass", "blue", "lavender", "yellow", "gap", "hidden"]
## Each zone's road paint and barrier colour.
const PAINT := {
	"purple": Color("8a5cf0"), "green": Color("4fc95a"), "gray": Color("9a9aa8"), "cyan": Color("3cc6e6"),
	"red": Color("e8463e"), "glass": Color("ff8a8a"), "blue": Color("4a78f0"), "lavender": Color("b8a2e6"),
	"yellow": Color("f2c83a"), "gap": Color("ffffff"), "hidden": Color("ffffff"),
}

var zones: PackedStringArray = []
var gaps: Array[Vector2] = []   # [from, to] offsets of each jump's gap
var hoops: Array[float] = []    # offsets of the boost hoops
var scenery: RainbowScenery
var _race: Node
var _jumped := {}
var _hooped := {}
var _log := OS.get_cmdline_user_args().has("--racelog")


func _init() -> void:
	road_width = 14.0
	line_margin = 3.0
	wall_height = 1.6   # (taller than the fences you see: no hopping over them)
	fall_limit = 5.0
	stray_limit = 40.0
	kill_y = -60.0
	control_points = _route()


## Drawing point -> track-local metres (x, z).
static func m(x: float, y: float) -> Vector2:
	return (Vector2(x, y) - ORIGIN) * U


## The route as dense control points [x, y, z, walls | zone << 4].
func _route() -> Array:
	var ops: Array = ROUTE.duplicate(true)
	# Join each spiral to its neighbours exactly (start and end on the arc).
	for i in ops.size():
		if str(ops[i][0]) != "H":
			continue
		var h: Array = ops[i][2]
		var a0 := deg_to_rad(float(h[3]))
		var a1 := deg_to_rad(float(h[3]) + float(h[4]))
		var c := Vector2(float(h[0]), float(h[1]))
		var st := c + Vector2(cos(a0), sin(a0)) * float(h[2])
		var en := c + Vector2(cos(a1), sin(a1)) * float(h[2])
		if i > 0 and str(ops[i - 1][0]) == "P":
			var prev: Array = ops[i - 1][2]
			var l: Array = prev[-1]
			if Vector2(float(l[0]), float(l[1])).distance_to(st) > 1.0:
				prev.append([st.x, st.y])
		if i + 1 < ops.size() and str(ops[i + 1][0]) == "P":
			var nxt: Array = ops[i + 1][2]
			var f: Array = nxt[0]
			if Vector2(float(f[0]), float(f[1])).distance_to(en) > 1.0:
				nxt.insert(0, [en.x, en.y])
	var pts: Array = []   # [Vector2 (m), zone]
	for op: Array in ops:
		var zone: String = op[1]
		var seg: Array = []
		if str(op[0]) == "H":
			var h: Array = op[2]
			var c := m(float(h[0]), float(h[1]))
			var r := float(h[2]) * U
			var a0 := deg_to_rad(float(h[3]))
			var sw := deg_to_rad(float(h[4]))
			var n := maxi(int(absf(sw) * r / 2.5), 8)
			for k in n + 1:
				var a := a0 + sw * k / n
				seg.append(c + Vector2(cos(a), sin(a)) * r)
		else:
			var raw: Array[Vector2] = []
			for q: Array in op[2]:
				raw.append(m(float(q[0]), float(q[1])))
			seg = _smooth(raw)
		for k in seg.size():
			if not pts.is_empty() and (pts[-1][0] as Vector2).distance_to(seg[k]) < 0.5:
				continue
			pts.append([seg[k], zone])
	if (pts[-1][0] as Vector2).distance_to(pts[0][0]) < 2.0:
		pts.pop_back()
	var heights := _heights(pts)
	var out: Array = []
	for k in pts.size():
		var p: Vector2 = pts[k][0]
		var z: String = pts[k][1]
		var w := 0 if z == "gap" or z == "hidden" else 3
		out.append([p.x, heights[k], p.y, w | (ZONES.find(z) << 4)])
	return out


## A Catmull-Rom run through the points, about every 2.5 m.
static func _smooth(p: Array[Vector2]) -> Array:
	var out: Array = []
	if p.size() < 3:
		for k in range(p.size() - 1):
			var n := maxi(int(p[k].distance_to(p[k + 1]) / 2.5), 1)
			for s in n:
				out.append(p[k].lerp(p[k + 1], float(s) / n))
		out.append(p[-1])
		return out
	for i in p.size() - 1:
		var p0 := p[maxi(i - 1, 0)]
		var p1 := p[i]
		var p2 := p[i + 1]
		var p3 := p[mini(i + 2, p.size() - 1)]
		var n := maxi(int(p1.distance_to(p2) / 2.5), 1)
		for s in n:
			var t := float(s) / n
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(p[-1])
	return out


## Heights down the run: always falling (G_MIN at least), steeper where the
## road has to clear itself (each crossing: CLEAR metres between the passes,
## the earlier one on top). The hidden stretch and the run-in stay at the
## start's height.
func _heights(pts: Array) -> PackedFloat32Array:
	var n := pts.size()
	var hidden := n
	for k in n:
		if str(pts[k][1]) == "hidden":
			hidden = k
			break
	var seg := PackedFloat32Array()   # length of segment k -> k+1
	seg.resize(n)
	for k in n - 1:
		seg[k] = (pts[k][0] as Vector2).distance_to(pts[k + 1][0])
	var along := PackedFloat32Array()
	along.resize(n)
	for k in range(1, n):
		along[k] = along[k - 1] + seg[k - 1]
	var drop := PackedFloat32Array()   # metres the road falls along segment k
	drop.resize(n)
	for k in hidden:
		drop[k] = seg[k] * G_MIN
	# Crossings: pairs of points close in plan but far apart along the road.
	const CELL := 12.0
	var grid := {}
	for k in hidden:
		var p: Vector2 = pts[k][0]
		var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
		if not grid.has(key):
			grid[key] = PackedInt32Array()
		var arr: PackedInt32Array = grid[key]
		arr.append(k)
		grid[key] = arr
	var pairs := {}
	for k in range(0, hidden, 2):
		var p: Vector2 = pts[k][0]
		var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
		for dx in range(-2, 3):
			for dz in range(-2, 3):
				var key := Vector2i(c.x + dx, c.y + dz)
				if not grid.has(key):
					continue
				for j: int in grid[key]:
					if j <= k or along[j] - along[k] < 35.0:
						continue
					if p.distance_to(pts[j][0]) > road_width + 1.5:
						continue
					pairs[Vector2i(k / 3, j / 3)] = Vector2i(k, j)
	var cons: Array = pairs.values()
	cons.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y - a.x < b.y - b.x)
	for pass_ in 3:
		for c: Vector2i in cons:
			var have := 0.0
			var room := 0.0
			for k in range(c.x, c.y):
				have += drop[k]
				room += maxf(seg[k] * G_MAX - drop[k], 0.0)
			var need := CLEAR - have
			if need <= 0.0 or room <= 0.0:
				continue
			var f := minf(need / room, 1.0)
			for k in range(c.x, c.y):
				drop[k] += maxf(seg[k] * G_MAX - drop[k], 0.0) * f
		if pass_ < 2:
			# Ease the grade changes (then put back anything that lost clearance).
			var sm := drop.duplicate()
			for k in hidden:
				var tot := 0.0
				var len_ := 0.0
				for j in range(maxi(k - 8, 0), mini(k + 9, hidden)):
					tot += drop[j]
					len_ += seg[j]
				sm[k] = seg[k] * tot / maxf(len_, 0.01)
			drop = sm
	var out := PackedFloat32Array()
	out.resize(n)
	var h := 0.0
	for k in hidden:
		out[k] = h
		h -= drop[k]
	var bottom := h
	# The hidden stretch climbs smoothly from the run-out's end back up to the
	# start's height; the run-in behind the grid is level with the start.
	var runin := n
	for k in range(hidden, n):
		if str(pts[k][1]) != "hidden":
			runin = k
			break
	var from_h := out[hidden - 1] - drop[hidden - 1]
	for k in range(hidden, n):
		if k < runin:
			var f := (along[k] - along[hidden - 1]) / maxf(along[runin] - along[hidden - 1], 1.0)
			out[k] = lerpf(from_h, 0.0, smoothstep(0.0, 1.0, f))
		else:
			out[k] = 0.0
	# Heights from the bottom (the finish's run-out ~ 0).
	for k in n:
		out[k] -= bottom
	if _log:
		var worst := 0.0
		for c: Vector2i in cons:
			var short := CLEAR - (out[c.x] - out[c.y])
			if short > 0.3:
				print("RAINBOW short %.1f at %s (%s) / %s (%s) span %.0f m" % [short, (pts[c.x][0] as Vector2).round(), pts[c.x][1], (pts[c.y][0] as Vector2).round(), pts[c.y][1], along[c.y] - along[c.x]])
			worst = maxf(worst, short)
		print("RAINBOW drop=%.0f crossings=%d worst_short=%.2f" % [-bottom, cons.size(), worst])
	return out


func build() -> void:
	_sample()
	_find_marks()
	if _log:
		var n := points.size()
		var i := 0
		while i < n:
			if is_gap(i) or is_gap((i + 4) % n) or is_gap((i - 4 + n) % n):
				i += 1
				continue
			var a := points[(i - 4 + n) % n]
			var b := points[i]
			var c := points[(i + 4) % n]
			var ab := Vector2(b.x - a.x, b.z - a.z)
			var bc := Vector2(c.x - b.x, c.z - b.z)
			var turn := absf(ab.angle_to(bc))
			var r := (ab.length() + bc.length()) * 0.5 / maxf(turn, 0.001)
			if r < 10.0:
				print("RAINBOW tight r=%.1f at off %.0f %s (%s)" % [r, i * length() / n, Vector2(b.x, b.z).round(), zones[i]])
				i += 6
			i += 1
		print("RAINBOW len=%.0f finish=%.0f end=%.0f samples=%d gaps=%s" % [length(), open_finish, open_end, points.size(), gaps])
	_build_road()
	_build_walls()
	_build_start_line()
	scenery = RainbowScenery.new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.build(self)
	for p: Array in _pads:
		_build_pad(p[0], p[1])


func _sample() -> void:
	super._sample()
	var cnt := points.size()
	zones.resize(cnt)
	for i in cnt:
		zones[i] = ZONES[clampi(walls[i] >> 4, 0, ZONES.size() - 1)]
		walls[i] = walls[i] & 3


## The jumps' gaps, the end of the run-out, the finish, the hoops.
func _find_marks() -> void:
	var cnt := points.size()
	var step := length() / cnt
	var from := -1.0
	for i in cnt:
		var z := zones[i]
		var prev := zones[(i - 1 + cnt) % cnt]
		if z == "gap" and prev != "gap":
			from = i * step
		if z != "gap" and prev == "gap" and from >= 0.0:
			gaps.append(Vector2(from, i * step))
		if z == "hidden" and prev != "hidden":
			open_end = i * step
	open_finish = off_near(FINISH_AT.x, FINISH_AT.y)
	for h: Vector2 in HOOPS:
		hoops.append(off_near(h.x, h.y))
	# Boost pads down the long straights.
	for q: Vector2 in [Vector2(527, 420), Vector2(527, 520), Vector2(420, 883), Vector2(300, 883), Vector2(900, 467)]:
		var o := off_near(q.x, q.y)
		add_boost_pad(o, -3.0)
		add_boost_pad(o + 30.0, 3.0)


func zone_at(offset: float) -> String:
	var i := int(fposmod(offset, length()) / length() * points.size()) % points.size()
	return zones[i]


func is_gap(i: int) -> bool:
	return zones.size() > i and (zones[i] == "gap" or zones[i] == "hidden")


## The scenery paints the road (by zone); this one stays for its collision.
func _build_road() -> void:
	super._build_road()
	var road := get_node_or_null("Road") as MeshInstance3D
	if road:
		road.visible = false
	var sides := get_node_or_null("RoadSides")
	if sides:
		sides.queue_free()


## Barriers in each zone's colour (white every other block).
func _build_walls() -> void:
	super._build_walls()
	var w := get_node_or_null("Walls") as MeshInstance3D
	if w:
		w.visible = false   # (the scenery draws them, coloured)


## The planet is the scenery's.
func _build_ground() -> void:
	pass


## Offset of the road sample nearest a drawing point (the earliest pass when
## the road crosses itself there).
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


## Nearest road point at about the same height (the spirals stack the road).
func nearest_offset(local: Vector3) -> float:
	var best := INF
	var bi := -1
	for i in points.size():
		var q := points[i]
		if absf(q.y - local.y) > 4.5 or is_gap(i):
			continue
		var d := q.distance_squared_to(local)
		if d < best:
			best = d
			bi = i
	if bi < 0:
		return super.nearest_offset(local)
	return bi * length() / points.size()


func item_rows() -> Array:
	var lanes := [-6.0, -3.0, 0.0, 3.0, 6.0]
	var rows: Array = []
	for p: Vector2 in [Vector2(1000, 467), Vector2(527, 360), Vector2(300, 596), Vector2(250, 883),
			Vector2(400, 968), Vector2(662, 540), Vector2(720, 72), Vector2(930, 440), Vector2(1060, 50)]:
		rows.append([off_near(p.x, p.y) / length(), lanes])
	return rows


func attach(race: Node) -> void:
	_race = race
	scenery.gate(open_finish, "FINISH", true)


## Off each jump's lip: a floaty launch across (the planet's low gravity).
## Through a hoop: a boost.
func _physics_process(_delta: float) -> void:
	if _race == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var info: Dictionary = _race.get("info")
	for k: Kart in _race.get("karts"):
		if k.remote or not info.has(k):
			continue
		var off: float = info[k].offset
		if k.airborne and _in_gap(off, 12.0):
			k.float_time = maxf(k.float_time, 0.1)
		for h in hoops.size():
			if absf(off - hoops[h]) < 2.0 and now - float(_hooped.get("%d_%d" % [k.get_instance_id(), h], -99.0)) > 2.0:
				var road := point_at(off)
				if absf(to_local(k.global_position).y - road.y) < 4.0:
					_hooped["%d_%d" % [k.get_instance_id(), h]] = now
					k.give_boost(0.9)
					scenery.hoop_hit(h)
					Sfx.at(k, "boost", -6.0)
		if k.airborne or now - float(_jumped.get(k, -99.0)) < 3.0:
			continue
		for g: Vector2 in gaps:
			if off > g.x - 4.0 and off < g.x + 0.5 and k.speed > 4.0:
				_jumped[k] = now
				k.speed = maxf(k.speed, JUMP_SPEED)
				k.launch(JUMP_UP, JUMP_FLOAT)
				if _log:
					print("JUMP %6.2f %s v=%.1f" % [_race.get("race_time"), k.name, k.speed])


func _in_gap(off: float, pad: float) -> bool:
	for g: Vector2 in gaps:
		if off > g.x - pad and off < g.y + pad:
			return true
	return false
