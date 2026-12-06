extends BingitSkater
## Helbob, from Tingot Clicker (built from the user's concept art; his in-game
## pixel art is a placeholder). A chill, mellow round green blob with big
## round glasses, half-lidded unimpressed eyes, a little smirk, and four
## short curly limbs underneath: the outer two are his arms, the inner two his
## legs (no fingers or feet, just curls). His arms curl round the wheel.

const GREEN := Color("5ad19c")
const INK := Color("101014")

var _legs: Array[Node3D] = []
var _arm_meshes: Array[MeshInstance3D] = []
var _shoulders: Array[Node3D] = []
var _hb_eyes: Array = []
var _mouths := {}
var _lid_y := 0.0
var _lid_tilt := 0.0
## His (chill) take on each expression: lid line height (m) and slant (deg),
## round or half pupils, pupil size, and which mouth.
const HB_FACES := {
	"neutral": {"lid_y": 0.0, "tilt": 0.0, "round": false, "pupil": 1.0, "mouth": "smirk"},
	"determined": {"lid_y": -0.012, "tilt": 12.0, "round": false, "pupil": 0.9, "mouth": "flat"},
	"smug": {"lid_y": -0.016, "tilt": -6.0, "round": false, "pupil": 0.85, "mouth": "smug"},
	"happy": {"lid_y": 0.022, "tilt": 0.0, "round": false, "pupil": 1.0, "mouth": "smile"},
	"excited": {"lid_y": 0.04, "tilt": -6.0, "round": true, "pupil": 1.1, "mouth": "open"},
	"angry": {"lid_y": -0.01, "tilt": 26.0, "round": false, "pupil": 0.9, "mouth": "frown"},
	"wince": {"lid_y": -0.025, "tilt": 16.0, "round": false, "pupil": 0.0, "mouth": "flat"},
	"shocked": {"lid_y": 0.055, "tilt": -8.0, "round": true, "pupil": 0.65, "mouth": "o"},
	"dizzy": {"lid_y": 0.02, "tilt": 0.0, "round": true, "pupil": 0.8, "mouth": "wavy"},
	"sad": {"lid_y": 0.004, "tilt": -24.0, "round": false, "pupil": 1.0, "mouth": "frown"},
}


func _init() -> void:
	color = GREEN
	height = 0.82
	outline = 4.0
	roundness = 2.2
	rings = [
		[0.0, 0.02, 0.02, 0.0],
		[0.02, 0.17, 0.15, 0.0],
		[0.08, 0.33, 0.3, 0.0],
		[0.2, 0.44, 0.4, 0.0],
		[0.4, 0.49, 0.44, 0.0],
		[0.6, 0.48, 0.43, 0.0],
		[0.78, 0.4, 0.36, 0.0],
		[0.92, 0.26, 0.23, 0.0],
		[0.99, 0.09, 0.08, 0.0],
		[1.0, 0.02, 0.02, 0.0],
	]
	eye_y = 0.6
	eye_spacing = 0.17


## Half-lidded eyes: a black half-moon pupil under a flat lid line, set in
## his green face (no whites), looking out from behind the glasses. For
## expressions the lid line rises, drops and slants, and the pupil can pop
## round (surprised) or vanish (eyes squeezed shut).
func _add_eyes() -> void:
	var ink := Toon.mat(INK, 0.0, 0.0, 0.0, 0.0)
	for side: float in [-1.0, 1.0]:
		var p := front_point(side * eye_spacing + 0.02, eye_y, 0.0)
		var eye := Node3D.new()
		eye.name = "Eye"
		_root.add_child(eye)
		var pupil := Node3D.new()
		eye.add_child(pupil)
		var half := SphereMesh.new()
		half.radius = 0.045 * height
		half.height = 0.045 * height
		half.is_hemisphere = true
		var half_mi := Toon.add(pupil, half, ink, Transform3D(Basis(Vector3.BACK, PI).scaled(Vector3(0.85, 1.3, 0.5)), Vector3(0.012 * height, 0, -0.005)))
		var full_mi := Toon.add(pupil, Toon.ball(0.045 * height, 8, 14), ink, Transform3D(Basis().scaled(Vector3(0.8, 1.05, 0.5)), Vector3(0.012 * height, -0.004, -0.005)))
		full_mi.visible = false
		var lid := Node3D.new()
		lid.position = Vector3(0, 0.002, -0.012)
		eye.add_child(lid)
		Toon.add(lid, Toon.capsule(0.011 * height, 0.12 * height), ink, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO))
		_eyes.append(eye)
		_pupils.append(pupil)
		_hb_eyes.append({"side": side, "half": half_mi, "full": full_mi, "lid": lid, "pupil": pupil})
		riders.append([eye, p + Vector3(0, 0, 0.01)])


func _extras(_body: Node3D) -> void:
	var ink := Toon.mat(INK, 0.0, 0.0, 0.0, 0.0)
	# Glasses: two big round rims, a bridge, and arms back to his ears.
	for side: float in [-1.0, 1.0]:
		var c := front_point(side * eye_spacing, eye_y + 0.01, 0.025)
		var rim := TorusMesh.new()
		rim.inner_radius = 0.13
		rim.outer_radius = 0.152
		rim.rings = 32
		rim.ring_segments = 8
		var b := Basis(Vector3.UP, -side * 0.28) * Basis(Vector3.RIGHT, PI * 0.5)
		add_part(rim, Transform3D(b, c), ink)
		# Arm of the glasses round the side of his head.
		var a0 := c + Basis(Vector3.UP, -side * 0.28) * Vector3(side * 0.141, 0.0, 0.0)
		var a1 := surface(0.0 if side > 0 else 180.0, eye_y + 0.02, 0.012)
		var a2 := surface(90.0 + side * -55.0, eye_y + 0.0, 0.01)
		var path := Toon.smooth_path(PackedVector3Array([a0, a0.lerp(a1, 0.5) + Vector3(side * 0.02, 0, 0), a1, a2]), 5)
		add_part(Toon.sweep(path, _radii(path.size(), 0.011, 0.011), 6), Transform3D.IDENTITY, ink)
	var br := PackedVector3Array([front_point(-0.03, eye_y + 0.03, 0.03), front_point(0.0, eye_y + 0.045, 0.035), front_point(0.03, eye_y + 0.03, 0.03)])
	add_part(Toon.sweep(Toon.smooth_path(br, 4), _radii(9, 0.012, 0.012), 6), Transform3D.IDENTITY, ink)

	_build_mouths(ink)


## His mouths (all bend with his body); expressions swap which one shows.
## Each is a curve through [x, y] points on his face (unit space).
## How far he sits up in the seat (he's short).
const SEAT_LIFT := 0.16

## Raised a touch so his mouth peeks over the steering wheel.
const MOUTH_LIFT := 0.035

func _build_mouths(ink: Material) -> void:
	var lines := {
		"smirk": [Vector2(-0.13, 0.4), Vector2(-0.07, 0.383), Vector2(-0.01, 0.38), Vector2(0.05, 0.412)],  # small, satisfied
		"smug": [Vector2(-0.13, 0.395), Vector2(-0.06, 0.38), Vector2(0.01, 0.385), Vector2(0.06, 0.41), Vector2(0.08, 0.43)],
		"smile": [Vector2(-0.12, 0.415), Vector2(-0.06, 0.385), Vector2(0.0, 0.378), Vector2(0.06, 0.385), Vector2(0.12, 0.415)],
		"frown": [Vector2(-0.1, 0.37), Vector2(-0.05, 0.392), Vector2(0.0, 0.397), Vector2(0.05, 0.392), Vector2(0.1, 0.37)],
		"flat": [Vector2(-0.09, 0.39), Vector2(0.0, 0.388), Vector2(0.08, 0.39)],
		"wavy": [Vector2(-0.11, 0.39), Vector2(-0.06, 0.405), Vector2(-0.01, 0.38), Vector2(0.04, 0.405), Vector2(0.09, 0.385)],
	}
	for shape: String in lines:
		var pts := PackedVector3Array()
		for q: Vector2 in lines[shape]:
			pts.append(front_point(q.x, q.y + MOUTH_LIFT, 0.004))
		var path := Toon.smooth_path(pts, 5)
		_mouths[shape] = add_part(Toon.sweep(path, _radii(path.size(), 0.013, 0.013), 6), Transform3D.IDENTITY, ink)
	var dark := Toon.mat(Color("1d3b2c"), 3.0, 0.0, 0.0, 0.0)
	_mouths["o"] = add_part(Toon.ball(0.032, 8, 14), Transform3D(Basis().scaled(Vector3(0.9, 1.2, 0.4)), front_point(-0.02, 0.39 + MOUTH_LIFT, 0.0)), dark)
	_mouths["open"] = add_part(Toon.ball(0.05, 8, 14), Transform3D(Basis().scaled(Vector3(1.5, 0.85, 0.4)), front_point(-0.02, 0.39 + MOUTH_LIFT, 0.0)), dark)
	for shape: String in _mouths:
		(_mouths[shape] as Node3D).visible = shape == "smirk"


func _on_expression(expr: String) -> void:
	var f: Dictionary = HB_FACES.get(expr, HB_FACES["neutral"])
	for shape: String in _mouths:
		(_mouths[shape] as Node3D).visible = shape == f["mouth"]
	for e: Dictionary in _hb_eyes:
		var ps: float = f["pupil"]
		(e["half"] as Node3D).visible = not f["round"] and ps > 0.0
		(e["full"] as Node3D).visible = f["round"] and ps > 0.0
		(e["pupil"] as Node3D).scale = Vector3.ONE * maxf(ps, 0.05)


## Lid lines spring toward the expression's height and slant.
func _update_lids(delta: float) -> void:
	var f: Dictionary = HB_FACES.get(expression, HB_FACES["neutral"])
	var k := minf(delta * 16.0, 1.0)
	_lid_y = lerpf(_lid_y, f["lid_y"], k)
	var tilt: float = f["tilt"]
	if expression == "dizzy":
		tilt = sin(t * 9.0) * 20.0
	_lid_tilt = lerpf(_lid_tilt, tilt, k)
	for e: Dictionary in _hb_eyes:
		var lid: Node3D = e["lid"]
		lid.position.y = 0.002 + _lid_y
		lid.rotation.z = deg_to_rad(_lid_tilt) * float(e["side"])


func _add_legs(mat: Material) -> void:
	# His two legs (the inner pair in his drawing), dangling toward the pedals,
	# curling inward. The outer pair are his arms (see _extras / drive).
	var xs := [-0.06, 0.06]
	var curls := [1.0, -1.0]
	for i in 2:
		var leg := Node3D.new()
		leg.position = Vector3(xs[i] * height, 0.05, -0.17)
		leg.rotation.x = -0.9
		_root.add_child(leg)
		var c: float = curls[i]
		var path := Toon.smooth_path(PackedVector3Array([
			Vector3(0, 0, 0), Vector3(0, -0.09, 0), Vector3(0, -0.16, 0), Vector3(c * 0.025, -0.205, 0),
			Vector3(c * 0.065, -0.2, 0), Vector3(c * 0.075, -0.16, 0), Vector3(c * 0.055, -0.14, 0)]), 5)
		var radii: Array = []
		for k in path.size():
			radii.append(0.028 if k < path.size() - 1 else 0.012)
		Toon.add(leg, Toon.sweep(path, radii, 10), Toon.mat(GREEN, 3.0, 0.0, 0.0, 0.0))
		_legs.append(leg)


func _radii(n: int, a: float, b: float) -> Array:
	var out: Array = []
	for i in n:
		out.append(lerpf(a, b, float(i) / maxf(n - 1, 1)))
	return out


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	_update_arms(state)
	_update_lids(delta)
	# Legs dangle and wiggle lazily; they flail when he's spun out.
	var tuck := _tuck()
	var star := _star()
	var speed := 2.5 + (9.0 if state.spinning else 0.0) + (3.0 if state.boosting else 0.0)
	for i in _legs.size():
		var l := _legs[i]
		l.rotation.x = -0.9 + sin(t * speed + i * 1.3) * 0.12 + (0.5 if state.airborne else 0.0) * (1.0 - tuck) - tuck * 0.75
		l.rotation.z = sin(t * speed * 0.7 + i * 2.1) * 0.15
		# Trick: legs flung wide (and out of the dangle).
		l.rotation.x = lerpf(l.rotation.x, -0.35, star)
		l.rotation.z += (1.0 if i == 0 else -1.0) * -0.9 * star


## Arms: the outer curly limbs. Rebuilt each frame as a tube that swings out
## from the lower sides of his body and curls round the wheel grip.
func _ready() -> void:
	super._ready()
	# He's short: sit him up higher so his face (and mouth) clears the wheel.
	position.y = SEAT_LIFT
	cheer_time = 0.85
	trick_time = 0.8
	var mat := Toon.mat(GREEN, 3.0, 0.0, 0.0, 0.0)
	for side: float in [-1.0, 1.0]:
		var sh := Node3D.new()
		ride(sh, surface(0.0 if side > 0 else 180.0, 0.2, -0.03))
		_shoulders.append(sh)
		var mi := MeshInstance3D.new()
		mi.material_override = mat
		add_child(mi)
		_arm_meshes.append(mi)


func _update_arms(state: Dictionary) -> void:
	var grips := [] if kart_body == null else [kart_body.wheel_grip_l.global_position, kart_body.wheel_grip_r.global_position]
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var s := to_local(_shoulders[i].global_position)
		var g: Vector3 = to_local(grips[i]) if not grips.is_empty() else Vector3(side * 0.18, 0.25, -0.45)
		var wave := sin(t * 2.2 + i * 1.7) * 0.012
		# Cannonball: arms wrapped round his tucked-up legs.
		var hug := _tuck() > 0.4
		var spread := _star() > 0.4
		if spread:   # Starfish: flung straight out to the sides.
			g = s + Vector3(side * 0.4, 0.3, 0.06)
		elif hug:
			g = s + Vector3(-side * 0.05, -0.06, -0.15)
		elif state.spinning:
			g = s + Vector3(side * 0.22, 0.3 + sin(t * 18.0 + i) * 0.08, 0.05)
		var out := Vector3(side, 0, 0)
		var ctrl := PackedVector3Array([
			s,
			s + out * 0.07 + Vector3(0, -0.02, -0.03),
			s.lerp(g, 0.5) + out * 0.08 + Vector3(0, -0.04 + wave, 0),
			g + out * 0.05 + Vector3(0, -0.02, 0.02),
		])
		if not state.spinning and not hug and not spread:
			# Curl over the top of the grip and back under it.
			ctrl.append_array(PackedVector3Array([
				g + out * 0.01 + Vector3(0, 0.035, 0),
				g - out * 0.035 + Vector3(0, 0.01, 0),
				g - out * 0.02 + Vector3(0, -0.03, 0),
			]))
		else:
			ctrl.append_array(PackedVector3Array([g + Vector3(side * 0.03, 0.05, 0), g + Vector3(0, 0.07, 0)]))
		var path := Toon.smooth_path(ctrl, 4)
		var radii: Array = []
		for k in path.size():
			radii.append(0.026 if k < path.size() - 1 else 0.012)
		_arm_meshes[i].mesh = Toon.sweep(path, radii, 10)


# --- Cheer: a cannonball front flip -------------------------------------------------

## Tucks into a cannonball (arms round his legs) and front-flips.
func _cheer_motion(p: float) -> Transform3D:
	var k := smoothstep(0.0, 1.0, p)
	# (Bounced up out of the seat so the roll clears the kart.)
	var lift := Transform3D(Basis(), Vector3(0, sin(p * PI) * 0.4, 0))
	return lift * spin_about(Vector3(0, 0.3, 0), Basis(Vector3.RIGHT, -TAU * k))


## 1 while he's tucked up for the cheer.
func _tuck() -> float:
	if cheer < 0.0:
		return 0.0
	return smoothstep(0.0, 0.12, cheer) * (1.0 - smoothstep(0.85, 1.0, cheer))


# --- Trick: the starfish ----------------------------------------------------------------

## All four limbs flung out wide, eyes wide, a little hang in the air: the
## opposite of his cannonball.
func _star() -> float:
	if trick < 0.0:
		return 0.0
	return smoothstep(0.0, 0.15, trick) * (1.0 - smoothstep(0.8, 1.0, trick))


func _trick_pose(_p: float) -> Dictionary:
	return {"squash": 0.12 * _star(), "wide": 0.15 * _star(), "eye": 1.5}


func _trick_motion(p: float) -> Transform3D:
	var up := sin(p * PI) * 0.3   # (high enough that his flung-out legs clear the kart)
	var wobble := sin(p * TAU * 2.0) * 0.08 * _star()
	return Transform3D(Basis(Vector3.FORWARD, wobble), Vector3(0, up, 0))
