class_name RigDriver
extends Driver
## Base for drivers made from a rigged model (Kip, Swat, Construction): sits
## the skeleton in the kart and poses it in code every frame. The spine leans
## and springs with the driving, the head looks into turns, the legs reach
## for the pedals and the arms hold the wheel (two-bone IK). Subclasses name
## the bones in _init and bend the pose for tricks and victory poses with the
## hooks at the bottom.
##
## All posing is in driver space: hips at the origin, forward -Z, right +X.

var model_scene: PackedScene
var model_scale := 0.8
## Bones that stay put under everything else (posed only by `rise`).
var root_bone := ""
## The bone that sits on the seat.
var seat_bone := ""
## Bottom to top; each leans a bit further than the last.
var spine_bones: Array[String] = []
var neck_bone := "Neck"
var head_bone := "Head"
## [left, right] each.
var upper_bones: Array[String] = []
var fore_bones: Array[String] = []
var hand_bones: Array[String] = []
var thigh_bones: Array[String] = []
var shin_bones: Array[String] = []
var foot_bones: Array[String] = []
## How far short of the wheel the wrist stops (the palm fills the rest).
var palm := 0.07
## Arms may stretch this much to reach (short cartoon arms).
var max_stretch := 1.0
var thigh_dir := Vector3(0.16, 0.08, -1.0)
var shin_dir := Vector3(0.05, -0.5, -1.0)
var foot_dir := Vector3(0.08, 0.75, -0.65)
## Where the hips sit, from the seat marker.
var seat_offset := Vector3.ZERO

## Body language per expression: [lean back (+) / forward (-), head pitch
## (+ = down), head roll, sit up (+) / sink (-)].
const BODY := {
	"neutral": [0.0, 0.0, 0.0, 0.0],
	"determined": [-0.18, 0.15, 0.0, 0.0],
	"smug": [0.2, -0.22, 0.22, 0.0],
	"happy": [0.1, -0.12, 0.0, 0.1],
	"excited": [0.05, -0.2, 0.0, 0.25],
	"angry": [-0.25, 0.25, 0.0, 0.15],
	"wince": [0.1, 0.3, 0.15, 0.2],
	"shocked": [0.3, -0.3, 0.0, 0.5],
	"dizzy": [0.1, 0.0, 0.0, 0.0],
	"sad": [-0.12, 0.5, 0.1, -0.3],
}

var _model: Node3D
var _skel: Skeleton3D
var _skel_x := Transform3D()        # skeleton -> driver space
var _skel_inv := Transform3D()
var _rest: Array[Transform3D] = []  # local rest per bone
var _parent: PackedInt32Array = []
var _idx := {}                      # bone name -> index
var _g := {}                        # bone index -> pose this frame, driver space
var _upper_len := 0.3
var _fore_len := 0.3
var _foot_rel: Array[Transform3D] = []   # foot relative to its shin (leg-IK rigs park feet at the root)

var _lean := 0.0
var _lean_v := 0.0
var _side := 0.0
var _side_v := 0.0
var _look := 0.0
var _pitch := 0.0
var _kick := 0.0
var _flail := 0.0
var _jolt := 0.0
var _act := Vector4.ZERO
var _act_v := Vector4.ZERO
var _state := {}


func _ready() -> void:
	_model = model_scene.instantiate()
	_model.scale = Vector3.ONE * model_scale
	_model.rotation.y = PI   # (the models face +Z)
	add_child(_model)
	for ap: AnimationPlayer in _model.find_children("*", "AnimationPlayer", true, false):
		ap.stop()
		ap.active = false
	_skel = _model.find_children("*", "Skeleton3D", true, false)[0]
	for i in _skel.get_bone_count():
		_idx[_skel.get_bone_name(i)] = i
		_rest.append(_skel.get_bone_rest(i))
		_parent.append(_skel.get_bone_parent(i))
	_skel_x = global_transform.affine_inverse() * _skel.global_transform
	_model.position = seat_offset - (_skel_x * _skel.get_bone_global_rest(_idx[seat_bone])).origin
	_skel_x = global_transform.affine_inverse() * _skel.global_transform
	_skel_inv = _skel_x.affine_inverse()
	var at := func(b: String) -> Vector3: return (_skel_x * _skel.get_bone_global_rest(_idx[b])).origin
	_upper_len = (at.call(upper_bones[0]) as Vector3).distance_to(at.call(fore_bones[0]))
	_fore_len = (at.call(fore_bones[0]) as Vector3).distance_to(at.call(hand_bones[0]))
	for i in foot_bones.size():
		_foot_rel.append(_skel.get_bone_global_rest(_idx[shin_bones[i]]).affine_inverse() * _skel.get_bone_global_rest(_idx[foot_bones[i]]))
	_setup()


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	_state = state
	var steer: float = state.steer
	var target_lean := deg_to_rad(-8.0)   # kart posture: sat back
	if state.boosting:
		target_lean = deg_to_rad(-20.0)
	if state.drifting:
		target_lean = deg_to_rad(4.0)
	if state.spinning:
		target_lean = deg_to_rad(-14.0) + sin(t * 20.0) * 0.2
	var target_side: float = steer * 0.22 + (state.drift_dir * 0.18 if state.drifting else 0.0)
	for e: String in state.events:
		match e:
			"hop":
				_lean_v -= 3.0
			"land":
				_lean_v += 5.0
				_jolt = 1.0
			"bump":
				_side_v += randf_range(-6.0, 6.0)
				_jolt = 1.0
			"boost":
				_lean_v -= 6.0
	# (Springs in steps of at most 1/60 s, so low frame rates can't blow them up.)
	var steps := ceili(delta * 60.0)
	var want: Array = BODY.get(expression, BODY["neutral"])
	for i in steps:
		var d := delta / steps
		_lean_v += (90.0 * (target_lean - _lean) - 9.0 * _lean_v) * d
		_lean += _lean_v * d
		_side_v += (110.0 * (target_side - _side) - 10.0 * _side_v) * d
		_side += _side_v * d
		_act_v += (140.0 * (Vector4(want[0], want[1], want[2], want[3]) - _act) - 12.0 * _act_v) * d
		_act += _act_v * d
	_look = lerpf(_look, steer * 0.5 + (state.drift_dir * 0.35 if state.drifting else 0.0), minf(delta * 8.0, 1.0))
	_pitch = lerpf(_pitch, 0.25 if state.boosting else (-0.1 if state.drifting else 0.0), minf(delta * 6.0, 1.0))
	_kick = lerpf(_kick, 1.0 if state.airborne else 0.0, minf(delta * 10.0, 1.0))
	_flail = lerpf(_flail, 1.0 if state.spinning else 0.0, minf(delta * 10.0, 1.0))
	_jolt = move_toward(_jolt, 0.0, delta * 4.0)
	_update_pose(delta)


func _update_pose(delta: float) -> void:
	_g.clear()
	var root: int = _idx[root_bone]
	_g[root] = Transform3D(Basis(), Vector3(0, _act.w * 0.07 + _rise(), 0)) * (_pose_of(_parent[root]) * _rest[root])
	var lean := _lean_by(_lean + sin(t * 2.2) * deg_to_rad(1.5) + _jolt * 0.08 - _act.x)
	var n := spine_bones.size()
	for i in n:
		var share := lerpf(0.6, 1.2, float(i + 1) / n)
		_aim(spine_bones[i], Vector3(_side * share, cos(lean * share), -sin(lean * share)))
	_pose_head()
	for i in 2:
		_pose_leg(i, -1.0 if i == 0 else 1.0)
	var grips := grip_points()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var hand: Vector3 = grips[i]
		if _flail > 0.05:
			hand = hand.lerp(_flail_hand(side), _flail)
		_arm(i, _hand_for(i, side, hand), _pole_for(i, side))
	_extra_pose(delta)
	_apply()


func _pose_head() -> void:
	var head: int = _idx[head_bone]
	var head0 := _pose_of(_parent[head]) * _rest[head]
	var yaw := -_look + sin(t * 23.0) * 0.4 * _flail
	var pitch := _pitch - _jolt * 0.15 - _act.y
	var roll := _side * 0.6 + _act.z
	match expression:
		"angry":   # cross head shake
			yaw += sin(t * 26.0) * 0.2
		"excited":   # bouncy nodding
			pitch += sin(t * 14.0) * 0.12
		"dizzy":   # head lolls in circles
			pitch += sin(t * 7.0) * 0.25
			roll += cos(t * 7.0) * 0.25
	var ypr := _head_by(Vector3(yaw, pitch, roll))
	_g[head] = Transform3D(Basis(Vector3.FORWARD, ypr.z) * Basis(Vector3.UP, ypr.x) * Basis(Vector3.RIGHT, ypr.y) * head0.basis, head0.origin)


func _pose_leg(i: int, side: float) -> void:
	var kick := _kick * (0.35 + 0.15 * sin(t * 18.0 + side))
	var dirs := _leg_by(i, side, Vector3(thigh_dir.x * side, thigh_dir.y + kick, thigh_dir.z),
		Vector3(shin_dir.x * side, shin_dir.y + kick * 0.6, shin_dir.z))
	_aim(thigh_bones[i], dirs[0])
	_aim(shin_bones[i], dirs[1])
	if foot_bones.is_empty():
		return
	var foot: int = _idx[foot_bones[i]]
	var f: Transform3D = _pose_of(_idx[shin_bones[i]]) * _foot_rel[i]
	var toes := Vector3(foot_dir.x * side, foot_dir.y, foot_dir.z)
	if dirs.size() > 2:
		toes = dirs[2]
	_g[foot] = Transform3D(Basis(_turn_to(f.basis.y.normalized(), toes.normalized())) * f.basis, f.origin)


# --- Bones -------------------------------------------------------------------------

