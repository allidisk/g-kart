extends BingitSkater
## The Contestant, from Tingot Clicker: the player. The user says his final
## look is basically his placeholder sprite (assets/characters/contestant/
## idle.png): a big square head with a brown hair cap and two black dot eyes,
## a round teal body with a dark ink outline, and dark shoes. He does have
## arms (the placeholder just doesn't show them): teal sleeves, bare hands.

const TEAL := Color("1aa3b8")
const SKIN := Color("f2c29b")
const HAIR := Color("5a3a22")
const SHOE := Color("1b1b22")

const HEAD_Y := 0.76
const HEAD := Vector3(0.44, 0.38, 0.4)

var _arms: Array[ToonArm] = []
var _shoulders: Array[Node3D] = []
var _ct_eyes: Array = []


func _init() -> void:
	color = TEAL
	height = 1.0
	outline = 4.0
	roundness = 2.4
	rings = [
		[0.0, 0.02, 0.02, 0.0],
		[0.02, 0.16, 0.14, 0.0],
		[0.08, 0.26, 0.22, 0.0],
		[0.25, 0.3, 0.26, 0.0],
		[0.42, 0.28, 0.24, 0.0],
		[0.53, 0.2, 0.18, 0.0],
		[0.58, 0.1, 0.1, 0.0],
		[0.6, 0.02, 0.02, 0.0],
	]
	eye_y = HEAD_Y - 0.03
	eye_spacing = 0.08


## Two plain black dot eyes on the front of his square head. He has no brows
## or mouth, so expressions are all in the eyes: squinting slits, tilted
## angry / sad dots, ^ ^ happy arcs, > < squeezed shut, tall shocked dots,
## and dizzy spirals.
func _add_eyes() -> void:
	var ink := Toon.mat(SHOE, 0.0, 0.0, 0.0, 0.0)
	for side: float in [-1.0, 1.0]:
		var eye := Node3D.new()
		eye.name = "Eye"
		_root.add_child(eye)
		var shapes := {}
		shapes["dot"] = Toon.add(eye, Toon.ball(0.035 * height, 8, 14), ink, Transform3D(Basis().scaled(Vector3(0.9, 1.15, 0.45)), Vector3.ZERO))
		shapes["arc"] = Toon.add(eye, _eye_line([Vector2(-0.034, -0.012), Vector2(0.0, 0.018), Vector2(0.034, -0.012)]), ink)
		# > < : each points in toward his nose.
		shapes["shut"] = Toon.add(eye, _eye_line([Vector2(side * 0.03, 0.026), Vector2(-side * 0.022, 0.0), Vector2(side * 0.03, -0.026)]), ink)
		var spiral: Array = []
		for k in 22:
			var a := float(k) / 21.0 * TAU * 2.0
			var r := lerpf(0.004, 0.036, float(k) / 21.0)
			spiral.append(Vector2(cos(a) * r, sin(a) * r))
		shapes["spiral"] = Toon.add(eye, _eye_line(spiral, 0.006), ink)
		# Eyelid: a skin-coloured slab just in front of the dot that slides down
		# and tilts to cut it (angry, sad, smug squints).
		var lid := Node3D.new()
		eye.add_child(lid)
		Toon.add(lid, Toon.box(Vector3(0.11, 0.06, 0.004)), Toon.mat(SKIN, 0.0, 0.0, 0.0, 0.0), Transform3D(Basis(), Vector3(0, 0.03, 0)))
		lid.position = Vector3(0, 0.06, -0.02)
		for s: String in shapes:
			(shapes[s] as Node3D).visible = s == "dot"
		_eyes.append(eye)
		_ct_eyes.append({"side": side, "shapes": shapes, "lid": lid})
		riders.append([eye, Vector3(side * eye_spacing, eye_y, -HEAD.z * 0.5 - 0.002)])


func _eye_line(points: Array, r := 0.008) -> ArrayMesh:
	var p := PackedVector3Array()
	for q: Vector2 in points:
		p.append(Vector3(q.x, q.y, -0.004))
	var path := Toon.smooth_path(p, 4) if points.size() < 8 else p
	var radii: Array = []
	for i in path.size():
		radii.append(r)
	return Toon.sweep(path, radii, 6)


## Which eye shape each expression uses, and how the dot is squashed/tilted:
## [shape, dot scale x, dot scale y, dot tilt (deg, + = inner corner down), dot y offset,
##  lid bottom edge y (0.06+ = open), lid tilt (deg, + = inner corner down)].
const CT_FACES := {
	"neutral": ["dot", 1.0, 1.0, 0.0, 0.0, 0.06, 0.0],
	"determined": ["dot", 1.1, 0.8, 0.0, 0.0, 0.012, 14.0],
	"smug": ["dot", 1.1, 1.0, 0.0, -0.004, 0.004, -6.0],
	"happy": ["arc", 1.0, 1.0, 0.0, 0.0, 0.06, 0.0],
	"excited": ["dot", 1.35, 1.35, 0.0, 0.004, 0.08, 0.0],
	"angry": ["dot", 1.15, 1.0, 0.0, -0.004, 0.004, 32.0],
	"wince": ["shut", 1.0, 1.0, 0.0, 0.0, 0.06, 0.0],
	"shocked": ["dot", 0.8, 1.7, 0.0, 0.01, 0.1, 0.0],
	"dizzy": ["spiral", 1.0, 1.0, 0.0, 0.0, 0.06, 0.0],
	"sad": ["dot", 1.05, 1.0, 0.0, -0.006, 0.006, -30.0],
}


func _on_expression(expr: String) -> void:
	var f: Array = CT_FACES.get(expr, CT_FACES["neutral"])
	for e: Dictionary in _ct_eyes:
		var side: float = e["side"]
		var shapes: Dictionary = e["shapes"]
		for s: String in shapes:
			(shapes[s] as Node3D).visible = s == f[0]
		var dot: MeshInstance3D = shapes["dot"]
		dot.transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(f[3]) * side) * Basis().scaled(Vector3(0.9 * f[1], 1.15 * f[2], 0.45)), Vector3(0, f[4], 0))
		var lid: Node3D = e["lid"]
		lid.visible = f[0] == "dot"
		lid.position.y = f[5]
		lid.rotation.z = deg_to_rad(f[6]) * side


func _extras(_body: Node3D) -> void:
	var skin := Toon.mat(SKIN, outline, 0.0, 0.0, 0.0)
	var hair := Toon.mat(HAIR, outline, 0.0, 0.0, 0.0)
	# Big square head, hair on top and down the back.
	add_part(Toon.soft_box(HEAD, 5.0), Transform3D(Basis(), Vector3(0, HEAD_Y, 0)), skin)
	add_part(Toon.soft_box(Vector3(HEAD.x + 0.02, 0.14, HEAD.z + 0.02), 5.0), Transform3D(Basis(), Vector3(0, HEAD_Y + HEAD.y * 0.5 - 0.05, 0)), hair)
	add_part(Toon.soft_box(Vector3(HEAD.x + 0.02, HEAD.y * 0.7, 0.12), 5.0), Transform3D(Basis(), Vector3(0, HEAD_Y + 0.04, HEAD.z * 0.5 - 0.05)), hair)

	# Arms: teal sleeves, bare hands on the wheel.
	var sleeve := Toon.mat(TEAL, 3.5, 0.0, 0.0, 0.0)
	for side: float in [-1.0, 1.0]:
		var sh := Node3D.new()
		ride(sh, surface(0.0 if side > 0 else 180.0, 0.44, -0.04))
		_shoulders.append(sh)
		var arm := ToonArm.new()
		arm.upper_len = 0.22
		arm.fore_len = 0.22
		arm.radius = 0.05
		_root.add_child(arm)
		arm.build(sleeve)
		Toon.add(arm.hand, Toon.ball(0.055, 8, 14), skin, Transform3D(Basis().scaled(Vector3(1.0, 0.9, 1.1)), Vector3(0, 0, -0.035)))
		_arms.append(arm)


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	# Hands on the wheel; a fist pump on a boost; flailing when spun out.
	var grips := [] if kart_body == null else [kart_body.wheel_grip_l.global_position, kart_body.wheel_grip_r.global_position]
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var sh := _shoulders[i].global_position
		var target: Vector3 = grips[i] if not grips.is_empty() else global_transform * Vector3(side * 0.18, 0.25, -0.45)
		if state.spinning:
			target = sh + global_basis * Vector3(side * 0.22, 0.36 + sin(t * 18.0 + i) * 0.08, 0.0)
		elif state.boosting and side > 0.0:
			target = sh + global_basis * Vector3(0.08, 0.4, -0.05)
		_arms[i].reach(sh, target, global_basis * Vector3(side, -0.6, 0.35))
	# Dizzy spirals spin.
	for e: Dictionary in _ct_eyes:
		(e["shapes"]["spiral"] as Node3D).rotation.z = t * 8.0 * float(e["side"])


func _add_legs(_mat: Material) -> void:
	# Short legs out toward the pedals, ending in his dark shoes.
	var leg_mat := Toon.mat(TEAL.darkened(0.15), 3.0, 0.0, 0.0, 0.0)
	var shoe := Toon.mat(SHOE, 3.0, 0.0, 0.0, 0.0)
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.11, 0.07, -0.1)
		_root.add_child(leg)
		Toon.add(leg, Toon.capsule(0.07, 0.36), leg_mat, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.25), Vector3(0, 0.0, -0.15)))
		Toon.add(leg, Toon.soft_box(Vector3(0.14, 0.1, 0.2), 4.0), shoe, Transform3D(Basis(), Vector3(0, -0.06, -0.34)))
