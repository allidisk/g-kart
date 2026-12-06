class_name BingitSkater
extends Driver
## Base for the Bingit Hockey skaters (Orange Guy, Blue Guy, Gobby, Drakos),
## also used for the other code-built cartoon drivers (the Tingot Clicker cast),
## which swap the eyes, legs and extras.
## In Bingit they're hand-drawn rounded blocks with huge googly eyes, thick
## black ink lines, flat matte colour, no arms, and little nub legs on
## skates. Here they're one soft lofted body with flat cel shading and a thick
## outline, so all four share a build and only their shape, colour and extras
## change.
##
## They animate like a squishy cartoon (think Kirby): everything is on loose,
## overshooting springs. They wind up before a hop and stretch tall in the
## air, splat flat on landing, whip back long on boosts, swish their whole
## body into turns and drifts, twist to look where they're going, and spin
## like a top when hit. Their eyes go wide, squint, and squeeze shut to match.
## Subclasses set the fields below in _init() and add extras in _extras().

## Body height in metres.
var height := 1.15
## Body shape rings for Toon.loft, in units of height: [y, half_w, half_d, z_offset].
var rings: Array = []
var color := Color("ff8c12")
var outline := 4.0
## Eye centres (unit body space) and size.
var eye_y := 0.72
var eye_z := -0.33
var eye_spacing := 0.09
var eye_size := Vector3(0.11, 0.135, 0.08)
var pupil_size := 0.055
## Optional painted markings: func(angle_deg, y) -> Color (see Toon.loft).
var body_painter := Callable()
## Cross-section shape: 2 = round, higher = boxier.
var roundness := 3.2

var body_mesh: MeshInstance3D
## Every mesh in body space that bends with the body.
var body_meshes: Array[MeshInstance3D] = []
var _body_node: Node3D
## Things that ride on the body and follow its bend (eyes, ears, hair...).
## Each entry: [node, unit-space rest position]
var riders: Array = []

var _root: Node3D
var _eyes: Array[Node3D] = []
var _pupils: Array[Node3D] = []
var _pupil_meshes: Array[MeshInstance3D] = []

# Springs. Low damping = wobbly overshoot.
var _bend := Vector2.ZERO  # top of the body: x = sideways (+ right), y = back (+) / forward (-)
var _bend_v := Vector2.ZERO
var _squash := 0.0  # + tall and thin, - short and wide
var _squash_v := 0.0
var _wide := 0.0  # + wider side to side, thinner front to back
var _wide_v := 0.0
var _twist := 0.0  # body yaw, radians
var _twist_v := 0.0
var _eye_open := 1.0  # 1 normal, >1 wide, <1 squint
var _eye_open_v := 0.0
var _spin_angle := 0.0
var _hop_kick := -1.0  # countdown to the stretch after a hop's wind-up
var _look := Vector2.ZERO
var _blink := 0.0
var _blink_in := 2.0

