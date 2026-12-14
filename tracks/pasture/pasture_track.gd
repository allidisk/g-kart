class_name PastureTrack
extends Track
## Windmill Pasture (Small Round World's first level; Claude's layout, approved
## by the user): over the round tops of six tiny planets. From under the
## windmill, over a gusty rope bridge to the Fluffbuds' world, another to the
## sandy world, off a Leap Star to the granary's world, up the ramp round the
## granary and off the top between two turning sails, over the broken bridge,
## through the hopper's burrow and home.
##
## PTS are the approved map's own units (x east, z south; U metres each). The
## heights are worked out: each planet is a ball with a flattened top (dome),
## the road follows it, the bridges hang between, and the ground is shaped to
## meet the road (ground_y).
##
## Nothing stops you driving off a planet or a bridge: you fall, and you're put
## back on the road.

const U := 1.3
const MID := Vector2(200, 110)
const PTS := [
	[95, 203], [128, 205], [160, 200], [192, 200], [222, 206], [244, 192], [246, 170], [264, 158],
	[290, 166], [318, 174], [346, 162], [355, 136], [341, 114], [327, 92], [310, 66], [307, 43],
	[293, 24], [268, 28], [242, 38], [208, 48], [184, 45], [160, 52], [136, 68], [110, 72],
	[92, 50], [66, 44], [50, 64], [56, 94], [66, 122], [52, 148], [40, 172], [54, 196],
]
## Each planet: middle (map), radius (map), how tall its top is (of its
## radius), the road's height round its edge (m), colour, ground pattern and
## that pattern's size (m).
const WORLDS := [
	{"name": "pasture", "at": Vector2(92, 170), "r": 57.0, "tall": 0.6, "edge": 0.0, "color": Color("7dbb63"), "pattern": "patches", "size": 26.0},
	{"name": "green", "at": Vector2(226, 190), "r": 35.0, "tall": 0.6, "edge": -3.0, "color": Color("5fb183"), "pattern": "patches", "size": 22.0},
	{"name": "sandy", "at": Vector2(326, 142), "r": 46.0, "tall": 0.55, "edge": 0.0, "color": Color("e2c88a"), "pattern": "ripples", "size": 16.0},
	{"name": "barn", "at": Vector2(286, 42), "r": 36.0, "tall": 0.45, "edge": 5.0, "color": Color("c3b168"), "pattern": "spots", "size": 20.0},
	{"name": "stony", "at": Vector2(183, 46), "r": 29.0, "tall": 0.55, "edge": 14.0, "color": Color("9a96b8"), "pattern": "stones", "size": 12.0},
	{"name": "warren", "at": Vector2(76, 58), "r": 39.0, "tall": 0.6, "edge": 2.0, "color": Color("a2b86c"), "pattern": "patches", "size": 24.0},
]
const WARREN := 5
## The burrow's way in and out: this far from the middle of its planet (m), and
## its middle height (its dome stands well over the road).
const MOUTH := 40.0
const WARREN_MID := -5.5
const BURROW_Y := 2.0
const CAVE_R := 32.0
const CAVE_H := 16.0
const TUNNEL_R := 9.4
## Where things are along the road (map points on it).
const STAR_AT := Vector2(331, 100)
const STAR_LAND := Vector2(308.5, 59)
const RAMP_AT := Vector2(307.5, 46)
const LIP_AT := Vector2(242, 38)
const LIP_LAND := Vector2(206, 48.2)
const LIP_Y := 24.0
const SAG := 3.0
## Missing planks on the broken bridge: how far along it (0..1), which side.
const HOLES := [[0.2, -1.0], [0.4, 1.0], [0.6, -1.0], [0.8, 1.0]]
## Over the gaps: float gravity makes a long, lazy arc.
const FLOAT_G := Kart.GRAVITY * Kart.FLOAT_GRAVITY

