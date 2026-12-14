extends Driver
## Robin, the Herder, from Small Round World: a tall, ageless shepherd of
## stars (they/them). Starlight eyes, long flowing silver-to-nebula hair and a
## worn coat whose inside is a universe of its own. Built in code like their
## own game builds them (its scripts/lighthouse/robin.gd; same shapes and
## colours), sat down and scaled to fit a kart. One hand on the wheel, the
## other always on the crook with its lantern.
##
## Trick: a twirl with the coat flung open, so the universe shows. Victory
## pose: the crook raised high, its lantern blazing, coat wide.

const SCALE := 0.55
## Their hips' height in their own game's units (the seat is there).
const HIP := 1.62
const SKIN := Color(0.86, 0.64, 0.5)
const COAT := Color(0.5, 0.41, 0.33)
const UNDER := Color(0.22, 0.22, 0.34)
const BOOTS := Color(0.3, 0.22, 0.18)
const WOOD := Color(0.48, 0.34, 0.22)
const HAIR_ROOT := Color(0.94, 0.94, 0.98)
const HAIR_MID := Color(0.42, 0.5, 0.98)
const HAIR_END := Color(0.6, 0.3, 0.9)
const EYES := Color(0.85, 0.93, 1.0)
const WARM := Color(1.0, 0.78, 0.42)
const METAL := Color(0.25, 0.22, 0.25)
const NECK := 2.9
const ARM := 0.56   # each half of the arm

var _rig: Node3D       # their own game's units, hips at the origin
var _torso: Node3D
var _head: Node3D
var _coat: Array[Node3D] = []
var _arms: Array = []    # [upper, fore, hand] nodes: left, right
var _locks: Array = []   # [pivot, sway, how much the wind takes it]
var _eyes: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _crook: Node3D
var _lantern: Node3D
var _glass_mat: StandardMaterial3D
var _dust: CPUParticles3D

var _lean := 0.0
var _side := 0.0
var _look := 0.0
var _open := 0.0
var _wind := 0.0
var _flail := 0.0
var _jolt := 0.0
var _act := Vector3.ZERO
var _face := [0.0, 0.0, 1.0]

## [lean back, head pitch (+ = down), sit up]
const BODY := {
	"neutral": [0.0, 0.0, 0.0], "determined": [-0.12, 0.08, 0.0], "smug": [0.12, -0.14, 0.0],
	"happy": [0.06, -0.08, 0.04], "excited": [0.0, -0.14, 0.1], "angry": [-0.16, 0.14, 0.05],
	"wince": [0.08, 0.22, 0.0], "shocked": [0.2, -0.2, 0.18], "dizzy": [0.08, 0.0, 0.0], "sad": [-0.1, 0.36, -0.08],
}
## Brows and eyes only (no mouth): [brow tilt (+ = worried, - = cross), brow lift, eye height].
const FACE := {
	"neutral": [0.0, 0.0, 1.0], "determined": [-0.28, -0.015, 0.8], "smug": [0.05, 0.02, 0.55],
	"happy": [0.1, 0.03, 0.4], "excited": [0.1, 0.05, 1.25], "angry": [-0.5, -0.03, 0.75],
	"wince": [0.3, -0.02, 0.2], "shocked": [0.15, 0.08, 1.45], "dizzy": [0.35, 0.02, 0.6], "sad": [0.5, 0.0, 0.7],
}


func _init() -> void:
	trick_time = 0.85
	cheer_time = 2.2
	cheer_gap = 1.2


func _ready() -> void:
	_rig = Node3D.new()
	_rig.scale = Vector3.ONE * SCALE
	add_child(_rig)
	_torso = Node3D.new()
	_rig.add_child(_torso)
	_build_lap()
	_build_coat()
	_build_head()
	for side: float in [-1.0, 1.0]:
		_build_arm(side)
	_build_crook()
	_build_dust()


