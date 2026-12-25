class_name LibraryTrack
extends Track
## Hop's Library (Project Hop's first level, Overnight Maintenance; Claude's
## layout, approved by the user 2026-12-25). The racers are toy-sized, the
## props are the level's own paper cut-outs, and everything moves to its song
## (the user's instrumental, 110 beats a minute, see "on_beat" in RaceMusic).
## A lap: the front door, the mop spills, the dust bunnies' aisle, up the book
## piles onto the cupboards under the big bookcase, over the gaps between them,
## off the end onto the reading table, round the desk lamp, down an open book,
## over the waxed floor, round the mop bucket, past the trash and under the
## swinging lamps.
##
## PTS are the approved map's points: x east, z south; metres. The bookcases
## between the aisles join up, so there's no way through from one to the next.

const MID := Vector2(200, 125)
const PTS := [
	[200, 230], [150, 230], [95, 230], [52, 226], [28, 204], [24, 165], [24, 120], [26, 78], [40, 46], [72, 33],
	[105, 31], [140, 31], [180, 31], [222, 31], [262, 36], [305, 38], [343, 48], [346, 72], [316, 84], [280, 94],
	[240, 104], [190, 107], [140, 106], [98, 110], [76, 132], [80, 160], [110, 174], [160, 174], [215, 172],
	[270, 174], [325, 166], [364, 172], [376, 198], [358, 223], [315, 230], [255, 230],
]
const ROOM := Rect2(4, 2, 392, 244)
const SHELF_H := 12.0
const TABLE_H := 10.0
const TABLE := Rect2(276, 19, 92, 74)
## Where each stretch starts (map).
const RAMP_AT := Vector2(48, 41)
const SHELF_AT := Vector2(96, 31)
const LEAP_AT := Vector2(236, 32)
const LAND_AT := Vector2(278, 37)
const SLIDE_AT := Vector2(274, 95.5)
const FLOOR_AT := Vector2(230, 105)
## The gaps between the cupboards: middle x, half width.
const CRACKS := [141.0, 191.0]
const CRACK := 2.8
const BPM := 110.0
const WAX := Rect2(120, 88, 112, 38)

## "floor", "books", "shelf", "gap", "table" or "page", per sample.
var zones: PackedStringArray = []
var leap_off := 0.0
var land_off := 0.0
var slide_off := 0.0
var home_off := 0.0
## Each crack: [offset it starts, offset it ends].
var cracks: Array = []
var scenery: Node3D
var hazards: Node3D
var road_mat: ShaderMaterial


func _init() -> void:
	road_width = 15.0
	line_margin = 3.0
	fall_limit = 4.0
	stray_limit = 60.0
	round_edges = true
	kill_y = -12.0
	for p: Array in PTS:
		control_points.append([p[0] - MID.x, 0.0, p[1] - MID.y, 0])


## A map point in track space, `y` up.
static func at(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x - MID.x, y, p.y - MID.y)


static func to_map(p: Vector3) -> Vector2:
	return Vector2(p.x + MID.x, p.z + MID.y)


## The song's beat, `t` seconds into the race.
static func beat_at(t: float) -> float:
	return t * BPM / 60.0


func build() -> void:
	_sample()
	_build_road()
	_build_start_line()
	for p: Vector2 in [Vector2(290, 230), Vector2(26, 84)]:
		add_boost_pad(off_near(p), 0.0)
	for p: Array in _pads:
		_build_pad(p[0], p[1])
	scenery = (load("res://tracks/library/library_scenery.gd") as GDScript).new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)
	hazards = (load("res://tracks/library/library_hazards.gd") as GDScript).new()
	hazards.name = "Hazards"
	add_child(hazards)
	hazards.call("build", self)


func attach(race: Node) -> void:
	hazards.set("race", race)
	scenery.set("race", race)


# --- Where the road goes -------------------------------------------------------------

func _sample() -> void:
	super._sample()
	var n := points.size()
	var ramp := _near(RAMP_AT)
	var shelf := _near(SHELF_AT)
	var leap := _near(LEAP_AT)
	var land := _near(LAND_AT)
	var slide := _near(SLIDE_AT)
	var flat := _near(FLOOR_AT)
	zones.resize(n)
	for i in n:
		var z := "floor"
		var y := 0.0
		if i > ramp and i < shelf:
			z = "books"
			y = SHELF_H * smoothstep(0.0, 1.0, float(i - ramp) / (shelf - ramp))
		elif i >= shelf and i <= leap:
			z = "shelf"
			y = SHELF_H
			for x: float in CRACKS:
				if absf(points[i].x + MID.x - x) < CRACK:
					z = "gap"
		elif i > leap and i < land:
			z = "gap"
			y = lerpf(SHELF_H, TABLE_H, float(i - leap) / (land - leap))
		elif i >= land and i <= slide:
			z = "table"
			y = TABLE_H
		elif i > slide and i < flat:
			z = "page"
			var f := float(i - slide) / (flat - slide)
			y = TABLE_H * (1.0 - lerpf(f, smoothstep(0.0, 1.0, f), 0.6))
		zones[i] = z
		points[i].y = y
	curve = Curve3D.new()
	curve.bake_interval = 0.5
	curve.up_vector_enabled = false
	for p in points:
		curve.add_point(p)
	curve.add_point(points[0])
	var step := length() / n
	leap_off = leap * step
	land_off = land * step
	slide_off = slide * step
	home_off = off_near(Vector2(325, 228))
	cracks.clear()
	for i in range(shelf, leap):
		if zones[i] == "gap" and zones[i - 1] != "gap":
			cracks.append([(i - 1) * step, 0.0])
		if zones[i] != "gap" and zones[i - 1] == "gap":
			cracks[-1][1] = i * step
	if OS.get_cmdline_user_args().has("--racelog"):
		print("LIBRARY len=%.0f leap=%.0f..%.0f cracks=%s" % [length(), leap_off, land_off, cracks])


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


## Down behind the cupboards or beside the table: no way back up.
func cut_off(here: Vector3, off: float) -> bool:
	var p := to_map(here)
	if here.y > 6.0 or not Rect2(56, 12, 220, 48).has_point(p):
		return false
	return p.x > 98.0 or point_at(off).y > here.y + 1.5


## The two shortcuts skip further round than the search looks: inside the desk
## lamp, you're near the slide; over the last bend, near the home straight.
func closest_offset(p: Vector3, hint := -1.0) -> float:
	var m := to_map(p)
	if p.y > TABLE_H - 1.0 and hint > land_off and Rect2(284, 64, 32, 24).has_point(m) and hint < slide_off:
		hint = slide_off
	elif p.y > 2.0 and hint > 0.0 and Rect2(312, 196, 26, 24).has_point(m):
		hint = home_off
	return super.closest_offset(p, hint)


## Riding the book cart.
func level_ok(here: Vector3) -> bool:
	return here.y > 4.0 and Rect2(300, 182, 50, 18).has_point(to_map(here))


func item_rows() -> Array:
	var lanes := [-5.0, -2.5, 0.0, 2.5, 5.0]
	var rows: Array = []
	for p: Vector2 in [Vector2(56, 227), Vector2(165, 31), Vector2(332, 43), Vector2(215, 106), Vector2(78, 146), Vector2(372, 184)]:
		rows.append([off_near(p) / length(), lanes])
	return rows


# --- The road ------------------------------------------------------------------------

func _build_road() -> void:
	const STRIPS := 4
	const KINDS := {"floor": 0.0, "books": 1.0, "shelf": 2.0, "table": 3.0, "page": 4.0}
	var half := road_width * 0.5
	var n := points.size()
	var step := length() / n
	var look := SurfaceTool.new()
	look.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid := SurfaceTool.new()
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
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
		var kind: float = KINDS[zones[i]]
		for s in STRIPS:
			var u0 := float(s) / STRIPS
			var u1 := float(s + 1) / STRIPS
			_strip(look, [l0.lerp(r0, u0), l1.lerp(r1, u0), l1.lerp(r1, u1), l0.lerp(r0, u1)], u0, u1, i * step, (i + 1) * step, kind, Vector3.UP)
		# Books and the open book are thick: their page edges show at the sides.
		if zones[i] in ["books", "page"]:
			for s: Array in [[l0, l1], [r1, r0]]:
				var a: Vector3 = s[0]
				var b: Vector3 = s[1]
				var a0 := Vector3(a.x, -0.05, a.z)
				var b0 := Vector3(b.x, -0.05, b.z)
				for t: Array in [[a, b, b0], [a, b0, a0]]:
					for v: Vector3 in t:
						look.set_uv(Vector2(0.5, i * step))
						look.set_uv2(Vector2(5.0, v.y))
						look.set_normal((b - a).cross(Vector3.UP).normalized())
						look.add_vertex(v)
				for t: Array in [[a, b, b0], [a, b0, a0]]:
					for v: Vector3 in t:
						solid.add_vertex(v)
	road_mat = ShaderMaterial.new()
	road_mat.shader = preload("res://tracks/library/library_road.gdshader")
	road_mat.set_shader_parameter("road_width", road_width)
	var mi := Toon.add(self, look.commit(), road_mat, Transform3D.IDENTITY, "Road")
	solid.generate_normals()
	_static_body(mi, solid.commit(), "road")


func _strip(st: SurfaceTool, c: Array, u0: float, u1: float, v0: float, v1: float, kind: float, normal: Vector3) -> void:
	for k: Array in [[0, u0, v0], [1, u0, v1], [2, u1, v1], [0, u0, v0], [2, u1, v1], [3, u1, v0]]:
		st.set_uv(Vector2(k[1], k[2]))
		st.set_uv2(Vector2(kind, 0.0))
		st.set_normal(normal)
		st.add_vertex(c[k[0]])
