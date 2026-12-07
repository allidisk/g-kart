class_name KartPark
extends Node
## Point-to-point tracks: after the finish, drives the parent kart to its own
## parking spot in the run-out (by finishing order, so nobody piles up at the
## end), slows down on the way in and stops there.

## Global position to park at.
var target := Vector3.ZERO
var _time := 0.0

@onready var kart: Kart = get_parent()


func _physics_process(delta: float) -> void:
	if kart.frozen:
		return
	_time += delta
	var to := target - kart.global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 1.8 or _time > 15.0:
		kart.throttle = 0.0
		kart.steer = 0.0
		kart.frozen = true   # (coasts the last bit to a stop)
		return
	var fwd := -kart.global_basis.z
	fwd.y = 0.0
	var ang := fwd.signed_angle_to(to.normalized(), Vector3.UP)   # + = target is to the left
	kart.steer = clampf(-ang * 2.2, -1.0, 1.0)
	kart.drift_held = false
	# Ease in: the closer, the slower.
	var want := clampf(dist * 0.7, 4.0, 22.0)
	if kart.speed > want + 2.0:
		kart.throttle = -1.0
	elif kart.speed < want:
		kart.throttle = 1.0
	else:
		kart.throttle = 0.0
