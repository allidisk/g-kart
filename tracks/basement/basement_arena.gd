class_name BasementArena
extends Track
## Battle arena (every battle game): Share Simulator's basement hangout, with
## the karts shrunk to toy size. The coffee table in the middle (drive under
## it) on its rug, ringed by the six mismatched seats (two armchairs, two
## bouncy beanbags, two crates, one with a four-in-a-row game on it); the
## couch along the back wall (drive under that too); the vending machine
## (drive into its tray for an item); the retro TV and its cable across the
## floor; the water heater puffing steam; a pile of cardboard boxes to smash;
## a squeaky rubber duck; sticky soda spills; the stairs, chalkboard and
## dartboard. No rig, no beer, no smoking: it's the hangout, not the share.
## Kart Hockey's nets sit in the corners (only for hockey); everyone starts
## in front of the corners.
##
## Layout approved by the user (overhead map, 2026-12-07); the nets and the
## corner props moved to make room for them when every arena became
## playable in every game. Positions in metres: x across (west -, east +),
## z down the map (north -, south +). The room is 160 x 120, square cornered.

const HALF := Vector2(80, 60)
const WALL_H := 40.0
const WALL_T := 2.0
const INK := 3.0
const TABLE := Rect2(-20, -12, 40, 24)
const TABLE_UNDER := 5.0        # clearance under the tabletop
const COUCH := Rect2(-30, -60, 60, 11)
const COUCH_UNDER := 4.5
const ARMCHAIRS := [Rect2(-10, -40, 20, 12), Rect2(-10, 28, 20, 12)]
const BEANBAGS := [Vector2(-46, -20), Vector2(46, 20)]
const BEANBAG_R := 7.5
const CRATES := [Vector2(-46, 20), Vector2(46, -20)]
const CRATE := 10.0
const DUCK := Vector2(-24, -43)
const DUCK_R := 3.6
const BUMP_PUSH := 15.0
const VENDING := Rect2(72, -10, 8, 20)
const TRAY := Rect2(63, -7, 9, 14)
const VEND_COOL := 4.0
const TV := Rect2(-80, -12, 8, 24)
const CABLE := [Vector2(-72, 4), Vector2(-64, 7), Vector2(-56, 1), Vector2(-48, -2), Vector2(-40, 2)]
const HEATER := Vector2(38, -53)
const HEATER_R := 6.5
## The steam: blows south out of the heater over this patch, every so often.
const STEAM := Rect2(31, -46, 14, 14)
const STEAM_EVERY := 3.5
const STEAM_PUSH := 20.0
const BOXES := [Rect2(-38, 44, 8, 8), Rect2(-29, 45, 8, 8), Rect2(-34, 46.5, 7, 7)]
const BOX_BACK := 25.0           # seconds before a smashed box is back
const BOX_SMASH_SPEED := 15.0
const SPILLS := [[Vector2(-8, 50), Vector2(8, 4.5)], [Vector2(26, -38), Vector2(7, 4)]]
const STAIRS := Rect2(14, 44, 26, 16)
const ITEM_SPOTS := [Vector2(0, -20), Vector2(0, 20), Vector2(-28, 0), Vector2(28, 0), Vector2(-58, -10),
	Vector2(24, 36), Vector2(-36, -46), Vector2(58, -30), Vector2(-33, 57), Vector2(58, 12)]

var nets: Array[Transform3D] = []
## Kart Hockey's nets (built only for hockey; null otherwise).
var arena_nets: ArenaNets
var _race: Node
var _mats := {}
var _beanbags: Array[Node3D] = []
var _duck: Node3D
var _bump_cool := {}     # Kart -> seconds
var _vend_cool := {}     # Kart -> seconds
var _vend_light: OmniLight3D
var _steam_t := 1.5
var _steam: CPUParticles3D
var _boxes: Array = []   # [StaticBody3D, Rect2, seconds until back (0 = standing)]
var _rng := RandomNumberGenerator.new()
var _t := 0.0


func _init() -> void:
	road_width = 30.0
	line_margin = 6.0
	# (No road here: a loop round the rug so the race has a line to measure.)
	control_points = [[-55, 0, -32, 0], [55, 0, -32, 0], [55, 0, 32, 0], [-55, 0, 32, 0]]


func build() -> void:
	_rng.seed = 2026
	_sample()
	_place_nets()
	_environment()
	_room()
	_rug_and_table()
	_couch()
	_seats()
	_vending()
	_tv()
	_heater()
	_boxes_pile()
	_spills()
	_duck_bumper()
	_stairs_and_walls_decor()
	_lights()
	if str(get_meta("battle_rules", "hockey")) == "hockey":
		arena_nets = ArenaNets.make(self, nets)
		arena_nets.fill_corners()


func attach(race: Node) -> void:
	_race = race


func wall_outlines() -> Array[PackedVector2Array]:
	return [PackedVector2Array([Vector2(-HALF.x, -HALF.y), Vector2(HALF.x, -HALF.y), Vector2(HALF.x, HALF.y), Vector2(-HALF.x, HALF.y)])]


