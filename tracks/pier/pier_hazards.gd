extends Node3D
## Neon Boardwalk's bots and pinball hardware (all Arlo the Robot 2's own):
##   Gallery Bots  tin ducks on the stall's counter. Each fires two shots
##                 across the road, then turns edge-on to reload.
##   pop bumpers   pop you up and off your line.
##   conveyors     through the arcade hall: one belt with you, one against.
##   awning        bounces you up onto the hall's roof.
##   Dodgem Bots   rev (flashing), ram across the floor, sit dazed, trundle back.
##   flippers      throw you over the neon wall and the sea to the coaster.
##   the coaster   the chain pulls you up; the drop hurries you down. Beams
##                 block half the track; coaster cars shuttle over the
##                 hairpin's middle; lamps blink before the gap in the track;
##                 the buffer stop at the end smashes and flings you home.
##   Pop Bots      grinning balloons drifting over the road; they burst on you.
## Anything that moves runs off the race's clock: the same for everyone online.

const T := preload("res://tracks/pier/pier_track.gd")
const S := preload("res://tracks/pier/pier_scenery.gd")

const DUCKS := [230.0, 251.0, 272.0]
const DUCK_Z := 22.0
const DUCK_CYCLE := 4.5
const SHOTS := [2.2, 2.65]
const SHOT_SPEED := 17.0
const BUMPERS := [Vector2(370, 88), Vector2(377.5, 98), Vector2(369, 108), Vector2(375.5, 119)]
const BUMPER_R := 1.7
const BELT := Vector2(146.0, 173.0)   # (map z, from and to)
const BELT_PUSH := 6.5
const AWNING := Rect2(381.6, 124.5, 12.0, 8.0)
## Dodgem Bots: from, to (map), phase.
const DODGEMS := [[Vector2(311, 205.5), Vector2(314, 226), 0.0], [Vector2(330, 226), Vector2(327, 205.5), 2.1], [Vector2(346, 209), Vector2(343, 226), 4.0]]
const DODGEM_CYCLE := 6.0
## Beams: map point on the track, which side (+1 right).
const BEAMS := [[Vector2(291, 128), 1.0], [Vector2(275, 158), -1.0]]
const POP_BOTS := [[Vector2(36, 144), 0.0], [Vector2(28, 110), 2.0], [Vector2(41, 70), 4.2]]
const CHAIN_PUSH := 5.0
const DROP_PUSH := 7.0
const CAR_LONG := 20.0
const CAR_WIDE := 10.0

var race: Node
var track: T
var _t := 0.0
var _cool := {}
var _fly := {}      # kart -> {heading, speed, left, age}
var _ducks: Array[Dictionary] = []
var _bumpers: Array[Dictionary] = []
var _dodgems: Array[Dictionary] = []
var _bots: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _lamps: Array[MeshInstance3D] = []
var _paddles: Array[Node3D] = []
var _flip_t := 9.0
var _cars: Array[AnimatableBody3D] = []
var _buffer: Node3D
var _buffer_gone := 0.0
var _belts: Array = []
var _line: Array = []    # where the coaster cars run: from, to
var _awning_t := 9.0
var _log := OS.get_cmdline_user_args().has("--racelog")


func build(t: T) -> void:
	track = t
	for x: float in DUCKS:
		_build_duck(x)
	for b: Vector2 in BUMPERS:
		_build_bumper(b)
	for d: Array in DODGEMS:
		_build_dodgem(d)
	for b: Array in BEAMS:
		_build_beam(b)
	for p: Array in POP_BOTS:
		_build_pop_bot(p)
	_build_belts()
	_build_flippers()
	_build_lamps()
	_build_cars()
	_build_buffer()


# --- Building --------------------------------------------------------------------------

func _avoid(n: Node3D, half: Vector2) -> void:
	n.set_meta("half", half)
	n.set_meta("vel", Vector3.ZERO)
	n.add_to_group("cpu_avoid")


static func _m(c: Color, ink := 2.5, glow := 0.0) -> ShaderMaterial:
	return Toon.mat(c, ink, 0.0, glow)


