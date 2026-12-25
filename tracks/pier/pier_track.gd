class_name PierTrack
extends Track
## Neon Boardwalk (Arlo the Robot 2's zone 2; Claude's layout, approved by the
## user 2026-12-25). Everything on it is from that zone. Act 1, the pier at
## night: past the shooting gallery's Gallery Bots, between the pop bumpers,
## over the arcade hall's prize conveyors (or off the awning onto its roof),
## through the Dodgem Bots, and off the flippers over the neon wall and the
## sea. Act 2, the roller coaster: up the lift hill, down the big drop, round
## the hairpin under the beams (or over the coaster cars), over the gap in the
## track and through the buffer stop, flung back to the pier. Then round the
## Ferris wheel past the Pop Bots.
##
## PTS are the approved map's points: x east, z south, height; metres.

const MID := Vector2(200, 125)
const PTS := [
	[150, 36, 0], [195, 36, 0], [245, 34, 0], [300, 34, 0], [345, 42, 0], [372, 68, 0], [374, 100, 0],
	[370, 130, 0], [370, 160, 0], [364, 192, 0], [338, 212, 0], [305, 216, 0], [282, 216, 0],
	[240, 214, 3], [208, 206, 5], [182, 184, 14], [172, 152, 24], [180, 118, 31], [206, 100, 32],
	[240, 98, 16], [270, 103, 7], [291, 124, 11], [282, 153, 15], [252, 164, 14], [214, 156, 14],
	[172, 154, 12], [136, 158, 11], [98, 170, 0], [66, 168, 0], [38, 146, 0], [28, 110, 0],
	[38, 74, 0], [68, 46, 0], [108, 37, 0],
]
## The pier's decks (map): the main pier, the wheel's, the arcade's and the dodgems'.
const DECKS := [Rect2(8, 18, 388, 42), Rect2(8, 60, 100, 124), Rect2(350, 60, 46, 172), Rect2(270, 198, 80, 34)]
## The arcade hall: walls round it, a way in at each end, its flat roof on top.
const HALL := Rect2(353, 138, 41, 42)
const HALL_DOOR := Vector2(358.0, 381.5)
const ROOF := 7.5
## The dodgem floor.
const FLOOR := Rect2(300, 201, 60, 29)
## Where each fling starts and lands (map).
const FLIP_AT := Vector2(281, 216)
const FLIP_LAND := Vector2(239, 214)
const WALL_X := 267.0
const WALL_H := 6.0
const GAP_AT := Vector2(202, 154.4)
const GAP_LAND := Vector2(181, 153.7)
const END_AT := Vector2(137, 157.8)
const END_LAND := Vector2(95, 170.3)
## The coaster cars' run across the hairpin: from, to (map; heights from the track).
const CARS_FROM := Vector2(259, 100.5)
const CARS_TO := Vector2(256, 163)
## The sea's height.
const SEA := -6.0

## "pier", "gap" or "coaster", per sample.
var zones: PackedStringArray = []
var flip_off := 0.0
var flip_land := 0.0
var gap_off := 0.0
var gap_land := 0.0
var end_off := 0.0
var end_land := 0.0
var chain_from := 0.0
var chain_to := 0.0
var drop_to := 0.0
var scenery: Node3D
var hazards: Node3D


func _init() -> void:
	road_width = 15.0
	line_margin = 3.2
	fall_limit = 5.0
	stray_limit = 60.0
	round_edges = true
	kill_y = -14.0
	for p: Array in PTS:
		control_points.append([p[0] - MID.x, p[2], p[1] - MID.y, 0])


## A map point in track space, `y` up.
static func at(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x - MID.x, y, p.y - MID.y)


## Track space back to the map.
static func to_map(p: Vector3) -> Vector2:
	return Vector2(p.x + MID.x, p.z + MID.y)


