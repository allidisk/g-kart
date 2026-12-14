extends DevDriver
## Hendrix: the instigator. He does not cause the chaos, he gets a rise out of
## everyone else and watches: as little effort as possible, and a smirk.

var _claps := 0


func _init() -> void:
	who = "hendrix"
	energy = 0.35
	trick_time = 1.05
	cheer_time = 3.0


func _on_trick() -> void:
	pass


func _trick_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _on_cheer() -> void:
	_claps = 0


func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _act(_state: Dictionary, _delta: float) -> void:
	# Trick: does not bother. A stretch, a huge yawn, a look at his wrist.
	if trick >= 0.0:
		var yawn := _hold(trick, 0.0, 0.18, 0.52, 0.66)
		var watch := _hold(trick, 0.6, 0.72, 0.92, 1.0)
		pitch += 0.22 * yawn
		head += Vector3(0.3 * yawn - 0.3 * watch, 0.25 * watch, 0.0)
		for i in 2:
			_reach(i, _by_shoulder(i, Vector3(0.1, 0.3, 0.02)), yawn, Vector3(-1.0 if i == 0 else 1.0, 0.2, 0.3))
		_reach(0, Vector3(-0.06, 0.22, -0.23), watch, Vector3(-1, -0.5, 0))
		held_face = "yawn" if yawn > 0.35 else "neutral"
	# Victory: a slow clap, then a tiny wave. "Aw. So close."
	if cheer >= 0.0:
		var clap := _hold(cheer, 0.0, 0.08, 0.56, 0.62)
		var wave := _hold(cheer, 0.6, 0.68, 0.94, 1.0)
		held_face = "smug"
		pitch += 0.1
		var beat := cheer / 0.56 * 3.0   # (three claps)
		var gap := 0.11 * pow(absf(cos(PI * beat)), 0.7)
		if clap > 0.5 and _claps < 3 and beat > _claps + 0.5:
			_claps += 1
			Sfx.at(self, "dev_clap", 0.0, 1.0, true)
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			_reach(i, Vector3(s * (0.042 + gap), 0.22, -0.22), clap, Vector3(s, -0.5, 0.1))
		head.x -= 0.1 * clap * (1.0 - gap * 5.0)
		_little_wave(wave)
	elif _gloat_t > 0.0 and trick < 0.0:   # (his item got someone: no idea who did that)
		held_face = "smug"
		_little_wave(_hold(1.3 - _gloat_t, 0.0, 0.15, 1.1, 1.3))


func _little_wave(w: float) -> void:
	head += Vector3(0.0, 0.0, -0.24) * w
	_reach(1, _by_shoulder(1, Vector3(0.04 + 0.03 * sin(t * 13.0), 0.12, -0.17)), w, Vector3(1, -1, 0))
