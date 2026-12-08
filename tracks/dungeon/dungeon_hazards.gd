class_name DungeonHazards
extends Node3D
## What's in Bingit Quest's rooms (positions: track-local metres, from the
## approved maps). Nothing on the road is solid except where the map put a
## wall: skaters, goalies, pucks, embers and vault doors are bumps and
## spin-outs, so CPUs (who can't dodge) are slowed, never stuck.
##   Hunters:   skaters patrolling straight lines across the road (bump).
##   Turrets:   puck cannons by the walls, firing across the road on a beat
##              (a red light first; a puck spins you out).
##   Goalies:   skaters sliding across a net you drive through (bump).
##   Bumpers:   pinball bumpers (solid, throw you off).
##   Builder:   wall pieces (solid, off the road), an archway, a teleporter.
##   Treasure:  the chest on its plinth (solid, mid-room).
##   Shop:      the counter, the Shopkeep, skate oil, boost pads.
##   Springs:   pools that boost you.
##   Incinerator: the fire pit (solid rim) and ember bursts on the road.
##   Vault:     half-width doors sliding to and fro across the road (bump).
##   Maze:      wall pieces (solid).

const ART := "res://tracks/dungeon/art/"
const CROWD := "res://tracks/rink/crowd/"

## [floor, from, to, sprite, speed m/s, phase 0..1]
const HUNTERS := [
	[0, Vector2(-64, -106), Vector2(-64, -58), "bingit_redskater", 7.0, 0.0],
	[0, Vector2(-44, -54), Vector2(-44, -106), "bingit_greenskater", 6.0, 0.35],
	[0, Vector2(-24, -106), Vector2(-24, -58), "bingit_pinkskater", 7.0, 0.7],
	[1, Vector2(-122, -106), Vector2(-122, -58), "bingit_WillionSkater", 6.5, 0.2],
	[1, Vector2(-106, -58), Vector2(-106, -106), "bingit_redskater", 7.0, 0.55],
	[1, Vector2(-162, -66), Vector2(-116, -66), "bingit_whiteskater", 6.0, 0.8],
]
## [floor, where, firing direction (z), period s, phase s]
const TURRETS := [
	[0, Vector2(24, -106), 1.0, 3.0, 0.0], [0, Vector2(44, -106), 1.0, 3.0, 1.0], [0, Vector2(64, -106), 1.0, 3.0, 2.0],
	[0, Vector2(34, -54), -1.0, 3.0, 0.5], [0, Vector2(54, -54), -1.0, 3.0, 1.5], [0, Vector2(74, -54), -1.0, 3.0, 2.5],
	[2, Vector2(18, 54), 1.0, 3.4, 0.0], [2, Vector2(32, 54), 1.0, 3.4, 0.85], [2, Vector2(46, 54), 1.0, 3.4, 1.7], [2, Vector2(60, 54), 1.0, 3.4, 2.55],
	[2, Vector2(26, 106), -1.0, 3.4, 0.42], [2, Vector2(40, 106), -1.0, 3.4, 1.27], [2, Vector2(54, 106), -1.0, 3.4, 2.12], [2, Vector2(68, 106), -1.0, 3.4, 2.97],
]
## [floor, net centre, along x (else z), sprite]
const GOALIES := [
	[0, Vector2(-44, 62), true, "bingit_goldenguy"],
	[0, Vector2(-64, 80), false, "bingit_retroguy"],
	[1, Vector2(60, 72), false, "bingit_steve"],
	[1, Vector2(44, 88), false, "bingit_specialguy"],
	[1, Vector2(28, 72), false, "bingit_robobingit"],
	[2, Vector2(-24, -80), false, "bingit_goldenguy"],
	[2, Vector2(-44, -62), true, "bingit_greenskater"],
]
## [floor, centre, radius]
const BUMPERS := [
	[0, Vector2(132, 0), 6.8], [0, Vector2(120, 0), 3.6], [0, Vector2(106, -22), 3.6], [0, Vector2(158, -22), 3.6],
	[0, Vector2(106, 22), 3.6], [0, Vector2(158, 22), 3.6],
	[2, Vector2(110, 60), 4.0], [2, Vector2(154, 60), 4.0], [2, Vector2(110, 100), 4.0], [2, Vector2(154, 100), 4.0],
	[2, Vector2(144, 80), 4.0],
]
## Wall pieces: builder rooms and the maze. [floor, rect]
const WALLS := [
	[0, Rect2(52, -30, 6, 28)], [0, Rect2(28, 2, 6, 28)],
	[2, Rect2(98, -14, 22, 6)], [2, Rect2(150, 10, 16, 6)],
	[1, Rect2(-28, -82, 84, 6)], [1, Rect2(58, -74, 6, 40)], [1, Rect2(-52, -8, 88, 6)], [1, Rect2(-22, -48, 6, 36)],
	[1, Rect2(24, -74, 6, 34)], [1, Rect2(20, 20, 6, 10)], [1, Rect2(-28, 20, 6, 10)],
]
## Archways the road goes under: [floor, centre, along x, how many, spacing, half span]
const ARCHES := [[0, Vector2(27, -12), true, 2, 6.0, 10.0], [2, Vector2(132, 2), true, 1, 0.0, 12.0]]
## [floor, pad, exit, exit heading]
const TELEPORTERS := [
	[0, Vector2(68, -18), Vector2(26, 0), PI * 0.5],
	[2, Vector2(110, 22), Vector2(134, -18), 0.0],
]
const TELE_R := 3.2
## [floor, chest]
const CHESTS := [[0, Vector2(-44, 0)], [2, Vector2(132, -80)]]
const CHEST_R := 3.4
## [floor, counter, shopkeep]
const SHOPS := [[0, Rect2(108, -109.5, 48, 4.5), Vector2(132, -109.2)], [2, Rect2(20, -109.5, 48, 4.5), Vector2(44, -109.2)]]
## Boost pads: [floor, map point (m)]
const PADS := [[0, Vector2(147, -71)], [2, Vector2(33, -81)], [2, Vector2(59, -81)], [2, Vector2(-131, -21)]]
## [floor, centre, radius]
const SPRINGS := [[1, Vector2(128, 4), 14.0], [2, Vector2(-48, 4), 12.0]]
const PIT := Vector2(-128, 0)
const PIT_R := 11.0
## Ember spots on the incinerator's road: [map point (m), lane, phase s]
const EMBERS := [[Vector2(-132, 24), -4.0, 0.0], [Vector2(-152, 8), 4.0, 0.8], [Vector2(-152, -8), -4.0, 1.6], [Vector2(-132, -24), 4.0, 2.4]]
const EMBER_R := 2.6
const EMBER_CYCLE := 3.2
## Vault doors: [floor, rail centre, along x, travel (± m), period s]
const DOORS := [[1, Vector2(132, 62), true, 4.0, 4.0], [1, Vector2(114, 80), false, 4.0, 4.6]]
const DOOR_W := 8.0
const DOOR_T := 2.4

var race: Node
var track: DungeonTrack
var _t := 0.0
var _hunters: Array[Dictionary] = []
var _turrets: Array[Dictionary] = []
var _pucks: Array[Dictionary] = []
var _goalies: Array[Dictionary] = []
var _bumpers: Array[Dictionary] = []
var _embers: Array[Dictionary] = []
var _doors: Array[Dictionary] = []
var _teles: Array[Node3D] = []
var _cool := {}          # [Kart, what] -> seconds before it can happen again
var _puck_mesh: Mesh
var _puck_mat: Material
var _mats := {}


func build(t: DungeonTrack) -> void:
	track = t
	var sc := t.scenery
	for h: Array in HUNTERS:
		_hunter(h)
	for tu: Array in TURRETS:
		_turret(tu)
	for g: Array in GOALIES:
		_goalie(g)
	for b: Array in BUMPERS:
		_bumper(b)
		sc.add_solid_circle(int(b[0]), b[1], float(b[2]))
	for w: Array in WALLS:
		_wall(w)
		sc.add_solid_rect(int(w[0]), w[1])
	for a: Array in ARCHES:
		_arch(a)
	for tp: Array in TELEPORTERS:
		_teleporter(tp)
	for c: Array in CHESTS:
		_chest(c)
		sc.add_solid_circle(int(c[0]), c[1], CHEST_R)
	for s: Array in SHOPS:
		_shop(s)
		sc.add_solid_rect(int(s[0]), s[1])
	for p: Array in PADS:
		t.add_boost_pad(t.off_near(p[1], int(p[0])), 0.0)
	for s: Array in SPRINGS:
		_spring(s)
	_incinerator()
	sc.add_solid_circle(1, PIT, PIT_R)
	for e: Array in EMBERS:
		_ember(e)
	for d: Array in DOORS:
		_door(d)
	_puck_mesh = Toon.tube(0.55, 0.55, 0.32, 16)
	_puck_mat = _mat(Color("15151a"), 2.0)


# --- Building ---------------------------------------------------------------------------------

static func _y(f: int) -> float:
	return DungeonTrack.floor_y(f)


func _v3(f: int, p: Vector2, up := 0.0) -> Vector3:
	return Vector3(p.x, _y(f) + up, p.y)


func _hunter(h: Array) -> void:
	var spr := _sprite(load(CROWD + str(h[3]) + ".png"), _v3(int(h[0]), h[1]), 3.4)
	var a: Vector2 = h[1]
	var b: Vector2 = h[2]
	_hunters.append({"f": int(h[0]), "a": a, "b": b, "spr": spr, "period": a.distance_to(b) * 2.0 / float(h[4]),
		"phase": float(h[5]), "pos": a})
	# Their beat: a faint blue line on the ice.
	var line := Toon.box(Vector3(a.distance_to(b), 0.02, 0.35))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.38, 0.9, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mid := (a + b) * 0.5
	var mi := Toon.add(self, line, m, Transform3D(Basis(Vector3.UP, -(b - a).angle()), _v3(int(h[0]), mid, 0.03)))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _turret(tu: Array) -> void:
	var f := int(tu[0])
	var p: Vector2 = tu[1]
	var dir := float(tu[2])
	var root := Node3D.new()
	root.position = _v3(f, p)
	add_child(root)
	var steel := _mat(Color("5a5a66"), 2.5)
	Toon.add(root, Toon.box(Vector3(3.2, 1.4, 3.2)), steel, Transform3D(Basis(), Vector3(0, 0.7, 0)))
	var barrel := Toon.add(root, Toon.tube(0.75, 0.75, 2.4, 16), _mat(Color("2b2b30"), 2.0),
		Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.0, dir * 1.6)))
	barrel.name = "Barrel"
	var lamp_m := StandardMaterial3D.new()
	lamp_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_m.albedo_color = Color(0.35, 0.05, 0.05)
	var lamp := Toon.add(root, Toon.ball(0.4), lamp_m, Transform3D(Basis(), Vector3(0, 1.85, 0)))
	# The gunner (the Turret Guy) stands behind it.
	_sprite(load(CROWD + "bingit_turretguy.png"), _v3(f, p - Vector2(0, dir * 2.4)), 3.0)
	_turrets.append({"f": f, "p": p, "dir": dir, "period": float(tu[3]), "phase": float(tu[4]),
		"lamp": lamp_m, "root": root, "last": -1})


func _goalie(g: Array) -> void:
	var f := int(g[0])
	var c: Vector2 = g[1]
	var along_x: bool = g[2]
	var across := Vector2(1, 0) if along_x else Vector2(0, 1)
	var red := _mat(Color("e0281e"), 2.5)
	var half := 11.0
	for s: float in [-1.0, 1.0]:
		var pp := c + across * half * s
		var post := Toon.add(self, Toon.tube(0.35, 0.35, 4.6, 12), red, Transform3D(Basis(), _v3(f, pp, 2.3)))
		_body_cyl(post, 0.35, 4.6)
		track.scenery.add_solid_circle(f, pp, 0.4)
	var bar := Vector3(half * 2.0 + 0.7 if along_x else 0.7, 0.7, 0.7 if along_x else half * 2.0 + 0.7)
	Toon.add(self, Toon.box(bar), red, Transform3D(Basis(), _v3(f, c, 4.6)))
	# Netting hanging from the bar (a see-through white panel up top).
	var net := StandardMaterial3D.new()
	net.albedo_color = Color(1, 1, 1, 0.35)
	net.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net.cull_mode = BaseMaterial3D.CULL_DISABLED
	net.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var panel := Vector3(half * 2.0 if along_x else 0.05, 1.4, 0.05 if along_x else half * 2.0)
	var pm := Toon.add(self, Toon.box(panel), net, Transform3D(Basis(), _v3(f, c, 3.6)))
	pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The crease in front, painted on.
	var spr := _sprite(load(CROWD + str(g[3]) + ".png"), _v3(f, c), 3.2)
	_goalies.append({"f": f, "c": c, "across": across, "spr": spr, "pos": c, "speed": 1.1 + 0.15 * _goalies.size()})


func _bumper(b: Array) -> void:
	var f := int(b[0])
	var r := float(b[2])
	var root := Node3D.new()
	root.position = _v3(f, b[1])
	add_child(root)
	var look := Node3D.new()
	look.name = "Look"
	root.add_child(look)
	Toon.add(look, Toon.tube(r, r, 1.6, 32), _mat(Color("ff8c12"), 3.0), Transform3D(Basis(), Vector3(0, 0.8, 0)))
	Toon.add(look, Toon.tube(r * 0.55, r * 0.55, 0.3, 32), _mat(Color("ffd23a"), 2.0), Transform3D(Basis(), Vector3(0, 1.75, 0)))
	Toon.add(look, Toon.tube(r + 0.25, r + 0.25, 0.35, 32), _mat(Color("f4f2ec"), 2.0), Transform3D(Basis(), Vector3(0, 0.18, 0)))
	_body_cyl(root, r, 1.6, 0.8)
	_bumpers.append({"f": f, "c": b[1], "r": r, "look": look})


func _wall(w: Array) -> void:
	var f := int(w[0])
	var r: Rect2 = w[1]
	var c := r.get_center()
	var size := Vector3(r.size.x, 2.2, r.size.y)
	var mi := Toon.add(self, Toon.box(size), _mat(Color("f4f2ec"), 2.5), Transform3D(Basis(), _v3(f, c, 1.1)))
	_body_box(mi, size)
	Toon.add(self, Toon.box(size + Vector3(0.04, -1.9, 0.04)), _mat(Color("f2c94c"), 0.0), Transform3D(Basis(), _v3(f, c, 0.15)))
	Toon.add(self, Toon.box(Vector3(size.x + 0.1, 0.18, size.z + 0.1)), _mat(Color("3356e0"), 0.0), Transform3D(Basis(), _v3(f, c, 2.15)))


## An archway (Bingit Quest's builder tunnel): stone arches either side of the
## road with a beam over, every few metres; posts well out of the road.
func _arch(a: Array) -> void:
	var f := int(a[0])
	var c: Vector2 = a[1]
	var along := Vector2(1, 0) if a[2] else Vector2(0, 1)
	var across := Vector2(along.y, along.x)
	var count := int(a[3])
	var spacing := float(a[4])
	var span := float(a[5])
	var stone := _mat(Color("6b8a99"), 2.5)
	for k in count:
		var at := c + along * (k - (count - 1) * 0.5) * spacing
		for s: float in [-1.0, 1.0]:
			var pp := at + across * span * s
			var post := Toon.add(self, Toon.box(Vector3(1.6, 7.0, 1.6)), stone, Transform3D(Basis(), _v3(f, pp, 3.5)))
			_body_box(post, Vector3(1.6, 7.0, 1.6))
			track.scenery.add_solid_circle(f, pp, 1.2)
		var beam := Vector3(1.6 if a[2] else span * 2.0 + 1.6, 1.4, span * 2.0 + 1.6 if a[2] else 1.6)
		Toon.add(self, Toon.box(beam), stone, Transform3D(Basis(), _v3(f, at, 7.7)))


func _teleporter(tp: Array) -> void:
	var f := int(tp[0])
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.75, 0.4, 1.0) * 1.5
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var core := StandardMaterial3D.new()
	core.albedo_color = Color(0.8, 0.55, 1.0, 0.5)
	core.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for which in 2:
		var p: Vector2 = tp[1] if which == 0 else tp[2]
		var pad := Node3D.new()
		pad.name = "Teleporter"
		pad.position = _v3(f, p)
		add_child(pad)
		var ring := TorusMesh.new()
		ring.inner_radius = TELE_R - 0.45
		ring.outer_radius = TELE_R
		ring.rings = 48
		var rmi := MeshInstance3D.new()
		rmi.mesh = ring
		rmi.material_override = glow
		rmi.position.y = 0.1
		rmi.scale = Vector3(1, 0.35, 1)
		pad.add_child(rmi)
		var disc := CylinderMesh.new()
		disc.top_radius = TELE_R - 0.4
		disc.bottom_radius = TELE_R - 0.4
		disc.height = 0.02
		var dmi := MeshInstance3D.new()
		dmi.mesh = disc
		dmi.material_override = core
		dmi.position.y = 0.06
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad.add_child(dmi)
		var sparks := CPUParticles3D.new()
		sparks.amount = 30
		sparks.lifetime = 1.2
		sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		sparks.emission_ring_axis = Vector3.UP
		sparks.emission_ring_radius = TELE_R - 0.3
		sparks.emission_ring_inner_radius = TELE_R - 0.6
		sparks.emission_ring_height = 0.1
		sparks.direction = Vector3.UP
		sparks.spread = 5.0
		sparks.gravity = Vector3.ZERO
		sparks.initial_velocity_min = 2.0
		sparks.initial_velocity_max = 3.5
		var dot := SphereMesh.new()
		dot.radius = 0.09
		dot.height = 0.18
		dot.material = glow
		sparks.mesh = dot
		pad.add_child(sparks)
		_teles.append(pad)


func _chest(c: Array) -> void:
	var f := int(c[0])
	var p: Vector2 = c[1]
	var plinth := Toon.add(self, Toon.tube(CHEST_R, CHEST_R + 0.4, 1.2, 8), _mat(Color("8a8296"), 2.5), Transform3D(Basis(), _v3(f, p, 0.6)))
	_body_cyl(plinth, CHEST_R, 1.2)
	var spr := _sprite(load(ART + "chestclosed.png"), _v3(f, p, 1.1), 5.0)
	spr.name = "Chest"
	# Coins round it.
	var coin: Texture2D = load(ART + "coin.png")
	for i in 8:
		var a := TAU * i / 8.0
		_sprite(coin, _v3(f, p + Vector2.from_angle(a) * (CHEST_R - 1.0), 1.2), 0.9)


func _shop(s: Array) -> void:
	var f := int(s[0])
	var r: Rect2 = s[1]
	var c := r.get_center()
	var size := Vector3(r.size.x, 1.3, r.size.y)
	var counter := Toon.add(self, Toon.box(size), _mat(Color("7a5a2e"), 2.5), Transform3D(Basis(), _v3(f, c, 0.65)))
	_body_box(counter, size)
	Toon.add(self, Toon.box(Vector3(size.x + 0.3, 0.2, size.z + 0.3)), _mat(Color("a57d3e"), 2.0), Transform3D(Basis(), _v3(f, c, 1.4)))
	_sprite(load(ART + "shopkeep.png"), _v3(f, s[2] as Vector2, 0.0), 5.4)
	var oil: Texture2D = load(ART + "skateoil.png")
	for i in 7:
		var x := r.position.x + 3.0 + i * (r.size.x - 6.0) / 6.0
		if absf(x - (s[2] as Vector2).x) < 4.0:
			continue
		_sprite(oil, Vector3(x, _y(f) + 1.5, c.y), 1.3)


func _spring(s: Array) -> void:
	var f := int(s[0])
	var r := float(s[2])
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.78, 0.86, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var water := CylinderMesh.new()
	water.top_radius = r
	water.bottom_radius = r
	water.height = 0.04
	water.radial_segments = 48
	var mi := MeshInstance3D.new()
	mi.mesh = water
	mi.material_override = m
	mi.position = _v3(f, s[1], 0.06)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var rim := TorusMesh.new()
	rim.inner_radius = r - 0.2
	rim.outer_radius = r + 0.5
	rim.rings = 48
	var rmi := MeshInstance3D.new()
	rmi.mesh = rim
	rmi.material_override = _mat(Color("266b7d"), 0.0)
	rmi.scale = Vector3(1, 0.12, 1)
	rmi.position = _v3(f, s[1], 0.04)
	add_child(rmi)


func _incinerator() -> void:
	var f := 1
	var rim := Toon.add(self, Toon.tube(PIT_R, PIT_R + 0.6, 1.4, 40), _mat(Color("3f384c"), 2.5), Transform3D(Basis(), _v3(f, PIT, 0.7)))
	_body_cyl(rim, PIT_R, 1.4)
	var fire := StandardMaterial3D.new()
	fire.albedo_color = Color(1.0, 0.45, 0.1) * 1.8
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Toon.add(self, Toon.tube(PIT_R - 1.0, PIT_R - 1.0, 0.05, 40), fire, Transform3D(Basis(), _v3(f, PIT, 1.43)))
	var iron := _mat(Color("2b2b30"), 1.5)
	for k in range(-4, 5):
		var w := sqrt(maxf((PIT_R - 1.0) * (PIT_R - 1.0) - pow(k * 2.2, 2), 0.0)) * 2.0
		Toon.add(self, Toon.box(Vector3(w, 0.2, 0.35)), iron, Transform3D(Basis(), _v3(f, PIT + Vector2(0, k * 2.2), 1.5)))
	var flames := CPUParticles3D.new()
	flames.amount = 60
	flames.lifetime = 1.0
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius = PIT_R - 2.0
	flames.direction = Vector3.UP
	flames.spread = 10.0
	flames.gravity = Vector3(0, 3, 0)
	flames.initial_velocity_min = 1.5
	flames.initial_velocity_max = 3.5
	flames.scale_amount_min = 0.6
	flames.scale_amount_max = 1.4
	var q := SphereMesh.new()
	q.radius = 0.4
	q.height = 0.8
	q.material = fire
	flames.mesh = q
	flames.position = _v3(f, PIT, 1.6)
	flames.scale = Vector3(1, 0.35, 1)
	add_child(flames)


func _ember(e: Array) -> void:
	var off := track.off_near(e[0], 1)
	var p := track.point_at(off, float(e[1]))
	var root := Node3D.new()
	root.position = p
	add_child(root)
	var warn := StandardMaterial3D.new()
	warn.albedo_color = Color(1.0, 0.35, 0.05, 0.0)
	warn.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	warn.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ring := TorusMesh.new()
	ring.inner_radius = EMBER_R - 0.45
	ring.outer_radius = EMBER_R
	ring.rings = 32
	var rmi := MeshInstance3D.new()
	rmi.mesh = ring
	rmi.material_override = warn
	rmi.scale = Vector3(1, 0.2, 1)
	rmi.position.y = 0.06
	root.add_child(rmi)
	# A grate in the floor it bursts out of.
	var iron := _mat(Color("2b2b30"), 1.0)
	for k in range(-2, 3):
		Toon.add(root, Toon.box(Vector3(EMBER_R * 1.5, 0.04, 0.22)), iron, Transform3D(Basis(), Vector3(0, 0.03, k * 0.7)))
	var flame := ShaderMaterial.new()
	flame.shader = DungeonScenery._flame_shader()
	var col := Toon.add(root, Toon.tube(EMBER_R * 0.35, EMBER_R * 0.9, 1.0, 12), flame, Transform3D(Basis(), Vector3(0, 0.5, 0)))
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	col.visible = false
	_embers.append({"p": p, "phase": float(e[2]), "warn": warn, "col": col})


func _door(d: Array) -> void:
	var f := int(d[0])
	var c: Vector2 = d[1]
	var along_x: bool = d[2]
	var travel := float(d[3])
	var steel := _mat(Color("8f8f9a"), 2.5)
	# The rail it runs in, right across.
	var rail := Vector3(DOOR_W + travel * 2.0 + 8.0 if along_x else 0.6, 0.06, 0.6 if along_x else DOOR_W + travel * 2.0 + 8.0)
	Toon.add(self, Toon.box(rail), _mat(Color("4a4a55"), 0.0), Transform3D(Basis(), _v3(f, c, 0.03)))
	var root := Node3D.new()
	root.position = _v3(f, c)
	add_child(root)
	var size := Vector3(DOOR_W if along_x else DOOR_T, 3.6, DOOR_T if along_x else DOOR_W)
	Toon.add(root, Toon.box(size), steel, Transform3D(Basis(), Vector3(0, 1.8, 0)))
	# The vault wheel on each face.
	for s: float in [-1.0, 1.0]:
		var face := Vector3(0, 1.9, s * (DOOR_T * 0.5 + 0.1)) if along_x else Vector3(s * (DOOR_T * 0.5 + 0.1), 1.9, 0)
		var basis := Basis(Vector3.RIGHT, PI * 0.5) if along_x else Basis(Vector3.BACK, PI * 0.5)
		Toon.add(root, Toon.tube(1.1, 1.1, 0.2, 20), _mat(Color("ffd23a"), 2.0), Transform3D(basis, face))
	_doors.append({"f": f, "c": c, "along_x": along_x, "travel": travel, "period": float(d[4]), "root": root})


# --- Live -----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	_move_hunters()
	_move_goalies()
	_tick_turrets(delta)
	_tick_embers()
	_move_doors()
	for b in _bumpers:
		var look: Node3D = b.look
		look.scale = look.scale.move_toward(Vector3.ONE, delta * 3.0)
	for p in _teles:
		p.get_child(0).rotation.y = _t * 1.5
	for key: Array in _cool.keys():
		_cool[key] -= delta
		if _cool[key] <= 0.0:
			_cool.erase(key)
	if race == null:
		return
	for k: Kart in race.get("karts"):
		if k.remote or k.process_mode == Node.PROCESS_MODE_DISABLED or k.rescue_time > 0.0:
			continue
		var lp := to_local(k.global_position)
		var f := DungeonTrack.floor_of_y(lp.y)
		if absf(lp.y - _y(f)) > 2.5:
			continue   # (falling between floors)
		var flat := Vector2(lp.x, lp.z)
		_hit_hunters(k, f, flat)
		_hit_goalies(k, f, flat)
		_hit_bumpers(k, f, flat)
		_hit_doors(k, f, flat)
		_hit_embers(k, f, lp)
		_springs(k, f, flat)
		_teleport(k, f, flat)


func _ready_for(k: Kart, what: String, seconds: float) -> bool:
	var key := [k, what]
	if _cool.has(key):
		return false
	_cool[key] = seconds
	return true


## Knock `k` away along `dir` (track-local, flat), slowing it.
func _bump(k: Kart, dir: Vector2, strength: float, slow: float) -> void:
	var d := global_transform.basis * Vector3(dir.x, 0, dir.y).normalized()
	k.push += d * strength * k.knock
	k.speed *= slow
	k.skid(0.35)
	Sfx.at(k, "kart_hit", 0.0, 1.0, true)


func _ping(a: Vector2, b: Vector2, u: float) -> Vector2:
	var w := fposmod(u, 1.0)
	return a.lerp(b, 1.0 - absf(1.0 - w * 2.0))


func _move_hunters() -> void:
	for h in _hunters:
		var prev: Vector2 = h.pos
		h.pos = _ping(h.a, h.b, _t / float(h.period) + float(h.phase))
		var spr: Sprite3D = h.spr
		spr.position = _v3(int(h.f), h.pos, 1.8)
		spr.flip_h = (h.pos as Vector2).x < prev.x or (h.pos as Vector2).y < prev.y


func _move_goalies() -> void:
	for g in _goalies:
		g.pos = (g.c as Vector2) + (g.across as Vector2) * sin(_t * float(g.speed)) * 8.0
		(g.spr as Sprite3D).position = _v3(int(g.f), g.pos, 1.7)


func _hit_hunters(k: Kart, f: int, flat: Vector2) -> void:
	for h in _hunters:
		if int(h.f) == f and flat.distance_to(h.pos) < 2.4 and _ready_for(k, "hunter", 1.2):
			_bump(k, flat - (h.pos as Vector2), 12.0, 0.55)
			return


func _hit_goalies(k: Kart, f: int, flat: Vector2) -> void:
	for g in _goalies:
		if int(g.f) == f and flat.distance_to(g.pos) < 2.3 and _ready_for(k, "goalie", 1.2):
			_bump(k, flat - (g.pos as Vector2), 11.0, 0.5)
			return


func _hit_bumpers(k: Kart, f: int, flat: Vector2) -> void:
	for b in _bumpers:
		var away := flat - (b.c as Vector2)
		if int(b.f) == f and away.length() < float(b.r) + 1.7 and _ready_for(k, "bumper", 0.4):
			var d := global_transform.basis * Vector3(away.x, 0, away.y).normalized()
			k.push += d * 16.0 * k.knock
			(b.look as Node3D).scale = Vector3(1.15, 0.8, 1.15)
			Sfx.at(k, "bumper")
			return


func _tick_turrets(_delta: float) -> void:
	for tu in _turrets:
		var u := fposmod(_t + float(tu.phase), float(tu.period))
		var lamp: StandardMaterial3D = tu.lamp
		var warning := u > float(tu.period) - 0.7
		lamp.albedo_color = Color(1.0, 0.12, 0.1) * 1.8 if warning and fmod(u * 8.0, 1.0) < 0.6 else Color(0.35, 0.05, 0.05)
		var shot := int((_t + float(tu.phase)) / float(tu.period))
		if shot != int(tu.last):
			if int(tu.last) >= 0:
				_fire(tu)
			tu.last = shot
	for i in range(_pucks.size() - 1, -1, -1):
		var pk: Dictionary = _pucks[i]
		var node: MeshInstance3D = pk.node
		node.position.z += float(pk.dir) * 26.0 * get_physics_process_delta_time()
		node.rotation.y += 0.4
		pk.life -= get_physics_process_delta_time()
		var gone: bool = pk.life <= 0.0
		if not gone and race:
			var at := Vector2(node.position.x, node.position.z)
			for k: Kart in race.get("karts"):
				if k.remote or k.airborne:
					continue
				var lp := to_local(k.global_position)
				if absf(lp.y - node.position.y) < 2.0 and Vector2(lp.x, lp.z).distance_to(at) < 1.7:
					race.get("items").hit(k, 0.9)
					gone = true
					break
		if gone:
			node.queue_free()
			_pucks.remove_at(i)


func _fire(tu: Dictionary) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _puck_mesh
	node.material_override = _puck_mat
	var p: Vector2 = tu.p
	node.position = _v3(int(tu.f), p + Vector2(0, float(tu.dir) * 3.2), 0.45)
	add_child(node)
	# Wall to wall: about 48 m.
	_pucks.append({"node": node, "dir": float(tu.dir), "life": 46.0 / 26.0})
	Sfx.at(tu.root as Node3D, "puck_hit", -6.0)


