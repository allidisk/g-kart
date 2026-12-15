class_name SeedlingTrack
extends Track
## The rocket-ship track (Project Seedling; the player's drawing): start at the
## landing site with the Captain's ship right by the line, then round the
## outline of a rocket through the game's biomes: meadow, forest floor (the
## top fin), rocky highlands (the top of the tail), a fire vent that launches
## you over the marsh between the tail's two flames, desert (the bottom
## flame), snow (the bottom fin), the giant garden (the long belly to the
## nose) and back into the meadow.
##
## Fenced with the game's own barricades (wooden, ore and electric). A
## handful of the game's monsters wander the road, each only in its home
## biome (SeedlingHazards).
##
## NAPKIN points are pixels on the drawing (x right, y down); PX turns them
## into metres.

## Metres per drawing pixel.
const PX := 0.36
const DIRT := preload("res://tracks/seedling/dirt_path.gdshader")
const SKY := preload("res://tracks/seedling/seedling_sky.gdshader")
## Drawing pixel that becomes the world origin (the start line).
const ORIGIN := Vector2(585, 292)
## [x, y, zone] in driving order from the start line. "gap" points are the
## jump: no road there. "launch" is the run-up to the fire vent.
const NAPKIN := [
	# Landing site (meadow), heading for the top fin.
	[585, 292, "meadow"], [680, 276, "meadow"], [770, 262, "meadow"],
	# The top fin: forest floor.
	[810, 236, "forest"], [845, 198, "forest"], [895, 164, "forest"], [965, 145, "forest"],
	[1045, 140, "forest"], [1112, 141, "forest"], [1160, 158, "forest"], [1170, 188, "forest"],
	[1135, 214, "forest"], [1080, 234, "forest"], [1036, 250, "forest"], [1016, 274, "forest"],
	[1036, 296, "forest"], [1062, 302, "forest"],
	# Along the top of the tail: rocky highlands, through the little dip.
	[1110, 301, "rocky"], [1170, 300, "rocky"], [1235, 302, "rocky"], [1278, 310, "rocky"],
	[1298, 336, "rocky"], [1310, 370, "rocky"], [1340, 392, "rocky"], [1374, 370, "rocky"], [1392, 338, "rocky"],
	# The top flame, up to the fire vent.
	[1425, 318, "rocky"], [1480, 306, "rocky"], [1560, 311, "launch"], [1618, 342, "launch"],
	[1647, 384, "launch"], [1655, 420, "launch"],
	# Over the marsh.
	[1652, 500, "gap"], [1648, 580, "gap"], [1644, 650, "gap"],
	# The bottom flame: desert, through its dip.
	[1640, 705, "desert"], [1615, 738, "desert"], [1560, 760, "desert"], [1480, 762, "desert"],
	[1400, 750, "desert"], [1362, 722, "desert"], [1346, 676, "desert"], [1318, 648, "desert"],
	[1290, 658, "desert"], [1276, 688, "desert"], [1262, 714, "desert"],
	# The bottom fin: snow.
	[1225, 724, "snow"], [1160, 724, "snow"], [1100, 722, "snow"], [1062, 726, "snow"],
	[1026, 740, "snow"], [1014, 766, "snow"], [1040, 788, "snow"], [1090, 794, "snow"], [1138, 806, "snow"], [1160, 830, "snow"],
	[1138, 854, "snow"], [1080, 862, "snow"], [960, 860, "snow"], [880, 852, "snow"],
	# The long belly to the nose: the giant garden.
	[815, 828, "garden"], [765, 795, "garden"], [720, 765, "garden"], [650, 750, "garden"],
	[565, 726, "garden"], [480, 688, "garden"], [400, 648, "garden"], [320, 606, "garden"],
	[262, 572, "garden"],
	# Round the nose and back up to the landing site: meadow.
	[228, 536, "meadow"], [244, 500, "meadow"], [302, 455, "meadow"], [372, 404, "meadow"],
	[442, 350, "meadow"], [512, 316, "meadow"],
]
## The fire vent: how hard it throws you up (m/s), and how long you float.
const LAUNCH_UP := 17.0
const LAUNCH_FLOAT := 4.5
## The vent sits this far before the gap (m), and is this long.
const VENT_BACK := 9.0
const VENT_LEN := 7.0
## Corner-cutting passes over the drawing (rounds its V corners).
const SMOOTH_PASSES := 2

