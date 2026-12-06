extends BingitSkater
## Gobby, from Bingit Hockey (art by Psychic Duck). A lime-green goblin bean,
## wider at the top, with big pointed ears, a dark green brow over his eyes,
## and a brown loincloth held up by orange straps.


func _init() -> void:
	color = Color("8fe84b")
	height = 1.05
	rings = [
		[0.0, 0.02, 0.02, 0.0],
		[0.015, 0.1, 0.12, 0.0],
		[0.05, 0.15, 0.18, 0.0],
		[0.15, 0.17, 0.2, 0.0],
		[0.35, 0.19, 0.23, 0.0],
		[0.55, 0.22, 0.27, -0.01],
		[0.75, 0.23, 0.28, -0.02],
		[0.88, 0.21, 0.26, -0.02],
		[0.95, 0.17, 0.21, -0.02],
		[0.99, 0.09, 0.12, -0.02],
		[1.0, 0.02, 0.03, -0.02],
	]
	eye_y = 0.7
	eye_z = -0.31
	eye_spacing = 0.1
	eye_size = Vector3(0.13, 0.14, 0.09)
	pupil_size = 0.06
	cheer_time = 1.1
	trick_time = 1.0


func _extras(_body: Node3D) -> void:
	var skin := Toon.mat(color, outline, 0.0, 0.0, 0.0)
	var dark := Toon.mat(Color("2f8a22"), 0.0, 0.0, 0.0, 0.0)
	var cloth := Toon.mat(Color("7a3d12"), outline, 0.0, 0.0, 0.0)
	var strap := Toon.mat(Color("ff6a1a"), 0.0, 0.0, 0.0, 0.0)

	# Big pointed ears sticking out and up from the sides of his head.
	for side: float in [-1.0, 1.0]:
		var base := surface(0.0 if side > 0 else 180.0, 0.84, -0.03)
		var ear := Toon.tube(0.0, 0.1, 0.4, 12)
		var b := Basis(Vector3.BACK, -side * 1.05) * Basis(Vector3.RIGHT, 0.25) * Basis().scaled(Vector3(1.0, 1.0, 0.45))
		add_part(ear, Transform3D(b, base + b.y * 0.17), skin)

	# Brows: one short dark line over each eye (no unibrow).
	for side: float in [-1.0, 1.0]:
		var brow := Node3D.new()
		Toon.add(brow, Toon.capsule(0.016, 0.1), dark, Transform3D(Basis(Vector3.BACK, PI * 0.5 - side * 0.12), Vector3.ZERO))
		ride(brow, Vector3(side * eye_spacing, eye_y + eye_size.y * 0.95, eye_z - 0.02))
		brows.append([brow, side])

	# Loincloth: a slightly bigger band of the body around his middle.
	var band: Array = []
	for r: Array in rings:
		var y: float = r[0]
		if y >= 0.1 and y <= 0.36:
			band.append([y, r[1] * 1.07 + 0.005, r[2] * 1.07 + 0.005, r[3]])
	band.insert(0, [0.08, rings[3][1] * 1.06, rings[3][2] * 1.06, 0.0])
	band.append([0.36, 0.2, 0.245, 0.0])
	band.append([0.37, 0.15, 0.18, 0.0])
	add_part(Toon.loft(band, 3.2, 32), Transform3D.IDENTITY, cloth)

	# Suspenders: from a button on the front of the cloth, curving up and out
	# around his side (highest at the side, as in the art), then down to a
	# button on the back. Built from short segments hugging the body.
	const SEGMENTS := 24
	const START := 22.0   # degrees either side of front/back centre
	const LOW := 0.36
	const RISE := 0.11
	for side: float in [-1.0, 1.0]:
		var pts: Array[Vector3] = []
		for i in SEGMENTS + 1:
			var t := float(i) / SEGMENTS
			var u := lerpf(START, 180.0 - START, t)
			var y := LOW + RISE * sin(PI * t)
			pts.append(surface(270.0 + side * u, y, 0.01))
		for i in SEGMENTS:
			var a := pts[i]
			var b := pts[i + 1]
			var mid := (a + b) * 0.5
			var up := (b - a).normalized()
			var n := Vector3(mid.x, 0.0, mid.z).normalized()
			var x := up.cross(n).normalized()
			var z := x.cross(up).normalized()
			add_part(Toon.box(Vector3(0.042, a.distance_to(b) * 1.2, 0.018)), Transform3D(Basis(x, up, z), mid), strap)
		for end: Vector3 in [pts[0], pts[SEGMENTS]]:
			var n := Vector3(end.x, 0.0, end.z).normalized()
			add_part(Toon.ball(0.022, 6, 10), Transform3D(Basis(), end + n * 0.01), strap)


## Cheer: no flip, he just giggles mischievously: little "hehehe" bounces,
## a squinty grin and shifty eyes darting side to side.

func _on_cheer() -> void:
	express("happy", cheer_time)


func _cheer_motion(p: float) -> Transform3D:
	var fade := 1.0 - smoothstep(0.75, 1.0, p)
	var beat := sin(p * PI * 11.0)
	var up := absf(beat) * 0.07 * fade
	var wiggle := beat * 0.13 * fade
	return Transform3D(Basis(Vector3.FORWARD, wiggle), Vector3(0, up, 0))


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	if trick >= 0.0:
		_peek_eyes()
	if cheer < 0.0:
		return
	# Each "he" squashes him a little.
	if int(cheer * 11.0) != int((cheer - delta / cheer_time) * 11.0):
		_squash_v -= 3.5
		_wide_v += 2.0
	# Shifty eyes: snapping left, right, left...
	var look := 0.55 if int(cheer * 5.0) % 2 == 0 else -0.55
	for pu in _pupils:
		pu.rotation = Vector3(0.1, look, 0.0)


## Trick: peek-a-boo. He ducks right down out of sight in his kart, then pops
## up leaning out over one side (either), eyes darting about, and settles.
## Timeline (share of trick_time): hidden by, peek starts, peek ends.
const DUCK := Vector3(0.18, 0.4, 0.72)
var _peek_side := 1.0


func _on_trick() -> void:
	super._on_trick()
	_peek_side = -1.0 if randf() < 0.5 else 1.0


func _trick_pose(p: float) -> Dictionary:
	if p < DUCK.y:
		return {"squash": -0.38, "wide": 0.25, "eye": 0.6}
	if p < DUCK.z:
		return {"squash": 0.2, "eye": 1.5, "bend": Vector2(0.15 * _peek_side, 0.0)}
	return {"squash": 0.0}


func _trick_motion(p: float) -> Transform3D:
	var down := smoothstep(0.0, DUCK.x, p) * (1.0 - smoothstep(DUCK.y - 0.04, DUCK.y + 0.06, p))
	var out := smoothstep(DUCK.x, DUCK.y, p) * (1.0 - smoothstep(DUCK.z, 1.0, p))
	return Transform3D(Basis(Vector3.FORWARD, out * 0.35 * _peek_side), Vector3(out * 0.3 * _peek_side, -down * 0.6, 0))


## Peeking out: eyes snapping this way and that.
func _peek_eyes() -> void:
	if trick < DUCK.y or trick > DUCK.z:
		return
	var look := 0.6 if int(trick * 14.0) % 2 == 0 else -0.6
	for pu in _pupils:
		pu.rotation = Vector3(0.1, look, 0.0)
