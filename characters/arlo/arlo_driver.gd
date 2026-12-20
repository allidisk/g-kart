extends ArloBotDriver
## Arlo, from Arlo the Robot: a teen robot with a red CRT head about a third
## of his height, cool angry slanted digital eyes and a smirk, two swept-back
## wire antennae with gold bulbs, a slim red oval torso with his glowing
## yellow core, long thin blue limbs, white mitts and chunky yellow sneakers
## (Arlo 3's approved look). His victory pose (the user's design): he hops
## out of his seat over the wheel and flops onto the hood, lying on his side,
## head propped on one hand, bored. He stays there while he's finished. His
## ramp trick (the user's design): he spins round to
## face the camera behind him and strikes a slick athletic pose, one arm
## thrust out pointing, the other fist on his hip, leaning into it.


func _init() -> void:
	pal = [
		[0, 0, 1], [3, 0, 1], [6, 1, 1], [7, 4, 3], [1, 1, 4], [2, 3, 7], [4, 5, 7], [5, 2, 0],
		[7, 5, 0], [7, 7, 3], [2, 2, 3], [4, 4, 5], [6, 6, 7], [7, 7, 7], [2, 7, 7],
	]
	casing = pc(3)
	casing_dark = pc(2)
	casing_light = pc(4)
	wire = pc(12)
	bulb = pc(9)
	arm_col = pc(6)
	mitt_col = pc(14)
	head_size = Vector3(0.44, 0.34, 0.32)
	head_y = 0.52
	screen_size = Vector2(0.36, 0.27)
	antennae = [
		[Vector3(-0.09, 0.16, 0.03), Vector3(-0.19, 0.37, 0.13)],
		[Vector3(0.05, 0.16, 0.05), Vector3(0.03, 0.42, 0.15)],
	]
	bulb_r = 0.038
	shoulders = [Vector3(-0.11, 0.3, -0.01), Vector3(0.11, 0.3, -0.01)]
	arm_len = Vector2(0.14, 0.14)
	sit = Vector3(0, 0.04, -0.2)
	arm_r = 0.022
	mitt_r = 0.055
	cheer_time = 1.4
	cheer_gap = -1.0   # (he lies on the hood until the race is over)
	trick_time = 0.9
	face_neutral = "cool"
	face_blink = "blink"
	face_for = {"determined": "cool", "smug": "smug", "happy": "happy", "excited": "excited", "angry": "angry",
		"wince": "wince", "shocked": "shocked", "dizzy": "xeyes", "sad": "sad"}
	# 16 x 12 screens. cool / wink / blink / xeyes are Arlo 3's own; the rest
	# are drawn the same way for the race.
	var top := ["3 1*14 3", "1 D D 1*13", "1 D 1*14"]
	var foot := "3 1*14 3"
	faces = {
		"cool": top + ["1*2 F F 1*8 F F 1*2", "1*2 F*4 1*4 F*4 1*2", "1*2 F*5 1*2 F*5 1*2", "1*3 F*4 1*2 F*4 1*3",
			"1*16", "1*16", "1*11 F 1*4", "1*6 F*5 1*5", foot],
		"wink": top + ["1*12 F F 1*2", "1*3 F*4 1*3 F*4 1*2", "1*2 F 1*4 F 1 F*5 1*2", "1*9 F*4 1*3",
			"1*16", "1*16", "1*11 F 1*4", "1*6 F*5 1*5", foot],
		"blink": top + ["1*16", "1*16", "1*2 F*5 1*2 F*5 1*2", "1*16", "1*16", "1*16", "1*11 F 1*4", "1*6 F*5 1*5", foot],
		"xeyes": top + ["1*4 F 1 F 1*3 F 1 F 1*3", "1*5 F 1*5 F 1*4", "1*4 F 1 F 1*3 F 1 F 1*3", "1*16", "1*16",
			"1*4 F*9 1*3", "1*4 F 1 F 1 F 1 F 1 F 1*3", "1*4 F*9 1*3", foot],
		"smug": top + ["1*16", "1*2 F*4 1*4 F*4 1*2", "1*3 F*3 1*4 F*3 1*3", "1*16",
			"1*16", "1*16", "1*12 F 1*3", "1*7 F*5 1*4", foot],
		"happy": top + ["1*3 F*3 1*4 F*3 1*3", "1*2 F 1*3 F 1*2 F 1*3 F 1*2", "1*16", "1*16",
			"1*16", "1*16", "1*4 F 1*6 F 1*4", "1*5 F*6 1*5", foot],
		"excited": top + ["1*3 F*3 1*4 F*3 1*3", "1*2 F 1*3 F 1*2 F 1*3 F 1*2", "1*16", "1*16",
			"1*16", "1*4 F*8 1*4", "1*4 F 1 1 1 1 1 1 F 1*4", "1*5 F*6 1*5", foot],
		"angry": top + ["1*16", "1*2 F F 1*8 F F 1*2", "1*2 F*5 1*2 F*5 1*2", "1*3 F*4 1*2 F*4 1*3",
			"1*16", "1*4 F*8 1*4", "1*4 F 1 F 1 F 1 F 1 1*4", "1*4 F*8 1*4", foot],
		"wince": top + ["1*2 F 1*10 F 1*2", "1*3 F F 1*6 F F 1*3", "1*2 F 1*10 F 1*2", "1*16",
			"1*16", "1*4 F*8 1*4", "1*4 F 1 F 1 F 1 F 1 1*4", "1*4 F*8 1*4", foot],
		"shocked": top + ["1*3 F*3 1*4 F*3 1*3", "1*3 F*3 1*4 F*3 1*3", "1*3 F*3 1*4 F*3 1*3", "1*16",
			"1*7 F F 1*7", "1*6 F 1 1 F 1*6", "1*7 F F 1*7", "1*16", foot],
		"sad": top + ["1*5 F F 1*2 F F 1*5", "1*3 F*4 1*2 F*4 1*3", "1*2 F*4 1*4 F*4 1*2", "1*16",
			"1*16", "1*16", "1*5 F*6 1*5", "1*4 F 1*6 F 1*4", foot],
		# Victory: lying on the hood, half-lidded and unimpressed.
		"bored": top + ["1*16", "1*16", "1*2 F*4 1*4 F*4 1*2", "1*3 F*3 1*4 F*3 1*3",
			"1*16", "1*16", "1*16", "1*6 F*5 1*5", foot],
	}