## A tin shooting-gallery duck on a stand, a cannon for a beak. Faces +Z.
func _build_duck(x: float) -> void:
	var root := Node3D.new()
	root.position = T.at(Vector2(x, DUCK_Z), 2.1)
	root.scale = Vector3.ONE * 1.25
	add_child(root)
	Toon.add(root, Toon.box(Vector3(2.4, 0.3, 1.2)), _m(S.NAVY), Transform3D(Basis(), Vector3(0, 0.15, 0)))
	Toon.add(root, Toon.tube(0.2, 0.2, 1.4, 10), _m(S.STEEL_LIGHT), Transform3D(Basis(), Vector3(0, 0.8, 0)))
	var duck := Node3D.new()
	duck.position.y = 1.3
	root.add_child(duck)
	var gold := _m(Color("ffc92e"))
	Toon.add(duck, Toon.ball(1.0), gold, Transform3D(Basis().scaled(Vector3(0.75, 0.75, 1.25)), Vector3(0, 0.7, -0.2)))
	Toon.add(duck, Toon.tube(0.02, 0.5, 1.0, 10), gold, Transform3D(Basis(Vector3.RIGHT, -0.9), Vector3(0, 1.05, -1.45)))
	Toon.add(duck, Toon.ball(0.62), gold, Transform3D(Basis(), Vector3(0, 1.85, 0.6)))
	for s: float in [-1.0, 1.0]:
		Toon.add(duck, Toon.soft_box(Vector3(0.18, 0.6, 1.2), 3.0), _m(Color("e09a10")), Transform3D(Basis(), Vector3(s * 0.74, 0.75, -0.3)))
		Toon.add(duck, Toon.ball(0.17), _m(S.RED, 1.5, 0.8), Transform3D(Basis(), Vector3(s * 0.36, 2.0, 1.03)))
		Toon.add(duck, Toon.box(Vector3(0.5, 0.12, 0.2)), _m(S.WOOD, 0.0), Transform3D(Basis(Vector3.BACK, s * 0.45), Vector3(s * 0.34, 2.24, 1.05)))
	Toon.add(duck, Toon.tube(0.26, 0.32, 1.0, 14), _m(S.STEEL), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.65, 1.5)))
	var muzzle := Toon.add(duck, Toon.ball(0.34), _m(S.YELLOW, 0.0, 1.8), Transform3D(Basis(), Vector3(0, 1.65, 2.05)))
	var shots: Array[Node3D] = []
	for k in SHOTS.size():
		var b := Node3D.new()
		add_child(b)
		Toon.add(b, Toon.ball(0.55), _m(S.YELLOW, 2.5, 1.0))
		Toon.add(b, Toon.tube(0.0, 0.42, 1.6, 10), _m(S.PINK, 0.0, 1.0), Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, -1.0)))
		b.visible = false
		shots.append(b)
	_ducks.append({"x": x, "duck": duck, "muzzle": muzzle, "shots": shots, "phase": _ducks.size() * 1.5, "was": 0.0})


## A fat red mushroom cap on a chrome skirt, ringed with lights.
func _build_bumper(p: Vector2) -> void:
	var root := Node3D.new()
	root.position = T.at(p, 0.05)
	add_child(root)
	Toon.add(root, Toon.tube(BUMPER_R * 0.8, BUMPER_R * 1.02, 0.9, 24), _m(S.STEEL_LIGHT), Transform3D(Basis(), Vector3(0, 0.45, 0)))
	for k in 10:
		var a := TAU * k / 10.0
		Toon.add(root, Toon.ball(0.15, 5, 8), _m([S.CREAM, S.CYAN][k % 2], 0.0, 1.5), Transform3D(Basis(), Vector3(cos(a) * BUMPER_R, 0.3, sin(a) * BUMPER_R)))
	var cap := Node3D.new()
	cap.position.y = 1.0
	root.add_child(cap)
	Toon.add(cap, Toon.ball(BUMPER_R), _m(S.RED, 3.0), Transform3D(Basis().scaled(Vector3(1, 0.55, 1)), Vector3(0, 0.15, 0)))
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.62
	hoop.outer_radius = 1.0
	Toon.add(cap, hoop, _m(S.YELLOW, 0.0, 0.9), Transform3D(Basis().scaled(Vector3(1, 0.5, 1)), Vector3(0, 0.93, 0)))
	Toon.add(cap, Toon.ball(0.35), _m(S.CREAM, 0.0, 1.0), Transform3D(Basis(), Vector3(0, 0.95, 0)))
	_avoid(root, Vector2(BUMPER_R, BUMPER_R))
	_bumpers.append({"root": root, "cap": cap, "at": p, "lit": 0.0})