## "ground", "bridge", "gap", "ramp" or "burrow", and which planet, per sample.
var zones: PackedStringArray = []
var world_of: PackedInt32Array = []
var star_off := 0.0
var star_land := 0.0
var lip_off := 0.0
var lip_land := 0.0
var mouth_in := 0.0
var mouth_out := 0.0
## Each bridge: [first sample, last sample].
var bridges: Array[Vector2i] = []
## Samples where half the planks are missing (two samples long) -> side.
var holes := {}
var scenery: Node3D
var hazards: Node3D


func _init() -> void:
	road_width = 16.0
	line_margin = 3.5
	fall_limit = 9.0
	stray_limit = 50.0
	round_edges = true
	kill_y = -25.0
	for p: Array in PTS:
		var q := at(Vector2(p[0], p[1]))
		control_points.append([q.x, 0.0, q.y, 0])


## A map point in metres (x, z).
static func at(p: Vector2) -> Vector2:
	return (p - MID) * U


static func middle(w: int) -> Vector2:
	return at(WORLDS[w].at)


static func radius(w: int) -> float:
	return float(WORLDS[w].r) * U


## How high planet `w`'s widest part is.
static func waist(w: int) -> float:
	if w == WARREN:
		return WARREN_MID
	return float(WORLDS[w].edge) - 0.6 * radius(w) * float(WORLDS[w].tall)


## The bare planet's ground, `d` metres out from its middle.
static func dome(w: int, d: float) -> float:
	var f := clampf(d / radius(w), 0.0, 1.0)
	return waist(w) + radius(w) * float(WORLDS[w].tall) * sqrt(1.0 - f * f)


func build() -> void:
	_sample()
	_build_road()
	_build_start_line()
	for p: Vector2 in [Vector2(112, 204.6), Vector2(354, 141), Vector2(40, 172)]:
		add_boost_pad(off_near(p), 0.0)
	for p: Array in _pads:
		_build_pad(p[0], p[1])
	scenery = (load("res://tracks/pasture/pasture_scenery.gd") as GDScript).new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)
	hazards = (load("res://tracks/pasture/pasture_hazards.gd") as GDScript).new()
	hazards.name = "Hazards"
	add_child(hazards)
	hazards.call("build", self)


func attach(race: Node) -> void:
	hazards.set("race", race)


# --- Where the road goes -------------------------------------------------------------

func _sample() -> void:
	super._sample()
	var n := points.size()
	zones.resize(n)
	world_of.resize(n)
	var star := _near(at(STAR_AT))
	var star_to := _near(at(STAR_LAND))
	var ramp := _near(at(RAMP_AT))
	var lip := _near(at(LIP_AT))
	var lip_to := _near(at(LIP_LAND))
	var mouth := Vector2i(-1, -1)
	for i in n:
		var q := Vector2(points[i].x, points[i].z)
		world_of[i] = _world_at(q)
		if i > star and i < star_to or i > lip and i < lip_to:
			zones[i] = "gap"
		elif i >= ramp and i <= lip:
			zones[i] = "ramp"
		elif world_of[i] == WARREN and q.distance_to(middle(WARREN)) < MOUTH:
			zones[i] = "burrow"
			mouth = Vector2i(i if mouth.x < 0 else mouth.x, i)
		elif world_of[i] >= 0:
			zones[i] = "ground"
		else:
			zones[i] = "bridge"
	# The bridges, and the heights.
	var raw := PackedFloat32Array()
	raw.resize(n)
	for i in n:
		if zones[i] != "bridge":
			raw[i] = _road_level(i)
			if zones[posmod(i + 1, n)] == "bridge":
				var j := i + 1
				while zones[j % n] == "bridge":
					j += 1
				bridges.append(Vector2i(i + 1, j - 1))
	for i in range(ramp, lip + 1):
		raw[i] = lerpf(_road_level(ramp), LIP_Y, float(i - ramp) / (lip - ramp))
	for span: Array in [[star, star_to], [lip, lip_to]]:
		for i in range(span[0] + 1, span[1]):
			raw[i] = lerpf(raw[span[0]], raw[span[1]], float(i - span[0]) / (span[1] - span[0]))
	for b in bridges:
		var y0 := raw[b.x - 1]
		var y1 := raw[(b.y + 1) % n]
		for i in range(b.x, b.y + 1):
			var f := float(i - b.x + 1) / (b.y - b.x + 2)
			raw[i] = lerpf(y0, y1, f) - SAG * 4.0 * f * (1.0 - f)
	# Smoothed along the road (but never across a jump).
	for pass_ in 3:
		var was := raw.duplicate()
		for i in n:
			if zones[i] == "gap":
				continue
			var sum := 0.0
			var count := 0
			for s: int in [-1, 1]:
				for k in range(1, 7):
					var j := posmod(i + s * k, n)
					if zones[j] == "gap" or j == lip and i != lip and s > 0 and lip - i < k:
						break
					sum += was[j]
					count += 1
			raw[i] = (sum + was[i]) / (count + 1)
	raw[lip] = raw[lip - 1] + (raw[lip - 1] - raw[lip - 3]) * 0.5
	# (Over a jump the line gets up to the landing in good time: items follow it.)
	for span: Array in [[star, star_to], [lip, lip_to]]:
		for i in range(span[0] + 1, span[1]):
			var f: float = float(i - span[0]) / (span[1] - span[0])
			raw[i] = lerpf(raw[span[0]], raw[span[1]], minf(f / 0.75, 1.0)) + 1.5 * sin(f * PI)
	for i in n:
		points[i].y = raw[i]
	_even_out([star, star_to, lip, lip_to, mouth.x, mouth.y])
	var broken := bridges[2]
	for h: Array in HOLES:
		var i := int(lerpf(broken.x, broken.y, h[0]))
		holes[i] = h[1]
		holes[i + 1] = h[1]
	if OS.get_cmdline_user_args().has("--racelog"):
		print("PASTURE len=%.0f star=%.0f..%.0f lip=%.0f..%.0f burrow=%.0f..%.0f bridges=%s" % [length(), star_off, star_land, lip_off, lip_land, mouth_in, mouth_out, bridges])


## The samples were evenly spaced on the flat; up and down hill they no longer
## are, and everything here (and in Track) counts on it. Spaces them out again,
## and works out where along the road everything is. `marks`: the samples
## either side of each jump, and the burrow's first and last.
func _even_out(marks: Array) -> void:
	var n := points.size()
	var along := PackedFloat32Array([0.0])
	for i in n:
		along.append(along[i] + points[i].distance_to(points[(i + 1) % n]))
	var total := along[n]
	var count := int(total / sample_spacing)
	var to_new := func(i: int) -> int: return roundi(along[i] / total * count)
	var was := points.duplicate()
	var was_zones := zones.duplicate()
	var was_world := world_of.duplicate()
	var new_marks := marks.map(to_new)
	points.resize(count)
	zones.resize(count)
	world_of.resize(count)
	walls.resize(count)
	walls.fill(0)
	var j := 0
	for k in count:
		var d := total * k / count
		while along[j + 1] < d:
			j += 1
		var f := (d - along[j]) / maxf(along[j + 1] - along[j], 0.001)
		points[k] = was[j].lerp(was[(j + 1) % n], f)
		var near := (j + (1 if f > 0.5 else 0)) % n
		zones[k] = was_zones[near]
		world_of[k] = was_world[near]
		if zones[k] == "gap":
			zones[k] = "ground"
	for m: int in [0, 2]:
		for k in range(new_marks[m] + 1, new_marks[m + 1]):
			zones[k] = "gap"
	for b in bridges.size():
		bridges[b] = Vector2i(to_new.call(bridges[b].x), to_new.call(bridges[b].y))
	rights.resize(count)
	for k in count:
		var t := points[(k + 1) % count] - points[(k - 1 + count) % count]
		t.y = 0.0
		rights[k] = t.normalized().cross(Vector3.UP)
	curve = Curve3D.new()
	curve.bake_interval = 0.5
	curve.up_vector_enabled = false
	for p in points:
		curve.add_point(p)
	curve.add_point(points[0])
	var step := length() / count
	star_off = new_marks[0] * step
	star_land = new_marks[1] * step
	lip_off = new_marks[2] * step
	lip_land = new_marks[3] * step
	mouth_in = new_marks[4] * step
	mouth_out = new_marks[5] * step


func _road_level(i: int) -> float:
	var w := world_of[i]
	if w < 0:
		return 0.0
	if w == WARREN:
		return BURROW_Y
	return dome(w, minf(Vector2(points[i].x, points[i].z).distance_to(middle(w)), radius(w) * 0.8))


func _world_at(q: Vector2) -> int:
	for w in WORLDS.size():
		if q.distance_to(middle(w)) < radius(w) * 0.97:
			return w
	return -1


func _near(q: Vector2) -> int:
	var best := INF
	var bi := 0
	for i in points.size():
		var d := Vector2(points[i].x, points[i].z).distance_squared_to(q)
		if d < best:
			best = d
			bi = i
	return bi


## Track offset of the road nearest a map point.
func off_near(p: Vector2) -> float:
	return _near(at(p)) * length() / points.size()


func sample_at(off: float) -> int:
	return int(fposmod(off, length()) / length() * points.size() + 0.01) % points.size()


func zone_at(off: float) -> String:
	return zones[sample_at(off)]


func is_gap(i: int) -> bool:
	return zones.size() > i and zones[i] == "gap"


## Up on the burrow's roof, behind a tunnel's end inside it, or down behind the
## ramp's rails.
func cut_off(here: Vector3, off: float) -> bool:
	var i := sample_at(off)
	var beside := absf((here - points[i]).dot(rights[i])) - road_width * 0.5
	if zones[i] == "burrow":
		return here.y > BURROW_Y + 5.0 or beside > 1.7 and Vector2(here.x, here.z).distance_to(middle(WARREN)) > 25.5
	return zones[i] == "ramp" and beside > 1.0


func item_rows() -> Array:
	var lanes := [-6.0, -3.0, 0.0, 3.0, 6.0]
	var rows: Array = []
	for p: Vector2 in [Vector2(134, 204.6), Vector2(310, 173), Vector2(308, 52), Vector2(174, 47), Vector2(78, 45), Vector2(50, 152)]:
		rows.append([off_near(p) / length(), lanes])
	return rows


# --- The ground ------------------------------------------------------------------------

## Planet `w`'s ground at (x, z), shaped to meet the road. (`spots` from
## road_spots: passed in, since this gets asked thousands of times.)
func ground_y(w: int, q: Vector2, spots: PackedInt32Array) -> float:
	var bare := dome(w, q.distance_to(middle(w)))
	var best := INF
	var bi := -1
	for k in range(0, spots.size(), 3):
		var p := points[spots[k]]
		var d := Vector2(p.x, p.z).distance_squared_to(q)
		if d < best:
			best = d
			bi = k
	if bi < 0 or best > 1000.0:
		return bare
	for k in range(maxi(bi - 3, 0), mini(bi + 4, spots.size())):
		var p := points[spots[k]]
		var d := Vector2(p.x, p.z).distance_squared_to(q)
		if d < best:
			best = d
			bi = k
	var i := spots[bi]
	if zones[i] == "burrow":
		return bare   # (over the top of it)
	# The height of the road's middle there, not just at the nearest sample.
	var p := points[i]
	var m := points.size()
	var ahead := points[(i + 1) % m] - points[(i - 1 + m) % m]
	var flat := Vector2(ahead.x, ahead.z)
	var along := clampf((q - Vector2(p.x, p.z)).dot(flat) / flat.length_squared(), -0.5, 0.5)
	var road := p.y + ahead.y * along
	if zones[i] == "bridge":
		road -= 0.5
	var d := sqrt(best)
	var half := road_width * 0.5
	if zones[i] == "ramp":   # (cut away wherever it would poke through)
		return minf(bare, lerpf(road - 0.9, maxf(bare, road), smoothstep(half + 1.5, half + 9.0, d)))
	var y := lerpf(road - 0.1, bare, smoothstep(half + 3.0, half + 19.0, d))
	# (Well under the path, but level with its ends at a jump: nothing to land short against.)
	if w == WARREN:   # (always over the burrow's roof)
		var out := q.distance_to(middle(w)) / (CAVE_R + 2.0)
		if out < 1.0:
			y = maxf(y, BURROW_Y + 1.0 + (CAVE_H + 1.0) * sqrt(1.0 - out * out))
	var at_end := is_gap((i + 3) % m) or is_gap((i - 3 + m) % m)
	return y - (0.0 if at_end else 0.35) * (1.0 - smoothstep(half - 2.6, half - 0.4, d))


## The road samples that matter to planet `w`'s ground.
func road_spots(w: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in points.size():
		if zones[i] == "gap":
			continue
		# (And the first few metres of the bridges.)
		if world_of[i] == w or world_of[i] < 0 and Vector2(points[i].x, points[i].z).distance_to(middle(w)) < radius(w) + 6.0:
			out.append(i)
	return out


# --- The road ------------------------------------------------------------------------

func _build_road() -> void:
	const STRIPS := 8   # (across, so the wheel tracks bend smoothly)
	var half := road_width * 0.5
	var n := points.size()
	var look := SurfaceTool.new()
	look.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid := SurfaceTool.new()
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skirt := SurfaceTool.new()
	skirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := length() / n
	var lift := Vector3.UP * 0.03
	for i in n:
		var j := (i + 1) % n
		if is_gap(i) or is_gap(j):
			continue
		var l0 := edge(i, -1.0, half) + lift
		var r0 := edge(i, 1.0, half) + lift
		var l1 := edge(j, -1.0, half) + lift
		var r1 := edge(j, 1.0, half) + lift
		# (Half of it, where planks are missing.)
		var a0 := l0
		var a1 := l1
		var b0 := r0
		var b1 := r1
		if holes.has(i):
			if float(holes[i]) < 0.0:
				a0 = (l0 + r0) * 0.5
				a1 = (l1 + r1) * 0.5
			else:
				b0 = (l0 + r0) * 0.5
				b1 = (l1 + r1) * 0.5
		_quad(solid, a0, a1, b1, b0)
		if planks(i):
			continue
		var v0 := i * step
		var v1 := (i + 1) * step
		var inside := 1.0 if zones[i] == "burrow" else 0.0
		for s in STRIPS:
			var u0 := float(s) / STRIPS
			var u1 := float(s + 1) / STRIPS
			var p0 := l0.lerp(r0, u0)
			var p1 := l1.lerp(r1, u0)
			var q0 := l0.lerp(r0, u1)
			var q1 := l1.lerp(r1, u1)
			for c: Array in [[p0, u0, v0], [p1, u0, v1], [q1, u1, v1], [p0, u0, v0], [q1, u1, v1], [q0, u1, v0]]:
				look.set_uv(Vector2(c[1], c[2]))
				look.set_uv2(Vector2(inside, 0.0))
				look.set_normal(Vector3.UP)
				look.add_vertex(c[0])
		var down := Vector3.DOWN * 0.7
		_quad(skirt, l0, l0 + down, l1 + down, l1)
		_quad(skirt, r0, r1, r1 + down, r0 + down)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://tracks/pasture/pasture_road.gdshader")
	mat.set_shader_parameter("road_width", road_width)
	var mi := Toon.add(self, look.commit(), mat, Transform3D.IDENTITY, "Road")
	skirt.generate_normals()
	Toon.add(self, skirt.commit(), _double_sided(Color("a5794e")), Transform3D.IDENTITY, "RoadSides")
	solid.generate_normals()
	_static_body(mi, solid.commit(), "road")


## Sample i is boards, not path.
func planks(i: int) -> bool:
	return zones[i] == "bridge" or zones[i] == "ramp"
