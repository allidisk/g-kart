extends Driver
## Dr. Servo, from Arlo the Robot: the mad scientist who built Arlo. Rebuilt
## from Arlo 3's redesign (the user's own sketch): a wild white spiky mane
## radiating in every direction, a round head, brass goggles over wide-open
## eyes with ANGRY lids (never a squint), a long pointed nose, a huge flared
## mustache, a soul patch, a manic open grin, a teal collared shirt with gold
## buttons, charcoal trousers and round shoes. His victory pose is his taunt:
## arms flung wide, cackling. His ramp trick (the user's pick): the mad
## cackle, stood up in the seat, arms flung wide, mane bristling, turning a
## slow circle.
##
## Sizes in metres from the hips (the seat); forward is -Z, +X his right.

## Arlo 3's palette line for him: index -> [r, g, b] in 0..7.
const PAL := [
	[0, 0, 1], [4, 2, 1], [6, 4, 3], [7, 6, 5], [4, 4, 5], [6, 6, 7], [7, 7, 7], [0, 2, 2],
	[1, 4, 4], [3, 6, 6], [1, 1, 2], [2, 2, 3], [7, 5, 1], [3, 5, 7], [5, 0, 1],
]
const SCALE := 0.92

## Mane spikes: [direction (x, y, back), length] from behind his head.
const SPIKES := [
	[Vector3(-0.55, 0.85, 0.2), 0.3], [Vector3(-0.05, 1.0, 0.25), 0.34], [Vector3(0.5, 0.9, 0.2), 0.3],
	[Vector3(1.0, 0.25, 0.25), 0.32], [Vector3(-1.0, 0.3, 0.25), 0.33], [Vector3(-0.9, -0.45, 0.3), 0.24],
	[Vector3(0.85, -0.35, 0.35), 0.22], [Vector3(0.25, 0.7, 0.7), 0.26], [Vector3(-0.35, 0.55, 0.75), 0.26],
]

## Each expression: lid height (m, + = higher / more open), lid slant (rad, +
## = angrier), mouth open (0..1), mouth width, pupil size.
const FACES := {
	"neutral": [0.0, 0.35, 0.55, 1.0, 1.0],
	"determined": [-0.008, 0.45, 0.3, 0.9, 1.0],
	"smug": [-0.012, 0.3, 0.45, 1.1, 0.9],
	"happy": [0.004, 0.25, 0.8, 1.15, 1.0],
	"excited": [0.01, 0.2, 1.0, 1.1, 0.8],
	"angry": [-0.006, 0.6, 0.15, 0.85, 0.9],
	"wince": [-0.016, 0.5, 0.08, 0.8, 0.7],
	"shocked": [0.02, -0.1, 0.9, 0.7, 0.55],
	"dizzy": [0.0, 0.2, 0.5, 0.9, 0.8],
	"sad": [0.0, -0.35, 0.15, 0.85, 1.0],
}

var _root: Node3D
var _upper: Node3D
var _head: Node3D
var _arms: Array[ToonArm] = []
var _lids: Array[Node3D] = []
var _pupils: Array[Node3D] = []
var _mouth: Node3D
var _face := [0.0, 0.35, 0.55, 1.0, 1.0]
var _tilt := Vector2.ZERO
var _tilt_v := Vector2.ZERO
var _bob := 0.0
var _bob_v := 0.0
var _yaw := 0.0
var _mane: Node3D
var _mane_v := Vector2.ZERO
var _mane_off := Vector2.ZERO


static func pc(i: int) -> Color:
	var c: Array = PAL[i - 1]
	return Color(c[0] / 7.0, c[1] / 7.0, c[2] / 7.0)


func _ready() -> void:
	cheer_time = 1.9
	trick_time = 0.9
	_root = Node3D.new()
	_root.scale = Vector3.ONE * SCALE
	add_child(_root)
	_upper = Node3D.new()
	_root.add_child(_upper)
	_build_legs()
	_build_torso()
	_build_head()
	_build_arms()


func _build_legs() -> void:
	var trousers := Toon.mat(pc(12), 3.5, 0.0, 0.0, 0.0)
	var shoes := Toon.mat(pc(11), 3.5, 0.2, 0.0, 0.2)
	for side: float in [-1.0, 1.0]:
		var path := Toon.smooth_path(PackedVector3Array([Vector3(side * 0.085, 0.04, 0.0), Vector3(side * 0.1, 0.16, -0.3),
			Vector3(side * 0.1, -0.12, -0.4)]), 5)
		var radii: Array = []
		for i in path.size():
			radii.append(0.06)
		Toon.add(_root, Toon.sweep(path, radii, 12), trousers)
		Toon.add(_root, Toon.ball(0.075, 10, 18), shoes, Transform3D(Basis().scaled(Vector3(1.0, 0.7, 1.45)), Vector3(side * 0.1, -0.17, -0.45)), "Shoe")


func _build_torso() -> void:
	var shirt := Toon.mat(pc(9), 3.5, 0.0, 0.0, 0.1)
	var collar := Toon.mat(pc(10), 3.0, 0.0, 0.0, 0.1)
	var gold := Toon.mat(pc(13), 2.0, 0.4, 0.2, 0.3)
	var skin := Toon.mat(pc(3), 3.0, 0.0, 0.0, 0.0)
	Toon.add(_upper, Toon.capsule(0.16, 0.52), shirt, Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.78)), Vector3(0, 0.25, 0)), "Shirt")
	for i in 4:
		var y := 0.1 + i * 0.085
		Toon.add(_upper, Toon.ball(0.016, 6, 10), gold, Transform3D(Basis(), Vector3(0, y, -0.125 + absf(y - 0.25) * 0.05)))
	# Collar points either side of the neck.
	for side: float in [-1.0, 1.0]:
		Toon.add(_upper, Toon.box(Vector3(0.1, 0.018, 0.07)), collar,
			Transform3D(Basis(Vector3.UP, side * 0.5) * Basis(Vector3.FORWARD, -side * 0.45) * Basis(Vector3.RIGHT, 0.5), Vector3(side * 0.06, 0.5, -0.07)))
	Toon.add(_upper, Toon.tube(0.055, 0.06, 0.08, 12), skin, Transform3D(Basis(), Vector3(0, 0.53, 0)), "Neck")