## A bumper car with a robot driver welded in: toothed grille, red eyes, a
## trolley pole sparking overhead. Faces -Z.
func _build_dodgem(d: Array) -> void:
	var root := Node3D.new()
	add_child(root)
	var car := Node3D.new()
	root.add_child(car)
	Toon.add(car, Toon.soft_box(Vector3(3.3, 0.8, 4.4), 4.0), _m(S.NAVY), Transform3D(Basis(), Vector3(0, 0.55, 0)))
	Toon.add(car, Toon.soft_box(Vector3(2.8, 1.5, 3.8), 4.0), _m(S.RED, 3.0), Transform3D(Basis(), Vector3(0, 1.05, 0)))
	Toon.add(car, Toon.box(Vector3(2.7, 0.14, 3.6)), _m(S.YELLOW, 0.0, 0.4), Transform3D(Basis(), Vector3(0, 1.6, 0)))
	Toon.add(car, Toon.box(Vector3(2.2, 0.7, 0.3)), _m(Color("1c1838")), Transform3D(Basis(), Vector3(0, 1.0, -1.95)))
	for k in 6:
		Toon.add(car, Toon.box(Vector3(0.24, 0.56, 0.16)), _m(S.CREAM, 0.0, 0.2), Transform3D(Basis(), Vector3((k - 2.5) * 0.36, 1.0, -2.1)))
	Toon.add(car, Toon.ball(0.9), _m(S.STEEL_LIGHT), Transform3D(Basis(), Vector3(0, 2.0, 0.2)))
	var eyes: Array[MeshInstance3D] = []
	for s: float in [-1.0, 1.0]:
		eyes.append(Toon.add(car, Toon.box(Vector3(0.5, 0.17, 0.2)), _m(Color("ff3b30"), 0.0, 1.8), Transform3D(Basis(Vector3.BACK, s * 0.35), Vector3(s * 0.34, 2.2, -0.62))))
	Toon.add(car, Toon.tube(0.07, 0.07, 6.0, 6), _m(S.STEEL, 1.5), Transform3D(Basis(), Vector3(0, 4.8, 1.4)))
	var spark := Toon.add(car, Toon.ball(0.3, 5, 8), _m(S.YELLOW, 0.0, 2.0), Transform3D(Basis(), Vector3(0, 7.9, 1.4)))
	var stars := Node3D.new()
	stars.position = Vector3(0, 3.5, 0.2)
	car.add_child(stars)
	for k in 3:
		Toon.add(stars, Toon.ball(0.24, 5, 8), _m(S.YELLOW, 1.0, 1.2), Transform3D(Basis(), Vector3(cos(k * TAU / 3.0), 0, sin(k * TAU / 3.0)) * 1.1))
	_avoid(root, Vector2(2.4, 2.4))
	_dodgems.append({"root": root, "car": car, "spark": spark, "stars": stars, "eyes": eyes, "a": T.at(d[0], 0.11), "b": T.at(d[1], 0.11), "phase": d[2], "was": 0.0, "ram": false})


## A low hazard-striped beam over half the track, on a post at the side.
func _build_beam(b: Array) -> void:
	var i := track.sample_at(track.off_near(b[0]))
	var side: float = b[1]
	var half := track.road_width * 0.5
	var way := Vector3.UP.cross(track.rights[i])
	var root := Node3D.new()
	root.transform = Transform3D(Basis(track.rights[i] * side, Vector3.UP, (track.rights[i] * side).cross(Vector3.UP)), track.points[i])
	add_child(root)
	for k in 6:
		Toon.add(root, Toon.box(Vector3(half / 6.0, 1.0, 1.0)), _m(S.YELLOW if k % 2 else Color("241c40"), 2.0, 0.5 if k % 2 else 0.0), Transform3D(Basis(), Vector3((k + 0.5) * half / 6.0 + 0.3, 1.5, 0)))
	Toon.add(root, Toon.box(Vector3(0.7, 5.6, 0.7)), _m(S.STEEL_LIGHT), Transform3D(Basis(), Vector3(half + 0.7, 1.4, 0)))
	Toon.add(root, Toon.ball(0.5), _m(S.RED, 0.0, 1.6), Transform3D(Basis(), Vector3(half + 0.7, 4.5, 0)))
	var mark := Node3D.new()   # (what the CPUs steer round)
	mark.position = track.points[i] + track.rights[i] * side * half * 0.5
	add_child(mark)
	_avoid(mark, Vector2(half * 0.5, 0.8))
	mark.set_meta("lat", side * half * 0.5)
	mark.set_meta("tall", 9.0)   # (seen from down the climb)
	_beams.append({"i": i, "side": side, "way": way})


## A grinning balloon robot with red eyes and a spiked weight on its string.
func _build_pop_bot(p: Array) -> void:
	var root := Node3D.new()
	add_child(root)
	var skin := _m(Color("a14fe0"), 3.0)
	Toon.add(root, Toon.ball(1.7), skin, Transform3D(Basis().scaled(Vector3(1, 1.12, 1)), Vector3(0, 3.2, 0)))
	Toon.add(root, Toon.tube(0.1, 0.45, 0.5, 10), skin, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 1.2, 0)))
	Toon.add(root, Toon.ball(0.42), _m(S.CREAM, 0.0, 0.7), Transform3D(Basis().scaled(Vector3(1, 1, 0.5)), Vector3(-0.75, 4.2, -1.2)))
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.box(Vector3(0.6, 0.36, 0.3)), _m(Color("ff3b30"), 0.0, 1.8), Transform3D(Basis(Vector3.BACK, s * 0.3), Vector3(s * 0.62, 3.6, -1.48)))
	Toon.add(root, Toon.box(Vector3(2.0, 0.6, 0.5)), _m(Color("1c1230"), 0.0), Transform3D(Basis(), Vector3(0, 2.72, -1.36)))
	for k in 6:
		Toon.add(root, Toon.tube(0.02, 0.17, 0.34, 4), _m(S.CREAM, 0.0, 0.5), Transform3D(Basis(Vector3.RIGHT, 0.0 if k % 2 else PI), Vector3((k - 2.5) * 0.32, 2.72 + (-0.12 if k % 2 else 0.12), -1.64)))
	Toon.add(root, Toon.tube(0.05, 0.05, 0.7, 5), _m(S.STEEL_LIGHT, 0.0), Transform3D(Basis(), Vector3(0, 0.75, 0)))
	Toon.add(root, Toon.ball(0.36), _m(S.STEEL), Transform3D(Basis(), Vector3(0, 0.3, 0)))
	_avoid(root, Vector2(1.5, 1.5))
	_bots.append({"root": root, "off": track.off_near(p[0]), "phase": p[1], "gone": 0.0})


func _build_belts() -> void:
	var a := track.off_near(Vector2(370, BELT.x))
	var b := track.off_near(Vector2(367.5, BELT.y))
	for s: float in [-1.0, 1.0]:   # (heading south: +1, right, is the west side)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://tracks/pier/pier_belt.gdshader")
		mat.set_shader_parameter("way", s)
		mat.set_shader_parameter("ink", Color("49ff8a") if s > 0.0 else Color("ff5a4a"))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var off := a
		while off < b:
			var to := minf(off + 1.5, b)
			var p0 := track.point_at(off, s * 3.6 - 2.9)
			var q0 := track.point_at(off, s * 3.6 + 2.9)
			var p1 := track.point_at(to, s * 3.6 - 2.9)
			var q1 := track.point_at(to, s * 3.6 + 2.9)
			for v: Array in [[p0, 0.0, off], [p1, 0.0, to], [q1, 1.0, to], [p0, 0.0, off], [q1, 1.0, to], [q0, 1.0, off]]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v[1], float(v[2]) - a))
				st.add_vertex((v[0] as Vector3) + Vector3.UP * 0.1)
			off = to
		Toon.add(self, st.commit(), mat)
	_belts = [a, b]


## Two chrome paddles, pivoted at the road's edges, lying flat until they flip.
func _build_flippers() -> void:
	for s: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = T.at(T.FLIP_AT + Vector2(4.0, s * 3.75), 0.12)
		add_child(pivot)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# A tapered paddle: fat and round at the pivot, narrow at the tip.
		for k in 12:
			var f := k / 11.0
			st.append_from(Toon.tube(lerpf(3.4, 1.7, f), lerpf(3.4, 1.7, f), 0.3, 20), 0, Transform3D(Basis(), Vector3(-f * 9.0, 0, 0)))
		Toon.add(pivot, st.commit(), _m(Color("b8b8e0"), 0.0))
		Toon.add(pivot, Toon.tube(1.1, 1.1, 0.5, 20), _m(S.RED, 2.0, 0.6), Transform3D(Basis(), Vector3(0, 0.03, 0)))
		for k in 3:
			Toon.add(pivot, Toon.box(Vector3(0.9, 0.36, 0.5)), _m(S.RED, 0.0, 0.8), Transform3D(Basis(), Vector3(-3.4 - k * 2.0, 0, 0)))
		_paddles.append(pivot)


## Signal lamps either side of the track, before its gap.
func _build_lamps() -> void:
	for back: float in [4.0, 16.0]:
		var i := track.sample_at(track.gap_off - back)
		for s: float in [-1.0, 1.0]:
			var p := track.points[i] + track.rights[i] * s * (track.road_width * 0.5 + 1.0)
			Toon.add(self, Toon.tube(0.16, 0.16, 4.4, 8), _m(S.STEEL), Transform3D(Basis(), p + Vector3.UP * 1.6))
			Toon.add(self, Toon.box(Vector3(1.5, 1.8, 1.0)), _m(Color("2a2148")), Transform3D(Basis(), p + Vector3.UP * 4.4))
			var way := Vector3.UP.cross(track.rights[i])
			_lamps.append(Toon.add(self, Toon.ball(0.6), _m(S.RED, 0.0, 2.0), Transform3D(Basis(), p + Vector3.UP * 4.4 - way * 0.4)))


## The coaster cars that shuttle across the hairpin's open middle.
func _build_cars() -> void:
	for k in 2:
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.set_meta("surface", "road")
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(CAR_WIDE, 1.4, CAR_LONG)
		cs.shape = box
		cs.position.y = -0.7
		body.add_child(cs)
		add_child(body)
		Toon.add(body, Toon.box(Vector3(CAR_WIDE, 1.0, CAR_LONG)), _m(S.PURPLE), Transform3D(Basis(), Vector3(0, -0.5, 0)))
		Toon.add(body, Toon.box(Vector3(CAR_WIDE + 0.1, 0.2, CAR_LONG + 0.1)), _m(S.CREAM, 0.0, 0.5), Transform3D(Basis(), Vector3(0, -0.12, 0)))
		Toon.add(body, Toon.box(Vector3(CAR_WIDE + 0.12, 0.16, CAR_LONG + 0.12)), _m(S.YELLOW, 0.0, 0.9), Transform3D(Basis(), Vector3(0, -0.5, 0)))
		Toon.add(body, Toon.box(Vector3(CAR_WIDE - 1.4, 0.7, CAR_LONG - 1.6)), _m(S.WOOD_DARK), Transform3D(Basis(), Vector3(0, -1.2, 0)))
		for z in 3:
			for s: float in [-1.0, 1.0]:
				Toon.add(body, Toon.box(Vector3(2.4, 0.04, 0.5)), _m(S.CYAN, 0.0, 1.0), Transform3D(Basis(Vector3.UP, -s * 0.6), Vector3(s * 0.95, 0.02, (z - 1) * 4.6)))
		_cars.append(body)
	# The rails they run on.
	_line = _car_line()
	var ends := _line
	var a: Vector3 = ends[0]
	var b: Vector3 = ends[1]
	var side := (b - a).cross(Vector3.UP).normalized()
	for s: float in [-1.0, 1.0]:
		var d := b - a
		Toon.add(self, Toon.tube(0.2, 0.2, d.length(), 8), _m(S.STEEL_LIGHT, 1.5, 0.3), Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), (a + b) * 0.5 + side * s * 2.6 + Vector3.DOWN * 1.8))
	for f: float in [0.2, 0.5, 0.8]:
		var p := a.lerp(b, f) + Vector3.DOWN * 2.0
		for s: float in [-1.0, 1.0]:
			var h := p.y - T.SEA + 1.0
			Toon.add(self, Toon.tube(0.3, 0.3, h, 8), _m(S.CREAM, 2.0, 0.12), Transform3D(Basis(), p + side * s * 2.6 + Vector3.DOWN * h * 0.5))


## Where the cars run, edge of the track to edge of the track (deck height).
func _car_line() -> Array:
	var half := track.road_width * 0.5
	var i := track.sample_at(track.off_near(T.CARS_FROM))
	var j := track.sample_at(track.off_near(T.CARS_TO))
	return [track.points[i] + track.rights[i] * half + Vector3.UP * 0.05, track.points[j] + track.rights[j] * half + Vector3.UP * 0.05]


## The striped block at the end of the line.
func _build_buffer() -> void:
	var i := track.sample_at(track.end_off)
	var way := Vector3.UP.cross(track.rights[i])
	_buffer = Node3D.new()
	_buffer.transform = Transform3D(Basis.looking_at(way), track.points[i] + way * 1.2)
	add_child(_buffer)
	for k in 8:
		Toon.add(_buffer, Toon.box(Vector3(track.road_width / 8.0, 1.5, 1.2)), _m(S.RED if k % 2 else S.CREAM, 2.0, 0.2), Transform3D(Basis(), Vector3((k - 3.5) * track.road_width / 8.0, 1.6, 0)))
	for x: float in [-6.6, -2.2, 2.2, 6.6]:
		Toon.add(_buffer, Toon.box(Vector3(0.6, 2.4, 0.9)), _m(S.STEEL), Transform3D(Basis(), Vector3(x, 1.0, -0.8)))
	for x: float in [-6.6, 6.6]:
		Toon.add(_buffer, Toon.ball(0.55), _m(S.RED, 0.0, 1.8), Transform3D(Basis(), Vector3(x, 2.8, 0)))


# --- Running ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	var now := _t
	if race and float(race.get("race_time")) > 0.0:
		now = race.get("race_time")
	for key: Variant in _cool.keys():
		_cool[key] = float(_cool[key]) - delta
		if _cool[key] <= 0.0:
			_cool.erase(key)
	var karts: Array = race.get("karts") if race else []
	_run_ducks(now, karts)
	_run_dodgems(now, delta, karts)
	_run_bots(now, delta, karts)
	_run_cars(now)
	_run_looks(delta)
	_steer_flights(delta)
	if race == null:
		return
	var info: Dictionary = race.get("info")
	for k: Kart in karts:
		if k.rescue_time > 0.0 or k.carried or not info.has(k):
			continue
		var here := track.to_local(k.global_position)
		if not k.remote and here.y < T.SEA + 0.4:
			_splash(k)
			continue
		var off: float = info[k].offset
		if off < 0.0:
			continue
		_touch(k, here, off, delta)


