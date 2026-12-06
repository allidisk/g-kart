extends Driver
## Share Dude, from Share Simulator. Uses his original model and his game's
## hand-drawn "sketch" materials (tri-tone hatching, boiling outlines), and
## poses his skeleton in code the same way Share Simulator does: aim each
## bone, two-bone IK for the arms. Like Share Simulator's other players, he
## is re-posed only on each new "drawing" (every 2nd frame) so he moves on
## twos like a flipbook.

const MODEL := preload("res://characters/share_dude/share_dude.glb")
const MATERIALS := {
	"Mat_Skin": preload("res://characters/share_dude/share_dude_skin.tres"),
	"Mat_Eyes": preload("res://characters/share_dude/share_dude_eyes.tres"),
	"Mat_Pupils": preload("res://characters/share_dude/share_dude_pupils.tres"),
	"Mat_Outfit": preload("res://characters/share_dude/share_dude_outfit.tres"),
}
const BONES := ["Root", "Spine", "Neck", "Head",
	"UpperArm.L", "Forearm.L", "UpperArm.R", "Forearm.R",
	"Thigh.L", "Shin.L", "Thigh.R", "Shin.R"]
## The model's hips are 1 m up in its T-pose.
const SCALE := 0.8

var _model: Node3D
var _skeleton: Skeleton3D
var _bone: Dictionary = {}
var _rest: Dictionary = {}
var _arm_length := 0.45
var _last_drawing := -1

# Springy pose values (radians unless noted).
var _lean := 0.0
var _lean_v := 0.0
var _side := 0.0
var _side_v := 0.0
var _look := 0.0
var _pitch := 0.0
var _kick := 0.0  # legs up in the air
var _flail := 0.0  # arms up (spun out / big air)
var _jolt := 0.0
var _state: Dictionary = {}

## He emotes with body language only (his face stays as modelled):
## [lean back (+) / forward (-), head pitch (+ = down), head roll, sit up (+) / sink (-)].
const BODY := {
	"neutral": [0.0, 0.0, 0.0, 0.0],
	"determined": [-0.18, 0.15, 0.0, 0.0],
	"smug": [0.2, -0.22, 0.22, 0.0],
	"happy": [0.1, -0.12, 0.0, 0.1],
	"excited": [0.05, -0.2, 0.0, 0.25],
	"angry": [-0.25, 0.25, 0.0, 0.15],
	"wince": [0.1, 0.3, 0.15, 0.2],
	"shocked": [0.3, -0.3, 0.0, 0.35],
	"dizzy": [0.0, 0.0, 0.0, 0.0],
	"sad": [-0.2, 0.5, 0.12, -0.25],
}
var _act := Vector4.ZERO
var _act_v := Vector4.ZERO


func _ready() -> void:
	_model = MODEL.instantiate()
	_model.scale = Vector3.ONE * SCALE
	_model.position.y = -1.0 * SCALE
	add_child(_model)
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m and MATERIALS.has(m.resource_name):
				mi.set_surface_override_material(i, MATERIALS[m.resource_name])
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	for bone_name: String in BONES:
		var idx := _skeleton.find_bone(bone_name)
		_bone[bone_name] = idx
		_rest[idx] = _skeleton.get_bone_rest(idx)
	_arm_length = (_rest[_bone["Forearm.L"]] as Transform3D).origin.length()
	cheer_time = 1.6
	trick_time = 0.9


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	_state = state
	var steer: float = state.steer
	var target_lean := deg_to_rad(-8.0)  # kart posture: sat back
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
	_lean_v += (90.0 * (target_lean - _lean) - 9.0 * _lean_v) * delta
	_lean += _lean_v * delta
	_side_v += (110.0 * (target_side - _side) - 10.0 * _side_v) * delta
	_side += _side_v * delta
	_look = lerpf(_look, steer * 0.5 + (state.drift_dir * 0.35 if state.drifting else 0.0), minf(delta * 8.0, 1.0))
	_pitch = lerpf(_pitch, 0.25 if state.boosting else (-0.1 if state.drifting else 0.0), minf(delta * 6.0, 1.0))
	_kick = lerpf(_kick, 1.0 if state.airborne else 0.0, minf(delta * 10.0, 1.0))
	_flail = lerpf(_flail, 1.0 if state.spinning else 0.0, minf(delta * 10.0, 1.0))
	_jolt = move_toward(_jolt, 0.0, delta * 4.0)
	# Expression body language springs in.
	var want: Array = BODY.get(expression, BODY["neutral"])
	_act_v += (140.0 * (Vector4(want[0], want[1], want[2], want[3]) - _act) - 12.0 * _act_v) * delta
	_act += _act_v * delta
	# Pose on twos, like Share Simulator's flipbook look.
	if SketchClock.drawing != _last_drawing:
		_last_drawing = SketchClock.drawing
		_update_pose()


func _update_pose() -> void:
	var g: Dictionary = {}
	var root := _bone["Root"] as int
	g[root] = _rest[root]
	var lean := _lean + sin(t * 2.2) * deg_to_rad(1.5) + _jolt * 0.08 - _act.x
	var chill := _chill()
	# Cheer: lies right back and has a good laugh (his laugh from Share
	# Simulator: shoulders bouncing, head thrown back, hands on his belly).
	lean = lerpf(lean, deg_to_rad(-42.0) + sin(t * 24.0) * deg_to_rad(5.0), chill)
	# Trick: kicks back for a second, hands behind his head. No big deal.
	var lazy := _lazy()
	lean = lerpf(lean, deg_to_rad(-26.0), lazy)
	_aim("Spine", g, Vector3(_side, cos(lean), -sin(lean)))  # leans into turns (+X = his right)
	_follow("Neck", g)
	var head := _bone["Head"] as int
	var head0: Transform3D = g[_skeleton.get_bone_parent(head)] * _rest[head]
	var yaw := -_look + (sin(t * 23.0) * 0.4 * _flail)
	var pitch := _pitch + _jolt * -0.15 - _act.y
	var roll := _side * 0.6 + _act.z
	pitch = lerpf(pitch, 0.3 + sin(t * 24.0 + 0.6) * 0.08, chill)
	yaw *= 1.0 - chill
	pitch = lerpf(pitch, 0.18, lazy)
	yaw *= 1.0 - lazy
	match expression:
		"angry":  # cross head shake
			yaw += sin(t * 26.0) * 0.2
		"excited":  # bouncy nodding
			pitch += sin(t * 14.0) * 0.12
		"dizzy":  # head lolls in circles
			pitch += sin(t * 7.0) * 0.25
			roll += cos(t * 7.0) * 0.25
	var turn := Basis(Vector3.FORWARD, roll) * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	g[head] = Transform3D(turn * head0.basis, head0.origin)

	# Legs stretched out to the pedals in the nose; they kick up in the air.
	for side: float in [-1.0, 1.0]:
		var sfx := ".L" if side < 0 else ".R"
		var kick := _kick * (0.35 + 0.15 * sin(t * 18.0 + side))
		kick = lerpf(kick, 0.22, chill)  # (feet up, relaxing)
		kick = lerpf(kick, 0.12, lazy)
		_aim("Thigh" + sfx, g, Vector3(0.14 * side, 0.08 + kick, -1.0))
		_aim("Shin" + sfx, g, Vector3(0.05 * side, -0.45 + kick * 0.6, -1.0))

	# Hands on the wheel (or flailing).
	var to_skel := _skeleton.global_transform.affine_inverse()
	var grips := [kart_body.wheel_grip_l.global_position, kart_body.wheel_grip_r.global_position] if kart_body else []
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var sfx := ".L" if side < 0 else ".R"
		var hand: Vector3
		if grips.is_empty():
			hand = Vector3(0.18 * side, 1.3, -0.6)
		else:
			hand = to_skel * (grips[i] as Vector3)
		if _flail > 0.05:
			var up := Vector3(0.45 * side, 2.0 + sin(t * 17.0 + side) * 0.15, -0.1)
			hand = hand.lerp(up, _flail)
		hand = hand.lerp(Vector3(0.12 * side, 0.98, -0.22), chill)  # clutching his belly
		hand = hand.lerp(Vector3(0.1 * side, 1.74, 0.14), lazy)   # (laced behind his head)
		var pole := Vector3(side, -0.8, 0.3).lerp(Vector3(side, 0.4, -0.3), lazy).normalized()
		_arm_ik(sfx, g, hand, pole)
	_apply(g)
	# Pops up in his seat (shocked, excited) or sinks into it (sad).
	_model.position.y = -1.0 * SCALE + _act.w * 0.07


## Bone points in a direction (skeleton space), keeping its rest twist.
func _aim(bone_name: String, g: Dictionary, direction: Vector3) -> void:
	var idx := _bone[bone_name] as int
	var g0: Transform3D = g[_skeleton.get_bone_parent(idx)] * _rest[idx]
	var rot := Quaternion(g0.basis.y.normalized(), direction.normalized())
	g[idx] = Transform3D(Basis(rot) * g0.basis, g0.origin)


func _follow(bone_name: String, g: Dictionary) -> void:
	var idx := _bone[bone_name] as int
	g[idx] = g[_skeleton.get_bone_parent(idx)] * _rest[idx]


## Two-bone arm reach: bends the elbow so the hand lands on the target.
func _arm_ik(sfx: String, g: Dictionary, target: Vector3, pole: Vector3) -> void:
	var upper := _bone["UpperArm" + sfx] as int
	var shoulder: Vector3 = (g[_skeleton.get_bone_parent(upper)] * _rest[upper]).origin
	var to_target := target - shoulder
	var reach := _arm_length * 2.0
	var dist := clampf(to_target.length(), 0.05, reach - 0.001)
	var dir := to_target.normalized()
	var cos_a := clampf((dist * dist) / (2.0 * _arm_length * dist), -1.0, 1.0)
	var perp := (pole - dir * pole.dot(dir)).normalized()
	var elbow := shoulder + (dir * cos_a + perp * sqrt(1.0 - cos_a * cos_a)) * _arm_length
	_aim("UpperArm" + sfx, g, elbow - shoulder)
	var fore := _bone["Forearm" + sfx] as int
	var fore_origin: Vector3 = (g[upper] * _rest[fore]).origin
	_aim("Forearm" + sfx, g, shoulder + dir * dist - fore_origin)


func _apply(g: Dictionary) -> void:
	for idx: int in g:
		var parent := _skeleton.get_bone_parent(idx)
		var local: Transform3D = g[idx] if parent < 0 else (g[parent] as Transform3D).affine_inverse() * g[idx]
		_skeleton.set_bone_pose_position(idx, local.origin)
		_skeleton.set_bone_pose_rotation(idx, local.basis.get_rotation_quaternion())


## How far into the cheer's lie-back he is (0 sat up driving, 1 lying back).
func _chill() -> float:
	if cheer < 0.0:
		return 0.0
	return smoothstep(0.0, 0.18, cheer) * (1.0 - smoothstep(0.82, 1.0, cheer))


## No flip: he just lies back where he sits.
func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _on_cheer() -> void:
	express("happy", cheer_time + 0.3)


## Trick: the lazy lean. How far he's kicked back (0..1).
func _lazy() -> float:
	if trick < 0.0:
		return 0.0
	return smoothstep(0.0, 0.2, trick) * (1.0 - smoothstep(0.8, 1.0, trick))


func _trick_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY
