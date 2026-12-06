class_name KartAutopilot
extends Node
## Drives the parent kart around a track's centre line. Used for demo
## recordings now, and the start of the CPU racers later. Drifts through
## long bends on its own.

@export var lookahead := 9.0
@export var lane := 0.0  ## metres right of the centre line
## 0 = never drifts. Off for now: CPU drifting needs proper racing lines first.
@export var drift_skill := 0.0

var track: Track
var _drift_hold := 0.0
var _off := -1.0   # last offset (searched near it: overpasses)

@onready var kart: Kart = get_parent()


func _physics_process(delta: float) -> void:
	if track == null:
		return
	var curve := track.curve
	var local := track.to_local(kart.global_position)
	var off := track.closest_offset(local, _off)
	_off = off
	var length := curve.get_baked_length()
	var ahead := fposmod(off + lookahead + kart.speed * 0.25, length)
	var target := track.to_global(track.point_at(ahead, lane))
	var to := target - kart.global_position
	to.y = 0.0
	var fwd := -kart.global_basis.z
	fwd.y = 0.0
	var ang := fwd.signed_angle_to(to.normalized(), Vector3.UP)  # + = target is to the left
	var want := clampf(-ang * 2.6, -1.0, 1.0)
	kart.steer = want
	kart.throttle = 1.0
	# How hard does the road itself bend over the next stretch? (+ = left)
	var bend := _road_dir(off + 4.0).signed_angle_to(_road_dir(off + 24.0), Vector3.UP)
	if drift_skill > 0.0:
		if kart.drifting:
			_drift_hold -= delta
			var keep := absf(bend) > 0.12 and signf(-bend) == kart.drift_dir and want * kart.drift_dir > -0.95
			kart.drift_held = not kart.offroad and (keep or _drift_hold > 0.0)
		else:
			var start := absf(bend) > 0.32 and kart.speed > 14.0 and not kart.airborne
			kart.drift_held = start
			if start:
				_drift_hold = 1.0
	else:
		kart.drift_held = false


func _road_dir(offset: float) -> Vector3:
	var a := track.point_at(offset)
	var b := track.point_at(offset + 2.0)
	var d := b - a
	d.y = 0.0
	return d.normalized()