func build() -> void:
	_sample()
	_build_road()
	_build_start_line()
	for p: Vector2 in [Vector2(330, 37.6), Vector2(120, 36.2)]:
		add_boost_pad(off_near(p), 0.0)
	for p: Array in _pads:
		_build_pad(p[0], p[1])
	scenery = (load("res://tracks/pier/pier_scenery.gd") as GDScript).new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)
	hazards = (load("res://tracks/pier/pier_hazards.gd") as GDScript).new()
	hazards.name = "Hazards"
	add_child(hazards)
	hazards.call("build", self)


func attach(race: Node) -> void:
	hazards.set("race", race)


# --- Where the road goes -------------------------------------------------------------

func _sample() -> void:
	super._sample()
	var n := points.size()
	var flip := _near(FLIP_AT)
	var flip_to := _near(FLIP_LAND)
	var gap := _near(GAP_AT)
	var gap_to := _near(GAP_LAND)
	var stop := _near(END_AT)
	var stop_to := _near(END_LAND)
	# Smooth the heights along the road (never across a jump), and keep the
	# pier dead flat.
	var raw := PackedFloat32Array()
	raw.resize(n)
	zones.resize(n)
	for i in n:
		raw[i] = points[i].y
		var gone := i > flip and i < flip_to or i > gap and i < gap_to or i > stop and i < stop_to
		zones[i] = "gap" if gone else ("coaster" if i >= flip_to and i <= stop else "pier")
		if zones[i] == "pier":
			raw[i] = 0.0
	for pass_ in 3:
		var was := raw.duplicate()
		for i in n:
			if zones[i] != "coaster":
				continue
			var sum := was[i]
			var count := 1
			for s: int in [-1, 1]:
				for k in range(1, 7):
					var j := i + s * k
					if zones[j] != "coaster":
						break
					sum += was[j]
					count += 1
			raw[i] = sum / count
	for span: Array in [[flip, flip_to], [gap, gap_to], [stop, stop_to]]:
		for i in range(span[0] + 1, span[1]):
			var f: float = float(i - span[0]) / (span[1] - span[0])
			raw[i] = lerpf(raw[span[0]], raw[span[1]], minf(f / 0.8, 1.0)) + 2.0 * sin(f * PI)
	for i in n:
		points[i].y = raw[i]
	curve = Curve3D.new()
	curve.bake_interval = 0.5
	curve.up_vector_enabled = false
	for p in points:
		curve.add_point(p)
	curve.add_point(points[0])
	var step := length() / n
	flip_off = flip * step
	flip_land = flip_to * step
	gap_off = gap * step
	gap_land = gap_to * step
	end_off = stop * step
	end_land = stop_to * step
	chain_from = off_near(Vector2(208, 206))
	chain_to = off_near(Vector2(184, 113))
	drop_to = off_near(Vector2(268, 102))
	if OS.get_cmdline_user_args().has("--racelog"):
		print("PIER len=%.0f flip=%.0f..%.0f gap=%.0f..%.0f end=%.0f..%.0f chain=%.0f..%.0f" % [length(), flip_off, flip_land, gap_off, gap_land, end_off, end_land, chain_from, chain_to])


func _near(p: Vector2) -> int:
	var q := at(p)
	var best := INF
	var bi := 0
	for i in points.size():
		var d := Vector2(points[i].x - q.x, points[i].z - q.z).length_squared()
		if d < best:
			best = d
			bi = i
	return bi


## Track offset of the road nearest a map point.
func off_near(p: Vector2) -> float:
	return _near(p) * length() / points.size()


func sample_at(off: float) -> int:
	return int(fposmod(off, length()) / length() * points.size() + 0.01) % points.size()


func zone_at(off: float) -> String:
	return zones[sample_at(off)]


func is_gap(i: int) -> bool:
	return zones.size() > i and zones[i] == "gap"


## The coaster crosses under itself: the nearest road at about this height.
func nearest_offset(local: Vector3) -> float:
	var best := INF
	var bi := 0
	for i in points.size():
		var d := points[i] - local
		var s := d.x * d.x + d.z * d.z + d.y * d.y * 6.0
		if s < best:
			best = s
			bi = i
	return bi * length() / points.size()


## Down in the sea, with no way back up.
func cut_off(here: Vector3, _off: float) -> bool:
	return here.y < -2.0


## On the arcade hall's roof, or the coaster cars over the hairpin.
func level_ok(here: Vector3) -> bool:
	var p := to_map(here)
	return here.y > ROOF - 1.0 and HALL.grow(1.0).has_point(p) or here.y > 4.0 and Rect2(248, 98, 18, 68).has_point(p)


func item_rows() -> Array:
	var lanes := [-5.0, -2.5, 0.0, 2.5, 5.0]
	var rows: Array = []
	for p: Vector2 in [Vector2(205, 35.8), Vector2(373, 76), Vector2(368, 178), Vector2(190, 193), Vector2(272, 104), Vector2(160, 154.6), Vector2(31, 125)]:
		rows.append([off_near(p) / length(), lanes])
	return rows


# --- The road ------------------------------------------------------------------------

## The way across the hairpin is open on the inside, by the coaster cars.
func open_side(i: int) -> bool:
	var p := to_map(points[i])
	return p.distance_to(CARS_FROM) < 7.5 or p.distance_to(CARS_TO) < 7.5


func _build_road() -> void:
	const STRIPS := 6
	var half := road_width * 0.5
	var n := points.size()
	var step := length() / n
	var look := SurfaceTool.new()
	look.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid := SurfaceTool.new()
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skirt := SurfaceTool.new()
	skirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail := SurfaceTool.new()
	rail.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lift := Vector3.UP * 0.05
	for i in n:
		var j := (i + 1) % n
		if is_gap(i) or is_gap(j):
			continue
		var l0 := edge(i, -1.0, half) + lift
		var r0 := edge(i, 1.0, half) + lift
		var l1 := edge(j, -1.0, half) + lift
		var r1 := edge(j, 1.0, half) + lift
		_quad(solid, l0, l1, r1, r0)
		var coaster := zones[i] == "coaster"
		var kind := 1.0 if coaster else 0.0
		var chain := 1.0 if coaster and i * step > chain_from and i * step < chain_to else 0.0
		var v0 := i * step
		var v1 := (i + 1) * step
		for s in STRIPS:
			var u0 := float(s) / STRIPS
			var u1 := float(s + 1) / STRIPS
			var p0 := l0.lerp(r0, u0)
			var p1 := l1.lerp(r1, u0)
			var q0 := l0.lerp(r0, u1)
			var q1 := l1.lerp(r1, u1)
			for c: Array in [[p0, u0, v0], [p1, u0, v1], [q1, u1, v1], [p0, u0, v0], [q1, u1, v1], [q0, u1, v0]]:
				look.set_uv(Vector2(c[1], c[2]))
				look.set_uv2(Vector2(kind, chain))
				look.set_normal(Vector3.UP)
				look.add_vertex(c[0])
		if not coaster:
			continue
		var down := Vector3.DOWN * 0.9
		_quad(skirt, l0, l0 + down, l1 + down, l1)
		_quad(skirt, r0, r1, r1 + down, r0 + down)
		_quad(skirt, l0 + down, r0 + down, r1 + down, l1 + down)
		# Low rails either side.
		for s: float in [-1.0, 1.0]:
			if s > 0.0 and open_side(i):
				continue
			var a := edge(i, s, half + 0.15)
			var b := edge(j, s, half + 0.15)
			var up := Vector3.UP * 1.3
			_quad(rail, a - Vector3.UP * 0.3, b - Vector3.UP * 0.3, b + up, a + up)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://tracks/pier/pier_road.gdshader")
	mat.set_shader_parameter("road_width", road_width)
	var mi := Toon.add(self, look.commit(), mat, Transform3D.IDENTITY, "Road")
	skirt.generate_normals()
	Toon.add(self, skirt.commit(), _double_sided(Color("5a2a6e")), Transform3D.IDENTITY, "RoadSides")
	solid.generate_normals()
	_static_body(mi, solid.commit(), "road")
	# (The rails you see are the scenery's; this is what you bump into.)
	rail.generate_normals()
	_static_body(mi, rail.commit(), "wall")