func item_spots() -> Array:
	var out: Array = []
	for s: Vector2 in ITEM_SPOTS:
		out.append(Vector3(s.x, 0.0, s.y))
	return out


func battle_spawn(team: int, idx: int, teams := 4) -> Transform3D:
	return ArenaNets.spawn(nets, team, idx, teams)


func puck_spots() -> Array:
	return [Vector2.ZERO, Vector2(-30, -14), Vector2(30, 14)]


func faceoff_spots() -> Array:
	return [Vector2.ZERO, Vector2(-30, -14), Vector2(30, 14), Vector2(-30, 14), Vector2(30, -14)]


func loot_spot() -> Vector3:
	return Vector3.ZERO


func loot_model() -> Node3D:
	return LootModel.tv_remote()


func loot_name() -> String:
	return "the remote"


func loot_title() -> String:
	return "Hog the Remote"


func _place_nets() -> void:
	nets = ArenaNets.corners(HALF)


# --- Helpers ---------------------------------------------------------------------------

func _toon(c: Color, outline := INK) -> Material:
	var key := "%s|%.1f" % [c.to_html(), outline]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline)
	return _mats[key]


## A box: centre, size; optional collision ("wall", "road", "offroad").
func _box(centre: Vector3, size: Vector3, mat: Material, surface := "", parent: Node3D = null) -> MeshInstance3D:
	var mi := Toon.add(parent if parent else self, Toon.box(size), mat, Transform3D(Basis(), centre))
	if surface != "":
		var b := BoxShape3D.new()
		b.size = size
		_solid(mi, b, surface)
	return mi


func _solid(mi: Node3D, shape: Shape3D, surface: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)
	return body


func _cylinder(base: Vector3, radius: float, height: float, mat: Material, surface := "", segs := 20) -> MeshInstance3D:
	var mi := Toon.add(self, Toon.tube(radius, radius, height, segs), mat, Transform3D(Basis(), base + Vector3.UP * height * 0.5))
	if surface != "":
		var c := CylinderShape3D.new()
		c.radius = radius
		c.height = height
		_solid(mi, c, surface)
	return mi


static func _v(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


# --- The room ---------------------------------------------------------------------------

func _environment() -> void:
	var p := get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color("1d1a17")
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.85, 0.78, 0.68)
			env.ambient_light_energy = 0.6
			env.glow_enabled = true
			env.glow_intensity = 0.3
			env.glow_hdr_threshold = 1.1
		elif n is DirectionalLight3D:
			# Daylight through the little windows up by the ceiling.
			var sun := n as DirectionalLight3D
			sun.light_color = Color(1.0, 0.93, 0.8)
			sun.light_energy = 0.45
			sun.rotation_degrees = Vector3(-62, 20, 0)


func _room() -> void:
	# Concrete floor (one big flat body: everywhere is drivable).
	_box(Vector3(0, -0.5, 0), Vector3(HALF.x * 2 + WALL_T * 2, 1.0, HALF.y * 2 + WALL_T * 2), _toon(Color("b9b2a5"), 0.0))
	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.set_meta("surface", "road")
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(cs)
	add_child(floor_body)
	# A few cracks in the concrete.
	var crack := _toon(Color("8f877a"), 0.0)
	for c: Array in [[Vector2(-66, 30), 0.4, 14.0], [Vector2(44, -46), -0.9, 10.0], [Vector2(60, 14), 1.2, 12.0], [Vector2(-10, -22), 0.2, 7.0]]:
		var mi := _box(_v(c[0], 0.015), Vector3(float(c[2]), 0.02, 0.35), crack)
		mi.rotation.y = float(c[1])
	# Walls: painted breeze block, square corners, and a dark skirting.
	var wall := _toon(Color("d6cdb8"))
	var skirt := _toon(Color("5a4a3a"))
	for w: Array in [[Vector3(0, WALL_H * 0.5, -HALF.y - WALL_T * 0.5), Vector3(HALF.x * 2 + WALL_T * 2, WALL_H, WALL_T)],
			[Vector3(0, WALL_H * 0.5, HALF.y + WALL_T * 0.5), Vector3(HALF.x * 2 + WALL_T * 2, WALL_H, WALL_T)],
			[Vector3(-HALF.x - WALL_T * 0.5, WALL_H * 0.5, 0), Vector3(WALL_T, WALL_H, HALF.y * 2)],
			[Vector3(HALF.x + WALL_T * 0.5, WALL_H * 0.5, 0), Vector3(WALL_T, WALL_H, HALF.y * 2)]]:
		var mi := _box(w[0], w[1], wall, "wall")
		(mi.get_child(0) as StaticBody3D).physics_material_override = ArenaNets._bouncy(0.4)
	for w: Array in [[Vector3(0, 0.8, -HALF.y + 0.15), Vector3(HALF.x * 2, 1.6, 0.3)], [Vector3(0, 0.8, HALF.y - 0.15), Vector3(HALF.x * 2, 1.6, 0.3)],
			[Vector3(-HALF.x + 0.15, 0.8, 0), Vector3(0.3, 1.6, HALF.y * 2)], [Vector3(HALF.x - 0.15, 0.8, 0), Vector3(0.3, 1.6, HALF.y * 2)]]:
		_box(w[0], w[1], skirt)
	# Block lines on the walls (the breeze blocks).
	var line := _toon(Color("b8ad96"), 0.0)
	for y in range(5, int(WALL_H), 5):
		_box(Vector3(0, y, -HALF.y + 0.05), Vector3(HALF.x * 2, 0.25, 0.1), line)
		_box(Vector3(0, y, HALF.y - 0.05), Vector3(HALF.x * 2, 0.25, 0.1), line)
		_box(Vector3(-HALF.x + 0.05, y, 0), Vector3(0.1, 0.25, HALF.y * 2), line)
		_box(Vector3(HALF.x - 0.05, y, 0), Vector3(0.1, 0.25, HALF.y * 2), line)
	# Ceiling with joists, and the little windows high on the north wall.
	_box(Vector3(0, WALL_H + 0.5, 0), Vector3(HALF.x * 2 + 4, 1.0, HALF.y * 2 + 4), _toon(Color("6b5a48"), 0.0))
	for x in range(-70, 71, 20):
		_box(Vector3(x, WALL_H - 1.2, 0), Vector3(2.0, 2.4, HALF.y * 2), _toon(Color("8a6a48")))
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = Color(0.75, 0.92, 1.0) * 1.3
	for x: float in [-40.0, 50.0]:
		_box(Vector3(x, WALL_H - 7, -HALF.y + 0.2), Vector3(12, 5, 0.3), glass)
		_box(Vector3(x, WALL_H - 7, -HALF.y + 0.3), Vector3(12.8, 5.8, 0.2), _toon(Color("f0f0ea")))


func _lights() -> void:
	# Two bare bulbs hanging from the joists, and the windows' daylight.
	for p: Vector3 in [Vector3(-30, WALL_H - 6, 0), Vector3(35, WALL_H - 6, 5)]:
		_cylinder(p + Vector3.UP * 1.0, 0.1, 5.0, _toon(Color("222222"), 0.0))
		var bulb := Toon.add(self, Toon.ball(1.1, 8, 12), _glow(Color(1.0, 0.9, 0.6), 1.6), Transform3D(Basis(), p))
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var l := OmniLight3D.new()
		l.position = p + Vector3.DOWN * 1.5
		l.light_color = Color(1.0, 0.86, 0.62)
		l.light_energy = 1.5
		l.omni_range = 75.0
		l.shadow_enabled = true
		add_child(l)


func _glow(c: Color, energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * energy
	return m


# --- The middle ------------------------------------------------------------------------

func _rug_and_table() -> void:
	_box(Vector3(0, 0.03, 0), Vector3(72, 0.06, 52), _toon(Color("b8584a"), 0.0))
	for r: Array in [[Vector3(0, 0.07, -22), Vector3(64, 0.02, 0.8)], [Vector3(0, 0.07, 22), Vector3(64, 0.02, 0.8)],
			[Vector3(-32, 0.07, 0), Vector3(0.8, 0.02, 44.8)], [Vector3(32, 0.07, 0), Vector3(0.8, 0.02, 44.8)]]:
		_box(r[0], r[1], _toon(Color("e8c27a"), 0.0))
	# The coffee table: tabletop up on four legs (drive under it).
	var wood := _toon(Color("8a5a33"))
	var dark := _toon(Color("4a2e18"))
	var c := TABLE.get_center()
	_box(Vector3(c.x, TABLE_UNDER + 0.7, c.y), Vector3(TABLE.size.x, 1.4, TABLE.size.y), wood, "wall")
	for corner: Vector2 in [TABLE.position + Vector2(1.5, 1.5), Vector2(TABLE.end.x - 1.5, TABLE.position.y + 1.5),
			Vector2(TABLE.position.x + 1.5, TABLE.end.y - 1.5), TABLE.end - Vector2(1.5, 1.5)]:
		_box(_v(corner, TABLE_UNDER * 0.5), Vector3(2.6, TABLE_UNDER, 2.6), dark, "wall")
	# On top: a big bowl of popcorn, a board game box and a few soda cans.
	var bowl := Vector3(-8, TABLE_UNDER + 1.4, -2)
	Toon.add(self, Toon.tube(3.4, 2.4, 2.2, 18), _toon(Color("3a7ac8")), Transform3D(Basis(), bowl + Vector3.UP * 1.1))
	for k in 14:
		var a := k * 2.4
		Toon.add(self, Toon.ball(0.7, 6, 8), _toon(Color("fff4d0"), 1.5), Transform3D(Basis(), bowl + Vector3(cos(a) * 2.0 * fmod(k * 0.37, 1.0), 2.4 + fmod(k * 0.61, 0.8), sin(a) * 2.0 * fmod(k * 0.53, 1.0))))
	_box(Vector3(8, TABLE_UNDER + 1.9, 3), Vector3(10, 1.0, 7), _toon(Color("e0b030")))
	_box(Vector3(8, TABLE_UNDER + 2.45, 3), Vector3(8, 0.1, 5), _toon(Color("e0281e"), 0.0))
	for p: Vector2 in [Vector2(14, -7), Vector2(16, -4), Vector2(-15, 7)]:
		_cylinder(_v(p, TABLE_UNDER + 1.4), 0.75, 2.4, _toon(Color("2fb36a")))


func _couch() -> void:
	var fabric := _toon(Color("5f7a4a"))
	var dark := _toon(Color("3f5530"))
	var c := COUCH.get_center()
	# Seat up on its legs (the tunnel underneath), back against the wall, arms.
	_box(Vector3(c.x, COUCH_UNDER + 3.0, c.y + 0.5), Vector3(COUCH.size.x, 6.0, COUCH.size.y - 1.0), fabric, "wall")
	_box(Vector3(c.x, COUCH_UNDER + 10.0, COUCH.position.y + 2.0), Vector3(COUCH.size.x, 14.0, 4.0), fabric, "wall")
	for s: float in [-1.0, 1.0]:
		_box(Vector3(c.x + s * (COUCH.size.x * 0.5 - 2.0), COUCH_UNDER + 7.5, c.y), Vector3(4.0, 7.0, COUCH.size.y), dark, "wall")
	# Cushions.
	for k in 3:
		_box(Vector3(c.x + (k - 1) * 17.4, COUCH_UNDER + 6.6, c.y + 1.0), Vector3(16.6, 1.4, COUCH.size.y - 3.0), _toon(Color("7a9a5e")))
	for x: float in [COUCH.position.x + 1.0, c.x, COUCH.end.x - 1.0]:
		for z: float in [COUCH.position.y + 1.0, COUCH.end.y - 1.5]:
			_box(Vector3(x, COUCH_UNDER * 0.5, z), Vector3(1.6, COUCH_UNDER, 1.6), _toon(Color("2f2418")), "wall")
	# Lost things under there: a sock and a game controller.
	_box(Vector3(-14, 0.3, -55), Vector3(4, 0.6, 1.8), _toon(Color("f4f1e8"), 2.0))
	_box(Vector3(12, 0.5, -54), Vector3(3.2, 1.0, 2.0), _toon(Color("33333a"), 2.0))


func _seats() -> void:
	# Two armchairs (purple north, blue south), backs away from the table.
	var cols := [[Color("7a4f8f"), Color("5a3570")], [Color("4f6f9a"), Color("34507a")]]
	for i in ARMCHAIRS.size():
		var r: Rect2 = ARMCHAIRS[i]
		var c := r.get_center()
		var back := -1.0 if i == 0 else 1.0   # (which side the back is on, in z)
		var main := _toon(cols[i][0])
		var dark := _toon(cols[i][1])
		_box(_v(c, 3.5), Vector3(r.size.x, 7.0, r.size.y), main, "wall")
		_box(_v(c + Vector2(0, back * (r.size.y * 0.5 - 1.6)), 10.0), Vector3(r.size.x, 6.0, 3.2), main, "wall")
		for s: float in [-1.0, 1.0]:
			_box(_v(c + Vector2(s * (r.size.x * 0.5 - 1.6), 0), 8.5), Vector3(3.2, 3.0, r.size.y), dark, "wall")
		_box(_v(c + Vector2(0, -back * 1.5), 7.5), Vector3(r.size.x - 6.4, 1.0, r.size.y - 5.0), _toon(cols[i][0].lightened(0.15)))
	# Two beanbags: squashy, they bounce you off.
	var bag_cols := [Color("e8a43a"), Color("3ac2a4")]
	for i in BEANBAGS.size():
		var body := StaticBody3D.new()
		body.name = "Beanbag"
		body.set_meta("surface", "wall")
		body.physics_material_override = ArenaNets._bouncy(1.0)
		body.position = _v(BEANBAGS[i])
		add_child(body)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = BEANBAG_R
		cyl.height = 5.0
		cs.shape = cyl
		cs.position.y = 2.5
		body.add_child(cs)
		var look := Node3D.new()
		look.name = "Look"
		body.add_child(look)
		var bag := Toon.add(look, Toon.ball(BEANBAG_R + 0.4, 12, 20), _toon(bag_cols[i]), Transform3D(Basis(), Vector3(0, 1.2, 0)))
		bag.scale = Vector3(1.0, 0.62, 1.0)
		var dent := Toon.add(look, Toon.ball(BEANBAG_R * 0.55, 8, 14), _toon(bag_cols[i].darkened(0.15), 0.0), Transform3D(Basis(), Vector3(-0.8, 4.8, 0.6)))
		dent.scale = Vector3(1.0, 0.3, 1.0)
		_beanbags.append(body)
	# Two crates (the north-east one has the four-in-a-row game on it).
	for i in CRATES.size():
		var p: Vector2 = CRATES[i]
		var wood := _toon(Color("c79a5a"))
		_box(_v(p, CRATE * 0.5), Vector3(CRATE, CRATE, CRATE), wood, "wall")
		for s: float in [-1.0, 1.0]:
			_box(_v(p, CRATE * 0.5 + s * 2.6), Vector3(CRATE + 0.2, 0.9, CRATE + 0.2), _toon(Color("a07840")))
	var g: Vector2 = CRATES[1]
	var frame := _toon(Color("2f5fc8"))
	_box(_v(g, CRATE + 4.2), Vector3(8.4, 8.0, 1.0), frame)
	for s: float in [-1.0, 1.0]:
		_box(_v(g + Vector2(s * 4.4, 0), CRATE + 3.6), Vector3(0.6, 7.2, 3.0), frame)
	var discs := [[0, 0, 0], [1, 0, 1], [2, 0, 0], [1, 1, 0], [2, 1, 1], [2, 2, 0], [3, 0, 1]]
	for d: Array in discs:
		var dp := Vector3(g.x - 3.0 + int(d[0]) * 1.5, CRATE + 0.9 + int(d[1]) * 1.4, g.y - 0.6)
		var disc := Toon.add(self, Toon.tube(0.6, 0.6, 0.3, 14), _toon(Color("ffd23a") if int(d[2]) == 0 else Color("e0281e"), 1.0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), dp))
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Round the walls ---------------------------------------------------------------------

