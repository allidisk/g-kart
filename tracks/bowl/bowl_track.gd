class_name BowlTrack
extends Track
## Share Bowl (Share Simulator's world; the user's idea, Claude's layout
## approved): tiny karts race through a giant blown-glass piece while a circle
## of giant Share Dudes pass it round. Only the shape comes over: no smoke, no
## flame, nothing burning, and it's never called anything but glass.
##
## One lap: round the water in the bulb (the start), one climbing lap up the
## bulb's inside wall, a corkscrew three turns up the neck, over the red rim
## and a long glide down into the white bowl, round its banked shelf, then down
## the arm, a glass tube, back into the bulb.
##
## The piece stands at the origin (x east, z south, y up, metres). The road
## never moves; the room and the dudes swing round it instead (bowl_room.gd).

## The bulb: an egg on its foot, half full of water.
const BULB_Y := 48.0
const BULB_RX := 68.0
const BULB_RY := 50.0
const WATER_Y := 40.0
const FOOT_Y := -2.0
## The neck: a tall tube on top of the bulb, a flared red rim on its mouth.
const NECK_GLASS := 34.0
const NECK_TOP := 171.0
## The road round the water, its climb up the wall, and the corkscrew.
const RING_R := 52.0
const RING_Y := 45.0
const CLIMB_R := 26.0
const NECK_R := 25.0
const NECK_Y0 := 95.0
const NECK_Y1 := 170.0
const TURNS := 3
## Where the lap starts on the ring (degrees round from +x, toward +z).
const START_A := 150.0
## Off the top of the ramp over the rim, and into the bowl.
const LIP := Vector3(44, 182, -25)
const BOWL := Vector3(96, 95, -47)
const BOWL_R := 22.0
const BOWL_OUT := 32.0
const BOWL_RIM := 108.0
## The arm: from the bowl's shelf down into the bulb.
const ARM := [Vector3(74, 95, -67), Vector3(74, 95, -47), Vector3(76, 90, -20), Vector3(80, 80, 10), Vector3(70, 68, 40),
	Vector3(48, 56, 58), Vector3(22, 49, 58), Vector3(0, 45, 52), Vector3(-20, 45, 48)]
const ARM_TUBE := 10.0
## Over the gap: float gravity makes a long, lazy arc.
const FLOAT_G := Kart.GRAVITY * Kart.FLOAT_GRAVITY
const RAIL_H := 1.15

## "ring", "climb", "neck", "ramp", "gap", "bowl" or "arm", per sample.
var zones: PackedStringArray = []
var lip_off := 0.0
var land_off := 0.0
var scenery: Node3D
var hazards: Node3D
var room: Node3D


func _init() -> void:
	road_width = 14.0
	line_margin = 3.0
	fall_limit = 9.0
	stray_limit = 40.0
	kill_y = -60.0


## A point `r` out from the piece's middle, `a` degrees round.
static func round_at(a: float, r: float, y: float, c := Vector3.ZERO) -> Vector3:
	var t := deg_to_rad(a)
	return c + Vector3(cos(t) * r, y, sin(t) * r)


## How wide the glass is at height y (bulb, then neck).
static func glass_r(y: float) -> float:
	var f := (y - BULB_Y) / BULB_RY
	var bulb := BULB_RX * sqrt(maxf(1.0 - f * f, 0.0))
	if y > BULB_Y:
		return maxf(bulb, NECK_GLASS)
	return bulb


func build() -> void:
	_sample()
	_build_road()
	_build_rails()
	_build_start_line()
	for o: float in [_off_in("arm", 0.35), _off_in("neck", 0.5), _off_in("climb", 0.55)]:
		add_boost_pad(o, 0.0)
	for p: Array in _pads:
		_build_pad(p[0], p[1])
	scenery = (load("res://tracks/bowl/bowl_scenery.gd") as GDScript).new()
	scenery.name = "Scenery"
	add_child(scenery)
	scenery.call("build", self)
	room = (load("res://tracks/bowl/bowl_room.gd") as GDScript).new()
	room.name = "Room"
	add_child(room)
	room.call("build", self)
	hazards = (load("res://tracks/bowl/bowl_hazards.gd") as GDScript).new()
	hazards.name = "Hazards"
	add_child(hazards)
	hazards.call("build", self)