func _touch(k: Kart, here: Vector3, off: float, delta: float) -> void:
	var i := track.sample_at(off)
	var lat := (here - track.points[i]).dot(track.rights[i])
	var map := T.to_map(here)
	# Pop bumpers.
	for b in _bumpers:
		var d: Vector2 = map - (b["at"] as Vector2)
		if d.length() < BUMPER_R + 1.2 and here.y < 2.0 and _ready_for(k, "bumper", 0.5):
			b["lit"] = 0.35
			Sfx.at(b["root"], "pier_bumper")
			if not k.remote:
				var out := Vector3(d.x, 0, d.y).normalized()
				k.push += track.global_basis * out * 10.0
				k.set("_vertical", 8.5)
				k.speed *= 0.8
			_note("BUMPER", k)
	if k.remote:
		# (The other machine flings it; here the hardware just reacts.)
		if off > track.flip_off - 3.0 and off < track.flip_off + 2.0 and _ready_for(k, "flip", 2.0):
			_flip_t = 0.0
		if off > track.end_off - 2.0 and off < track.end_off + 4.0 and _buffer_gone <= 0.0 and _ready_for(k, "end", 2.0):
			_smash()
		return
	# The arcade's belts.
	if off > float(_belts[0]) and off < float(_belts[1]) and absf(lat) > 0.7 and absf(lat) < 6.6 and not k.airborne and here.y < 2.0:
		var way := track.global_basis * Vector3.UP.cross(track.rights[i]) * signf(lat)
		_shove(k, way, BELT_PUSH, delta)
	# The awning, up onto the hall's roof.
	if AWNING.has_point(map) and here.y < 2.5 and k.speed > 5.0 and _ready_for(k, "awning", 2.0):
		_awning_t = 0.0
		Sfx.at(k, "pier_spring")
		_fling(k, here, T.at(Vector2(clampf(map.x, 383.5, 391.0), 147.0), T.ROOF + 0.3), 0.8, "AWNING")
		k.give_boost(2.0)   # (it lasts across the roof)
	# Flippers, the gap in the track, the end of the line.
	if _at(off, track.flip_off) and k.speed > 3.0 and here.y < 4.0 and _ready_for(k, "flip", 2.0):
		_flip_t = 0.0
		Sfx.at(k, "pier_flipper")
		_fling(k, here, track.point_at(track.flip_land + 5.0, clampf(lat, -5.5, 5.5) * 0.8) + Vector3.UP * 0.4, 1.5, "FLIP")
	if _at(off, track.gap_off) and k.speed > 3.0 and here.y > track.point_at(track.gap_off).y - 2.0 and _ready_for(k, "gap", 2.0):
		_fling(k, here, track.point_at(track.gap_land + 3.0, clampf(lat, -5.5, 5.5) * 0.9) + Vector3.UP * 0.4, 0.9, "GAP")
	if _at(off, track.end_off) and k.speed > 3.0 and here.y > track.point_at(track.end_off).y - 2.0 and _ready_for(k, "end", 2.0):
		if _buffer_gone <= 0.0:
			_smash()
		_fling(k, here, track.point_at(track.end_land + 4.0, clampf(lat, -5.5, 5.5) * 0.8) + Vector3.UP * 0.4, 1.55, "END")
	# The chain up, and the hurry down.
	if track.zones[i] == "coaster" and not k.airborne:
		var ahead := track.points[(i + 1) % track.points.size()] - track.points[i]
		var way := (track.global_basis * ahead).normalized()
		if off > track.chain_from and off < track.chain_to:
			_shove(k, way, CHAIN_PUSH, delta)
		elif off > track.chain_to + 12.0 and off < track.drop_to:
			_shove(k, way, DROP_PUSH, delta)
	# Over the hairpin: a kick up off the track, and off the last car, to clear
	# the drop at either end. (The gap between the cars is yours to time.)
	if not k.airborne and here.y > 4.0 and k.speed > 10.0:
		var a: Vector3 = _line[0]
		var b: Vector3 = _line[1]
		var run := (b - a).normalized()
		var along := (here - a).dot(run)
		var to_side := absf((here - a).dot(run.cross(Vector3.UP).normalized()))
		var last := (_cars[1].position - a).dot(run) + CAR_LONG * 0.5
		var going := (track.global_basis.inverse() * k.velocity).dot(run)
		if to_side < CAR_WIDE * 0.5 + 0.5 and going > 8.0 and (along > -1.6 and along < 0.8 or along > last - 1.8 and along < last + 0.6) and _ready_for(k, "hop", 0.6):
			k.launch(7.0, 0.02)
			Sfx.at(k, "pier_spring", -4.0)
			_note("CARS", k)
	# The beams.
	for b in _beams:
		var d := here - track.points[b["i"]]
		if absf(d.dot(b["way"])) < 1.2 and lat * float(b["side"]) > 0.0 and absf(d.y) < 1.6 and k.spin_time <= 0.0 and _ready_for(k, "beam", 1.5):
			k.spin_out(0.6)
			Sfx.at(k, "pier_clank")
			_note("BEAM", k)


func _at(off: float, where: float) -> bool:
	return off > where - 2.5 and off < where + 1.0


func _shove(k: Kart, way: Vector3, strong: float, delta: float) -> void:
	var have := k.push.dot(way)
	if have < strong:
		k.push += way * minf(strong - have, 40.0 * delta)


func _note(what: String, k: Kart) -> void:
	if _log:
		print("%s %6.2f %s" % [what, float(race.get("race_time")), k.name])


## Throws a kart so it comes down at `to` (track space) in `time` s, whatever
## it's doing: its speed and heading are held till it lands.
func _fling(k: Kart, here: Vector3, to: Vector3, time: float, what: String) -> void:
	var flat := Vector2(to.x - here.x, to.z - here.z)
	var v := flat.length() / time
	k.speed = v
	k.launch((to.y - here.y) / time + 0.5 * Kart.GRAVITY * time, 0.02)
	k.boost_time = maxf(k.boost_time, time)
	k.push = Vector3.ZERO
	k.drifting = false
	_fly[k] = {"heading": atan2(-flat.x, -flat.y), "speed": v, "left": time + 0.25, "age": 0.0}
	if _log:
		print("%s %6.2f %s v=%.1f" % [what, float(race.get("race_time")), k.name, v])