## A bone's pose in driver space (unposed ones just follow their parent).
func _pose_of(i: int) -> Transform3D:
	if i < 0:
		return _skel_x
	if not _g.has(i):
		_g[i] = _pose_of(_parent[i]) * _rest[i]
	return _g[i]


func _turn_to(from: Vector3, to: Vector3) -> Quaternion:
	return Quaternion(Vector3.RIGHT, PI) if from.dot(to) < -0.9999 else Quaternion(from, to)


## Point a bone in `direction`, keeping its natural twist.
func _aim(bone: String, direction: Vector3) -> void:
	var i: int = _idx[bone]
	var g0 := _pose_of(_parent[i]) * _rest[i]
	_g[i] = Transform3D(Basis(_turn_to(g0.basis.y.normalized(), direction.normalized())) * g0.basis, g0.origin)


## Two-bone arm: bends the elbow (toward `pole`) so the palm lands on `target`.
func _arm(i: int, target: Vector3, pole: Vector3) -> void:
	var upper: int = _idx[upper_bones[i]]
	var shoulder := (_pose_of(_parent[upper]) * _rest[upper]).origin
	var dir := (target - shoulder).normalized()
	var want := maxf((target - shoulder).length() - palm, 0.05)
	var stretch := clampf(want / (_upper_len + _fore_len) * 1.01, 1.0, max_stretch)
	var a := _upper_len * stretch
	var b := _fore_len * stretch
	var dist := clampf(want, absf(a - b) + 0.005, a + b - 0.002)
	var ca := clampf((a * a + dist * dist - b * b) / (2.0 * a * dist), -1.0, 1.0)
	var perp := (pole - dir * pole.dot(dir)).normalized()
	var elbow := shoulder + (dir * ca + perp * sqrt(1.0 - ca * ca)) * a
	var wrist := shoulder + dir * dist
	_aim(upper_bones[i], elbow - shoulder)
	_aim(fore_bones[i], wrist - elbow)
	var fore: int = _idx[fore_bones[i]]
	_g[fore] = Transform3D((_g[fore] as Transform3D).basis, elbow)
	var hand: int = _idx[hand_bones[i]]
	_aim(hand_bones[i], _hand_dir(i, wrist - elbow))
	_g[hand] = Transform3D((_g[hand] as Transform3D).basis, wrist)


## Curl the fingers of hand `sfx` (bones named Finger + number + sfx).
func curl_fingers(sfx: String, amount: float, axis := Vector3.RIGHT) -> void:
	for b: String in _idx:
		if b.ends_with(sfx) and (b.begins_with("Index") or b.begins_with("Middle") or b.begins_with("Ring") or b.begins_with("Pinky")):
			var i: int = _idx[b]
			_skel.set_bone_pose_rotation(i, (_rest[i].basis.orthonormalized() * Basis(axis, -amount)).get_rotation_quaternion())


func _apply() -> void:
	for i: int in _g:
		var p := _parent[i]
		var local: Transform3D = (_skel_inv if p < 0 else (_pose_of_ro(p)).affine_inverse()) * _g[i]
		_set_bone(i, local.origin, local.basis.orthonormalized().get_rotation_quaternion())


func _pose_of_ro(i: int) -> Transform3D:
	return _g[i]   # (a posed bone's parents are always in _g: _pose_of put them there)


func _set_bone(i: int, at: Vector3, rot: Quaternion) -> void:
	_skel.set_bone_pose_position(i, at)
	_skel.set_bone_pose_rotation(i, rot)


# --- For subclasses ----------------------------------------------------------------

## After the model is in (materials, props).
func _setup() -> void:
	pass


## Extra height of the whole body off the seat (m).
func _rise() -> float:
	return 0.0


func _lean_by(lean: float) -> float:
	return lean


## Head [yaw, pitch, roll].
func _head_by(ypr: Vector3) -> Vector3:
	return ypr


## [thigh direction, shin direction (, toes direction)].
func _leg_by(_i: int, _s: float, thigh: Vector3, shin: Vector3) -> Array[Vector3]:
	return [thigh, shin]


func _flail_hand(side: float) -> Vector3:
	return Vector3(0.36 * side, 0.85 + sin(t * 17.0 + side) * 0.12, -0.1)


func _hand_for(_i: int, _s: float, hand: Vector3) -> Vector3:
	return hand


func _pole_for(_i: int, side: float) -> Vector3:
	return Vector3(side, -0.8, 0.3)


## Which way the hand points (default: on from the forearm).
func _hand_dir(_i: int, forearm: Vector3) -> Vector3:
	return forearm


func _extra_pose(_delta: float) -> void:
	pass


## A window: 0 outside [a, b], 1 inside, easing over `ease_t` at each end.
static func hold(p: float, a: float, b: float, ease_t := 0.12) -> float:
	if p < 0.0:
		return 0.0
	return smoothstep(a, a + ease_t, p) * (1.0 - smoothstep(b - ease_t, b, p))