## How stretched (+) or squashed (-) the body goes during a trick.
var trick_stretch := 0.24
## Eyelid colour (defaults to the body colour; set for heads that differ).
var lid_color := Color(0, 0, 0, 0)
## Brows that move with expressions: [node, side (-1 left / +1 right)], plus
## optionally its rest Transform3D (for brows that aren't riders).
## (Only for characters who have brows in their art.)
var brows: Array = []
## Per-expression face shape for googly eyes:
##   top/low = how far the upper/lower lid closes (0 open .. 1 shut)
##   tilt = lid slant in degrees (+ angry, inner corners down; - sad)
##   pupil = pupil size, eye = eye size, brow_y / brow_tilt for brows.
const FACES := {
	"neutral": {"top": 0.12, "low": 0.0, "tilt": 0.0, "pupil": 1.0, "eye": 1.0, "brow_y": 0.0, "brow_tilt": 0.0},
	"determined": {"top": 0.36, "low": 0.12, "tilt": 16.0, "pupil": 0.95, "eye": 1.0, "brow_y": -0.012, "brow_tilt": 0.3},
	"smug": {"top": 0.5, "low": 0.18, "tilt": -6.0, "pupil": 0.9, "eye": 1.0, "brow_y": 0.012, "brow_tilt": -0.15},
	"happy": {"top": 0.0, "low": 0.6, "tilt": -8.0, "pupil": 1.05, "eye": 1.05, "brow_y": 0.025, "brow_tilt": -0.2},
	"excited": {"top": 0.0, "low": 0.28, "tilt": -4.0, "pupil": 1.2, "eye": 1.15, "brow_y": 0.035, "brow_tilt": -0.1},
	"angry": {"top": 0.42, "low": 0.1, "tilt": 30.0, "pupil": 0.75, "eye": 1.0, "brow_y": -0.02, "brow_tilt": 0.55},
	"wince": {"top": 0.62, "low": 0.5, "tilt": 22.0, "pupil": 0.8, "eye": 0.95, "brow_y": -0.02, "brow_tilt": 0.4},
	"shocked": {"top": 0.0, "low": 0.0, "tilt": 0.0, "pupil": 0.45, "eye": 1.3, "brow_y": 0.06, "brow_tilt": -0.15},
	"dizzy": {"top": 0.25, "low": 0.2, "tilt": -12.0, "pupil": 0.8, "eye": 1.05, "brow_y": 0.02, "brow_tilt": -0.35},
	"sad": {"top": 0.45, "low": 0.06, "tilt": -34.0, "pupil": 1.15, "eye": 0.95, "brow_y": 0.02, "brow_tilt": -0.5},
}
var _lids: Array = []   # per eye: [upper MeshInstance3D, lower MeshInstance3D, side]
var _face := {}          # current (sprung) values of the FACES keys
var _face_v := {}


func _ready() -> void:
	_root = Node3D.new()
	_root.name = "Skater"
	_root.position.y = -0.08
	add_child(_root)
	# Matte: no gloss spot, no rim shine.
	var mat := Toon.mat(color, outline, 0.0, 0.0, 0.0)
	var body := Node3D.new()
	body.name = "BodyScale"
	body.scale = Vector3.ONE * height
	_root.add_child(body)
	_body_node = body
	var body_mat := mat
	var paint := Callable()
	if body_painter.is_valid():
		# Painted bodies: white material, the real colours live in the vertices
		# (converted to linear, which is what the shader works in).
		body_mat = Toon.mat(Color.WHITE, outline, 0.0, 0.0, 0.0).duplicate() as ShaderMaterial
		body_mat.set_shader_parameter("use_vertex_color", true)
		paint = func(a: float, y: float) -> Color: return (body_painter.call(a, y) as Color).srgb_to_linear()
	var segs := 72 if paint.is_valid() else 32  # finer around for crisp markings
	body_mesh = Toon.add(body, Toon.loft(rings, roundness, segs, paint), body_mat, Transform3D.IDENTITY, "Body")
	body_meshes.append(body_mesh)

	_add_eyes()
	_add_legs(mat)
	_extras(body)


## Big white googly eyes with black pupils (override for other eye styles;
## put eye nodes in _eyes so they blink/squint, pupils in _pupils so they look).
func _add_eyes() -> void:
	var white := Toon.mat(Color("fbfbf6"), outline, 0.0, 0.0, 0.0)
	var black := Toon.mat(Color("101014"), 0.0, 0.0, 0.0, 0.0)
	for side: float in [-1.0, 1.0]:
		var eye := Node3D.new()
		eye.name = "Eye"
		_root.add_child(eye)
		Toon.add(eye, Toon.ball(1.0, 10, 20), white, Transform3D(Basis().scaled(eye_size * height), Vector3.ZERO))
		var pupil := Node3D.new()
		eye.add_child(pupil)
		var pm := Toon.add(pupil, Toon.ball(pupil_size * height, 8, 16), black,
			Transform3D(Basis().scaled(Vector3(1, 1.15, 0.6)), Vector3(0, 0, -eye_size.z * height * 0.85)))
		pm.set_meta("base_scale", Vector3(1, 1.15, 0.6))
		_pupil_meshes.append(pm)
		_eyes.append(eye)
		_pupils.append(pupil)
		riders.append([eye, Vector3(side * eye_spacing, eye_y, eye_z)])
		_add_lids(eye, side)


## Upper and lower eyelids (body-coloured caps just bigger than the eye) that
## close, slant and squint to make expressions.
func _add_lids(eye: Node3D, side: float) -> void:
	var lid_mat := Toon.mat(lid_color if lid_color.a > 0.0 else color, 3.0, 0.0, 0.0, 0.0)
	var holder := Node3D.new()
	holder.name = "Lids"
	holder.scale = eye_size * height * Vector3(1.07, 1.07, 1.4)  # deep enough to cover the pupils
	eye.add_child(holder)
	var cap := SphereMesh.new()
	cap.radius = 1.0
	cap.height = 1.0
	cap.is_hemisphere = true
	cap.rings = 8
	cap.radial_segments = 20
	var upper := Toon.add(holder, cap, lid_mat)
	var lower := Toon.add(holder, cap, lid_mat)
	_lids.append([upper, lower, side])


## The point on the front of the body (unit space) at sideways offset x and
## height y, pushed `out` further.
func front_point(x: float, y: float, out := 0.0) -> Vector3:
	var lo := 180.0
	var hi := 270.0  # 270 = dead front; 180 = left side
	var target := -absf(x)
	for i in 24:
		var mid := (lo + hi) * 0.5
		if surface(mid, y, out).x < target:
			lo = mid
		else:
			hi = mid
	var p := surface((lo + hi) * 0.5, y, out)
	return Vector3(x, y, p.z)


## Add character-specific bits here. `body` is scaled to height, so use unit
## coordinates. Call ride(node, unit_pos) for anything that should follow the bend.
func _extras(_body: Node3D) -> void:
	pass


## Adds a piece to the body (unit space) that bends and squashes with it:
## ears, bumps, clothes, scars.
func add_part(mesh: Mesh, xf: Transform3D, material: Material) -> MeshInstance3D:
	var mi := Toon.add(_body_node, Toon.baked(mesh, xf), material)
	body_meshes.append(mi)
	return mi


## A point on the body's surface (unit space) at `angle_deg` around
## (0 = right side, 90 = back, 270 = front) and height y, pushed `out` further.
func surface(angle_deg: float, y: float, out := 0.0) -> Vector3:
	var r0: Array = rings[0]
	var r1: Array = rings[rings.size() - 1]
	for i in rings.size() - 1:
		if y >= float(rings[i][0]) and y <= float(rings[i + 1][0]):
			r0 = rings[i]
			r1 = rings[i + 1]
			break
	var span := float(r1[0]) - float(r0[0])
	var f := (y - float(r0[0])) / span if span > 0.0 else 0.0
	var hw := lerpf(r0[1], r1[1], f) + out
	var hd := lerpf(r0[2], r1[2], f) + out
	var zo := lerpf(r0[3], r1[3], f)
	var u := deg_to_rad(angle_deg)
	var e := 2.0 / roundness
	return Vector3(signf(cos(u)) * pow(absf(cos(u)), e) * hw, y, signf(sin(u)) * pow(absf(sin(u)), e) * hd + zo)


## Makes `node` follow the body's bend from unit position `unit_pos`.
func ride(node: Node3D, unit_pos: Vector3) -> void:
	if node.get_parent() == null:
		_root.add_child(node)
	riders.append([node, unit_pos])


func _add_legs(mat: Material) -> void:
	# Stubby legs stuck out toward the pedals, little skates on the end.
	var blade := Toon.mat(Color("b8bec9"), 3.0, 0.0, 0.0, 0.0)
	var boot := Toon.mat(Color("2a2a30"), 3.0, 0.0, 0.0, 0.0)
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.12, 0.08, -0.12)
		_root.add_child(leg)
		Toon.add(leg, Toon.capsule(0.075, 0.42), mat, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.25), Vector3(0, 0.0, -0.18)))
		Toon.add(leg, Toon.soft_box(Vector3(0.14, 0.1, 0.2), 4.0), boot, Transform3D(Basis(), Vector3(0, -0.08, -0.4)))
		Toon.add(leg, Toon.soft_box(Vector3(0.03, 0.03, 0.26), 4.0), blade, Transform3D(Basis(), Vector3(0, -0.16, -0.4)))


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	var steer: float = state.steer
	var speed: float = clampf(state.speed_ratio, 0.0, 1.3)
	var drift_dir: float = state.drift_dir

	# --- Where each spring wants to be right now.
	var bend_t := Vector2(steer * 0.3, -0.08 * speed)  # swish into turns, lean into the wind
	var squash_t := 0.0
	var wide_t := 0.0
	var twist_t := -steer * 0.35  # turn to face the corner
	var eye_t := 1.0
	if state.drifting:
		bend_t = Vector2(drift_dir * 0.24 + steer * 0.07, -0.08)
		squash_t = -0.14  # hunker down
		wide_t = 0.12
		twist_t = -drift_dir * 0.5
		eye_t = 0.55  # determined squint
	if state.boosting:
		bend_t.y = 0.3  # whipped back long by the boost
		squash_t = 0.22
		wide_t = -0.08
		eye_t = 1.35
	if state.airborne:
		squash_t = 0.2  # stretched tall in the air
		bend_t.y += 0.06
		eye_t = 1.3
	if trick >= 0.0:
		# (Each character's own trick shape: see _trick_pose.)
		var tp := _trick_pose(trick)
		squash_t = tp.get("squash", trick_stretch)
		wide_t = tp.get("wide", wide_t)
		bend_t = tp.get("bend", bend_t)
		twist_t = tp.get("twist", twist_t)
		eye_t = tp.get("eye", 1.35)
	if state.spinning:
		_spin_angle += delta * 22.0
		bend_t = Vector2(sin(t * 11.0), cos(t * 11.0)) * 0.35
		squash_t = -0.1
		eye_t = 1.4
	else:
		_spin_angle = lerp_angle(_spin_angle, 0.0, minf(delta * 8.0, 1.0))
	# Engine rumble: a tiny constant jiggle.
	squash_t += sin(t * 38.0) * 0.012

	# --- Kicks from things that just happened.
	for e: String in state.events:
		match e:
			"hop":
				_squash_v -= 7.0  # wind up...
				_wide_v += 3.0
				_hop_kick = 0.07  # ...then spring up
			"land":
				_squash_v -= 10.0  # splat
				_wide_v += 5.0
				_bend_v.y -= 2.0
				_eye_open_v -= 6.0
			"bump":
				_bend_v.x += randf_range(3.0, 5.0) * (1.0 if randf() < 0.5 else -1.0)
				_squash_v -= 6.0
				_wide_v += 5.0
				_blink = 0.25
			"boost":
				_squash_v += 7.0
				_bend_v.y += 5.0
				_eye_open_v += 8.0
			"tier_up":
				_squash_v += 5.0
				_wide_v -= 2.0
			"spin":
				_twist_v += 20.0
	if _hop_kick > 0.0:
		_hop_kick -= delta
		if _hop_kick <= 0.0:
			_squash_v += 10.0
			_wide_v -= 4.0

	# --- Springs.
	_bend_v += (90.0 * (bend_t - _bend) - 4.5 * _bend_v) * delta
	_bend += _bend_v * delta
	_bend = _bend.limit_length(0.4)
	_squash_v += (170.0 * (squash_t - _squash) - 5.5 * _squash_v) * delta
	_squash = clampf(_squash + _squash_v * delta, -0.38, 0.45)
	_wide_v += (150.0 * (wide_t - _wide) - 6.0 * _wide_v) * delta
	_wide = clampf(_wide + _wide_v * delta, -0.3, 0.4)
	_twist_v += (120.0 * (twist_t - _twist) - 7.0 * _twist_v) * delta
	_twist += _twist_v * delta
	_eye_open_v += (220.0 * (eye_t - _eye_open) - 9.0 * _eye_open_v) * delta
	_eye_open = clampf(_eye_open + _eye_open_v * delta, 0.2, 1.7)

	# --- Apply. Squash keeps the volume: taller means thinner.
	var bend3 := Vector3(_bend.x, 0.0, _bend.y)
	for m in body_meshes:
		m.set_instance_shader_parameter("bend", bend3)
	var sy := 1.0 + _squash
	var thin := 1.0 / sqrt(maxf(sy, 0.3))
	_root.scale = Vector3(thin * (1.0 + _wide), sy, thin / (1.0 + _wide))
	_root.rotation.y = _twist + _spin_angle
	for r: Array in riders:
		var node: Node3D = r[0]
		var p: Vector3 = r[1]
		var k := clampf(p.y, 0.0, 1.5)
		node.position = (p + bend3 * k * k) * height
		node.rotation = Vector3(-_bend.y * 2.0 * k, 0.0, -_bend.x * 2.0 * k)

	# --- Eyes: dart toward the steering, wide / squint / blink.
	var look_target: Vector2 = Vector2(steer * 0.6 + drift_dir * 0.4, 0.15 if state.boosting else 0.0)
	if state.spinning or expression == "dizzy":
		look_target = Vector2(sin(t * 25.0), cos(t * 19.0)) * 0.8
	_look = _look.lerp(look_target, minf(delta * 14.0, 1.0))
	for p in _pupils:
		p.rotation = Vector3(_look.y * 0.5, -_look.x * 0.6, 0.0)
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink = 0.12
		_blink_in = randf_range(1.5, 4.5)
	_blink = maxf(_blink - delta, 0.0)
	# With eyelids, blinks and expressions are done by the lids; without, the
	# eye just squashes shut.
	var has_lids := not _lids.is_empty()
	var open := _eye_open if has_lids or _blink <= 0.0 else 0.1
	var across := 1.0 + (_eye_open - 1.0) * 0.4
	for e in _eyes:
		e.scale = Vector3(across, open, across) * float(_face.get("eye", 1.0))
	if expression == "dizzy" and _eyes.size() == 2:
		_eyes[0].scale *= 1.15  # one eye big, one small
		_eyes[1].scale *= 0.85
	_update_face(delta)


## Springs the face toward the current expression (FACES) and poses the
## eyelids, pupils and brows.
func _update_face(delta: float) -> void:
	var target: Dictionary = FACES.get(expression, FACES["neutral"])
	for k: String in target:
		var x: float = _face.get(k, target[k])
		var v: float = _face_v.get(k, 0.0)
		v += (300.0 * (float(target[k]) - x) - 21.0 * v) * delta
		x += v * delta
		_face[k] = x
		_face_v[k] = v
	var top: float = 1.0 if _blink > 0.0 else _face["top"]
	var low: float = _face["low"]
	for l: Array in _lids:
		var side: float = l[2]
		var tilt := deg_to_rad(float(_face["tilt"])) * side
		(l[0] as MeshInstance3D).basis = Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, deg_to_rad(95.0 - clampf(top, -0.1, 1.05) * 175.0))
		(l[1] as MeshInstance3D).basis = Basis(Vector3.BACK, -tilt * 0.5) * Basis(Vector3.RIGHT, deg_to_rad(-95.0 + clampf(low, -0.1, 1.05) * 175.0)) * Basis(Vector3.BACK, PI)
	var ps: float = _face["pupil"]
	for pm in _pupil_meshes:
		pm.scale = (pm.get_meta("base_scale") as Vector3) * maxf(ps, 0.2)
	for b: Array in brows:
		var n: Node3D = b[0]
		if b.size() > 2:
			n.transform = b[2]
		var side: float = b[1]
		n.position.y += float(_face["brow_y"]) * height
		n.rotation.z += side * float(_face["brow_tilt"])
		if expression == "dizzy":
			n.rotation.z += sin(t * 9.0 + side) * 0.25


## The body springs' targets during a ramp trick, at progress `p` (0..1):
## any of "squash" (+ tall / - short), "wide", "bend" (Vector2: x sideways,
## y back), "twist" (yaw) and "eye" (1 normal, >1 wide, <1 squint). Anything
## left out keeps its usual value. The default: stretched out, eyes wide.
func _trick_pose(_p: float) -> Dictionary:
	return {"squash": trick_stretch, "eye": 1.35}