func _steer_flights(delta: float) -> void:
	for k: Variant in _fly.keys():
		var f: Dictionary = _fly[k]
		if not is_instance_valid(k):
			_fly.erase(k)
			continue
		var kart := k as Kart
		f["age"] = float(f["age"]) + delta
		f["left"] = float(f["left"]) - delta
		if float(f["left"]) <= 0.0 or float(f["age"]) > 0.15 and not kart.airborne or kart.rescue_time > 0.0 or kart.spin_time > 0.0 or kart.carried:
			_fly.erase(k)
			continue
		kart.heading = lerp_angle(kart.heading, f["heading"], minf(delta * 14.0, 1.0))
		kart.speed = f["speed"]


func _splash(k: Kart) -> void:
	_note("SPLASH", k)
	var puff := _burst(k.global_position + Vector3.UP * 0.4, S.CREAM, 30, 13.0, 0.4)
	Sfx.at(puff, "pier_crush", -3.0, 0.7)
	k.rescue()


func _smash() -> void:
	_buffer_gone = 3.0
	_buffer.visible = false
	Sfx.at(_buffer, "pier_crush")
	for c: Color in [S.RED, S.CREAM]:
		_burst(_buffer.global_position + Vector3.UP * 1.6, c, 16, 14.0, 0.6)


func _run_ducks(now: float, karts: Array) -> void:
	for d in _ducks:
		var u := fposmod(now + float(d["phase"]), DUCK_CYCLE)
		var was: float = d["was"]
		d["was"] = u
		var duck: Node3D = d["duck"]
		# Edge-on while it reloads, then back round.
		var turned := smoothstep(3.0, 3.2, u) * (1.0 - smoothstep(4.0, 4.3, u))
		duck.rotation.y = turned * PI * 0.5
		var kick := 0.0
		for s: float in SHOTS:
			if u > s and u < s + 0.2:
				kick = 1.0 - (u - s) / 0.2
			if was < s and u >= s and u - was < 0.5:
				Sfx.at(duck, "pier_shot")
		if was < 3.0 and u >= 3.0 and u - was < 0.5:
			Sfx.at(duck, "pier_snap")
		duck.position.z = -0.35 * kick
		var glow := maxf(kick, clampf((u - 1.5) / 0.7, 0.0, 1.0) * float(u < 2.7) * (0.6 + 0.4 * sin(u * 30.0)))
		(d["muzzle"] as Node3D).scale = Vector3.ONE * maxf(glow, 0.01)
		for n in SHOTS.size():
			var b: Node3D = d["shots"][n]
			var age := fposmod(u - float(SHOTS[n]), DUCK_CYCLE)
			var z := DUCK_Z + 2.6 + age * SHOT_SPEED
			b.visible = z < 47.0 and (now > 1.0 or race == null)
			if not b.visible:
				continue
			b.position = T.at(Vector2(d["x"], z), lerpf(3.6, 0.95, clampf(age / 0.35, 0.0, 1.0)))
			for k: Kart in karts:
				if k.remote or k.rescue_time > 0.0 or k.carried or k.spin_time > 0.0:
					continue
				var h := track.to_local(k.global_position) - b.position
				if absf(h.y) < 1.7 and Vector2(h.x, h.z).length() < 1.5 and _ready_for(k, "shot", 2.0):
					k.spin_out(0.6)
					_note("SHOT", k)


func _run_dodgems(now: float, delta: float, karts: Array) -> void:
	for d in _dodgems:
		var u := fposmod(now + float(d["phase"]), DODGEM_CYCLE)
		var a: Vector3 = d["a"]
		var b: Vector3 = d["b"]
		var root: Node3D = d["root"]
		var car: Node3D = d["car"]
		var way := b - a
		var p := a
		var turn := atan2(-way.x, -way.z)
		var shake := 0.0
		var ram := false
		if u < 0.8:                       # revving, eyes and spark flashing
			shake = 0.12
		elif u < 1.6:                     # the ram
			var f := (u - 0.8) / 0.8
			p = a.lerp(b, f * f * (3.0 - 2.0 * f))
			ram = true
		elif u < 2.8:                     # dazed against the wall
			p = b
		else:                             # turning round, and trundling back
			var f := clampf((u - 3.2) / 2.3, 0.0, 1.0)
			p = b.lerp(a, f)
			turn += PI * (smoothstep(2.8, 3.2, u) - smoothstep(5.5, 5.9, u))
		if race and u >= 0.0 and u < 0.8 and float(d["was"]) > 5.0:
			Sfx.at(root, "pier_rev")
		if u >= 1.6 and float(d["was"]) < 1.6 and float(d["was"]) > 0.7:
			Sfx.at(root, "pier_clank")
		d["was"] = u
		var vel := (p - root.position) / maxf(delta, 0.001)
		root.position = p
		root.rotation.y = turn
		root.set_meta("vel", vel if vel.length() < 60.0 else Vector3.ZERO)
		car.position = Vector3(sin(now * 70.0) * shake, 0, 0)
		var dazed := u >= 1.6 and u < 2.8
		var flash := u < 0.8 and fposmod(u, 0.16) < 0.08
		(d["stars"] as Node3D).visible = dazed
		(d["stars"] as Node3D).rotation.y = now * 6.0
		(d["spark"] as Node3D).visible = not dazed and fposmod(now * 7.0, 1.0) < 0.6
		for e: Node3D in d["eyes"]:
			e.visible = not dazed and not flash
		for k: Kart in karts:
			if k.remote or k.rescue_time > 0.0 or k.carried:
				continue
			var h := track.to_local(k.global_position) - p
			var flat := Vector2(h.x, h.z)
			if absf(h.y) > 2.0 or flat.length() > 3.1 or not _ready_for(k, "dodgem", 1.0):
				continue
			var out := Vector3(flat.x, 0, flat.y).normalized()
			k.push += track.global_basis * (out * 7.0 + (way.normalized() * 6.0 if ram else Vector3.ZERO))
			Sfx.at(k, "pier_clank")
			if ram:
				k.spin_out(0.7)
			else:
				k.speed *= 0.75
			_note("DODGEM", k)


func _run_bots(now: float, delta: float, karts: Array) -> void:
	for b in _bots:
		var root: Node3D = b["root"]
		var t := now + float(b["phase"])
		var off := float(b["off"])
		var i := track.sample_at(off)
		var p := track.point_at(off + 2.0 * sin(t * 0.5), 5.4 * sin(t * 0.62)) + Vector3.UP * (0.15 + 0.3 * sin(t * 1.9))
		root.set_meta("vel", (p - root.position) / maxf(delta, 0.001))
		root.position = p
		var ahead := Vector3.UP.cross(track.rights[i])
		root.rotation = Vector3(0, atan2(ahead.x, ahead.z), 0.1 * sin(t * 1.5))   # (facing who's coming)
		if float(b["gone"]) > 0.0:
			b["gone"] = float(b["gone"]) - delta
			var back := clampf(1.0 - float(b["gone"]) / 0.5, 0.0, 1.0)
			root.visible = back > 0.0
			root.scale = Vector3.ONE * maxf(back, 0.02)
			if float(b["gone"]) <= 0.0:
				root.add_to_group("cpu_avoid")
			continue
		for k: Kart in karts:
			if k.rescue_time > 0.0 or k.carried:
				continue
			var h := track.to_local(k.global_position) - p
			if absf(h.y) < 2.6 and Vector2(h.x, h.z).length() < 2.3:
				b["gone"] = 5.0
				root.visible = false
				root.remove_from_group("cpu_avoid")
				var puff := _burst(track.to_global(p + Vector3.UP * 3.0), Color("a14fe0"), 24, 12.0, 0.45)
				Sfx.at(puff, "pier_pop")
				k.spin_out(0.8)
				_note("POPBOT", k)
				break


func _run_cars(now: float) -> void:
	var a: Vector3 = _line[0]
	var b: Vector3 = _line[1]
	var long := a.distance_to(b)
	var base := Basis.looking_at((b - a).normalized())
	# Together and apart: now and then the gaps are all small enough to hop.
	var d := CAR_LONG * 0.5 + 0.2 + (long * 0.5 - CAR_LONG - 0.2) * (0.5 + 0.5 * sin(now * 1.3))
	for k in 2:
		var f := 0.5 + (d / long) * (1.0 if k else -1.0)
		_cars[k].transform = Transform3D(base, a.lerp(b, f))


func _run_looks(delta: float) -> void:
	for b in _bumpers:
		b["lit"] = maxf(float(b["lit"]) - delta, 0.0)
		var f: float = b["lit"] / 0.35
		(b["cap"] as Node3D).scale = Vector3(1.0 + 0.25 * f, 1.0 - 0.3 * f, 1.0 + 0.25 * f)
	_flip_t += delta
	var up := smoothstep(0.0, 0.07, _flip_t) * (1.0 - smoothstep(0.3, 0.6, _flip_t))
	for p in _paddles:
		p.rotation.z = -0.75 * up
	for k in _lamps.size():
		_lamps[k].visible = fposmod(_t * 1.6 + 0.5 * (k / 2), 1.0) < 0.5
	if _buffer_gone > 0.0:
		_buffer_gone -= delta
		_buffer.visible = _buffer_gone <= 0.0


func _burst(where: Vector3, color: Color, count: int, fast: float, size: float) -> CPUParticles3D:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.explosiveness = 0.95
	puff.amount = count
	puff.lifetime = 0.9
	puff.mesh = Toon.ball(size, 5, 8)
	puff.material_override = _m(color, 0.0, 0.4)
	puff.direction = Vector3.UP
	puff.spread = 80.0
	puff.initial_velocity_min = fast * 0.4
	puff.initial_velocity_max = fast
	puff.gravity = Vector3(0, -18, 0)
	puff.scale_amount_min = 0.5
	puff.scale_amount_max = 1.2
	add_child(puff)
	puff.global_position = where
	puff.emitting = true
	puff.finished.connect(puff.queue_free)
	return puff


func _ready_for(k: Kart, what: String, seconds: float) -> bool:
	var id := "%d|%s" % [k.get_instance_id(), what]
	if _cool.has(id):
		return false
	_cool[id] = seconds
	return true
