class_name MoshArena
extends HeightArena
## Battle arena (every battle game): the mosh pit at one of Hop's concerts,
## in Hop's paper look. Everything moves to the beat (BPM):
## - the stage across the north end, 1.5 m up, ramps at both ends, with the
##   band riser at the back where Hop and Binn play (their paper rigs,
##   grooving and hitting poses on the beat),
## - the thrust: a catwalk out into the pit, ending in a stage-dive lip,
## - the mosh circle in the middle: a turning floor that carries you round,
##   and a ring of paper moshers going the other way who shove you off,
## - two speaker stacks in the pit that thump on every beat (pushing karts
##   away), and the beat floor on each side: light-up tiles that pop karts
##   into the air when they light,
## - two crowd-surf lanes that pass karts along towards the stage,
## - the sound desk (solid) to the south,
## - a packed paper crowd round three sides, jumping on the beat.
## Kart Hockey's nets sit in the four corners (only for hockey); everyone
## starts in front of them.
##
## Layout approved by the user (overhead map, 2026-12-07).

const HALF := Vector2(90, 60)
const BPM := 120.0
const PINK := Color("ff5aa8")
const CYAN := Color("5ae0ff")
const GOLD := Color("ffd23a")
const PURPLE := Color("6a3fb0")
const DARK := Color("1c1a28")

const STAGE_H := 1.5
const STAGE_X := 40.0               # the deck spans x -40..40
const RAMP_X := 56.0                # ramps down to the floor at x ±56
const STAGE_FRONT := -44.0
const THRUST_W := 7.0               # half-width
const THRUST_END := -26.0
const LIP_FROM := -31.0
const LIP_H := 0.9                  # the stage-dive lip kicks up this much more
const RISER := Rect2(-30, -60, 60, 5)
const RISER_H := 1.0
const BACK_SPEAKERS := [Vector2(-62, -55), Vector2(62, -55)]
const THUMPERS := [Vector2(-43, -3), Vector2(43, -3)]
const THUMP_R := 9.0
const CIRCLE := Vector2(0, 8)
const FLOOR_R := 13.0
const RING_R := 15.5
const TURN_SPEED := 0.35            # the floor (anticlockwise from above)
const RING_SPEED := -0.5            # the moshers (the other way)
const MOSHERS := 10
const TILE := 5.0
## Beat floor tiles: centre, group (groups take turns lighting).
const TILES := [[Vector2(-71.5, -9.5), 0], [Vector2(-71.5, 0.5), 0], [Vector2(-71.5, 10.5), 0], [Vector2(-61.5, -4.5), 1], [Vector2(-61.5, 5.5), 1],
	[Vector2(71.5, -9.5), 0], [Vector2(71.5, 0.5), 0], [Vector2(71.5, 10.5), 0], [Vector2(61.5, -4.5), 1], [Vector2(61.5, 5.5), 1]]
const POP := 7.5
## Crowd-surf lanes: from, to (karts are passed along from -> to).
const LANES := [[Vector2(-50, 46), Vector2(-29, 32)], [Vector2(50, 46), Vector2(29, 32)]]
const LANE_W := 4.5
const DESK := Rect2(-10, 40, 20, 10)
const DESK_H := 2.4
const ITEM_SPOTS := [Vector2(0, -19), Vector2(0, 28), Vector2(-25, 8), Vector2(25, 8), Vector2(0, 55), Vector2(-69, -28), Vector2(69, -28),
	Vector2(-69, 32), Vector2(69, 32), Vector2(-24, -23), Vector2(24, -23)]

var _t := 0.0
var _beat_n := -1
var _crowd: Array[PaperCrowd] = []
var _band: Array[PaperRig] = []
var _floor: Node3D
var _ring: Node3D
var _tile_mats: Array[StandardMaterial3D] = []
var _thump_rings: Array[MeshInstance3D] = []
var _thump_age := 9.0
var _beams: Array[Node3D] = []
var _lane_marks: Array = []          # per lane: its chevron materials
var _cool := {}                      # Kart -> seconds (mosher shove)
var _fan_tex: Texture2D


func _init() -> void:
	half = HALF
	road_width = 30.0
	line_margin = 6.0
	# (No road here: a loop round the pit so the race has a line to measure.)
	control_points = [[-70, 0, -25, 0], [70, 0, -25, 0], [70, 0, 30, 0], [-70, 0, 30, 0]]