func _vending() -> void:
	var c := VENDING.get_center()
	var red := _toon(Color("d23a4a"))
	_box(_v(c, 19.0), Vector3(VENDING.size.x, 38.0, VENDING.size.y), red, "wall")
	# The glowing front: rows of snacks behind the glass, the coin slot and the tray.
	var glass := _glow(Color(0.8, 0.95, 1.0), 1.1)
	_box(Vector3(VENDING.position.x - 0.1, 23.0, c.y - 2.0), Vector3(0.3, 24.0, 13.0), glass)
	var snack_cols := [Color("ff8c12"), Color("2fb36a"), Color("3356e0"), Color("ffd23a"), Color("a64ae0")]
	for row in 5:
		_box(Vector3(VENDING.position.x - 0.15, 13.0 + row * 4.6, c.y - 2.0), Vector3(0.2, 0.3, 13.0), _toon(Color("9aa0a8"), 0.0))
		for col in 4:
			_box(Vector3(VENDING.position.x - 0.35, 14.6 + row * 4.6, c.y - 7.0 + col * 3.3), Vector3(0.4, 2.6, 2.2), _toon(snack_cols[(row + col) % snack_cols.size()], 1.0))
	_box(Vector3(VENDING.position.x - 0.2, 26.0, c.y + 7.0), Vector3(0.4, 6.0, 3.0), _toon(Color("2b2b33")))
	_box(Vector3(VENDING.position.x - 0.3, 5.0, c.y), Vector3(0.6, 5.0, 14.0), _toon(Color("2b2b33")))
	# The tray out front: a lit mat on the floor (drive onto it for an item).
	_box(Vector3(TRAY.get_center().x, 0.05, TRAY.get_center().y), Vector3(TRAY.size.x, 0.08, TRAY.size.y), _glow(Color(1.0, 0.88, 0.45), 1.0))
	_vend_light = OmniLight3D.new()
	_vend_light.position = Vector3(VENDING.position.x - 4.0, 20.0, c.y)
	_vend_light.light_color = Color(0.8, 0.95, 1.0)
	_vend_light.light_energy = 1.4
	_vend_light.omni_range = 34.0
	add_child(_vend_light)


func _tv() -> void:
	var c := TV.get_center()
	var wood := _toon(Color("5a4636"))
	_box(_v(c, 4.0), Vector3(TV.size.x, 8.0, TV.size.y), wood, "wall")
	# The retro set on top: a fat cabinet, the screen facing into the room, rabbit ears.
	_box(_v(c + Vector2(0, 0), 15.0), Vector3(7.0, 14.0, 16.0), _toon(Color("3a3028")), "wall")
	_box(Vector3(TV.end.x + 0.05, 15.5, c.y - 1.5), Vector3(0.3, 10.0, 11.0), _glow(Color(0.45, 0.8, 0.95), 1.2))
	for s: float in [-1.0, 1.0]:
		var ant := _cylinder(Vector3(c.x, 22.0, c.y), 0.18, 8.0, _toon(Color("888888"), 0.0), "", 6)
		ant.rotation.x = s * 0.5
	var glow := OmniLight3D.new()
	glow.position = Vector3(TV.end.x + 6.0, 15.0, c.y)
	glow.light_color = Color(0.5, 0.8, 1.0)
	glow.light_energy = 1.2
	glow.omni_range = 40.0
	add_child(glow)
	# The cable across the floor: a low bump to drive over.
	var black := _toon(Color("222222"), 1.5)
	for i in CABLE.size() - 1:
		var a: Vector2 = CABLE[i]
		var b: Vector2 = CABLE[i + 1]
		var mid := (a + b) * 0.5
		var seg_len := a.distance_to(b)
		var ang := -(b - a).angle()
		var xf := Transform3D(Basis(Vector3.UP, ang), _v(mid, 0.0))
		var mi := Toon.add(self, _bump_mesh(seg_len + 0.6, 1.8, 0.45), black, xf)
		var shape := ConvexPolygonShape3D.new()
		shape.points = _bump_hull(seg_len + 0.6, 1.8, 0.45)
		_solid(mi, shape, "road")


## A low rounded bump (along x, `w` across, `h` high), for the cable.
func _bump_mesh(l: float, w: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 8
	for i in n:
		var z0 := -w * 0.5 + w * i / n
		var z1 := -w * 0.5 + w * (i + 1) / n
		var y0 := h * sin(PI * i / n)
		var y1 := h * sin(PI * (i + 1) / n)
		for p: Vector3 in [Vector3(-l * 0.5, y0, z0), Vector3(l * 0.5, y1, z1), Vector3(l * 0.5, y0, z0),
				Vector3(-l * 0.5, y0, z0), Vector3(-l * 0.5, y1, z1), Vector3(l * 0.5, y1, z1)]:
			st.add_vertex(p)
	st.generate_normals()
	return st.commit()


func _bump_hull(l: float, w: float, h: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for x: float in [-l * 0.5, l * 0.5]:
		out.append_array([Vector3(x, 0, -w * 0.5), Vector3(x, h, 0), Vector3(x, 0, w * 0.5), Vector3(x, h * 0.7, -w * 0.3), Vector3(x, h * 0.7, w * 0.3)])
	return out


func _heater() -> void:
	var metal := _toon(Color("c9cfd4"))
	_cylinder(_v(HEATER), HEATER_R, 30.0, metal, "wall", 24)
	_cylinder(_v(HEATER, 30.0), HEATER_R * 0.7, 2.0, _toon(Color("9aa2a8")), "", 24)
	_cylinder(_v(HEATER, 32.0), 1.0, WALL_H - 32.0, _toon(Color("8a8f94")), "", 10)
	# The pressure valve and its pipe, pointing south (where the steam goes).
	var pipe := _cylinder(Vector3(HEATER.x, 3.0, HEATER.y + HEATER_R), 0.9, 3.0, _toon(Color("b87333")), "", 10)
	pipe.rotation.x = PI * 0.5
	pipe.position.z += 1.2
	_box(Vector3(HEATER.x, 12.0, HEATER.y + HEATER_R + 0.1), Vector3(4.0, 2.4, 0.3), _toon(Color("ffd23a"), 1.0))
	_steam = CPUParticles3D.new()
	_steam.emitting = false
	_steam.one_shot = true
	_steam.explosiveness = 0.6
	_steam.amount = 60
	_steam.lifetime = 1.4
	_steam.direction = Vector3(0, 0.25, 1)
	_steam.spread = 18.0
	_steam.initial_velocity_min = 9.0
	_steam.initial_velocity_max = 14.0
	_steam.damping_min = 4.0
	_steam.damping_max = 6.0
	_steam.gravity = Vector3(0, 1.5, 0)
	_steam.scale_amount_min = 2.0
	_steam.scale_amount_max = 4.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.85))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	_steam.color_ramp = grad
	var q := SphereMesh.new()
	q.radius = 0.5
	q.height = 1.0
	var sm := StandardMaterial3D.new()
	sm.vertex_color_use_as_albedo = true
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = sm
	_steam.mesh = q
	_steam.position = Vector3(HEATER.x, 3.0, HEATER.y + HEATER_R + 3.0)
	add_child(_steam)


func _boxes_pile() -> void:
	var card := _toon(Color("c9a061"))
	var tape := _toon(Color("e8d8a8"), 0.0)
	for r: Rect2 in BOXES:
		var h := r.size.x
		var mi := _box(_v(r.get_center(), h * 0.5), Vector3(r.size.x, h, r.size.y), card, "wall")
		_box(Vector3(0, h * 0.5 + 0.02, 0), Vector3(r.size.x + 0.05, 0.05, 1.2), tape, "", mi)
		var body := mi.get_child(0) as StaticBody3D
		_boxes.append([mi, body, r, 0.0])


func _spills() -> void:
	for s: Array in SPILLS:
		var c: Vector2 = s[0]
		var r: Vector2 = s[1]
		var pts := PackedVector3Array()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 20
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var w0 := 1.0 + 0.12 * sin(a0 * 3.0)
			var w1 := 1.0 + 0.12 * sin(a1 * 3.0)
			st.add_vertex(Vector3(0, 0.08, 0))
			st.add_vertex(Vector3(cos(a1) * r.x * w1, 0.08, sin(a1) * r.y * w1))
			st.add_vertex(Vector3(cos(a0) * r.x * w0, 0.08, sin(a0) * r.y * w0))
			pts.append(Vector3(cos(a0) * r.x * w0, 0.08, sin(a0) * r.y * w0))
			pts.append(Vector3(cos(a0) * r.x * w0, 0.0, sin(a0) * r.y * w0))
		st.generate_normals()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.48, 0.25, 0.16, 0.8)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.1
		m.metallic_specular = 0.8
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := Toon.add(self, st.commit(), m, Transform3D(Basis(), _v(c)))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shape := ConvexPolygonShape3D.new()
		shape.points = pts
		_solid(mi, shape, "offroad")
	# The empty can that spilled each one.
	_cylinder(Vector3(-1, 0, 47), 0.75, 2.4, _toon(Color("e0281e"))).rotation.z = PI * 0.5
	_cylinder(Vector3(31, 0, -40), 0.75, 2.4, _toon(Color("2fb36a"))).rotation.x = PI * 0.5


func _duck_bumper() -> void:
	var body := StaticBody3D.new()
	body.name = "Duck"
	body.set_meta("surface", "wall")
	body.physics_material_override = ArenaNets._bouncy(1.0)
	body.position = _v(DUCK)
	add_child(body)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = DUCK_R
	cyl.height = 5.0
	cs.shape = cyl
	cs.position.y = 2.5
	body.add_child(cs)
	var look := Node3D.new()
	look.name = "Look"
	look.rotation.y = 0.6
	body.add_child(look)
	var yellow := _toon(Color("ffd23a"))
	var b := Toon.add(look, Toon.ball(DUCK_R, 12, 18), yellow, Transform3D(Basis(), Vector3(0, 2.6, 0)))
	b.scale = Vector3(1.25, 0.8, 1.0)
	Toon.add(look, Toon.ball(DUCK_R * 0.6, 10, 16), yellow, Transform3D(Basis(), Vector3(DUCK_R * 0.6, 5.6, 0)))
	var beak := Toon.add(look, Toon.ball(DUCK_R * 0.3, 8, 10), _toon(Color("ff8c12")), Transform3D(Basis(), Vector3(DUCK_R * 1.15, 5.3, 0)))
	beak.scale = Vector3(1.4, 0.5, 1.0)
	for s: float in [-1.0, 1.0]:
		Toon.add(look, Toon.ball(0.32, 6, 8), _toon(Color("1a1a1a"), 0.0), Transform3D(Basis(), Vector3(DUCK_R * 0.95, 6.1, s * 0.9)))
	_duck = body


func _stairs_and_walls_decor() -> void:
	# The stairs down into the basement, against the south wall (solid).
	var wood := _toon(Color("6b4a2c"))
	var tread := _toon(Color("8a6238"))
	var steps := 8
	for i in steps:
		var x0 := STAIRS.position.x + STAIRS.size.x * i / steps
		var h := 5.0 * (i + 1)
		_box(Vector3(x0 + STAIRS.size.x / steps * 0.5, h * 0.5, STAIRS.get_center().y), Vector3(STAIRS.size.x / steps, h, STAIRS.size.y), wood, "wall")
		_box(Vector3(x0 + STAIRS.size.x / steps * 0.5, h + 0.15, STAIRS.get_center().y), Vector3(STAIRS.size.x / steps + 0.2, 0.3, STAIRS.size.y + 0.2), tread)
	# The chalkboard and the dartboard on the south wall.
	_box(Vector3(-54, 16, HALF.y - 0.4), Vector3(18, 11, 0.4), _toon(Color("2f4a3a")))
	_box(Vector3(-54, 16, HALF.y - 0.3), Vector3(19.4, 12.4, 0.3), _toon(Color("8a6238")))
	var chalk := _toon(Color("e8e8e0"), 0.0)
	for l: Array in [[Vector3(-58, 18, HALF.y - 0.65), 6.0, 0.2], [Vector3(-51, 14, HALF.y - 0.65), 7.0, -0.3], [Vector3(-55, 13, HALF.y - 0.65), 3.0, 0.9]]:
		var mi := _box(l[0], Vector3(float(l[1]), 0.35, 0.05), chalk)
		mi.rotation.z = float(l[2])
	var board := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 18, HALF.y - 0.5))
	for ring: Array in [[3.2, Color("1a1a1a")], [2.5, Color("e8e0d0")], [1.6, Color("2f8a4a")], [0.8, Color("e0281e")], [0.3, Color("1a1a1a")]]:
		Toon.add(self, Toon.tube(float(ring[0]), float(ring[0]), 0.3 + (3.2 - float(ring[0])) * 0.05, 24), _toon(ring[1], 1.0), board)
	# A water stain and a calendar on the north wall.
	_box(Vector3(-62, 24, -HALF.y + 0.3), Vector3(7, 10, 0.2), _toon(Color("f0ece0")))
	_box(Vector3(-62, 27, -HALF.y + 0.42), Vector3(6, 3, 0.05), _toon(Color("3a7ac8"), 0.0))


# --- Things going on -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	for b in _beanbags:
		var look := b.get_node("Look") as Node3D
		look.scale = look.scale.move_toward(Vector3.ONE, delta * 3.0)
	if _duck:
		var dl := _duck.get_node("Look") as Node3D
		dl.scale = dl.scale.move_toward(Vector3.ONE, delta * 3.0)
	_vend_light.light_energy = 1.3 + 0.15 * sin(_t * 9.0)
	if _race == null:
		return
	var karts: Array = _race.get("karts")
	# Steam: every few seconds the heater vents, shoving karts in its way.
	_steam_t -= delta
	var venting := false
	if _steam_t <= 0.0:
		_steam_t = STEAM_EVERY
		_steam.restart()
		_steam.emitting = true
		venting = true
		Sfx.at(_steam, "boost")
	for k: Kart in karts:
		_bump_cool[k] = maxf(float(_bump_cool.get(k, 0.0)) - delta, 0.0)
		_vend_cool[k] = maxf(float(_vend_cool.get(k, 0.0)) - delta, 0.0)
		if k.rescue_time > 0.0:
			continue
		var lp := to_local(k.global_position)
		var flat := Vector2(lp.x, lp.z)
		# Beanbags and the duck throw you off.
		for b in _beanbags:
			_bounce(k, flat, b, BEANBAG_R)
		if _duck:
			_bounce(k, flat, _duck, DUCK_R)
		# The vending machine's tray: an item, if your hands are free.
		if TRAY.has_point(flat) and k.item == "" and k.item_roll <= 0.0 and _vend_cool[k] <= 0.0:
			_vend_cool[k] = VEND_COOL
			k.item = ItemInfo.roll(6, 12, _rng)
			k.item_roll = ItemSystem.ROULETTE
			Sfx.at(k, "item_box", 3.0 if k == _race.get("player") else 0.0)
		if venting and STEAM.has_point(flat):
			k.push += global_transform.basis * Vector3(0, 0, 1) * STEAM_PUSH * k.knock
			if k.driver:
				k.driver.express("shocked", 1.0)
		# Ram a box hard enough and it goes over.
		for bx: Array in _boxes:
			if float(bx[3]) <= 0.0 and absf(k.speed) > BOX_SMASH_SPEED and (bx[2] as Rect2).grow(1.6).has_point(flat):
				_smash(bx)
	# Smashed boxes come back once nobody's in the way.
	for bx: Array in _boxes:
		if float(bx[3]) > 0.0:
			bx[3] = float(bx[3]) - delta
			if float(bx[3]) <= 0.0:
				var clear := true
				for k: Kart in karts:
					var lp := to_local(k.global_position)
					if (bx[2] as Rect2).grow(2.0).has_point(Vector2(lp.x, lp.z)):
						clear = false
				if clear:
					_restore(bx)
				else:
					bx[3] = 1.0
	var hockey: Node = _race.get("hockey")
	if hockey:
		for pk: HockeyPuck in hockey.get("pucks"):
			if venting and pk.visible:
				var pl := to_local(pk.global_position)
				if STEAM.has_point(Vector2(pl.x, pl.z)):
					pk.shove(pk.linear_velocity + global_transform.basis * Vector3(0, 0, 1) * STEAM_PUSH)


func _bounce(k: Kart, flat: Vector2, b: Node3D, r: float) -> void:
	var away := flat - Vector2(b.position.x, b.position.z)
	if away.length() < r + 1.6 and float(_bump_cool[k]) <= 0.0:
		_bump_cool[k] = 0.4
		k.push += global_transform.basis * Vector3(away.x, 0, away.y).normalized() * BUMP_PUSH * k.knock
		(b.get_node("Look") as Node3D).scale = Vector3(1.15, 0.8, 1.15)
		Sfx.at(b, "bumper")


func _smash(bx: Array) -> void:
	var mi := bx[0] as MeshInstance3D
	var body := bx[1] as StaticBody3D
	bx[3] = BOX_BACK
	mi.visible = false
	body.collision_layer = 0
	_puff(mi.global_position)
	Sfx.at(mi, "hit")


func _restore(bx: Array) -> void:
	var mi := bx[0] as MeshInstance3D
	var body := bx[1] as StaticBody3D
	mi.visible = true
	body.collision_layer = 1
	_puff(mi.global_position)


func _puff(p: Vector3) -> void:
	var fx := CPUParticles3D.new()
	fx.one_shot = true
	fx.explosiveness = 0.95
	fx.amount = 30
	fx.lifetime = 0.9
	fx.spread = 180.0
	fx.initial_velocity_min = 4.0
	fx.initial_velocity_max = 9.0
	fx.gravity = Vector3(0, -14, 0)
	fx.scale_amount_min = 0.6
	fx.scale_amount_max = 1.4
	var q := BoxMesh.new()
	q.size = Vector3(1.2, 0.2, 1.2)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("c9a061")
	q.material = m
	fx.mesh = q
	add_child(fx)
	fx.global_position = p
	fx.emitting = true
	get_tree().create_timer(1.5).timeout.connect(fx.queue_free)


# --- Items -----------------------------------------------------------------------------

## A thrown item reaching a box smashes it; passing a puck knocks it along.
func item_touch(p: Vector3) -> bool:
	var lp := to_local(p)
	for bx: Array in _boxes:
		if float(bx[3]) <= 0.0 and (bx[2] as Rect2).grow(1.0).has_point(Vector2(lp.x, lp.z)) and lp.y < (bx[2] as Rect2).size.x + 1.0:
			_smash(bx)
			return true
	if _race and _race.get("hockey"):
		_race.get("hockey").call("knock", p, 2.4, 22.0)
	return false


func item_blast(p: Vector3, radius: float) -> void:
	var lp := to_local(p)
	for bx: Array in _boxes:
		if float(bx[3]) <= 0.0 and (bx[2] as Rect2).get_center().distance_to(Vector2(lp.x, lp.z)) < radius + 4.0:
			_smash(bx)
	if _race and _race.get("hockey"):
		_race.get("hockey").call("knock", p, radius, 34.0)
