class_name CaveTrack
extends Track
## Cave Circuit (Project Seedling's caves; Claude's layout, approved by the
## user): from the daylight at the cave mouth down into the dark, lit by
## Glowbuds along the way. The fungus grove, the fork at the crystal wall
## (the main way loops round it; a shortcut goes straight through once
## someone breaks the wall with an item: the user's idea), the causeway
## over the deep pool, the Drip Bat cavern, the ledge down the side of the
## chasm, a jump into the sleeping Crystal Matriarch's arena, and the long
## ore climb back up to the mouth.
##
## Lots of height: fall off the causeway or the ledge, or into the chasm,
## and you're rescued back onto the road (fall_limit, stray_limit).
##
## MAP points are units on the approved overhead map (x right, y down); U
## turns them into metres, with the start line at the origin.

const U := 0.6
const ORIGIN := Vector2(120, 400)
## [map x, map y, height (m), zone] in driving order from the start line
## (heading north into the cave). "gap" is the jump into the arena.
const MAP := [
	[120, 400, 0, "mouth"], [120, 345, -2, "mouth"],
	# The fungus grove.
	[115, 300, -4, "fungus"], [95, 272, -5, "fungus"], [105, 245, -6, "fungus"], [135, 220, -6, "fungus"],
	[125, 190, -6, "fungus"], [105, 165, -6, "fungus"], [125, 138, -7, "bend"],
	# The fork: the main way round the crystal wall.
	[160, 122, -7, "fork"], [190, 110, -7, "fork"],
	[200, 62, -7, "round"], [240, 45, -8, "round"], [275, 55, -9, "round"], [295, 80, -10, "round"],
	# The causeway over the pool.
	[305, 98, -10, "pool"], [350, 98, -10, "pool"], [400, 98, -10, "pool"],
	# The Drip Bat cavern.
	[440, 80, -10, "cavern"], [490, 80, -11, "cavern"], [540, 98, -12, "cavern"], [580, 125, -14, "cavern"],
	# Down the ledge beside the chasm, and the jump.
	[600, 165, -17, "ledge"], [600, 205, -20, "ledge"], [600, 240, -22, "ledge"],
	[600, 268, -25, "gap"], [600, 296, -28, "gap"],
	# Round the Matriarch's arena.
	[600, 328, -30, "arena"], [596, 400, -30, "arena"], [570, 440, -30, "arena"], [510, 455, -30, "arena"],
	[455, 445, -30, "arena"], [432, 405, -29, "arena"],
	# The ore climb back up to the mouth.
	[400, 386, -27, "climb"], [330, 393, -20, "climb"], [260, 401, -13, "climb"], [205, 418, -7, "climb"],
	[170, 450, -3, "climb"], [140, 462, -1, "bend"], [120, 440, 0, "bend"],
]
## The shortcut through the crystal wall: from the fork straight to the
## causeway (map units, heights).
const SHORT_A := Vector2(190, 110)
const SHORT_B := Vector2(305, 98)
const SHORT_HA := -7.0
const SHORT_HB := -10.0
## Floor (and rock walls) out from each edge of the road, per zone, [left,
## right] in metres; -1 = nothing there (water, the chasm).
const MARGIN := {
	"mouth": [12.0, 12.0], "fungus": [12.0, 12.0], "fork": [6.0, 6.0], "round": [5.0, 3.0],
	"pool": [-1.0, -1.0], "cavern": [14.0, 14.0], "ledge": [3.0, -1.0], "gap": [8.0, 8.0],
	"arena": [22.0, 22.0], "climb": [5.0, 5.0],
	# (Tight bends: the walls close in, so you bounce back onto the road
	# rather than wandering out over a wide floor.)
	"bend": [5.0, 5.0],
}
## The pool (map units): centre, radii.
const POOL_C := Vector2(345, 100)
const POOL_R := Vector2(70, 42)
## The arena's centre (map units) and the Matriarch's mound radius (m).
const ARENA_C := Vector2(510, 380)
const MOUND_R := 19.0
const ARENA_Y := -30.0
## Off the end of the ledge: up-kick (m/s) and float.
const JUMP_UP := 7.0
const JUMP_FLOAT := 0.6

var zones: PackedStringArray = []
var scenery: Node3D
var gap_from := 0.0
var gap_to := 0.0
var _cp_zones: Array[String] = []
var _race: Node
var _jumped := {}
var _log := OS.get_cmdline_user_args().has("--racelog")


func _init() -> void:
	road_width = 15.0
	line_margin = 3.0
	wall_height = 1.2
	fall_limit = 3.0
	stray_limit = 45.0
	kill_y = -75.0
	var pts: Array = []
	for n: Array in MAP:
		var p := m(float(n[0]), float(n[1]))
		pts.append([p.x, float(n[2]), p.y, 0 if str(n[3]) == "gap" else 3])
		_cp_zones.append(str(n[3]))
	control_points = pts


## A map point in metres (x, z).
static func m(x: float, y: float) -> Vector2:
	return (Vector2(x, y) - ORIGIN) * U