func attach(race: Node) -> void:
	hazards.set("race", race)
	room.set("race", race)
	Kart.air_test = _real_air


## Tricks: real air only if you'll be well above the road under you (the
## spirals bend too tight for the kart's own look straight ahead).
func _real_air(at: Vector3) -> bool:
	var here := to_local(at)
	var off := nearest_offset(here)
	if is_gap(sample_at(off)):
		return true
	return here.y - point_at(off).y > 0.7


# --- Where the road goes -------------------------------------------------------------

## The whole lap as a fine line, with what each bit is.
func _path() -> Array:
	var pts := PackedVector3Array()
	var tags := PackedStringArray()
	var add := func(p: Vector3, tag: String) -> void:
		pts.append(p)
		tags.append(tag)
	var a := START_A
	while a < 270.0:
		add.call(round_at(a, RING_R, RING_Y), "ring")
		a += 0.25
	var n := 1440
	for i in n:
		var t := float(i) / n
		add.call(round_at(270.0 + t * 360.0, lerpf(RING_R, CLIMB_R, smoothstep(0.0, 1.0, t)), lerpf(RING_Y, NECK_Y0, t)), "climb")
	n = 4320
	for i in n:
		var t := float(i) / n
		add.call(round_at(630.0 + t * 360.0 * TURNS, lerpf(CLIMB_R, NECK_R, minf(t * 6.0, 1.0)), lerpf(NECK_Y0, NECK_Y1, t)), "neck")
	var top := round_at(630.0 + 360.0 * TURNS, NECK_R, NECK_Y1)
	for i in 120:
		add.call(top.lerp(LIP, i / 120.0), "ramp")
	var land := round_at(90.0, BOWL_R, 0.0, BOWL)
	for i in 160:
		add.call(LIP.lerp(land, i / 160.0), "gap")
	n = 540
	for i in n:
		add.call(round_at(90.0 - 270.0 * i / n, BOWL_R, 0.0, BOWL), "bowl")
	# (Its drop spread evenly along it, so it's never steeper in one place.)
	var arm := PackedVector3Array()
	for k in range(1, ARM.size() - 2):
		for i in 80:
			arm.append((ARM[k] as Vector3).cubic_interpolate(ARM[k + 1], ARM[k - 1], ARM[k + 2], i / 80.0))
	var run := PackedFloat32Array([0.0])
	for i in range(1, arm.size()):
		run.append(run[i - 1] + Vector2(arm[i].x - arm[i - 1].x, arm[i].z - arm[i - 1].z).length())
	for i in arm.size():
		var p := arm[i]
		p.y = lerpf(BOWL.y, RING_Y, run[i] / run[arm.size() - 1])
		add.call(p, "arm")
	a = 90.0
	while a < START_A:
		add.call(round_at(a, RING_R, RING_Y), "ring")
		a += 0.25
	return [pts, tags]


func _sample() -> void:
	var path := _path()
	var dense: PackedVector3Array = path[0]
	var tags: PackedStringArray = path[1]
	_resample(dense, tags)
	# Smoothed heights along the road (never across the jump), so every change
	# of slope is a gentle one.
	var n := points.size()
	for pass_ in 3:
		var was := points.duplicate()
		for i in n:
			if zones[i] == "gap":
				continue
			var sum := was[i].y
			var count := 1
			for s: int in [-1, 1]:
				for k in range(1, 7):
					var j := posmod(i + s * k, n)
					if zones[j] == "gap":
						break
					sum += was[j].y
					count += 1
			points[i].y = sum / count
	# Over the jump the line gets down to the landing in good time (items follow it).
	var lip := zones.find("gap") - 1
	var land := zones.rfind("gap") + 1
	for i in range(lip + 1, land):
		var f := float(i - lip) / (land - lip)
		points[i].y = lerpf(points[lip].y, points[land].y, minf(f / 0.75, 1.0)) + 1.5 * sin(f * PI)
	_resample(points, zones)
	lip = zones.find("gap") - 1
	# (The last of the ramp keeps climbing right to the lip.)
	for i in [lip - 1, lip]:
		points[i].y = points[i - 1].y + (points[i - 1].y - points[i - 2].y)
		curve.set_point_position(i, points[i])
	land = zones.rfind("gap") + 1
	lip_off = lip * length() / points.size()
	land_off = land * length() / points.size()
	if OS.get_cmdline_user_args().has("--racelog"):
		var steep := 0.0
		for i in points.size():
			var d := points[(i + 1) % points.size()] - points[i]
			if zones[i] != "gap" and zones[(i + 1) % points.size()] != "gap":
				var g := absf(d.y) / Vector2(d.x, d.z).length()
				if g > 0.33:
					print("STEEP %d %s %.0f%%" % [i, zones[i], g * 100.0])
				steep = maxf(steep, g)
		print("BOWL len=%.0f lip=%.0f land=%.0f steepest=%.0f%%" % [length(), lip_off, land_off, steep * 100.0])


## Evenly spaced samples along a fine line (every sample_spacing m), each with
## its tag; the sideways directions and the curve to go with them.
func _resample(line: PackedVector3Array, tags: PackedStringArray) -> void:
	var n := line.size()
	var along := PackedFloat32Array([0.0])
	for i in n:
		along.append(along[i] + line[i].distance_to(line[(i + 1) % n]))
	var total := along[n]
	var count := int(total / sample_spacing)
	var was := line.duplicate()
	var was_tags := tags.duplicate()
	points.resize(count)
	zones.resize(count)
	walls.resize(count)
	walls.fill(0)
	var j := 0
	for k in count:
		var d := total * k / count
		while along[j + 1] < d:
			j += 1
		var f := (d - along[j]) / maxf(along[j + 1] - along[j], 0.001)
		points[k] = was[j].lerp(was[(j + 1) % n], f)
		zones[k] = was_tags[(j + (1 if f > 0.5 else 0)) % n]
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


## Track offset `share` of the way along the first run of zone `z`.
func _off_in(z: String, share: float) -> float:
	var a := zones.find(z)
	var b := a
	while b + 1 < zones.size() and zones[b + 1] == z:
		b += 1
	return lerpf(a, b, share) * length() / points.size()


## (For the hazards and scenery.)
func span_of(z: String) -> Vector2i:
	var a := zones.find(z)
	var b := a
	while b + 1 < zones.size() and zones[b + 1] == z:
		b += 1
	return Vector2i(a, b)


func sample_at(off: float) -> int:
	return int(fposmod(off, length()) / length() * points.size() + 0.01) % points.size()


func zone_at(off: float) -> String:
	return zones[sample_at(off)]


func is_gap(i: int) -> bool:
	return zones.size() > i and zones[i] == "gap"


## Never over the jump: anyone near its line is on the ramp before it or the
## bowl's shelf after it (so nobody is ever put back on the track in mid-air).
func closest_offset(local: Vector3, hint := -1.0) -> float:
	var off := super.closest_offset(local, hint)
	if not is_gap(sample_at(off)):
		return off
	var mid := (point_at(lip_off).y + point_at(land_off).y) * 0.5
	return land_off + 2.0 if local.y < mid else lip_off - 2.0


## Items look for the road on their own level (the corkscrew's turns are
## stacked 25 m apart; the climb runs over the ring).
func nearest_offset(local: Vector3) -> float:
	var best := INF
	var bi := -1
	for i in points.size():
		var q := points[i]
		if absf(q.y - local.y) > 9.0 or is_gap(i):
			continue
		var d := q.distance_squared_to(local)
		if d < best:
			best = d
			bi = i
	if bi < 0:
		return super.nearest_offset(local)
	return bi * length() / points.size()


func item_rows() -> Array:
	var lanes := [-5.0, -2.5, 0.0, 2.5, 5.0]
	var rows: Array = []
	for at: Array in [["ring", 0.75], ["climb", 0.3], ["neck", 0.22], ["neck", 0.72], ["bowl", 0.6], ["arm", 0.75]]:
		rows.append([_off_in(at[0], at[1]) / length(), lanes])
	return rows


# --- The road ------------------------------------------------------------------------

## A frosted glass shelf, edged in red, with glass rails both sides.
func _build_road() -> void:
	const STRIPS := 6
	var half := road_width * 0.5
	var n := points.size()
	var look := SurfaceTool.new()
	look.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid := SurfaceTool.new()
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shelf := SurfaceTool.new()
	shelf.begin(Mesh.PRIMITIVE_TRIANGLES)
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
		_quad(solid, l0, l1, r1, r0)
		var v0 := i * step
		var v1 := (i + 1) * step
		var white := 1.0 if zones[i] == "bowl" else 0.0
		for s in STRIPS:
			var u0 := float(s) / STRIPS
			var u1 := float(s + 1) / STRIPS
			var p0 := l0.lerp(r0, u0)
			var p1 := l1.lerp(r1, u0)
			var q0 := l0.lerp(r0, u1)
			var q1 := l1.lerp(r1, u1)
			for c: Array in [[p0, u0, v0], [p1, u0, v1], [q1, u1, v1], [p0, u0, v0], [q1, u1, v1], [q0, u1, v0]]:
				look.set_uv(Vector2(c[1], c[2]))
				look.set_uv2(Vector2(white, 0.0))
				look.set_normal(Vector3.UP)
				look.add_vertex(c[0])
		# The shelf's thickness, under it.
		var down := Vector3.DOWN * 1.2
		_quad(shelf, l0, l0 + down, l1 + down, l1)
		_quad(shelf, r0, r1, r1 + down, r0 + down)
		_quad(shelf, l0 + down, r0 + down, r1 + down, l1 + down)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://tracks/bowl/bowl_road.gdshader")
	mat.set_shader_parameter("road_width", road_width)
	var mi := Toon.add(self, look.commit(), mat, Transform3D.IDENTITY, "Road")
	shelf.generate_normals()
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://tracks/bowl/bowl_glass.gdshader")
	glass.set_shader_parameter("base_alpha", 0.35)
	var sm := Toon.add(self, shelf.commit(), glass, Transform3D.IDENTITY, "Shelf")
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	solid.generate_normals()
	_static_body(mi, solid.commit(), "road")


## Rails both sides all the way round: clear glass with a red top bar. None
## over the jump, nor just where you land in the bowl.
func _build_rails() -> void:
	var half := road_width * 0.5 + 0.2
	var n := points.size()
	var pane := SurfaceTool.new()
	pane.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bar := SurfaceTool.new()
	bar.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid := SurfaceTool.new()
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3.UP * RAIL_H
	for i in n:
		var k := (i + 1) % n
		if is_gap(i) or is_gap(k):
			continue
		for s: float in [-1.0, 1.0]:
			var a := edge(i, s, half)
			var b := edge(k, s, half)
			# (The bar is a closed box a little either side of the pane, which stops
			# under it: no two faces in the same place to flicker.)
			var ai := edge(i, s, half - 0.12)
			var bi := edge(k, s, half - 0.12)
			var ao := edge(i, s, half + 0.35)
			var bo := edge(k, s, half + 0.35)
			var down := Vector3.DOWN * 1.2
			var lo := up * 0.8
			_quad(pane, a + down, b + down, b + up * 0.86, a + up * 0.86)
			_quad(solid, a + down, b + down, b + up * 3.5, a + up * 3.5)   # (well over the glass: no hopping out)
			_quad(bar, ai + up, bi + up, bo + up, ao + up)
			_quad(bar, ai + lo, bi + lo, bi + up, ai + up)
			_quad(bar, ao + up, bo + up, bo + lo, ao + lo)
			_quad(bar, ao + lo, bo + lo, bi + lo, ai + lo)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://tracks/bowl/bowl_glass.gdshader")
	glass.set_shader_parameter("base_alpha", 0.18)
	var mi := Toon.add(self, pane.commit(), glass, Transform3D.IDENTITY, "Rails")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.generate_normals()
	Toon.add(self, bar.commit(), _double_sided(Color("e0382a")), Transform3D.IDENTITY, "RailBars")
	solid.generate_normals()
	_static_body(mi, solid.commit(), "wall")