func build() -> void:
	_sample()
	nets = ArenaNets.corners(HALF)
	_fan_tex = PaperCrowd.texture()
	_environment()
	_ground()
	_boundary()
	_stage()
	_band_riser()
	_truss()
	_pit()
	_mosh_circle()
	_beat_floor()
	_lanes()
	_desk()
	_barriers()
	_crowds()
	# (No omni lights: on the toon floor they draw hard-edged discs.)
	_make_nets()


func item_spots() -> Array:
	var out: Array = []
	for s: Vector2 in ITEM_SPOTS:
		out.append(Vector3(s.x, ground_y(s.x, s.y), s.y))
	return out


func puck_spots() -> Array:
	return [CIRCLE, Vector2(-30, 30), Vector2(30, 30)]


func faceoff_spots() -> Array:
	return [CIRCLE, Vector2(-30, 30), Vector2(30, 30), Vector2(-28, -20), Vector2(28, -20)]


func loot_spot() -> Vector3:
	return Vector3(CIRCLE.x, 0.0, CIRCLE.y)


func loot_model() -> Node3D:
	return LootModel.backstage_pass()


func loot_name() -> String:
	return "the backstage pass"


func loot_title() -> String:
	return "Grab the Pass"


# --- The height field ------------------------------------------------------------------

func _height(x: float, z: float) -> float:
	var h := 0.0
	var ax := absf(x)
	if z <= STAGE_FRONT:
		if ax <= STAGE_X:
			h = STAGE_H
		elif ax < RAMP_X:
			h = STAGE_H * (RAMP_X - ax) / (RAMP_X - STAGE_X)
	elif ax <= THRUST_W and z <= THRUST_END:
		h = STAGE_H
		if z > LIP_FROM:
			var u := (z - LIP_FROM) / (THRUST_END - LIP_FROM)
			h += LIP_H * u * u
	return h


func _paint(x: float, z: float, h: float) -> Color:
	var ax := absf(x)
	if z <= STAGE_FRONT + 0.01 or (ax <= THRUST_W and z <= THRUST_END):
		if ax > STAGE_X + 0.01 and z <= STAGE_FRONT + 0.01:
			return Color("e0c08e") if ax < RAMP_X - 0.5 else Color("b89c6e")
		if h > STAGE_H + 0.05:
			return Color("ff3d6e")
		if ax > STAGE_X - 0.8 or (z > STAGE_FRONT - 0.8 and ax > THRUST_W) or (ax > THRUST_W - 0.8 and z > STAGE_FRONT):
			return Color("fff2d0")      # (painted edge so the drop reads)
		return Color("b08a5a") if int(floorf((x + 100.0) / 2.0)) % 2 == 0 else Color("a27e50")
	# The pit floor: dark boards with scuffs.
	var n := sin(x * 0.37 + z * 0.11) * sin(z * 0.29 - x * 0.07)
	return Color("3a2f4f").lerp(Color("443a5c"), clampf(n * 0.5 + 0.5, 0.0, 1.0) * 0.6)


# --- Dressing --------------------------------------------------------------------------

func _environment() -> void:
	var p := get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.05, 0.03, 0.1)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.85, 0.78, 1.0)
			env.ambient_light_energy = 0.62
			env.glow_enabled = true
			env.glow_intensity = 0.5
			env.glow_bloom = 0.0
			env.glow_hdr_threshold = 1.1
		elif n is DirectionalLight3D:
			var sun := n as DirectionalLight3D
			sun.light_color = Color(1.0, 0.92, 0.98)
			sun.light_energy = 0.6
			sun.rotation_degrees = Vector3(-64, 25, 0)