## Zone of each sample (track.points).
var zones: PackedStringArray = []
## [[offset, zone], ...] where each zone run starts, in order.
var zone_starts: Array = []
## Offsets (m) where the gap starts and ends.
var gap_from := 0.0
var gap_to := 0.0
var _cp_zones: PackedStringArray = []
var _race: Node
var _launched := {}   # Kart -> time it last launched (one launch per pass)
var _sinking := {}    # Kart -> seconds left sinking in the marsh
var _log := OS.get_cmdline_user_args().has("--racelog")

var scenery: SeedlingScenery
var hazards: SeedlingHazards


func _init() -> void:
	road_width = 18.0
	wall_height = 1.6   # (taller than the fences you see: no hopping over them)
	line_margin = 2.5
	round_edges = true   # (the fin tips and the flames' notches)
	var ps: Array[Vector2] = []
	var zs: Array[String] = []
	for n: Array in NAPKIN:
		ps.append((Vector2(n[0], n[1]) - ORIGIN) * PX)
		zs.append(str(n[2]))
	# Round off the drawing's sharp V corners (the flames' notches, the fin
	# tips) so a kart can actually drive them: two passes of corner cutting
	# keep the shape but turn each point into a curve.
	for pass_i in SMOOTH_PASSES:
		var nps: Array[Vector2] = []
		var nzs: Array[String] = []
		for i in ps.size():
			var a := ps[i]
			var b := ps[(i + 1) % ps.size()]
			nps.append(a.lerp(b, 0.25))
			nzs.append(zs[i])
			nps.append(a.lerp(b, 0.75))
			nzs.append(zs[(i + 1) % ps.size()])
		ps = nps
		zs = nzs
	var pts: Array = []
	for i in ps.size():
		pts.append([ps[i].x, 0, ps[i].y, 0 if zs[i] == "gap" else 3])
		_cp_zones.append(zs[i])
	control_points = pts


func build() -> void:
	_sample()
	_tag_zones()
	if _log:
		print("SEEDLING len=%.0f gap=%.0f..%.0f zones=%s" % [length(), gap_from, gap_to, str(zone_starts)])
	_build_road()
	_build_walls()
	_build_ground()
	_build_start_line()
	_apply_sky()
	scenery = SeedlingScenery.new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.build(self)
	hazards = SeedlingHazards.new()
	hazards.name = "Hazards"
	add_child(hazards)
	hazards.build(self)


## Each sample takes the zone of its nearest control point.
func _tag_zones() -> void:
	zones.resize(points.size())
	var cps: Array[Vector3] = []
	for c: Array in control_points:
		cps.append(Vector3(c[0], 0, c[2]))
	for i in points.size():
		var best := 0
		var bd := INF
		for k in cps.size():
			var d := Vector2(points[i].x - cps[k].x, points[i].z - cps[k].z).length_squared()
			if d < bd:
				bd = d
				best = k
		zones[i] = _cp_zones[best]
	# Gap samples: the stretch of "gap" (and the bits of "launch"/"desert"
	# nearest to it that sit past the road ends) between the two flames.
	zone_starts.clear()
	var step := length() / points.size()
	for i in points.size():
		if i == 0 or zones[i] != zones[i - 1]:
			zone_starts.append([i * step, zones[i]])
		if zones[i] == "gap" and (i == 0 or zones[i - 1] != "gap"):
			gap_from = i * step
		if zones[i] != "gap" and i > 0 and zones[i - 1] == "gap":
			gap_to = i * step


func is_gap(i: int) -> bool:
	return zones.size() > i and zones[i] == "gap"


## Which zone the track is in at `offset` metres along it.
func zone_at(offset: float) -> String:
	var i := int(fposmod(offset, length()) / length() * points.size()) % points.size()
	return zones[i]


## Offsets [from, to] of zone `z` (its first run).
func zone_span(z: String) -> Vector2:
	for k in zone_starts.size():
		if zone_starts[k][1] == z:
			var to: float = zone_starts[k + 1][0] if k + 1 < zone_starts.size() else length()
			return Vector2(zone_starts[k][0], to)
	return Vector2.ZERO