func _build_head() -> void:
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, 0.68, 0)
	_upper.add_child(_head)
	var skin := Toon.mat(pc(3), 3.5, 0.0, 0.0, 0.1)
	var hair := Toon.mat(pc(6), 3.5, 0.1, 0.0, 0.25)
	var white := Toon.mat(pc(7), 2.0, 0.0, 0.0, 0.0)
	var ink := Toon.mat(pc(1), 0.0, 0.0, 0.0, 0.0)
	var brass := Toon.mat(pc(13), 2.5, 0.5, 0.15, 0.3)
	var lens := Toon.mat(pc(14), 1.5, 0.3, 0.0, 0.2)
	var mouth := Toon.mat(pc(15), 2.0, 0.0, 0.0, 0.0)
	var tongue := Toon.mat(Color("e0505a"), 1.5, 0.0, 0.0, 0.0)
	Toon.add(_head, Toon.ball(0.15, 16, 28), skin, Transform3D(Basis().scaled(Vector3(1.0, 1.04, 0.98)), Vector3.ZERO), "Skull")
	for side: float in [-1.0, 1.0]:
		Toon.add(_head, Toon.ball(0.035, 8, 12), skin, Transform3D(Basis().scaled(Vector3(0.5, 1.0, 0.8)), Vector3(side * 0.148, -0.01, 0.01)))
	# The mane: a white cap over the back and spikes radiating out.
	_mane = Node3D.new()
	_mane.name = "Mane"
	_mane.position = Vector3(0, 0.03, 0.04)
	_head.add_child(_mane)
	Toon.add(_mane, Toon.ball(0.16, 12, 22), hair, Transform3D(Basis().scaled(Vector3(1.05, 1.0, 0.9)), Vector3(0, 0.01, 0.03)))
	for s: Array in SPIKES:
		var d: Vector3 = (s[0] as Vector3).normalized()
		var length: float = s[1]
		var y_axis := d
		var x_axis := y_axis.cross(Vector3.BACK if absf(d.z) < 0.9 else Vector3.UP).normalized()
		var z_axis := x_axis.cross(y_axis)
		var b := Basis(x_axis, y_axis, z_axis).scaled(Vector3(1.0, 1.0, 0.55))
		Toon.add(_mane, Toon.tube(0.0, 0.065, length, 10), hair, Transform3D(b, d * (0.1 + length * 0.5)))
	# Goggles over wide eyes, angry lids.
	for side: float in [-1.0, 1.0]:
		var c := Vector3(side * 0.066, 0.035, -0.128)
		var face_turn := Basis(Vector3.UP, -side * 0.35)
		var rim := TorusMesh.new()
		rim.inner_radius = 0.046
		rim.outer_radius = 0.062
		rim.rings = 24
		rim.ring_segments = 8
		Toon.add(_head, rim, brass, Transform3D(face_turn * Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 0, -0.012)))
		var ring := TorusMesh.new()
		ring.inner_radius = 0.04
		ring.outer_radius = 0.047
		Toon.add(_head, ring, lens, Transform3D(face_turn * Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 0, -0.008)))
		Toon.add(_head, Toon.ball(0.044, 10, 16), white, Transform3D(face_turn * Basis().scaled(Vector3(1, 1, 0.45)), c))
		var pupil := Node3D.new()
		pupil.position = c + face_turn * Vector3(side * -0.006, -0.004, -0.02)
		_head.add_child(pupil)
		Toon.add(pupil, Toon.ball(0.014, 6, 10), ink)
		_pupils.append(pupil)
		var lid := Node3D.new()
		lid.position = c + face_turn * Vector3(0, 0.03, -0.016)
		lid.basis = face_turn
		_head.add_child(lid)
		Toon.add(lid, Toon.soft_box(Vector3(0.11, 0.04, 0.03), 3.0), hair, Transform3D(Basis(), Vector3(0, 0.02, -0.004)), "Brow")
		_lids.append(lid)
	# The long pointed nose.
	Toon.add(_head, Toon.tube(0.0, 0.034, 0.17, 12), skin, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 - 0.3), Vector3(0, -0.005, -0.2)), "Nose")
	# Mouth (scaled open and shut), tongue and teeth.
	_mouth = Node3D.new()
	_mouth.position = Vector3(0, -0.112, -0.118)
	_head.add_child(_mouth)
	Toon.add(_mouth, Toon.ball(0.062, 10, 18), mouth, Transform3D(Basis().scaled(Vector3(1.3, 0.8, 0.5)), Vector3.ZERO))
	Toon.add(_mouth, Toon.ball(0.03, 8, 12), tongue, Transform3D(Basis().scaled(Vector3(1.1, 0.7, 0.6)), Vector3(0, -0.025, -0.01)))
	# The flared mustache over it and the soul patch under it.
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array([Vector3(side * 0.005, -0.05, -0.17), Vector3(side * 0.09, -0.06, -0.155),
			Vector3(side * 0.19, -0.04, -0.11), Vector3(side * 0.27, 0.0, -0.07)])
		var path := Toon.smooth_path(pts, 5)
		var radii: Array = []
		for i in path.size():
			var k := float(i) / (path.size() - 1)
			radii.append(lerpf(0.042, 0.006, k * k))
		Toon.add(_head, Toon.sweep(path, radii, 10), hair)
		# Jagged tufts off the bottom edge.
		for j in 2:
			var at := Vector3(side * (0.11 + j * 0.07), -0.075 + j * 0.012, -0.14 + j * 0.03)
			Toon.add(_head, Toon.tube(0.0, 0.022, 0.07, 8), hair, Transform3D(Basis(Vector3.FORWARD, side * (2.4 + j * 0.3)), at))
	Toon.add(_head, Toon.tube(0.0, 0.022, 0.05, 8), hair, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, -0.168, -0.1)), "SoulPatch")


func _build_arms() -> void:
	var shirt := Toon.mat(pc(9), 3.0, 0.0, 0.0, 0.1)
	var skin := Toon.mat(pc(3), 3.0, 0.0, 0.0, 0.0)
	for i in 2:
		var arm := ToonArm.new()
		arm.upper_len = 0.27
		arm.fore_len = 0.27
		arm.radius = 0.042
		add_child(arm)
		arm.build(shirt)
		Toon.add(arm.hand, Toon.ball(0.048, 8, 14), skin, Transform3D(Basis().scaled(Vector3(1.0, 0.75, 1.2)), Vector3(0, 0, -0.04)))
		Toon.add(arm.hand, Toon.capsule(0.016, 0.06), skin, Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3((-1.0 if i == 0 else 1.0) * -0.035, 0.02, -0.04)))
		_arms.append(arm)


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	var dt := minf(delta, 0.05)
	var steer: float = state.steer
	var target := Vector2(0.05, steer * 0.15)
	if state.drifting:
		target = Vector2(0.12, state.drift_dir * 0.25)
	if state.boosting:
		target.x = -0.18
	if state.spinning:
		target = Vector2(sin(t * 13.0), cos(t * 13.0)) * 0.25
	for e: String in state.events:
		match e:
			"land":
				_tilt_v.x += 3.0
				_bob_v -= 2.5
				_mane_v.y -= 3.0
			"hop":
				_bob_v += 2.0
			"bump":
				_tilt_v.y += randf_range(-4.0, 4.0)
				_mane_v += Vector2(randf_range(-3, 3), randf_range(-3, 3))
			"boost":
				_tilt_v.x -= 4.0
				_mane_v.y += 2.0
	_tilt_v += (110.0 * (target - _tilt) - 9.0 * _tilt_v) * dt
	_tilt += _tilt_v * dt
	_bob_v += (-220.0 * _bob - 9.0 * _bob_v) * dt
	_bob += _bob_v * dt
	_mane_v += (-200.0 * _mane_off - 6.0 * _mane_v) * dt
	_mane_off += _mane_v * dt
	_yaw = lerpf(_yaw, -steer * 0.35 - (state.drift_dir * 0.25 if state.drifting else 0.0), minf(dt * 7.0, 1.0))

	# The face eases toward the expression.
	var goal: Array = FACES.get(expression, FACES["neutral"])
	for i in 5:
		_face[i] = lerpf(_face[i], goal[i], minf(dt * 14.0, 1.0))
	var cackle := ArloBotDriver.hold(trick, 0.05, 0.2, 0.8, 0.95)
	var taunt := maxf(ArloBotDriver.hold(cheer, 0.05, 0.2, 0.85, 1.0), cackle)
	var open: float = _face[2]
	if taunt > 0.0:
		open = lerpf(open, 0.65 + 0.35 * absf(sin(t * 15.0)), taunt)   # cackling
	_mouth.scale = Vector3(_face[3], 0.25 + open * 0.95, 1.0)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_lids[i].position.y = 0.035 + 0.03 + _face[0] - 0.005 * open
		_lids[i].rotation.z = side * float(_face[1])
		var look := Vector3.ZERO
		if expression == "dizzy":
			look = Vector3(sin(t * 9.0 + i), cos(t * 9.0 + i), 0) * 0.012
		_pupils[i].scale = Vector3.ONE * float(_face[4])
		_pupils[i].position = Vector3(side * 0.066, 0.035, -0.128) + Basis(Vector3.UP, -side * 0.35) * Vector3(side * -0.006, -0.004, -0.02) + look

	var shake := sin(t * 24.0) * 0.1 if expression == "angry" else 0.0
	_upper.rotation = Vector3(-_tilt.x + 0.2 * taunt + sin(t * 15.0) * 0.03 * taunt, 0.0, -_tilt.y)
	_head.position.y = 0.68 + _bob * 0.1
	_head.rotation = Vector3(-_bob * 0.5 + 0.25 * taunt, _yaw + shake, sin(t * 7.0) * 0.15 if expression == "dizzy" else 0.0)
	_mane.rotation = Vector3(_mane_off.y * 0.2, 0.0, _mane_off.x * 0.2)
	_mane.scale = Vector3.ONE * (1.0 + _bob * 0.4 + 0.22 * cackle + 0.04 * cackle * sin(t * 30.0))

	# Hands on the wheel, or flung wide for his taunt.
	var grips := grip_points()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var goal_p: Vector3 = grips[i].lerp(Vector3(side * 0.5, 0.72 + sin(t * 15.0) * 0.02, -0.05), taunt)
		var sh := _upper.global_transform * Vector3(side * 0.16, 0.44, 0.0)
		var pole := global_transform.basis * Vector3(side * 0.8, -0.7, 0.4)
		_arms[i].reach(sh, global_transform * goal_p, sh + pole)


func _on_cheer() -> void:
	express("excited", cheer_time + 0.3)


func _on_trick() -> void:
	express("excited", trick_time + 0.2)
	say("attack")   # (his cackle)


## Stood up in the seat, turning a slow circle.
func _trick_motion(p: float) -> Transform3D:
	var up := Vector3(0, 0.16 * ArloBotDriver.hold(p, 0.0, 0.18, 0.8, 1.0), 0)
	return Transform3D(Basis(), up) * spin_about(Vector3(0, 0.4, 0), Basis(Vector3.UP, TAU * smoothstep(0.05, 0.95, p)))


func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY
