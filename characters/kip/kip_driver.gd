extends RigDriver
## Kip, the silent little shepherd from Small Round World: a kid in an
## oversized hooded poncho with a bell. Genderless and silent (they/them):
## they react only with their body and the bell, never a voice or a mouth.
##
## Trick: their spin, arms out and the poncho flaring. Victory pose: up on
## the seat for the Cheer animation from their own game.

const KIP := preload("res://characters/kip/kip.glb")
## (Feet are this far below the hips when standing: how far to rise for the cheer.)
const STAND := 0.2

var _ap: AnimationPlayer
var _anim_w := 0.0
var _flare := 0.0


func _init() -> void:
	model_scene = KIP
	model_scale = 0.84
	root_bone = "Hips"
	seat_bone = "Hips"
	spine_bones = ["Spine", "Chest"]
	upper_bones = ["LeftUpperArm", "RightUpperArm"]
	fore_bones = ["LeftLowerArm", "RightLowerArm"]
	hand_bones = ["LeftHand", "RightHand"]
	thigh_bones = ["LeftUpperLeg", "RightUpperLeg"]
	shin_bones = ["LeftLowerLeg", "RightLowerLeg"]
	foot_bones = ["LeftFoot", "RightFoot"]
	thigh_dir = Vector3(0.3, 0.0, -1.0)
	shin_dir = Vector3(0.15, -0.15, -1.0)
	foot_dir = Vector3(0.15, 0.95, -0.35)
	seat_offset = Vector3(0, 0.02, -0.12)   # (little: scooted up to the wheel)
	palm = 0.04
	max_stretch = 1.35
	trick_time = 0.65
	cheer_time = 2.0   # (two rounds of the 1 s Cheer)
	cheer_gap = 1.2


func _setup() -> void:
	# The same soft toon their own game gives them.
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m:
				mi.set_surface_override_material(i, SoftToon.mat(m.albedo_color.srgb_to_linear()))
	_ap = _model.find_children("*", "AnimationPlayer", true, false)[0]
	_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func _lean_by(lean: float) -> float:
	return lean * 0.7 + 0.2   # (leaning in to reach)


func _flail_hand(side: float) -> Vector3:
	return Vector3(0.4 * side, 0.6 + sin(t * 17.0 + side) * 0.1, -0.05)


func _hand_for(_i: int, side: float, hand: Vector3) -> Vector3:
	return hand.lerp(Vector3(0.5 * side, 0.32, -0.12), hold(trick, 0.0, 1.0, 0.2))


func _rise() -> float:
	return STAND * _anim_w


func _trick_motion(p: float) -> Transform3D:
	var spin := spin_about(Vector3(0, 0, seat_offset.z), Basis(Vector3.UP, TAU * 2.0 * ease_cheer(p)))
	return Transform3D(Basis(), Vector3(0, 0.22 * sin(p * PI), 0)) * spin


func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _extra_pose(delta: float) -> void:
	_anim_w = move_toward(_anim_w, 1.0 if cheer >= 0.0 else 0.0, delta * 5.0)
	# The poncho lifts when they spin, fly or go fast.
	var want := 0.0
	if trick >= 0.0:
		want = 0.45
	elif _state.get("spinning", false):
		want = 0.4
	elif _state.get("airborne", false):
		want = 0.22
	elif _state.get("boosting", false):
		want = 0.12
	_flare = lerpf(_flare, want, minf(delta * 9.0, 1.0))


func _apply() -> void:
	super._apply()
	var flare: int = _idx["Flare"]
	if _anim_w > 0.001:
		# Blend to the Cheer animation from their game.
		var mine := {}
		for i in _skel.get_bone_count():
			mine[i] = [_skel.get_bone_pose_position(i), _skel.get_bone_pose_rotation(i)]
		_ap.active = true
		_ap.play("Cheer")
		_ap.seek(fmod(maxf(cheer, 0.0) * cheer_time, 1.0), true)
		_ap.active = false
		var up := _skel_inv.basis * Vector3(0, _rise(), 0)
		for i: int in mine:
			var at := _skel.get_bone_pose_position(i)
			if i == int(_idx["Hips"]):
				at += up
			_set_bone(i, (mine[i][0] as Vector3).lerp(at, _anim_w), (mine[i][1] as Quaternion).slerp(_skel.get_bone_pose_rotation(i), _anim_w))
	_skel.set_bone_pose_scale(flare, Vector3(1.0 + _flare, 1.0 - _flare * 0.25, 1.0 + _flare))
