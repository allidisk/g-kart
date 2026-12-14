extends DevDriver
## Elec: started G-Block. Never in a hurry, always in a good mood; he would
## rather have a nice time than win.

func _init() -> void:
	who = "elec"
	energy = 0.7
	trick_time = 1.0
	cheer_time = 3.2
	cheer_gap = 0.3


func _on_trick() -> void:
	express("happy", trick_time)


func _trick_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _act(_state: Dictionary, _delta: float) -> void:
	head.x += 0.05 * sin(t * 4.6)   # (there is always a beat going)
	# Trick: hands behind his head, floating along.
	var chill := _hold(trick, 0.0, 0.18, 0.82, 1.0)
	if chill > 0.0:
		pitch += 0.42 * chill
		lift += 0.07 * chill
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			_reach(i, Vector3(s * 0.12, look.torso + 0.16, 0.14), chill, Vector3(s, 0.35, -0.1))
	# Victory: nodding along, one hand swaying in the air.
	var vibe := _hold(cheer, 0.0, 0.1, 0.9, 1.0)
	if vibe > 0.0:
		held_face = "happy"
		pitch += 0.12 * vibe
		head += Vector3(0.14 * sin(t * 4.6), 0.0, 0.08 * sin(t * 2.3)) * vibe
		side += 0.07 * sin(t * 2.3) * vibe
		_reach(1, _by_shoulder(1, Vector3(0.05 + 0.08 * sin(t * 2.3), 0.31, -0.06)), vibe, Vector3(1, -0.3, 0))