## The stage's front skirt (black drape with a lit strip), and footlights.
func _stage() -> void:
	var drape := _toon(DARK, 0.0)
	var strip := _glow(PINK, 1.6)
	# Front edge of the deck (both sides of the thrust) and the thrust's sides.
	for seg: Array in [[Vector2(-STAGE_X, STAGE_FRONT), Vector2(-THRUST_W, STAGE_FRONT)], [Vector2(THRUST_W, STAGE_FRONT), Vector2(STAGE_X, STAGE_FRONT)],
			[Vector2(-THRUST_W, STAGE_FRONT), Vector2(-THRUST_W, THRUST_END)], [Vector2(THRUST_W, STAGE_FRONT), Vector2(THRUST_W, THRUST_END)],
			[Vector2(-THRUST_W, THRUST_END), Vector2(THRUST_W, THRUST_END)]]:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var c := (a + b) * 0.5
		var out := Vector2(signf(c.x) if a.x == b.x else 0.0, 1.0 if a.y == b.y else 0.0) * 0.12
		var size := Vector3(maxf(absf(b.x - a.x), 0.2), STAGE_H, maxf(absf(b.y - a.y), 0.2))
		_box(Vector3(c.x + out.x, STAGE_H * 0.5 - 0.02, c.y + out.y), size, drape)
		_box(Vector3(c.x + out.x * 1.2, 0.25, c.y + out.y * 1.2), Vector3(size.x if size.x > 0.3 else 0.12, 0.12, size.z if size.z > 0.3 else 0.12), strip)
	# Footlights along the front.
	var lamp := _glow(Color(1.0, 0.92, 0.6), 1.8)
	var x := -STAGE_X + 3.0
	while x < STAGE_X - 2.0:
		if absf(x) > THRUST_W + 1.0:
			_box(Vector3(x, STAGE_H + 0.12, STAGE_FRONT - 0.5), Vector3(0.8, 0.24, 0.4), lamp)
		x += 4.0
	# Stage-dive sign on the lip.
	var flat := Basis(Vector3.RIGHT, -PI * 0.5)
	_label(self, "DIVE!", 0.02, Color.WHITE, Transform3D(flat, Vector3(0, STAGE_H + 0.08, -34.5)), Color("a0103a"), 200)


## The band riser at the back of the stage (solid): Hop and Binn on it as
## their paper selves, drum kit and amps, and the backdrop behind.
func _band_riser() -> void:
	var top := STAGE_H + RISER_H
	_box(Vector3(RISER.get_center().x, STAGE_H + RISER_H * 0.5, RISER.get_center().y), Vector3(RISER.size.x, RISER_H, RISER.size.y), _toon(Color("2a1a10"), 2.0), "wall")
	_box(Vector3(RISER.get_center().x, top + 0.04, RISER.position.y + RISER.size.y - 0.15), Vector3(RISER.size.x, 0.08, 0.3), _glow(GOLD, 1.4))
	# The back speakers (solid) either side of the stage.
	for p: Vector2 in BACK_SPEAKERS:
		_speaker(Vector3(p.x, 0, p.y), Vector3(8, 7, 10), true)
	# Amps and a drum kit on the riser (paper-flat props).
	for s: float in [-1.0, 1.0]:
		_speaker(Vector3(s * 22.0, top, -58.0), Vector3(4, 3, 2), false)
	var kit := Node3D.new()
	kit.position = Vector3(0, top, -58.2)
	add_child(kit)
	var shell := _toon(Color("e0281e"), 2.0, 0.6)
	var skin := _toon(Color("f4ecd8"), 2.0)
	var bass := _cylinder(Vector3(0, 0, 0), 1.1, 1.4, shell, "", 20, kit)
	bass.rotation.x = PI * 0.5
	for p: Vector3 in [Vector3(-1.9, 0, 0.6), Vector3(1.9, 0, 0.6)]:
		_cylinder(p, 0.6, 1.1, shell, "", 16, kit)
		_cylinder(p + Vector3.UP * 1.1, 0.62, 0.06, skin, "", 16, kit)
	for p: Vector3 in [Vector3(-2.8, 0, -0.4), Vector3(2.8, 0, -0.4)]:
		_cylinder(p, 0.05, 2.2, _toon(Color("c9ced8"), 0.0), "", 6, kit)
		_cylinder(p + Vector3.UP * 2.2, 0.9, 0.04, _toon(GOLD, 0.0, 0.9), "", 16, kit)
	# Hop and Binn (their paper rigs), up front on the riser.
	for b: Array in [["res://characters/hop/rig/rig.json", -7.0], ["res://characters/binn/rig/rig.json", 7.0]]:
		if not FileAccess.file_exists(str(b[0])):
			continue
		var rig := RigBuilder.build(str(b[0]))
		if rig == null:
			continue
		rig.position = Vector3(float(b[1]), top, RISER.end.y - 1.2)
		rig.scale = Vector3.ONE * 3.4
		rig.energy = 1.0
		add_child(rig)
		_band.append(rig)
	# The backdrop: a huge paper banner behind it all.
	var back_z := -HALF.y - 1.2
	_box(Vector3(0, 8.0, back_z - 0.3), Vector3(STAGE_X * 2 + 30, 16.0, 0.6), _toon(Color("241a3a"), 0.0))
	_box(Vector3(0, 9.0, back_z + 0.05), Vector3(64, 11.0, 0.1), _toon(Color("fff2d0"), 0.0))
	_box(Vector3(0, 9.0, back_z + 0.1), Vector3(61, 8.6, 0.1), _toon(PINK, 0.0))
	_label(self, "HOP & BINN", 0.06, Color.WHITE, Transform3D(Basis(), Vector3(0, 11.6, back_z + 0.2)), Color("6a103a"), 160)
	_label(self, "LIVE!", 0.032, GOLD, Transform3D(Basis(), Vector3(0, 6.0, back_z + 0.2)), Color("6a103a"), 160)
	# Paper stars pinned round the banner.
	var star := _toon(GOLD, 2.0, 0.6)
	for p: Vector2 in [Vector2(-36, 13), Vector2(36, 13), Vector2(-38, 5), Vector2(38, 5), Vector2(-26, 15.5), Vector2(26, 15.5)]:
		Toon.add(self, _star_mesh(1.6), star, Transform3D(Basis(), Vector3(p.x, p.y, back_z + 0.2)))


