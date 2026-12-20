extends ArloBotDriver
## Zip, from Arlo the Robot: Arlo's small, loyal sidekick. A green CRT head
## about half his height with huge cyan eyes and pink cheeks, one wire
## antenna with an orange ball, a little round green body with a grey belly
## plate, stubby metal limbs, white mitts and orange rocket boots (Arlo 3's
## approved look). His victory pose is his act-clear cheer: eyes shut in
## happy arcs, mitts up, hopping on his boot jets. His ramp trick (the
## user's pick): a rocket hover spin, lifting out of the seat on his boot
## jets and spinning round in the air before dropping back in.

var _flames: Array[Node3D] = []


func _init() -> void:
	pal = [
		[0, 0, 1], [0, 2, 1], [2, 5, 1], [4, 7, 3], [4, 1, 0], [7, 3, 0], [7, 6, 2], [2, 2, 3],
		[4, 4, 5], [6, 6, 7], [7, 7, 7], [3, 6, 7], [7, 3, 5], [7, 7, 3], [1, 2, 4],
	]
	casing = pc(3)
	casing_dark = pc(2)
	casing_light = pc(4)
	wire = pc(9)
	bulb = pc(6)
	arm_col = pc(9)
	mitt_col = pc(11)
	head_size = Vector3(0.4, 0.33, 0.32)
	head_y = 0.39
	screen_size = Vector2(0.34, 0.285)
	antennae = [[Vector3(0.02, 0.155, 0.03), Vector3(-0.01, 0.31, 0.08)]]
	bulb_r = 0.035
	shoulders = [Vector3(-0.09, 0.15, -0.01), Vector3(0.09, 0.15, -0.01)]
	arm_len = Vector2(0.1, 0.1)
	arm_r = 0.02
	mitt_r = 0.05
	sit = Vector3(0, 0.12, -0.25)
	cheer_time = 1.6
	trick_time = 0.8
	face_neutral = "happy"
	face_blink = "blink"
	face_for = {"determined": "focus", "smug": "smug", "happy": "grin", "excited": "joy", "angry": "angry",
		"wince": "ouch", "shocked": "shocked", "dizzy": "ouch", "sad": "sad"}
	# 12 x 10 screens. happy / joy / ouch are Zip's own; the rest are drawn the
	# same way for the race.
	var top := "3 1*10 3"
	var eyes := ["1 1 C C 1 1 1 1 C C 1 1", "1 C B C C 1 1 C B C C 1", "1 C C C C 1 1 C C C C 1",
		"1 C C C C 1 1 C C C C 1", "1 1 C C 1 1 1 1 C C 1 1"]
	var cheeks := "1 D 1*8 D 1"
	faces = {
		"happy": [top] + eyes + [cheeks, "1*4 C 1 1 C 1*4", "1*5 C C 1*5", top],
		"joy": [top, "1*12", "1 1 C C 1 1 1 1 C C 1 1", "1 C 1 1 C 1 1 C 1 1 C 1", "1*12",
			"1*12", cheeks, "1*3 C*6 1*3", "1*4 C D D C 1*4", top],
		"ouch": [top, "1*12", "1 1 C 1 1 1 1 1 1 C 1 1", "1 1 1 C C 1 1 C C 1 1 1", "1 1 C 1 1 1 1 1 1 C 1 1",
			"1*12", cheeks, "1*5 C C 1*5", "1*4 C 1 1 C 1*4", top],
		"blink": [top, "1*12", "1*12", "1 C C C C 1 1 C C C C 1", "1*12", "1*12", cheeks,
			"1*4 C 1 1 C 1*4", "1*5 C C 1*5", top],
		"grin": [top] + eyes + [cheeks, "1*3 C*6 1*3", "1*4 C D D C 1*4", top],
		"focus": [top, "1*12", "1*12", "1 C B C C 1 1 C B C C 1", "1 C C C C 1 1 C C C C 1",
			"1 1 C C 1 1 1 1 C C 1 1", cheeks, "1*4 C*4 1*4", "1*12", top],
		"smug": [top, "1*12", "1*12", "1 C C C C 1 1 C C C C 1", "1 C C C C 1 1 C C C C 1",
			"1 1 C C 1 1 1 1 C C 1 1", cheeks, "1*8 C 1*3", "1*4 C*4 1*4", top],
		"angry": [top, "1 C C 1*6 C C 1", "1 1 1 C C 1 1 C C 1 1 1", "1 C C C C 1 1 C C C C 1",
			"1 1 C C 1 1 1 1 C C 1 1", "1*12", cheeks, "1*4 C*4 1*4", "1*3 C 1*4 C 1*3", top],
		"shocked": [top] + eyes + ["1*12", "1*5 C C 1*5", "1*5 C C 1*5", top],
		"sad": [top, "1*12", "1 1 C C 1 1 1 1 C C 1 1", "1 C C C C 1 1 C C C C 1", "1 C C C C 1 1 C C C C 1",
			"1 1 C C 1 1 1 1 C C 1 1", cheeks, "1*5 C C 1*5", "1*4 C 1 1 C 1*4", top],
	}


func _build_body() -> void:
	var green := Toon.mat(pc(3), 3.5, 0.15, 0.0, 0.2)
	var plate := Toon.mat(pc(10), 2.5, 0.1, 0.0, 0.1)
	var metal := Toon.mat(pc(9), 2.5, 0.1, 0.0, 0.1)
	var boot := Toon.mat(pc(6), 3.5, 0.15, 0.0, 0.2)
	var nozzle := Toon.mat(pc(8), 2.5, 0.0, 0.0, 0.0)
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = pc(14)
	flame.emission_enabled = true
	flame.emission = pc(7)
	flame.emission_energy_multiplier = 2.0
	# A little round body with a grey belly plate.
	Toon.add(upper, Toon.ball(0.105, 14, 24), green, Transform3D(Basis().scaled(Vector3(1.0, 0.95, 0.92)), Vector3(0, 0.12, 0)), "Torso")
	Toon.add(upper, Toon.ball(0.062, 10, 16), plate, Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.4)), Vector3(0, 0.11, -0.085)), "Belly")
	# Stubby legs and rocket boots.
	for side: float in [-1.0, 1.0]:
		var hip := Vector3(side * 0.05, 0.05, -0.02)
		var knee := Vector3(side * 0.065, 0.04, -0.09)
		var ankle := Vector3(side * 0.065, -0.03, -0.12)
		limb(self, [hip, knee, ankle], 0.021, metal)
		var at := ankle + Vector3(0, -0.025, -0.035)
		Toon.add(self, Toon.soft_box(Vector3(0.1, 0.08, 0.17), 3.0), boot, Transform3D(Basis(), at), "Boot")
		Toon.add(self, Toon.tube(0.022, 0.03, 0.04, 10), nozzle, Transform3D(Basis(), at + Vector3(0, -0.055, 0.04)))
		var f := Node3D.new()
		f.position = at + Vector3(0, -0.08, 0.04)
		add_child(f)
		Toon.add(f, Toon.tube(0.024, 0.0, 0.12, 10), flame, Transform3D(Basis(), Vector3(0, -0.05, 0)))
		f.visible = false
		_flames.append(f)


# --- Victory: the cheer, hopping on his boot jets -------------------------------------

var _joy := 0.0


func _cheer_face(f: String) -> String:
	return "joy" if _joy > 0.3 or _hover > 0.3 else f


func _pose(state: Dictionary, _dt: float) -> void:
	_joy = hold(cheer, 0.0, 0.12, 0.85, 1.0)
	_hover = hold(trick, 0.0, 0.15, 0.8, 1.0)
	var jets: bool = _joy > 0.2 or _hover > 0.1 or state.get("boosting", false)
	for i in _flames.size():
		_flames[i].visible = jets
		_flames[i].scale = Vector3.ONE * (0.8 + 0.35 * absf(sin(t * 31.0 + i * 1.7)))
	if _joy > 0.0:
		head.rotation.z += sin(t * 9.0) * 0.12 * _joy
		upper.rotation.x += 0.1 * _joy


func hand_targets(grips: Array[Vector3]) -> Array[Vector3]:
	if _hover > 0.0:
		# Mitts out to the sides for balance.
		return [grips[0].lerp(Vector3(-0.24, 0.16, -0.02), _hover), grips[1].lerp(Vector3(0.24, 0.16, -0.02), _hover)]
	if _joy <= 0.0:
		return grips
	# Both mitts thrown up, waving.
	var w := sin(t * 14.0) * 0.05
	return [grips[0].lerp(Vector3(-0.2 + w, 0.3, -0.04), _joy), grips[1].lerp(Vector3(0.2 - w, 0.3, -0.04), _joy)]


# --- Ramp trick: the rocket hover spin ----------------------------------------------

var _hover := 0.0


func _trick_motion(p: float) -> Transform3D:
	var lift := Vector3(0, 0.38 * hold(p, 0.0, 0.2, 0.75, 1.0), 0)
	return Transform3D(Basis(), lift) * spin_about(Vector3(0, 0.2, 0), Basis(Vector3.UP, TAU * smoothstep(0.12, 0.88, p)))


func _cheer_motion(p: float) -> Transform3D:
	# Two little hops on the jets.
	var h := absf(sin(p * TAU)) * 0.12 * hold(p, 0.0, 0.08, 0.9, 1.0)
	return Transform3D(Basis(), Vector3(0, h, 0))