func _build_lap() -> void:
	# The dark under-robe over the knees, boots out the end.
	for side: float in [-1.0, 1.0]:
		var path := Toon.smooth_path(PackedVector3Array([Vector3(0.1 * side, 0.12, 0.1), Vector3(0.17 * side, 0.2, -0.45),
			Vector3(0.2 * side, 0.1, -0.85), Vector3(0.2 * side, -0.32, -1.2)]), 5)
		var radii: Array = []
		for i in path.size():
			radii.append(lerpf(0.24, 0.17, float(i) / path.size()))
		Toon.add(_rig, Toon.sweep(path, radii, 12), SoftToon.mat(UNDER), Transform3D.IDENTITY, "Robe")
		var boot := SoftToon.part(_rig, Toon.ball(0.14), BOOTS, Vector3(0.2 * side, -0.4, -1.28))
		boot.scale = Vector3(1.0, 1.3, 0.8)
	SoftToon.part(_torso, Toon.tube(0.2, 0.27, 1.25), UNDER, Vector3(0, 0.6, 0))


## The coat in two halves that overlap at the back, so each can swing open.
func _build_coat() -> void:
	var profile := PackedVector2Array([Vector2(0.66, HIP - 0.34), Vector2(0.52, HIP + 0.02), Vector2(0.43, HIP + 0.35),
		Vector2(0.39, 2.3), Vector2(0.37, 2.62), Vector2(0.26, 2.86), Vector2(0.15, 2.98)])
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://characters/robin/universe_coat.gdshader")
	mat.set_shader_parameter(&"cloth", COAT)
	mat.set_shader_parameter(&"hem_band", HIP - 0.34 - NECK + 2.75 + 0.09)   # (the darker hem, moved up with it)
	for half: float in [1.0, -1.0]:
		var pivot := Node3D.new()
		pivot.position.y = NECK - HIP
		_torso.add_child(pivot)
		var mesh := MeshInstance3D.new()
		mesh.mesh = _lathe(profile, -0.9 * half, (PI - 0.22) * half, 18)
		mesh.material_override = mat
		pivot.add_child(mesh)
		_coat.append(pivot)
	var collar := TorusMesh.new()
	collar.inner_radius = 0.12
	collar.outer_radius = 0.24
	SoftToon.part(_torso, collar, COAT.darkened(0.15), Vector3(0, 2.95 - HIP, 0))


func _lathe(profile: PackedVector2Array, from: float, to: float, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in segments:
		var a0 := lerpf(from, to, float(s) / segments)
		var a1 := lerpf(from, to, float(s + 1) / segments)
		if to < from:
			var swap := a0
			a0 = a1
			a1 = swap
		for i in profile.size() - 1:
			var p := _ring(profile[i], a0)
			var q := _ring(profile[i], a1)
			var r := _ring(profile[i + 1], a1)
			var u := _ring(profile[i + 1], a0)
			for v: Vector3 in [p, r, q, p, u, r]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _ring(point: Vector2, angle: float) -> Vector3:
	return Vector3(sin(angle) * point.x, point.y - NECK, cos(angle) * point.x)


func _build_head() -> void:
	_head = Node3D.new()
	_head.position.y = 3.22 - HIP
	_torso.add_child(_head)
	var skull := SoftToon.part(_head, Toon.ball(0.28), SKIN, Vector3.ZERO)
	skull.scale = Vector3(1.0, 1.05, 1.0)
	SoftToon.part(_head, Toon.ball(0.04), SKIN.darkened(0.06), Vector3(0, -0.04, -0.28))
	for side: float in [-1.0, 1.0]:
		_eyes.append(Toon.add(_head, Toon.ball(0.042), SoftToon.glow(EYES, 2.5), Transform3D(Basis(), Vector3(0.1 * side, 0.04, -0.245))))
		_brows.append(SoftToon.part(_head, Toon.box(Vector3(0.1, 0.02, 0.03)), HAIR_ROOT.darkened(0.1), Vector3(0.1 * side, 0.13, -0.245)))
		var cheek := SoftToon.part(_head, Toon.ball(0.05), SKIN.lerp(Color(0.95, 0.55, 0.5), 0.5), Vector3(0.15 * side, -0.07, -0.22))
		cheek.scale = Vector3(1.0, 0.6, 0.4)
	var cap := SoftToon.part(_head, Toon.ball(0.31), HAIR_ROOT, Vector3(0, 0.145, 0.1))   # (a touch further back than at home, so their eyes still show at kart size)
	cap.scale = Vector3(1.08, 1.0, 1.08)
	var mat := StandardMaterial3D.new()
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.roughness = 1.0
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# A full curtain of locks down the back and sides.
	var count := 15
	for i in count:
		var a := lerpf(-2.05, 2.05, float(i) / (count - 1))
		var out := Vector3(sin(a), 0, cos(a))
		var root := Vector3(0, 0.12 + 0.08 * cos(a), 0.05) + out * 0.27
		var length := 1.75 - 0.3 * absf(a) / 2.05 + 0.1 * sin(i * 2.3)
		var wave := 0.05 + 0.02 * sin(i * 1.7)
		var points := PackedVector3Array()
		for k in 6:
			var u := k / 5.0
			points.append(root + out * (0.1 * sin(u * PI * 0.9) + 0.2 * u) + Vector3.DOWN * length * u
				+ out.cross(Vector3.UP) * wave * sin(u * 7.0 + i))
		_add_lock(points, 0.085, mat, 0.04, 0.55 + 0.45 * maxf(cos(a), 0.0))
	# Over the shoulders in front, and the sweep across the face.
	for side: float in [-1.0, 1.0]:
		_add_lock(PackedVector3Array([Vector3(0.24 * side, 0.14, -0.06), Vector3(0.33 * side, -0.15, -0.12),
			Vector3(0.36 * side, -0.5, -0.2), Vector3(0.35 * side, -0.9, -0.28), Vector3(0.34 * side, -1.3, -0.33)]), 0.08, mat, 0.04, 0.12)
	_add_lock(PackedVector3Array([Vector3(0.12, 0.3, -0.08), Vector3(0.0, 0.22, -0.27), Vector3(-0.13, 0.1, -0.3),
		Vector3(-0.23, -0.08, -0.26), Vector3(-0.28, -0.35, -0.19), Vector3(-0.31, -0.75, -0.2)]), 0.07, mat, 0.015, 0.0)


func _add_lock(points: PackedVector3Array, width: float, mat: Material, sway: float, wind: float) -> void:
	var pivot := Node3D.new()
	pivot.position = points[0]
	_head.add_child(pivot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 18
	var sides := 7
	var rings: Array = []
	for s in steps + 1:
		var u := float(s) / steps
		var p := _along(points, u) - points[0]
		var ahead := (_along(points, minf(u + 0.02, 1.0)) - _along(points, maxf(u - 0.02, 0.0))).normalized()
		var flat := Vector3(p.x + points[0].x, 0, p.z + points[0].z)
		if flat.length() < 0.01:
			flat = Vector3.BACK
		var across := ahead.cross(flat.normalized()).normalized()
		var outward := across.cross(ahead).normalized()
		var size := width * (0.75 + 0.5 * sin(u * PI * 0.8)) * (1.0 - 0.85 * pow(u, 4.0))
		var colour := HAIR_ROOT.lerp(HAIR_MID, smoothstep(0.2, 0.6, u)) if u < 0.6 else HAIR_MID.lerp(HAIR_END, (u - 0.6) / 0.4)
		var ring: Array = []
		for k in sides:
			var a := TAU * k / sides
			var offset := across * cos(a) * size * 1.5 + outward * sin(a) * size * 0.7
			ring.append([p + offset, offset.normalized(), colour])
		rings.append(ring)
	for s in steps:
		for k in sides:
			var c := [rings[s][k], rings[s][(k + 1) % sides], rings[s + 1][(k + 1) % sides], rings[s + 1][k]]
			for j: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(c[j][2])
				st.set_normal(c[j][1])
				st.add_vertex(c[j][0])
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	mesh.material_override = mat
	pivot.add_child(mesh)
	_locks.append([pivot, sway, wind])


static func _along(points: PackedVector3Array, u: float) -> Vector3:
	var span := u * (points.size() - 1)
	var i := clampi(int(span), 0, points.size() - 2)
	return points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], span - i)


func _build_arm(side: float) -> void:
	var upper := Node3D.new()
	upper.position = Vector3(0.36 * side, 2.72 - HIP, 0)
	_torso.add_child(upper)
	SoftToon.part(upper, Toon.ball(0.14), COAT, Vector3.ZERO)
	SoftToon.part(upper, Toon.tube(0.14, 0.125, ARM), COAT, Vector3(0, -ARM * 0.5, 0))
	var fore := Node3D.new()
	_torso.add_child(fore)
	SoftToon.part(fore, Toon.ball(0.125), COAT, Vector3.ZERO)
	SoftToon.part(fore, Toon.tube(0.125, 0.135, ARM - 0.06), COAT, Vector3(0, -(ARM - 0.06) * 0.5, 0))
	var hand := SoftToon.part(_torso, Toon.ball(0.1), SKIN, Vector3.ZERO)
	_arms.append([upper, fore, hand])


## The crook, its lantern hanging from the hook (held in the right hand).
func _build_crook() -> void:
	_crook = Node3D.new()
	_torso.add_child(_crook)
	var low := -0.95
	var high := 1.5
	SoftToon.part(_crook, Toon.tube(0.045, 0.05, high - low, 10), WOOD, Vector3(0, (high + low) / 2.0, 0))
	var hook := PackedVector3Array()
	var radii: Array = []
	for i in 13:
		var a := PI * i / 12.0
		hook.append(Vector3(0, high + sin(a) * 0.24, -(1.0 - cos(a)) * 0.24))
		radii.append(0.048)
	Toon.add(_crook, Toon.sweep(hook, radii, 10), SoftToon.mat(WOOD))
	_lantern = Node3D.new()
	_lantern.position = hook[-1]
	_crook.add_child(_lantern)
	SoftToon.part(_lantern, Toon.ball(0.05), WOOD, Vector3.ZERO)
	SoftToon.part(_lantern, Toon.tube(0.012, 0.012, 0.16, 6), METAL, Vector3(0, -0.08, 0))
	for y: float in [-0.16, -0.46]:
		var plate := SoftToon.part(_lantern, Toon.box(Vector3(0.22, 0.04, 0.22)), METAL, Vector3(0, y, 0))
		plate.rotation.y = PI / 4.0
	_glass_mat = SoftToon.glow(WARM, 1.6).duplicate()
	Toon.add(_lantern, Toon.ball(0.135), _glass_mat, Transform3D(Basis(), Vector3(0, -0.31, 0)))


## Stardust off the ends of their hair.
func _build_dust() -> void:
	_dust = CPUParticles3D.new()
	_dust.amount = 10
	_dust.lifetime = 1.1
	_dust.local_coords = false
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(0.2, 0.18, 0.06)
	_dust.position = Vector3(0, 0.12, 0.34)
	_dust.direction = Vector3(0, 1, 0)
	_dust.spread = 60.0
	_dust.gravity = Vector3(0, 0.3, 0)
	_dust.initial_velocity_min = 0.1
	_dust.initial_velocity_max = 0.4
	_dust.scale_amount_min = 0.5
	_dust.scale_amount_max = 1.2
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(1, 0))
	_dust.scale_amount_curve = fade
	_dust.mesh = Toon.ball(0.018, 4, 6)
	_dust.material_override = SoftToon.glow(Color(0.72, 0.62, 1.0), 1.8)
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dust)


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	var k := minf(delta * 8.0, 1.0)
	var want: Array = BODY.get(expression, BODY["neutral"])
	_act = _act.lerp(Vector3(want[0], want[1], want[2]), minf(delta * 10.0, 1.0))
	var drift: float = state.drift_dir if state.drifting else 0.0
	_lean = lerpf(_lean, -0.2 if state.boosting else (0.06 if state.drifting else -0.06), k)
	_side = lerpf(_side, float(state.steer) * 0.2 + drift * 0.14, k)
	_look = lerpf(_look, float(state.steer) * 0.5 + drift * 0.35, k)
	_flail = lerpf(_flail, 1.0 if state.spinning else 0.0, minf(delta * 10.0, 1.0))
	_jolt = move_toward(_jolt, 1.0 if "land" in state.events or "bump" in state.events else 0.0, delta * (60.0 if "land" in state.events else 4.0))
	_wind = lerpf(_wind, clampf(float(state.speed_ratio), 0.0, 1.4) * 0.45 + (0.35 if state.boosting else 0.0), minf(delta * 4.0, 1.0))

	var raise := RigDriver.hold(cheer, 0.0, 1.0, 0.16)
	var twirl := RigDriver.hold(trick, 0.0, 1.0, 0.18)
	# The coat: breezes open with speed, flung wide for the twirl and the pose.
	var open := 0.06 + 0.22 * _wind + 0.3 * _flail + (0.25 if state.airborne else 0.0)
	open = maxf(open, maxf(twirl * 1.35, raise * 1.15))
	_open = lerpf(_open, open, minf(delta * 12.0, 1.0))
	var flap := _open + sin(t * (3.0 + _wind * 9.0)) * (0.02 + 0.05 * _wind)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var wide := maxf(flap - 0.3, 0.0)   # (flung open: swept right back and spread like wings)
		_coat[i].basis = Basis.from_scale(Vector3(1.0 + 0.85 * wide, 1.0, 1.0)) * Basis.from_euler(Vector3(0.12 * wide, s * (flap * 0.72 + wide * 0.75), -s * (flap * 0.2 + wide * 0.12)))

	var lean := lerpf(_lean - _act.x + sin(t * 1.6) * 0.012 + _jolt * 0.08, -0.06, raise)
	_torso.transform = Transform3D(Basis(Vector3.BACK, -_side) * Basis(Vector3.RIGHT, -lean), Vector3(0, _act.z * 0.4, 0))
	var pitch := lerpf(_act.y - _lean * 0.6 + _jolt * 0.1, -0.25, raise)
	var yaw := -_look + sin(t * 23.0) * 0.35 * _flail
	var roll := 0.0
	if expression == "dizzy":
		pitch += sin(t * 7.0) * 0.2
		roll = cos(t * 7.0) * 0.2
	_head.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.BACK, roll)
	_pose_arms(raise, twirl)
	_pose_face(delta)
	_pose_hair()
	_glass_mat.emission_energy_multiplier = 1.5 + 0.2 * sin(t * 5.0) + 2.2 * raise


func _pose_arms(raise: float, twirl: float) -> void:
	var inv := _torso.global_transform.affine_inverse()
	var grip := Vector3(-0.28, 0.4, -0.8)
	if kart_body:
		grip = inv * kart_body.wheel_grip_l.global_position
	grip = grip.lerp(Vector3(-0.75, 1.5 + sin(t * 17.0) * 0.15, -0.2), _flail)
	grip = grip.lerp(Vector3(-1.1, 1.0, -0.25), twirl)
	grip = grip.lerp(Vector3(-0.95, 0.85, -0.45), raise)
	_reach(0, -1.0, grip)
	# Right hand: the crook, upright beside them; held out for the twirl, up high to win.
	var at := Vector3(0.88, 0.6, -0.4)
	at = at.lerp(Vector3(0.8, 1.2 + sin(t * 15.0) * 0.12, -0.35), _flail)
	at = at.lerp(Vector3(1.05, 0.95, -0.3), twirl)
	at = at.lerp(Vector3(0.62, 1.72, -0.42), raise)
	_reach(1, 1.0, at)
	var up := _torso.basis.inverse() * Vector3.UP   # (stays upright as they lean)
	var tilt := Vector3(0.1 + 0.25 * twirl + 0.1 * sin(t * 12.0) * _flail, 0, 0.1 * _wind)
	var hand: Node3D = _arms[1][2]
	_crook.transform = Transform3D(Basis(Quaternion(Vector3.UP, (up + tilt).normalized())), hand.position)
	# The lantern hangs straight down, swinging.
	_lantern.basis = _crook.basis.inverse() * _torso.basis.inverse() * Basis.from_euler(
		Vector3(0.12 * sin(t * 1.4) - 0.35 * _wind, 0, 0.1 * sin(t * 1.1) - _side * 1.2))


## Two-bone arm to `target` (torso space); stretches a touch if it must.
func _reach(i: int, side: float, target: Vector3) -> void:
	var upper: Node3D = _arms[i][0]
	var fore: Node3D = _arms[i][1]
	var hand: Node3D = _arms[i][2]
	var from := upper.position
	var to := target - from
	var s := clampf(to.length() / (ARM * 2.0) * 1.01, 1.0, 1.25)
	var a := ARM * s
	var dist := clampf(to.length(), 0.1, a * 2.0 - 0.002)
	var dir := to.normalized()
	var pole := Vector3(side * 0.45, -1.0, 0.3)
	var perp := (pole - dir * pole.dot(dir)).normalized()
	var ca := dist / (2.0 * a)
	var elbow := from + (dir * ca + perp * sqrt(maxf(1.0 - ca * ca, 0.0))) * a
	var wrist := from + dir * dist
	upper.basis = Basis(Quaternion(Vector3.DOWN, (elbow - from).normalized())) * Basis.from_scale(Vector3(1, s, 1))
	fore.transform = Transform3D(Basis(Quaternion(Vector3.DOWN, (wrist - elbow).normalized())) * Basis.from_scale(Vector3(1, s, 1)), elbow)
	hand.position = wrist


func _pose_face(delta: float) -> void:
	var f: Array = FACE.get(expression, FACE["neutral"])
	var k := minf(delta * 14.0, 1.0)
	for i in 3:
		_face[i] = lerpf(_face[i], f[i], k)
	var blink := 0.12 if fmod(t, 3.7) < 0.12 else 1.0
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_brows[i].rotation.z = -(0.12 + _face[0]) * side if _face[0] > 0.0 else (0.12 * -1.0 - _face[0]) * side
		_brows[i].position.y = 0.13 + _face[1]
		_eyes[i].scale = Vector3(1.0, maxf(_face[2] * blink, 0.1), 1.0)


## Drifts like a nebula when still, streams out behind at speed.
func _pose_hair() -> void:
	for i in _locks.size():
		var pivot: Node3D = _locks[i][0]
		var sway: float = _locks[i][1]
		var wind: float = _locks[i][2] * _wind
		pivot.rotation = Vector3(sin(t * (0.7 + _wind * 5.0) + i * 1.3) * sway * (1.0 + _wind) - wind * 0.95, 0.0,
			sin(t * (0.55 + _wind * 4.0) + i * 0.9) * sway * 0.8 - _side * 0.6 * _locks[i][2])


func _trick_motion(p: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(0, 0.3 * sin(p * PI), 0)) * Transform3D(Basis(Vector3.UP, TAU * ease_cheer(p)), Vector3.ZERO)


func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY
