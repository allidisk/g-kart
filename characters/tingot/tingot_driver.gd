extends BingitSkater
## Tingot, the game-show host from Tingot Clicker (built from the user's
## concept art; his in-game pixel art is a placeholder). A puffy pink cloud
## head with big scheming eyebrows, a blue tailcoat over a pink waistcoat,
## a black bow tie, white gloves, a pointer he can make appear in his hand
## (stick with an arrow tip; shown when he clicks and in his victory pose), and
## dark red legs. He can fly: driving, he sits normally; his victory pose
## is making his pointer appear, flipping it, poofing it away, then floating
## up off the seat, cross-legged, looking down his nose at everyone.
## Same squishy cartoon springs as the Bingit cast, plus arms on the wheel.

const PINK := Color("e8a4cc")
const JACKET := Color("4b66a0")
const VEST := Color("c87eb0")
const LEGS := Color("4a0606")
const INK := Color("101014")
## Where his head meets his collar (unit height); the head nods about here.
const NECK_Y := 0.7

var _cloud: Node3D
var _arms: Array[ToonArm] = []
var _shoulders: Array[Node3D] = []
var _legs: Node3D
var _cross: Node3D
var _float := 0.0
var _forced_smug := false
var _pointer: Node3D
var _pointer_shown := false
var _pointer_tween: Tween
var _click := 0.0
var _mouths := {}   # shape -> Node3D
## A posed photo (tools/gen_billboards: his ads), used while he floats. Empty =
## his usual smug float. Keys (all optional): expr (his expression instead
## of smug), lean (how far back he lounges, radians), nod (0..1 of his
## looking-down-his-nose tip), hands ([left, right] targets relative to his
## shoulders, in his leaned body's space), pointer (bool: hold it up),
## cock (bool: one brow cocked up, as in his smug float).
var ad_pose := {}
## Which mouth each expression uses.
const MOUTH_FOR := {"neutral": "smirk", "determined": "smirk", "smug": "smug", "happy": "grin", "excited": "open",
	"angry": "gritted", "wince": "gritted", "shocked": "o", "dizzy": "wavy", "sad": "frown"}


func _init() -> void:
	color = JACKET
	height = 1.0
	cheer_time = 1.9
	cheer_gap = -1.0   # (once: then he stays up in his flying pose)
	trick_time = 1.0
	outline = 4.0
	roundness = 2.6
	rings = [
		[0.0, 0.02, 0.02, 0.0],
		[0.02, 0.19, 0.17, 0.0],
		[0.1, 0.24, 0.2, 0.0],
		[0.3, 0.23, 0.18, 0.0],
		[0.48, 0.22, 0.17, 0.0],
		[0.56, 0.18, 0.14, 0.0],
		[0.61, 0.1, 0.09, 0.0],
		[0.68, 0.085, 0.08, 0.0],
		[0.7, 0.02, 0.02, 0.0],
	]
	body_painter = _paint
	lid_color = PINK
	eye_y = 0.93
	eye_z = -0.255
	eye_spacing = 0.1
	eye_size = Vector3(0.085, 0.1, 0.06)
	pupil_size = 0.034


## Pink waistcoat down the front, white collar and neck at the top.
func _paint(angle: float, y: float) -> Color:
	if y > 0.57:
		return Color.WHITE
	var d := absf(wrapf(angle - 270.0, -180.0, 180.0))
	if y > 0.06 and d < 18.0 + (y - 0.06) * 26.0:
		return VEST
	return JACKET


## No Bingit skates for Tingot: his own legs are built in _extras.
func _add_legs(_mat: Material) -> void:
	pass


func _extras(_body: Node3D) -> void:
	var ink := Toon.mat(INK, 0.0, 0.0, 0.0, 0.0)
	var pink := Toon.mat(PINK, outline, 0.0, 0.0, 0.0)

	# Cloud head: one big puff with smaller puffs all round its edge.
	_cloud = Node3D.new()
	_cloud.name = "Cloud"
	Toon.add(_cloud, Toon.ball(0.25, 14, 28), pink, Transform3D(Basis().scaled(Vector3(1.3, 0.95, 1.0)), Vector3.ZERO))
	var puffs := [
		# [x, y, z, r]
		[-0.32, 0.02, 0.0, 0.13], [0.32, 0.0, 0.0, 0.13], [-0.24, 0.15, 0.02, 0.13], [0.22, 0.16, 0.0, 0.13],
		[-0.05, 0.22, 0.03, 0.13], [0.1, 0.21, -0.02, 0.12], [-0.22, -0.14, 0.0, 0.12], [0.2, -0.15, 0.0, 0.12],
		[0.0, -0.18, 0.02, 0.12], [0.0, 0.08, 0.15, 0.17], [-0.17, 0.05, 0.12, 0.13], [0.17, 0.05, 0.12, 0.13],
	]
	for p: Array in puffs:
		Toon.add(_cloud, Toon.ball(p[3], 10, 20), pink, Transform3D(Basis(), Vector3(p[0], p[1], p[2])))
	# Eyebrows: big black wedges, slanted down toward the middle (scheming).
	# (Each brow sits on a pivot so expressions can raise, drop and slant it.)
	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 0.12, 0.16, -0.27)
		_cloud.add_child(pivot)
		var b := Basis(Vector3.BACK, side * (PI * 0.5 + 0.38)) * Basis(Vector3.UP, PI / 6.0)
		Toon.add(pivot, Toon.tube(0.0, 0.045, 0.2, 3), ink, Transform3D(b.scaled(Vector3(1.0, 1.0, 0.45)), Vector3.ZERO))
		brows.append([pivot, side, pivot.transform])
	_build_mouths(ink)
	ride(_cloud, Vector3(0, 0.9, 0))

	# Bow tie at the collar.
	var front := front_point(0.0, 0.58, 0.02)
	for side: float in [-1.0, 1.0]:
		add_part(Toon.tube(0.0, 0.06, 0.11, 10), Transform3D(Basis(Vector3.BACK, side * PI * 0.5).scaled(Vector3(1.0, 1.0, 0.5)), front + Vector3(side * 0.055, 0, 0)), ink)
	add_part(Toon.ball(0.03, 8, 12), Transform3D(Basis(), front + Vector3(0, 0, -0.01)), ink)

	var coat := Toon.mat(JACKET, outline, 0.0, 0.0, 0.0)

	# Arms: blue sleeves, pink cuffs, white gloves.
	var cuff := Toon.mat(VEST, 3.0, 0.0, 0.0, 0.0)
	var glove := Toon.mat(Color("fbfbf6"), 3.0, 0.0, 0.0, 0.0)
	for side: float in [-1.0, 1.0]:
		var sh := Node3D.new()
		ride(sh, surface(0.0 if side > 0 else 180.0, 0.5, -0.03))
		_shoulders.append(sh)
		var arm := ToonArm.new()
		arm.upper_len = 0.25
		arm.fore_len = 0.25
		_root.add_child(arm)
		arm.build(coat, cuff)
		Toon.add(arm.hand, Toon.ball(0.055, 8, 14), glove, Transform3D(Basis().scaled(Vector3(1.0, 0.85, 1.15)), Vector3(0, 0, -0.04)))
		Toon.add(arm.hand, Toon.ball(0.022, 6, 10), glove, Transform3D(Basis(), Vector3(-side * 0.045, 0.03, -0.04)))
		if side > 0:
			# His pointer: a separate prop he holds (a stick with an arrow
			# tip), which he can make appear and disappear. Hidden until used.
			_pointer = Node3D.new()
			_pointer.name = "Pointer"
			_pointer.position = Vector3(0, 0.0, -0.05)
			_pointer.scale = Vector3.ONE * 0.001
			_pointer.visible = false
			arm.hand.add_child(_pointer)
			var stick := Toon.mat(Color("fbfbf6"), 3.0, 0.0, 0.0, 0.0)
			Toon.add(_pointer, Toon.capsule(0.012, 0.13), stick, Transform3D(Basis(), Vector3(0, 0.08, 0)))
			Toon.add(_pointer, Toon.tube(0.0, 0.03, 0.05, 6), stick, Transform3D(Basis(), Vector3(0, 0.16, 0)))
		_arms.append(arm)

	# Legs: while driving he sits like anyone else, legs out to the pedals.
	_legs = Node3D.new()
	_legs.name = "Legs"
	_root.add_child(_legs)
	var trousers := Toon.mat(LEGS, outline, 0.0, 0.0, 0.0)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.09
		_leg(_legs, trousers, [
			Vector3(x, 0.06, -0.06), Vector3(x * 1.15, 0.06, -0.22), Vector3(x * 1.25, 0.02, -0.36),
			Vector3(x * 1.25, -0.04, -0.44)])

	# Victory pose legs: sat cross-legged in mid-air (shown once he finishes).
	_cross = Node3D.new()
	_cross.name = "CrossedLegs"
	_cross.visible = false
	_root.add_child(_cross)
	for side: float in [-1.0, 1.0]:
		# Thighs out sideways past his coat, knees wide, shins crossing in front.
		var x := side * 0.1
		var lift := 0.035 if side > 0.0 else 0.0   # right shin tucked over the left
		_leg(_cross, trousers, [
			Vector3(x, 0.05, -0.1), Vector3(x * 2.4, 0.0, -0.18), Vector3(x * 3.0, -0.04 + lift, -0.28),
			Vector3(x * 1.2, -0.07 + lift, -0.36), Vector3(-x * 1.4, -0.06 + lift, -0.33)])


## One leg along `points`, tapering, with a rounded end.
func _leg(parent: Node3D, mat: Material, points: Array) -> void:
	var path := Toon.smooth_path(PackedVector3Array(points), 6)
	var radii: Array = []
	for i in path.size():
		radii.append(lerpf(0.075, 0.035, float(i) / (path.size() - 1)))
	Toon.add(parent, Toon.sweep(path, radii, 12), mat)
	Toon.add(parent, Toon.ball(0.035, 8, 12), mat, Transform3D(Basis(), points[points.size() - 1]))


## Make the pointer appear (a quick springy pop) or disappear (shrinks away).
func _set_pointer(show: bool) -> void:
	if show == _pointer_shown:
		return
	_pointer_shown = show
	if _pointer_tween:
		_pointer_tween.kill()
	_pointer_tween = create_tween()
	if show:
		_pointer.visible = true
		_pointer_tween.tween_property(_pointer, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_pointer_tween.tween_property(_pointer, "scale", Vector3.ONE * 0.001, 0.12).set_ease(Tween.EASE_IN)
		_pointer_tween.tween_callback(func() -> void: _pointer.visible = false)


func _radii(n: int, a: float, b: float) -> Array:
	var out: Array = []
	for i in n:
		out.append(lerpf(a, b, float(i) / (n - 1)))
	return out


func drive(state: Dictionary, delta: float) -> void:
	# Floating in victory, he's as smug as can be (beats the finisher's "happy").
	# (His routine floats him up early, so the pose uses whichever is up.)
	var pose := maxf(_float, _cheer_fly())
	if pose > 0.3:
		forced_expression = str(ad_pose.get("expr", "smug"))
		_forced_smug = true
	elif _forced_smug:
		forced_expression = ""
		_forced_smug = false
	super.drive(state, delta)
	# Victory pose: once he's finished he floats up off the seat, legs
	# crossed, bobbing. (He can fly; he just shows off.)
	# (He floats up partway through his pointer routine, and stays up.)
	var fly_up: bool = state.get("finished", false) and (cheer < 0.0 or cheer >= FLY.x)
	_float = move_toward(_float, 1.0 if fly_up else 0.0, delta * 1.2)
	pose = maxf(_float, _cheer_fly())
	# While lounging back, tip his head forward at the neck so he looks down
	# his nose at everyone (every head rider pivots together, face intact).
	var nod := ease(pose, -2.0) * 0.38 * float(ad_pose.get("nod", 1.0))
	if nod > 0.0:
		var neck := Vector3(0, NECK_Y * height, 0)
		var tip := Basis(Vector3.RIGHT, -nod)
		for r: Array in riders:
			var node: Node3D = r[0]
			if (r[1] as Vector3).y >= NECK_Y:
				node.position = neck + tip * (node.position - neck)
				node.rotation.x -= nod
	# Extra smug: eyes looking down his nose at you...
	if nod > 0.0:
		for p in _pupils:
			p.rotation.x = -0.45 * pose * float(ad_pose.get("nod", 1.0))
	# ...brows brought forward out of his tipped-back cloud, one cocked up.
	if pose > 0.3:
		for b: Array in brows:
			var n: Node3D = b[0]
			n.position.y += 0.05 * pose   # up, clear of the eyes (they sit above them, never across)
			n.position.z -= 0.06 * pose
			if float(b[1]) < 0.0 and bool(ad_pose.get("cock", true)):
				n.position.y += 0.035 * pose
				n.rotation.z -= 0.3 * pose
	for e: String in state.events:
		if e == "boost":
			_click = 0.55
	_click = maxf(_click - delta, 0.0)

	# His pointer pops into his hand when he clicks (boosts) and for the
	# victory pose, and pops away again otherwise. (His cheer works it by hand.)
	var twirling := _cheer_pointer()
	if not twirling:
		_set_pointer(_click > 0.0 or bool(ad_pose.get("pointer", false)))
	var up := ease(pose, -2.0)
	_root.position.y = -0.08 + up * (0.6 + sin(t * 2.2) * 0.05)
	# Lounging back in mid-air like it's an armchair (top tips toward +Z, behind).
	_root.rotation.x = up * (float(ad_pose.get("lean", 0.62)) + sin(t * 1.3) * 0.04)
	_legs.visible = pose < 0.5
	_cross.visible = not _legs.visible
	if pose > 0.5:
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var sh := _shoulders[i].global_position
			# (Relative to his leaned-back body, so the pose leans with him.)
			var lean := _root.global_basis.orthonormalized()
			var target := sh + lean * (Vector3(0.14, 0.45, -0.12) if side > 0.0 else Vector3(-0.3, -0.12, -0.08))
			if ad_pose.has("hands"):
				target = sh + lean * (ad_pose.hands[i] as Vector3)
			elif side > 0.0:
				target += lean * Vector3(0, sin(t * 6.0) * 0.04, 0)   # clicking away
			_arms[i].reach(sh, target, global_basis * Vector3(side, -0.6, 0.35))
		return

	# Hands on the wheel; the right hand pops up to click his pointer on a
	# boost (or to twirl it in his cheer); both fly up when spun out.
	var bow := _bowing()
	var grips := [] if kart_body == null else [kart_body.wheel_grip_l.global_position, kart_body.wheel_grip_r.global_position]
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var sh := _shoulders[i].global_position
		var target: Vector3 = grips[i] if not grips.is_empty() else global_transform * Vector3(side * 0.18, 0.25, -0.45)
		if state.spinning:
			target = sh + global_basis * Vector3(side * 0.25, 0.4 + sin(t * 18.0 + i) * 0.08, 0.0)
		elif bow > 0.0:   # (trick: one hand sweeps in to his waistcoat, the other out behind)
			var sweep := smoothstep(TURN.x, BOW.x, trick)
			var pose_at := Vector3(-0.12, -0.18, -0.24).lerp(Vector3(0.36, 0.2, -0.12), 1.0 - sweep) if side > 0.0 else Vector3(-0.34, 0.06, 0.18)
			target = target.lerp(sh + global_basis * pose_at, bow)
		elif side > 0.0 and twirling:   # (out to the side, clear of his cloud)
			target = sh + global_basis * Vector3(0.34, 0.26, -0.12)
		elif side > 0.0 and _click > 0.0:
			target = sh + global_basis * Vector3(0.12, 0.42, -0.15)
		_arms[i].reach(sh, target, global_basis * Vector3(side, -0.6, 0.35))


# --- Cheer: pointer flip, poof, then up into his flying pose ------------------------

## Cheer timeline (share of cheer_time): the pointer pops into his raised
## hand, he tosses it into a double flip and catches it, it vanishes in a
## puff of smoke, then he floats up cross-legged (and stays up: see drive).
const POINTER_IN := 0.08
const FLIP := Vector2(0.1, 0.34)
const POOF_AT := 0.4
const FLY := Vector2(0.42, 0.62)   # rise starts, fully up (then he stays up)

var _poofed := false
var _twirled := false


func _on_cheer() -> void:
	super._on_cheer()
	_poofed = false
	if _pointer_tween:
		_pointer_tween.kill()


## No spin: the cheer is all hands and floating.
func _cheer_motion(_p: float) -> Transform3D:
	return Transform3D.IDENTITY


func _cheer_fly() -> float:
	if cheer < 0.0:
		return 0.0
	return smoothstep(FLY.x, FLY.y, cheer)


## Works the pointer by hand during the cheer. True while it's his to hold.
func _cheer_pointer() -> bool:
	if cheer < 0.0 or cheer > POOF_AT + 0.06:
		if _twirled:   # (cheer over: back to normal, hidden)
			_twirled = false
			_pointer.rotation.x = 0.0
			_pointer.position = Vector3(0, 0.0, -0.05)
			if _click <= 0.0:
				_pointer.visible = false
				_pointer.scale = Vector3.ONE * 0.001
				_pointer_shown = false
		return false
	_pointer.visible = true
	_pointer_shown = true
	_twirled = true
	var grow := clampf(cheer / POINTER_IN, 0.0, 1.0)
	var s := 1.0 + sin(grow * PI) * 0.35   # springy pop in
	if cheer > POOF_AT:
		s = maxf(1.0 - (cheer - POOF_AT) / 0.03, 0.001)
	else:
		s *= grow
	_pointer.scale = Vector3.ONE * maxf(s * 1.8, 0.001)
	# Tossed up out of his glove, end over end twice, caught again.
	var f := clampf((cheer - FLIP.x) / (FLIP.y - FLIP.x), 0.0, 1.0)
	_pointer.rotation.x = -TAU * 2.0 * smoothstep(0.0, 1.0, f)
	_pointer.position = Vector3(0, sin(f * PI) * 0.22, -0.05)
	if cheer >= POOF_AT and not _poofed:
		_poofed = true
		_poof(_pointer.global_position)
	return true


## A little cartoon puff of smoke where the pointer was.
func _poof(at: Vector3) -> void:
	var puff := Node3D.new()
	add_child(puff)
	puff.global_position = at
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.97, 1.0)
	var tw := puff.create_tween().set_parallel(true)
	for i in 7:
		var a := TAU * i / 7.0
		var mi := MeshInstance3D.new()
		var b := SphereMesh.new()
		b.radius = 0.05
		b.height = 0.1
		mi.mesh = b
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3.ONE * 0.3
		puff.add_child(mi)
		var dir := Vector3(cos(a), sin(a), 0.0) * 0.13
		tw.tween_property(mi, "position", dir, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(mi, "scale", Vector3.ONE * 1.1, 0.12).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.16).set_delay(0.14).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(puff.queue_free)
	Sfx.at(self, "cheer_poof")


## A point on the front of his cloud face (cloud space).
func _face_pt(x: float, y: float, out := 0.012) -> Vector3:
	var k := 1.0 - pow(x / 0.325, 2.0) - pow(y / 0.2375, 2.0)
	return Vector3(x, y, -0.25 * sqrt(maxf(k, 0.05)) - out)


func _line(points: Array, r := 0.012) -> ArrayMesh:
	var p := PackedVector3Array()
	for q: Vector2 in points:
		p.append(_face_pt(q.x, q.y))
	var path := Toon.smooth_path(p, 5)
	return Toon.sweep(path, _radii(path.size(), r, r), 8)


## Every mouth he can pull, built once; expressions just swap which shows.
func _build_mouths(ink: Material) -> void:
	var shapes := {}
	# His trademark smirk, curling up at one end.
	shapes["smirk"] = [[_line([Vector2(0.09, -0.12), Vector2(0.0, -0.145), Vector2(-0.1, -0.14), Vector2(-0.17, -0.1)]), ink]]
	# Smug: the smirk pushed further up the cheek.
	shapes["smug"] = [[_line([Vector2(0.1, -0.13), Vector2(0.0, -0.145), Vector2(-0.1, -0.13), Vector2(-0.16, -0.08), Vector2(-0.15, -0.05)]), ink]]
	# Grin: a big wide smile.
	shapes["grin"] = [[_line([Vector2(-0.16, -0.09), Vector2(-0.08, -0.15), Vector2(0.0, -0.165), Vector2(0.08, -0.15), Vector2(0.16, -0.09)], 0.014), ink]]
	# Frown: the smile flipped.
	shapes["frown"] = [[_line([Vector2(-0.11, -0.16), Vector2(-0.05, -0.13), Vector2(0.0, -0.125), Vector2(0.05, -0.13), Vector2(0.11, -0.16)]), ink]]
	# Wavy dizzy mouth.
	shapes["wavy"] = [[_line([Vector2(-0.12, -0.14), Vector2(-0.07, -0.12), Vector2(-0.02, -0.15), Vector2(0.03, -0.12), Vector2(0.08, -0.15), Vector2(0.12, -0.13)]), ink]]
	# Open mouths: a dark oval (small "o" when shocked, wide when excited).
	var dark := Toon.mat(Color("3a0d22"), 3.0, 0.0, 0.0, 0.0)
	shapes["o"] = [[Toon.baked(Toon.ball(0.04, 8, 14), Transform3D(Basis().scaled(Vector3(0.9, 1.2, 0.35)), _face_pt(0.0, -0.14, 0.0))), dark]]
	shapes["open"] = [[Toon.baked(Toon.ball(0.06, 8, 14), Transform3D(Basis().scaled(Vector3(1.5, 0.9, 0.35)), _face_pt(0.0, -0.13, 0.0))), dark]]
	# Gritted teeth: a white bar of teeth with a line through it.
	var teeth := Toon.mat(Color("fbfbf6"), 3.0, 0.0, 0.0, 0.0)
	shapes["gritted"] = [
		[Toon.baked(Toon.soft_box(Vector3(0.2, 0.06, 0.03), 4.0), Transform3D(Basis(), _face_pt(0.0, -0.135, -0.01))), teeth],
		[_line([Vector2(-0.09, -0.135), Vector2(0.0, -0.135), Vector2(0.09, -0.135)], 0.005), ink],
	]
	for shape: String in shapes:
		var n := Node3D.new()
		n.name = "Mouth_" + shape
		n.visible = shape == "smirk"
		_cloud.add_child(n)
		for part: Array in shapes[shape]:
			Toon.add(n, part[0], part[1])
		_mouths[shape] = n


func _on_expression(expr: String) -> void:
	var want: String = MOUTH_FOR.get(expr, "smirk")
	for shape: String in _mouths:
		(_mouths[shape] as Node3D).visible = shape == want


# --- Trick: the showman's bow ----------------------------------------------------------

## The host takes a bow: he turns round to his audience (the camera), sweeps
## one gloved hand in to his waistcoat with the other out behind him, bows
## low from the waist, comes back up and turns to the road again.
## Timeline (share of trick_time): turned round by, bowed low by, rises from, turns back from.
const TURN := Vector2(0.2, 0.8)
const BOW := Vector2(0.38, 0.62)


func _on_trick() -> void:
	express("happy", trick_time)


## 0..1: how much of the trick's pose he's in (round and bowing).
func _bowing() -> float:
	if trick < 0.0:
		return 0.0
	return smoothstep(0.0, TURN.x, trick) * (1.0 - smoothstep(TURN.y, 1.0, trick))


func _trick_motion(p: float) -> Transform3D:
	var yaw := PI * smoothstep(0.0, TURN.x, p) + PI * smoothstep(TURN.y, 1.0, p)
	var low := smoothstep(TURN.x, BOW.x, p) * (1.0 - smoothstep(BOW.y, TURN.y, p))
	# (Bows forward from the hips: forward is -Z, so the top tips toward -Z.)
	return spin_about(Vector3(0, 0.05, 0), Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.85 * low))