func _tick_embers() -> void:
	for e in _embers:
		var u := fposmod(_t + float(e.phase), EMBER_CYCLE)
		var warn: StandardMaterial3D = e.warn
		var col: MeshInstance3D = e.col
		# 0..1.4 quiet, 1.4..2.4 glowing, 2.4..3.2 burst.
		var glow := clampf((u - 1.4) / 1.0, 0.0, 1.0) if u < 2.4 else 1.0
		warn.albedo_color.a = glow * (0.6 + 0.4 * sin(_t * 18.0)) if u < 2.4 else 0.9
		var burst := u >= 2.4
		if burst != col.visible:
			col.visible = burst
			if burst:
				Sfx.at(col, "item_shockwave", -12.0, 1.6)
		if burst:
			var s := clampf((u - 2.4) / 0.15, 0.0, 1.0) * clampf((EMBER_CYCLE - u) / 0.15, 0.0, 1.0)
			col.scale = Vector3(1, maxf(s * 6.0, 0.01), 1)
			col.position.y = col.scale.y * 0.5


func _hit_embers(k: Kart, f: int, lp: Vector3) -> void:
	if f != 1:
		return
	for e in _embers:
		if not (e.col as MeshInstance3D).visible:
			continue
		var p: Vector3 = e.p
		if Vector2(lp.x - p.x, lp.z - p.z).length() < EMBER_R + 0.8 and _ready_for(k, "ember", 1.5):
			race.get("items").hit(k, 0.8)
			return


func _move_doors() -> void:
	for d in _doors:
		var s := sin(_t * TAU / float(d.period)) * float(d.travel)
		var off := Vector2(s, 0) if d.along_x else Vector2(0, s)
		(d.root as Node3D).position = _v3(int(d.f), (d.c as Vector2) + off)
		d.pos = (d.c as Vector2) + off


func _hit_doors(k: Kart, f: int, flat: Vector2) -> void:
	for d in _doors:
		if int(d.f) != f or not d.has("pos"):
			continue
		var c: Vector2 = d.pos
		var half := Vector2(DOOR_W * 0.5, DOOR_T * 0.5) if d.along_x else Vector2(DOOR_T * 0.5, DOOR_W * 0.5)
		var rel := flat - c
		if absf(rel.x) < half.x + 1.3 and absf(rel.y) < half.y + 1.3 and _ready_for(k, "door", 0.8):
			# Back the way it came (off the door's face).
			var n := Vector2(0, signf(rel.y)) if d.along_x else Vector2(signf(rel.x), 0)
			if n == Vector2.ZERO:
				n = Vector2(0, 1)
			_bump(k, n, 13.0, 0.4)
			Sfx.at(d.root as Node3D, "wall")
			return


func _springs(k: Kart, f: int, flat: Vector2) -> void:
	for s: Array in SPRINGS:
		if int(s[0]) == f and flat.distance_to(s[1]) < float(s[2]) and _ready_for(k, "spring", 3.0):
			k.give_boost(0.8)
			_splash(_v3(f, flat, 0.2))
			return


func _splash(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 22
	p.lifetime = 0.7
	p.direction = Vector3.UP
	p.spread = 45.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -16, 0)
	var q := SphereMesh.new()
	q.radius = 0.2
	q.height = 0.4
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.6, 0.9, 1.0)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = m
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


func _teleport(k: Kart, f: int, flat: Vector2) -> void:
	for tp: Array in TELEPORTERS:
		if int(tp[0]) != f or flat.distance_to(tp[1]) > TELE_R - 0.4:
			continue
		if not _ready_for(k, "tele", 1.5):
			return
		var ex: Vector2 = tp[2]
		var h := float(tp[3])
		k.global_position = to_global(_v3(f, ex, 0.3))
		k.heading = h + global_rotation.y
		k.rotation = Vector3(0, k.heading, 0)
		k.velocity = Vector3(-sin(k.heading), 0, -cos(k.heading)) * absf(k.speed)
		# Its progress jumps ahead with it (the race only looks nearby).
		var info: Dictionary = race.get("info")
		if info.has(k):
			info[k].offset = track.off_near(ex, f)
		Sfx.at(k, "teleport", 0.0, 1.0, true)
		return


# --- Helpers ----------------------------------------------------------------------------------

func _mat(c: Color, outline := 3.0) -> Material:
	var key := "%s|%.1f" % [c.to_html(), outline]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline, 0.0)
	return _mats[key]


func _sprite(tex: Texture2D, at: Vector3, h: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = h / float(tex.get_height())
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.double_sided = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.position = at + Vector3.UP * (h * 0.5)
	add_child(s)
	return s


func _body_box(n: Node3D, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", "wall")
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	body.add_child(cs)
	n.add_child(body)


func _body_cyl(n: Node3D, r: float, h: float, lift := 0.0) -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", "wall")
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	cs.shape = c
	cs.position.y = lift
	body.add_child(cs)
	n.add_child(body)