## A dirt trail, not tarmac (Project Seedling has no roads): same mesh,
## the dirt shader instead of asphalt and kerbs.
func _build_road() -> void:
	super._build_road()
	var road := get_node_or_null("Road") as MeshInstance3D
	if road:
		var mat := ShaderMaterial.new()
		mat.shader = DIRT
		mat.set_shader_parameter("road_width", road_width)
		road.material_override = mat


## Walls stay for the karts to bump into, but you see the fences instead
## (SeedlingScenery puts the game's barricades on top).
func _build_walls() -> void:
	super._build_walls()
	var w := get_node_or_null("Walls") as MeshInstance3D
	if w:
		w.visible = false


## The ground is SeedlingScenery's biome patchwork; this is just the floor
## you drive on off the road (off-road, slows you down).
func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.set_meta("surface", "offroad")
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)


func item_rows() -> Array:
	var lanes := [-6.0, -3.0, 0.0, 3.0, 6.0]
	var rows: Array = []
	for z: Array in [["meadow", 40.0], ["rocky", 30.0], ["snow", 20.0], ["garden", 45.0]]:
		var span := zone_span(str(z[0]))
		if span != Vector2.ZERO:
			rows.append([(span.x + float(z[1])) / length(), lanes])
	return rows


func attach(race: Node) -> void:
	_race = race
	hazards.race = race


## A drawing pixel as a track-local point on the ground.
static func napkin(px: float, py: float, y := 0.0) -> Vector3:
	var p := (Vector2(px, py) - ORIGIN) * PX
	return Vector3(p.x, y, p.y)


## The drawing pixel under a track-local point.
static func to_napkin(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z) / PX + ORIGIN


## Which biome the ground at a drawing pixel belongs to. The rocket's top
## half runs meadow - forest - rocky from nose to tail, its bottom half
## meadow - garden - snow - desert, with the marsh between the two flames.
## (A little noise wobbles the borders.)
static func biome_at(n: Vector2, wobble := 0.0) -> String:
	var x := n.x + wobble
	if x > 1560.0 and n.y > 430.0 and n.y < 690.0:
		return "marsh"
	if n.y < 520.0 + wobble * 0.3:
		if x < 790.0:
			return "meadow"
		return "forest" if x < 1075.0 else "rocky"
	if x < 300.0:
		return "meadow"
	if x < 830.0:
		return "garden"
	return "snow" if x < 1285.0 else "desert"


# --- Fire vent and marsh ----------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _race == null:
		return
	var vent_to := gap_from - VENT_BACK + VENT_LEN
	var vent_from := gap_from - VENT_BACK
	var now := Time.get_ticks_msec() / 1000.0
	for k: Kart in _race.karts:
		var off := curve.get_closest_offset(to_local(k.global_position))
		# Over the vent on the ground: launch!
		if off > vent_from and off < vent_to and not k.airborne and now - float(_launched.get(k, -99.0)) > 3.0:
			_launched[k] = now
			k.launch(LAUNCH_UP, LAUNCH_FLOAT)
			scenery.vent_burst()
			if _log:
				print("VENT %6.2f %s off=%.0f v=%.1f" % [_race.race_time, k.name, off, k.speed])
			continue
		# Came down in the marsh: sink, then back to the run-up.
		if _sinking.has(k):
			_sinking[k] -= delta
			k.speed = 0.0
			if _sinking[k] <= 0.0:
				_sinking.erase(k)
				k.spawn_transform = transform_at(gap_from - 45.0)
				k.respawn()
			continue
		var beside := to_local(k.global_position).distance_to(curve.sample_baked(off))
		if off > gap_from - 1.0 and off < gap_to - 4.0 and beside < road_width + 8.0 and not k.airborne and k.float_time <= 0.0:
			_sinking[k] = 1.1
			if _log:
				print("SINK %s off=%.0f beside=%.1f" % [k.name, off, beside])
			k.hold(1.1)
			Sfx.at(k, "chips_slip", 0.0, 0.7, true)
			if k.driver:
				k.driver.express("shocked", 1.2)


## Swap the race's plain gradient for Rocket Run's toon sky (clouds, sun,
## rolling hills on the horizon).
func _apply_sky() -> void:
	var p := get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			if env and env.sky:
				var mat := ShaderMaterial.new()
				mat.shader = SKY
				env.sky.sky_material = mat