func build() -> void:
	_sample()
	_tag_zones()
	_flatten_landing()
	if _log:
		print("CAVE len=%.0f gap=%.0f..%.0f" % [length(), gap_from, gap_to])
	_build_road()
	_build_walls()
	_build_ground()
	_build_start_line()
	add_boost_pad(off_near(112, 152), 0.0)
	add_boost_pad(off_near(365, 389), -3.5)
	add_boost_pad(off_near(365, 389), 3.5)
	add_boost_pad(off_near(232, 408), 0.0)
	for p: Array in _pads:
		_build_pad(p[0], p[1])
	var cls: Variant = load("res://tracks/cave/cave_scenery.gd")
	scenery = (cls as GDScript).new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)


## Each sample takes the zone of its nearest control point; find the gap.
func _tag_zones() -> void:
	var cnt := points.size()
	zones.resize(cnt)
	for i in cnt:
		var best := INF
		var z := "mouth"
		for c in control_points.size():
			var cp: Array = control_points[c]
			var d := Vector2(points[i].x - float(cp[0]), points[i].z - float(cp[2])).length_squared()
			if d < best:
				best = d
				z = _cp_zones[c]
		zones[i] = z
	var step := length() / cnt
	for i in cnt:
		var z := zones[i]
		var prev := zones[(i - 1 + cnt) % cnt]
		if z == "gap" and prev != "gap":
			gap_from = i * step
		if z != "gap" and prev == "gap":
			gap_to = i * step


func is_gap(i: int) -> bool:
	return zones.size() > i and zones[i] == "gap"


func zone_at(offset: float) -> String:
	var i := int(fposmod(offset, length()) / length() * points.size()) % points.size()
	return zones[i]


## Track offset of the sample nearest a map point.
func off_near(x: float, y: float) -> float:
	var q := m(x, y)
	var best := INF
	var bi := 0
	for i in points.size():
		var d := Vector2(points[i].x - q.x, points[i].z - q.y).length_squared()
		if d < best:
			best = d
			bi = i
	return bi * length() / points.size()


## Stone road (Project Seedling's dirt-path look, in cave colours).
func _build_road() -> void:
	super._build_road()
	var road := get_node_or_null("Road") as MeshInstance3D
	if road:
		road.material_override = road_material()
	var sides := get_node_or_null("RoadSides")
	if sides:
		sides.queue_free()   # (the scenery builds the cliffs)


func road_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://tracks/seedling/dirt_path.gdshader")
	mat.set_shader_parameter("road_width", road_width)
	mat.set_shader_parameter("dirt", Color(0.55, 0.5, 0.52))
	mat.set_shader_parameter("dirt_dark", Color(0.38, 0.34, 0.4))
	mat.set_shader_parameter("dirt_light", Color(0.66, 0.6, 0.6))
	return mat


## The rock walls are the scenery's (with gaps for the shortcut and the
## chasm); the kerb walls aren't built.
func _build_walls() -> void:
	pass


## The cave floor is the scenery's; under everything, far down, a last floor
## (anyone who gets there is rescued long before).
func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.set_meta("surface", "offroad")
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	body.position.y = kill_y + 5.0
	add_child(body)


func attach(race: Node) -> void:
	_race = race
	scenery.call("attach", race)


func item_rows() -> Array:
	var lanes := [-5.0, -2.5, 0.0, 2.5, 5.0]
	var rows: Array = []
	for p: Vector2 in [Vector2(118, 330), Vector2(352, 98), Vector2(515, 84), Vector2(540, 452), Vector2(300, 397)]:
		rows.append([off_near(p.x, p.y) / length(), lanes])
	return rows


## Items reaching the crystal wall (ItemSystem asks): it shatters.
func item_touch(p: Vector3) -> bool:
	return bool(scenery.call("crystal_touch", to_local(p), 0.0))


func item_blast(p: Vector3, radius: float) -> void:
	scenery.call("crystal_touch", to_local(p), radius)


func _physics_process(_delta: float) -> void:
	if _race == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	for k: Kart in _race.karts:
		if k.airborne or now - float(_jumped.get(k, -99.0)) < 3.0:
			continue
		var off: float = _race.info[k].offset if _race.info.has(k) else -1.0
		if off > gap_from - 4.0 and off < gap_from + 1.0 and k.speed > 4.0 and to_local(k.global_position).y > -24.5:
			_jumped[k] = now
			k.launch(JUMP_UP, JUMP_FLOAT)
			if _log:
				print("JUMP %6.2f %s v=%.1f" % [_race.race_time, k.name, k.speed])


## The guide line over the jump runs straight down from the ledge to the
## arena floor, and the road you land on starts level with the floor (no lip
## to catch your wheels).
func _flatten_landing() -> void:
	var n := points.size()
	var step := length() / n
	var i0 := int(gap_from / step)
	var i1 := int(gap_to / step)
	var top := points[maxi(i0 - 1, 0)].y
	for i in range(i0, i1):
		var p := points[i]
		p.y = lerpf(top, ARENA_Y, float(i - i0) / maxf(i1 - i0, 1))
		points[i] = p
	for i in range(i1, i1 + int(30.0 / step)):
		var p := points[i % n]
		p.y = ARENA_Y
		points[i % n] = p
	curve = Curve3D.new()
	curve.bake_interval = 0.5
	for p in points:
		curve.add_point(p)
	curve.add_point(points[0])