func _build_body() -> void:
	var red := Toon.mat(pc(3), 3.5, 0.15, 0.0, 0.2)
	var blue := Toon.mat(pc(6), 2.5, 0.0, 0.0, 0.0)
	var metal := Toon.mat(pc(12), 2.5, 0.1, 0.0, 0.1)
	var core := Toon.mat(pc(9), 2.5, 0.4, 0.9, 0.4)
	var shoe := Toon.mat(pc(9), 3.5, 0.1, 0.0, 0.2)
	var sole := Toon.mat(pc(10), 2.5, 0.0, 0.0, 0.0)
	# Slim oval torso, his core glowing in the front.
	Toon.add(upper, Toon.ball(0.14, 14, 24), red, Transform3D(Basis().scaled(Vector3(0.85, 1.08, 0.78)), Vector3(0, 0.2, 0)), "Torso")
	Toon.add(upper, Toon.ball(0.042, 10, 16), core, Transform3D(Basis().scaled(Vector3(1, 1, 0.6)), Vector3(0.02, 0.22, -0.105)), "Core")
	# Thin legs, knees up, chunky sneakers on the kart floor; and a second
	# pair stretched out for lying on the hood (shown in his victory pose).
	_sit_legs = Node3D.new()
	add_child(_sit_legs)
	_lie_legs = Node3D.new()
	_lie_legs.visible = false
	add_child(_lie_legs)
	for side: float in [-1.0, 1.0]:
		var hip := Vector3(side * 0.07, 0.05, -0.02)
		_leg(_sit_legs, hip, Vector3(side * 0.09, 0.09, -0.15), Vector3(side * 0.09, -0.05, -0.21), -0.1, blue, metal, shoe, sole)
	# (Lying on his left side: the under leg straight, the top one bent forward.)
	_leg(_lie_legs, Vector3(-0.07, 0.05, -0.02), Vector3(-0.07, -0.12, -0.03), Vector3(-0.07, -0.27, -0.01), 0.0, blue, metal, shoe, sole)
	_leg(_lie_legs, Vector3(0.07, 0.05, -0.02), Vector3(0.07, -0.05, -0.15), Vector3(0.06, -0.21, -0.11), 0.3, blue, metal, shoe, sole)


func _leg(parent: Node3D, hip: Vector3, knee: Vector3, ankle: Vector3, toe: float, blue: Material, metal: Material, shoe: Material, sole: Material) -> void:
	limb(parent, [hip, knee, ankle], 0.024, blue)
	Toon.add(parent, Toon.ball(0.03, 8, 12), metal, Transform3D(Basis(), knee))
	Toon.add(parent, Toon.soft_box(Vector3(0.13, 0.09, 0.22), 3.0), shoe, Transform3D(Basis(Vector3.RIGHT, toe), ankle + Vector3(0, -0.035, -0.05)), "Shoe")
	Toon.add(parent, Toon.soft_box(Vector3(0.135, 0.03, 0.225), 4.0), sole, Transform3D(Basis(Vector3.RIGHT, toe), ankle + Vector3(0, -0.08, -0.045)))


# --- Victory: out of the seat and lounging on the hood, bored --------------------------

var _sit_legs: Node3D
var _lie_legs: Node3D
## 0..1: hopping out onto the hood (1 = lying there).
var _lounge := 0.0
## Where the top of the hood is, in seat space (found when he finishes).
var _hood := Vector3.ZERO
var _hood_known := false


func _on_cheer() -> void:
	pass


func _cheer_face(f: String) -> String:
	if _cool > 0.4:
		return "wink"
	if _lounge > 0.6:
		return "blink" if fmod(t, 4.0) < 0.25 else "bored"
	return f


func _pose(state: Dictionary, dt: float) -> void:
	_cool = hold(trick, 0.18, 0.32, 0.7, 0.85)
	if _cool > 0.0:
		# Leaning into the pose, head cocked at the camera.
		upper.rotation.z += 0.22 * _cool
		upper.rotation.x -= 0.1 * _cool
		head.rotation.z -= 0.25 * _cool
		head.rotation.y += 0.25 * _cool
	if state.get("finished", false):
		if not _hood_known:
			_hood_known = true
			_find_hood()
		_lounge = move_toward(_lounge, 1.0, dt / cheer_time)
	else:
		_lounge = 0.0
		_hood_known = false
	_lie_legs.visible = _lounge > 0.55
	_sit_legs.visible = not _lie_legs.visible
	if _lounge > 0.0:
		transform = _seat_xf * _lounge_xf(_lounge)
		var lie := smoothstep(0.55, 0.85, _lounge)
		# Settled: no swaying, head lolled onto his hand, antennae drooping.
		upper.rotation = upper.rotation.lerp(Vector3.ZERO, lie)
		head.rotation = head.rotation.lerp(Vector3(0.0, -0.15, 0.3 + 0.03 * sin(t * 1.3)), lie)
		for a in _ants:
			a.rotation = a.rotation.lerp(Vector3(0.5, 0.0, 0.2), lie)


## Where he is on his way out (k = 0..1), in seat space: up, an arc over the
## wheel, rolling onto his left side, and down onto the hood.
func _lounge_xf(k: float) -> Transform3D:
	var go := smoothstep(0.1, 0.7, k)
	var roll := smoothstep(0.3, 0.75, k)
	var rest := Vector3(_hood.x + 0.1, _hood.y + 0.1, _hood.z - 0.12)
	var at := Vector3.ZERO.lerp(rest, go) + Vector3(0, 0.45 * sin(go * PI) + 0.08 * hold(k, 0.0, 0.1, 0.1, 0.3), 0)
	# (A little settling bounce as he lands.)
	at.y -= 0.03 * sin(clampf((k - 0.7) / 0.3, 0.0, 1.0) * PI)
	return Transform3D(Basis(Vector3.BACK, PI * 0.5 * roll), at)


## The top of the kart's nose, ahead of the wheel (any body): the highest
## point of its meshes out front, in seat space.
func _find_hood() -> void:
	_hood = Vector3(0, -0.05, -0.75)
	if kart_body == null:
		return
	var to_seat := (get_parent() as Node3D).global_transform * _seat_xf
	var inv := to_seat.affine_inverse()
	var top := -INF
	for n in kart_body.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if is_ancestor_of(mi) or not mi.is_visible_in_tree():
			continue
		var box: AABB = inv * mi.global_transform * mi.get_aabb()
		var c := box.get_center()
		# Out in front of the wheel, across the middle, not a wheel.
		if c.z > -0.55 or absf(c.x) > 0.3 or box.size.x > 1.2 or mi.name.contains("Wheel") or mi.name.contains("Tyre"):
			continue
		if box.end.y > top and box.end.y < 0.4:
			top = box.end.y
			_hood = Vector3(0.0, top, clampf(c.z, -1.0, -0.6))


func hand_targets(grips: Array[Vector3]) -> Array[Vector3]:
	if _cool > 0.0:
		# Right arm thrust out pointing (at the camera once he's turned), left fist on his hip.
		return [grips[0].lerp(Vector3(-0.2, 0.16, 0.02), _cool), grips[1].lerp(Vector3(0.36, 0.38, -0.12), _cool)]
	if _lounge > 0.0:
		# Off the wheel; lying down, the under hand props his head, the other rests on his hip.
		var lie := smoothstep(0.5, 0.8, _lounge)
		var air := [grips[0].lerp(Vector3(-0.2, 0.3, -0.1), smoothstep(0.0, 0.2, _lounge)), grips[1].lerp(Vector3(0.2, 0.3, -0.1), smoothstep(0.0, 0.2, _lounge))]
		return [(air[0] as Vector3).lerp(Vector3(-0.21, 0.44, -0.04), lie), (air[1] as Vector3).lerp(Vector3(0.13, 0.08, -0.07), lie)]
	return grips


# --- Ramp trick: turn to the camera and pose ----------------------------------------

var _cool := 0.0


func _trick_motion(p: float) -> Transform3D:
	# Round to face backward, hold the pose, then round the rest of the way.
	var yaw := PI * smoothstep(0.0, 0.25, p) + PI * smoothstep(0.75, 1.0, p)
	var lift := Vector3(0, 0.12 * sin(clampf(p, 0.0, 1.0) * PI), 0)
	return Transform3D(Basis(), lift) * spin_about(Vector3(0, 0.3, 0), Basis(Vector3.UP, yaw))


func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY
