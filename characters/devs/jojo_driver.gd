extends DevDriver
## Jojo: energetic, easygoing, gets on with most people. The cowlick floats
## half a beat behind his head.

var _lick: Node3D
var _lick_home := Vector3.ZERO
var _lick_off := Vector3.ZERO
var _lick_v := Vector3.ZERO


func _init() -> void:
	who = "jojo"
	energy = 1.0
	trick_time = 0.85
	cheer_time = 1.9


func _act(_state: Dictionary, _delta: float) -> void:
	# Trick: an air-guitar solo, spinning (the spin is the base _trick_motion).
	var solo := _hold(trick, 0.0, 0.12, 0.86, 1.0)
	if solo > 0.0:
		pitch += 0.2 * solo
		head.x += 0.25 * solo + sin(t * 26.0) * 0.14 * solo   # (headbanging)
		lift += 0.06 * solo
		_reach(0, Vector3(-0.33, 0.24, -0.16), solo, Vector3(-0.4, -1.0, 0.0))
		_reach(1, Vector3(0.05, 0.09 + sin(t * 34.0) * 0.055, -0.19), solo, Vector3(1.0, -0.3, 0.4))
	# Victory: "eyyy": a shot from each hand, then both at once, sat well back.
	var cool := _hold(cheer, 0.0, 0.1, 0.9, 1.0)
	if cool > 0.0:
		pitch += 0.14 * cool
		head += Vector3(0.1, 0.0, 0.16 * sin(cheer * TAU)) * cool
		held_face = "happy"
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			var shots := [0.2, 0.62] if i == 1 else [0.4, 0.62]
			var out := 0.35
			for at: float in shots:
				out = maxf(out, _hold(cheer, at - 0.08, at, at + 0.14, at + 0.22))
			if cheer > 0.62:
				out = 1.0
			_reach(i, Vector3(s * 0.15, 0.3 + 0.05 * out, -0.14 - 0.22 * out), cool, Vector3(s, -0.6, 0.2))


func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _after(_state: Dictionary, delta: float) -> void:
	if _lick == null:
		_lick = _head.get_node("Cowlick")
		_lick_home = _lick.position
	var dt := minf(delta, 0.03)
	var pull := Vector3(_side_v * 0.05, -_jolt * 0.07 + sin(t * 2.6) * 0.008 + lift * 0.4, 0.0)
	_lick_v += ((pull - _lick_off) * 90.0 - _lick_v * 7.0) * dt
	_lick_off = (_lick_off + _lick_v * dt).limit_length(0.1)
	_lick.position = _lick_home + _lick_off + Vector3(0, 0.012, 0)
	_lick.rotation.z = _lick_off.x * 4.0 + sin(t * 2.6 + 0.8) * 0.06