## A speaker cabinet: black box, two cones, pink trim. Solid if asked.
func _speaker(base: Vector3, size: Vector3, solid: bool) -> Node3D:
	var root := Node3D.new()
	root.position = base
	add_child(root)
	_box(Vector3(0, size.y * 0.5, 0), size, _toon(Color("141418"), 2.0), "wall" if solid else "", root)
	var face := size.z * 0.5 + 0.02
	var cone := _toon(Color("2a2a34"), 0.0, 0.5)
	var rim := _toon(PINK, 0.0, 0.5)
	var count := maxi(1, floori(size.y / 3.0))
	for k in count:
		var y := size.y * (k + 0.5) / count
		var r := minf(size.x, size.y / count) * 0.36
		var c := _cylinder(Vector3(0, y, face), r, 0.08, cone, "", 20, root)
		c.rotation.x = PI * 0.5
		var ring := _cylinder(Vector3(0, y, face - 0.02), r + 0.15, 0.06, rim, "", 20, root)
		ring.rotation.x = PI * 0.5
	return root


static func _star_mesh(r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	for k in 10:
		var a0 := TAU * k / 10.0
		var a1 := TAU * (k + 1) / 10.0
		var r0 := r if k % 2 == 0 else r * 0.45
		var r1 := r * 0.45 if k % 2 == 0 else r
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a1) * r1, cos(a1) * r1, 0))
		st.add_vertex(Vector3(sin(a0) * r0, cos(a0) * r0, 0))
	return st.commit()


## The lighting truss over the stage: two towers at the back corners, beams
## across, and moving-head lights that sweep coloured beams over the pit.
func _truss() -> void:
	var metal := _toon(Color("c9ced8"), 2.0, 0.7)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * 52.0, 7.0, -59.0), Vector3(1.0, 14.0, 1.0), metal)
	for z: float in [-59.0, -46.0]:
		_box(Vector3(0, 14.0, z), Vector3(105.0, 0.8, 0.8), metal)
	for x: float in [-52.0, 52.0]:
		_box(Vector3(x, 14.0, -52.5), Vector3(0.8, 0.8, 13.0), metal)
	var cols := [PINK, CYAN, GOLD, Color("8a5aff"), PINK, CYAN]
	for k in 6:
		var head := Node3D.new()
		head.name = "Beam%d" % k
		head.position = Vector3(-40.0 + k * 16.0, 13.4, -46.0)
		add_child(head)
		_box(Vector3.ZERO, Vector3(1.0, 0.9, 1.0), _toon(Color("2a2a32"), 2.0), "", head)
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 3.2
		cm.height = 16.0
		cm.radial_segments = 16
		cm.cap_top = false
		cm.cap_bottom = false
		cone.mesh = cm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(cols[k], 0.13)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
		cone.material_override = m
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.position = Vector3(0, -8.0, 0)
		head.add_child(cone)
		_beams.append(head)


## The pit: the speaker stacks that thump on the beat (solid), each with a
## ring that pulses out across the floor.
func _pit() -> void:
	for p: Vector2 in THUMPERS:
		var sp := _speaker(Vector3(p.x, 0, p.y), Vector3(6, 5, 6), true)
		sp.rotation.y = 0.0
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.92
		tm.outer_radius = 1.0
		tm.rings = 48
		tm.ring_segments = 6
		ring.mesh = tm
		var m := _glow(PINK, 1.6)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = m
		ring.position = Vector3(p.x, 0.15, p.y)
		ring.scale = Vector3(1, 0.05, 1)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_thump_rings.append(ring)
		# A painted circle on the floor shows the thump's reach.
		var dash := _toon(Color("ff8ccc"), 0.0)
		for k in 24:
			var a := TAU * k / 24.0
			var d := _box(Vector3(p.x + cos(a) * THUMP_R, 0.03, p.y + sin(a) * THUMP_R), Vector3(1.0, 0.02, 0.35), dash)
			d.rotation.y = -a + PI * 0.5


## The mosh circle: the turning floor and the ring of moshers round it.
func _mosh_circle() -> void:
	_floor = Node3D.new()
	_floor.name = "TurningFloor"
	_floor.position = Vector3(CIRCLE.x, 0, CIRCLE.y)
	add_child(_floor)
	Toon.add(_floor, Toon.tube(FLOOR_R, FLOOR_R, 0.06, 48), _toon(Color("5c4880"), 0.0), Transform3D(Basis(), Vector3(0, 0.03, 0)))
	Toon.add(_floor, Toon.tube(RING_R + 1.2, RING_R + 1.2, 0.04, 48), _toon(Color("4a3a66"), 0.0), Transform3D(Basis(), Vector3(0, 0.02, 0)))
	var stripe := _toon(Color("7a64a8"), 0.0)
	for k in 8:
		var a := TAU * k / 8.0
		var mid := Vector3(cos(a), 0, sin(a)) * (FLOOR_R * 0.55 + 1.0)
		Toon.add(_floor, Toon.box(Vector3(FLOOR_R * 0.8, 0.02, 0.6)), stripe, Transform3D(Basis(Vector3.UP, -a), mid + Vector3.UP * 0.07))
	_box(Vector3(CIRCLE.x, 0.07, CIRCLE.y), Vector3(0.1, 0.01, 0.1), stripe)
	# The moshers: clumps of paper fans on a ring, turning the other way.
	_ring = Node3D.new()
	_ring.name = "Moshers"
	_ring.position = Vector3(CIRCLE.x, 0, CIRCLE.y)
	add_child(_ring)
	var spots: Array[Transform3D] = []
	for i in MOSHERS:
		var a := TAU * i / MOSHERS
		for j in 3:
			var aa := a + (j - 1) * 0.07
			var p := Vector3(cos(aa), 0, sin(aa)) * (RING_R + (j % 2) * 0.6)
			spots.append(Transform3D(Basis.looking_at(-p.normalized(), Vector3.UP).rotated(Vector3.UP, PI), p))
	var crowd := PaperCrowd.make(spots, [PINK, CYAN, GOLD, Color("ff7a1a"), Color("8a5aff"), Color("2fbf71")], _fan_tex, 2.0, 9)
	crowd.set_hop(0.7)
	_ring.add_child(crowd)
	_crowd.append(crowd)


## The beat floor: light-up tiles (a glow panel each) on both sides.
func _beat_floor() -> void:
	for g in 2:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = CYAN * 0.4
		_tile_mats.append(m)
	for t: Array in TILES:
		var p: Vector2 = t[0]
		_box(Vector3(p.x, 0.02, p.y), Vector3(TILE + 0.5, 0.03, TILE + 0.5), _toon(Color("fff2d0"), 0.0))
		var tile := _box(Vector3(p.x, 0.04, p.y), Vector3(TILE, 0.04, TILE), _tile_mats[int(t[1])])
		tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The crowd-surf lanes: a strip of raised paper hands, chevrons lighting in
## sequence along it.
func _lanes() -> void:
	for lane: Array in LANES:
		var a: Vector2 = lane[0]
		var b: Vector2 = lane[1]
		var d := (b - a)
		var basis := Basis(Vector3.UP, atan2(-d.x, -d.y))     # (-z points along the lane)
		var mid := (a + b) * 0.5
		var strip := Toon.add(self, Toon.box(Vector3(LANE_W, 0.04, d.length())), _toon(Color("ffb86a"), 0.0), Transform3D(basis, Vector3(mid.x, 0.03, mid.y)))
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var marks: Array[StandardMaterial3D] = []
		var n := int(d.length() / 3.0)
		for k in n:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color.WHITE
			marks.append(m)
			var at := a + d * (k + 0.5) / n
			for s: float in [-1.0, 1.0]:
				var arm := Toon.add(self, Toon.box(Vector3(1.6, 0.03, 0.4)), m, Transform3D(basis * Basis(Vector3.UP, s * 0.6), Vector3(at.x, 0.07, at.y) + basis * Vector3(s * 0.6, 0, 0)))
				arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lane_marks.append(marks)
		# Paper hands sticking up along both edges.
		var spots: Array[Transform3D] = []
		var k2 := 0.0
		while k2 < d.length():
			for s: float in [-1.0, 1.0]:
				var at := a + d.normalized() * k2
				spots.append(Transform3D(basis, Vector3(at.x, 0, at.y) + basis * Vector3(s * (LANE_W * 0.5 + 0.4), 0, 0)))
			k2 += 1.4
		var hands := PaperCrowd.make(spots, [Color("ffb86a"), Color("ff8ccc"), GOLD], _fan_tex, 0.9, 4)
		hands.set_hop(0.25)
		add_child(hands)
		_crowd.append(hands)


## The sound desk (front of house): a solid booth under a little canopy, the
## mixing desk glowing inside.
func _desk() -> void:
	var c := DESK.get_center()
	_box(Vector3(c.x, DESK_H * 0.5, c.y), Vector3(DESK.size.x, DESK_H, DESK.size.y), _toon(Color("2a2a2a"), 2.0), "wall")
	_box(Vector3(c.x, DESK_H + 0.04, c.y), Vector3(DESK.size.x + 0.3, 0.08, DESK.size.y + 0.3), _toon(GOLD, 0.0))
	_box(Vector3(c.x, DESK_H + 0.4, c.y - 1.5), Vector3(12.0, 0.6, 3.0), _toon(Color("3a3a48"), 2.0))
	var knob := _glow(CYAN, 1.5)
	for k in 10:
		_box(Vector3(c.x - 5.4 + k * 1.2, DESK_H + 0.75, c.y - 1.5), Vector3(0.3, 0.12, 2.2), knob if k % 3 else _glow(PINK, 1.5))
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_box(Vector3(c.x + s.x * (DESK.size.x * 0.5 - 0.4), DESK_H + 2.0, c.y + s.y * (DESK.size.y * 0.5 - 0.4)), Vector3(0.3, 4.0, 0.3), _toon(Color("c9ced8"), 0.0))
	_box(Vector3(c.x, DESK_H + 4.1, c.y), Vector3(DESK.size.x + 1.0, 0.3, DESK.size.y + 1.0), _toon(PURPLE, 2.0))
	_label(self, "SOUND", 0.012, GOLD, Transform3D(Basis(), Vector3(c.x, DESK_H * 0.5, DESK.end.y + 0.02)), DARK, 160)


## Crowd barriers along the east, west and south edges.
func _barriers() -> void:
	var metal := _toon(Color("c9ced8"), 2.0, 0.7)
	var panel := _toon(Color("2a2a32"), 2.0)
	for w: Array in [[Vector3(-HALF.x, 0, 0), Vector3(0.3, 0, HALF.y * 2)], [Vector3(HALF.x, 0, 0), Vector3(0.3, 0, HALF.y * 2)], [Vector3(0, 0, HALF.y), Vector3(HALF.x * 2, 0, 0.3)]]:
		var c: Vector3 = w[0]
		var s: Vector3 = w[1]
		var out := Vector3(signf(c.x), 0, signf(c.z)) * 0.2
		_box(c + out + Vector3.UP * 0.65, Vector3(maxf(s.x, 0.15), 1.1, maxf(s.z, 0.15)), panel)
		_box(c + out + Vector3.UP * 1.25, Vector3(maxf(s.x, 0.2), 0.14, maxf(s.z, 0.2)), metal)
	_box(Vector3(0, 0.25, HALF.y + 0.2), Vector3(HALF.x * 2, 0.5, 0.3), _glow(PINK, 1.2))


## The packed paper crowd round three sides, on risers so they show over the
## barriers, jumping on the beat.
func _crowds() -> void:
	var spots: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var riser := _toon(Color("2a2040"), 0.0)
	var rows := 7
	for r in rows:
		var y := 0.4 + r * 0.55
		# West and east.
		for side: float in [-1.0, 1.0]:
			var x := side * (HALF.x + 2.0 + r * 1.4)
			_box(Vector3(x + side * 0.7, y * 0.5, 2.0), Vector3(1.4, y, HALF.y * 2 - 4), riser)
			var face := Basis(Vector3.UP, -side * PI * 0.5)
			var z := -HALF.y + 18.0
			while z < HALF.y:
				if rng.randf() < 0.8:
					spots.append(Transform3D(face, Vector3(x + rng.randf_range(-0.3, 0.3), y, z)))
				z += 1.0
		# South.
		var zs := HALF.y + 2.0 + r * 1.4
		_box(Vector3(0, y * 0.5, zs + 0.7), Vector3(HALF.x * 2 + 4, y, 1.4), riser)
		var xs := -HALF.x
		while xs < HALF.x:
			if rng.randf() < 0.8:
				spots.append(Transform3D(Basis(Vector3.UP, PI), Vector3(xs + rng.randf_range(-0.3, 0.3), y, zs)))
			xs += 1.0
	var crowd := PaperCrowd.make(spots, [PINK, CYAN, GOLD, Color("ff7a1a"), Color("8a5aff"), Color("2fbf71"), Color("e8242e"), Color("fff2d0")], _fan_tex, 1.8, 3)
	add_child(crowd)
	_crowd.append(crowd)
	# A dark wall behind them all.
	for w: Array in [[Vector3(-HALF.x - 13.0, 6.0, 0), Vector3(1.0, 12.0, HALF.y * 2 + 30)], [Vector3(HALF.x + 13.0, 6.0, 0), Vector3(1.0, 12.0, HALF.y * 2 + 30)],
			[Vector3(0, 6.0, HALF.y + 13.0), Vector3(HALF.x * 2 + 30, 12.0, 1.0)]]:
		_box(w[0], w[1], _toon(Color("120c1e"), 0.0))


# --- Moving parts ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	var beat := _t * BPM / 60.0
	var n := floori(beat)
	var on_beat := n != _beat_n
	_beat_n = n
	var frac := beat - n
	for c: PaperCrowd in _crowd:
		c.set_beat(beat)
	for i in _band.size():
		_band[i].set_beat(beat)
		if on_beat and n % 2 == i % 2:
			_band[i].pose(["east", "west", "north", "south", "l", "r"][(floori(n * 0.5) + i * 3) % 6])
	if _floor:
		_floor.rotation.y += TURN_SPEED * delta
	if _ring:
		_ring.rotation.y += RING_SPEED * delta
	# The lights sweep, swapping direction every bar.
	for k in _beams.size():
		var sw := sin(beat * PI * 0.25 + k * 1.1)
		_beams[k].rotation = Vector3(0.55 + 0.25 * sin(beat * PI * 0.5 + k), 0, sw * 0.6)
	# The beat floor: one group lights on each beat, the other dims.
	var lit := n % 2
	for g in _tile_mats.size():
		var e := (1.0 - frac) * 1.6 + 0.6 if g == lit else 0.35
		_tile_mats[g].albedo_color = (CYAN if g == 0 else PINK) * e
	# The thump rings run out from the speakers.
	if on_beat:
		_thump_age = 0.0
	_thump_age += delta
	var ring_r := lerpf(3.5, THUMP_R, clampf(_thump_age / 0.3, 0.0, 1.0))
	for r: MeshInstance3D in _thump_rings:
		r.scale = Vector3(ring_r, 0.05, ring_r)
		(r.material_override as StandardMaterial3D).albedo_color = Color(PINK * 1.6, clampf(1.0 - _thump_age / 0.45, 0.0, 1.0))
	# The crowd-surf chevrons light in sequence.
	for marks: Array in _lane_marks:
		for k in marks.size():
			var on := fmod(beat * 2.0 - k * 0.5, float(marks.size()) * 0.5) < 0.5
			(marks[k] as StandardMaterial3D).albedo_color = Color(1.0, 0.95, 0.7) * (1.8 if on else 0.6)
	if _race == null:
		return
	for k: Kart in _karts():
		_cool[k] = maxf(float(_cool.get(k, 0.0)) - delta, 0.0)
		if k.rescue_time > 0.0:
			continue
		var lp := _local(k)
		var flat := Vector2(lp.x, lp.z)
		var low := lp.y < 1.0
		# Speaker thumps: pushed away on the beat.
		if on_beat and low:
			for p: Vector2 in THUMPERS:
				var off := flat - p
				if off.length() < THUMP_R and off.length() > 0.1:
					var away := off.normalized() * lerpf(14.0, 6.0, off.length() / THUMP_R)
					_shove(k, Vector3(away.x, 0, away.y))
		# The beat floor: a tile that lights under you pops you up.
		if on_beat and low and not k.airborne:
			for t: Array in TILES:
				if int(t[1]) == lit and absf(flat.x - (t[0] as Vector2).x) < TILE * 0.5 and absf(flat.y - (t[0] as Vector2).y) < TILE * 0.5:
					k.launch(POP, 0.4)
					Sfx.at(k, "item_beat_boost")
					break
		# The mosh circle: the floor carries you round...
		var off := flat - CIRCLE
		if off.length() < FLOOR_R and low:
			var tv := global_transform.basis * _spin_vel(off, TURN_SPEED)
			k.push = k.push.move_toward(tv + tv.normalized() * 16.0 * delta, 60.0 * delta)
		# ...and the moshers shove you off.
		if absf(off.length() - RING_R - 0.3) < 1.6 and low and float(_cool[k]) <= 0.0 and _near_mosher(off):
			_cool[k] = 0.5
			var out := off.normalized() * (1.0 if off.length() > RING_R else -1.0)
			var along := Vector2(off.y, -off.x).normalized() * signf(RING_SPEED) * 0.6
			var v := (out + along).normalized() * 11.0
			_shove(k, Vector3(v.x, 0, v.y))
			k.skid(0.35)
			Sfx.at(k, "bumper")
		# The crowd-surf lanes pass you along.
		if not k.airborne:
			for lane: Array in LANES:
				var a: Vector2 = lane[0]
				var d: Vector2 = (lane[1] as Vector2) - a
				var u := (flat - a).dot(d) / d.length_squared()
				if u >= 0.0 and u <= 1.0 and absf((flat - a).cross(d.normalized())) < LANE_W * 0.5:
					var tv := global_transform.basis * Vector3(d.normalized().x, 0, d.normalized().y) * 12.0
					k.push = k.push.move_toward(tv, 50.0 * delta)
					if k.boost_time < 0.15:
						k.give_boost(0.3)
	var hockey: Node = _race.get("hockey")
	if hockey:
		for pk: HockeyPuck in hockey.get("pucks"):
			if not pk.visible:
				continue
			var pl := to_local(pk.global_position)
			var off := Vector2(pl.x, pl.z) - CIRCLE
			if off.length() < FLOOR_R:
				pk.shove(pk.linear_velocity.lerp(global_transform.basis * _spin_vel(off, TURN_SPEED) + Vector3.UP * pk.linear_velocity.y, minf(delta * 2.0, 1.0)))
			if on_beat:
				for p: Vector2 in THUMPERS:
					var po := Vector2(pl.x, pl.z) - p
					if po.length() < THUMP_R and po.length() > 0.1:
						var away := po.normalized() * 10.0
						pk.shove(pk.linear_velocity + global_transform.basis * Vector3(away.x, 0, away.y))


## True if a mosher clump is near `off` (from the circle's middle, flat).
func _near_mosher(off: Vector2) -> bool:
	var a := atan2(off.y, off.x)
	for i in MOSHERS:
		# (the ring node turns by rotation.y: a point at angle t sits at t - rotation.y)
		var ma := TAU * i / MOSHERS - _ring.rotation.y
		if absf(angle_difference(a, ma)) * RING_R < 2.0:
			return true
	return false


## The turning floor's speed at `off` from its middle (track-local, flat).
func _spin_vel(off: Vector2, speed: float) -> Vector3:
	return Vector3(off.y, 0.0, -off.x) * speed
