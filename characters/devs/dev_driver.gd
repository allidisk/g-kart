class_name DevDriver
extends Driver
## The five people who make the games, after the user's own marker drawings
## (2026-12): one shared build (round head, hooded sweater with a front
## pocket, ball hands, flared trousers) and a LOOKS entry each. Faces are ink
## strokes laid on the head, like the drawings.
##
## Sizes are in the drawings' scale: standing up, Jojo is about 1.1 tall.
## Forward is -Z, so +X is their right.

const INK := Color("14121a")
const SKIN := Color("f3c6a5")
const JEANS := Color("4a6796")
## Her ponytail: true = swings behind her head when she faces left; false =
## always on the same side of the picture.
const PONYTAIL_SWINGS := true
## How far forward they sit, so their hands reach the wheel.
const SIT_Z := {"jojo": -0.06, "nai": -0.12, "twan": -0.04, "hendrix": -0.05, "elec": -0.05}

## leg / torso: heights. hem / shoulder: half widths. head: half size.
const LOOKS := {
	"jojo": {"scale": 1.0, "leg": 0.28, "torso": 0.34, "hem": 0.115, "shoulder": 0.15, "head": Vector3(0.172, 0.168, 0.162),
		"top": Color("8d9098"), "line": Color("3a3b42"), "hood": true, "hair": Color("24232b")},
	"nai": {"scale": 0.84, "leg": 0.23, "torso": 0.31, "hem": 0.1, "shoulder": 0.135, "head": Vector3(0.18, 0.182, 0.17),
		"top": Color("34353e"), "line": Color("0c0b10"), "hood": true, "hair": Color("24232b")},
	"twan": {"scale": 1.0, "leg": 0.33, "torso": 0.4, "hem": 0.15, "shoulder": 0.2, "head": Vector3(0.187, 0.165, 0.17),
		"top": Color("2f5f43"), "line": Color("16301f"), "hood": true, "hair": Color("d4662a")},
	"hendrix": {"scale": 1.0, "leg": 0.37, "torso": 0.34, "hem": 0.128, "shoulder": 0.165, "head": Vector3(0.185, 0.165, 0.17),
		"top": Color("b6b7ba"), "line": Color("5c5f68"), "hood": false, "hair": Color("b8935a")},
	"elec": {"scale": 1.0, "leg": 0.36, "torso": 0.36, "hem": 0.135, "shoulder": 0.172, "head": Vector3(0.168, 0.168, 0.162),
		"top": Color("34353e"), "line": Color("0c0b10"), "hood": true, "hair": Color("a87a4c")},
}

## Which of LOOKS this is (set by each one's own script before _ready).
var who := "jojo"
var look := {}
var _skin: Material
var _hair: Material
var _ink: Material
var _root: Node3D      # everything, at their size
var _torso: Node3D
var _head: Node3D
var _rings: Array = []     # the sweater's shape, for drawing on it
var _arms: Array[DevArm] = []
var _hips: Array[Node3D] = []


func _ready() -> void:
	look = LOOKS[who]
	_root = Node3D.new()
	_root.scale = Vector3.ONE * float(look.scale) * SEATED
	add_child(_root)
	_skin = Toon.mat(SKIN, 3.5, 0.0, 0.0, 0.0)
	_hair = Toon.mat(look.hair, 3.5, 0.0, 0.0, 0.12)
	_ink = Toon.mat(INK, 0.0, 0.0, 0.0, 0.0)
	_build_legs()
	_build_torso()
	_build_arms()
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, float(look.torso) + 0.045 + look.head.y, 0)
	_torso.add_child(_head)
	Toon.add(_head, Toon.soft_box(look.head * 2.0, 2.0, 24, 36), _skin, Transform3D.IDENTITY, "Skull")
	match who:
		"jojo":
			_jojo()
		"nai":
			_nai()
		"twan":
			_twan()
		"hendrix":
			_hendrix()
		"elec":
			_elec()


# --- The body --------------------------------------------------------------------

func _build_legs() -> void:
	var jeans := Toon.mat(JEANS, 3.5, 0.0, 0.0, 0.0)
	var h: float = look.leg
	var w: float = look.hem * 0.5
	for side: float in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(side * w * 1.02, 0.05, -0.02)
		_root.add_child(hip)
		_hips.append(hip)
		# One piece down to the pointed toes, turned out like in the drawings.
		Toon.add(hip, Toon.loft([
			[-h, 0.0, 0.0, -0.05],
			[-h + 0.004, w * 1.0, 0.115, -0.055],
			[-h + 0.03, w * 1.02, 0.105, -0.045],
			[-h + 0.07, w * 1.0, 0.07, -0.01],
			[-h + 0.11, w * 0.98, w * 1.05, 0.0],
			[-h * 0.4, w * 0.96, w * 1.1, 0.0],
			[0.0, w * 1.0, w * 1.2, 0.0],
			[0.04, 0.0, 0.0, 0.0],
		], 2.3), jeans, Transform3D(Basis(Vector3.UP, -side * 0.75), Vector3.ZERO))


func _build_torso() -> void:
	_torso = Node3D.new()
	_torso.name = "Torso"
	_torso.position.y = 0.0
	_root.add_child(_torso)
	var h: float = look.torso
	var a: float = look.hem
	var b: float = look.shoulder
	_rings = [
		[-0.002, a * 0.8, a * 0.6, 0.0],
		[0.0, a * 1.0, a * 0.8, 0.0],
		[0.03, a * 1.06, a * 0.86, 0.0],
		[h * 0.35, a * 1.0, a * 0.82, 0.0],
		[h * 0.7, lerpf(a, b, 0.55), a * 0.8, 0.0],
		[h * 0.86, b * 0.88, a * 0.72, 0.0],
		[h * 0.95, b * 0.66, a * 0.6, 0.0],
		[h, 0.072, 0.07, 0.0],
		[h + 0.004, 0.0, 0.0, 0.0],
	]
	Toon.add(_torso, Toon.loft(_rings, 2.4, 36), Toon.mat(look.top, 3.5, 0.0, 0.0, 0.1), Transform3D.IDENTITY, "Sweater")
	var hem := PackedVector3Array()   # (an ink line round the hem)
	for i in 49:
		var u := TAU * i / 48.0
		hem.append(Vector3(Toon._sp(cos(u), 2.0 / 2.4) * a, 0.0, Toon._sp(sin(u), 2.0 / 2.4) * a * 0.8))
	Toon.add(_torso, Toon.sweep(hem, _same(0.0042, 49), 8), _ink)
	Toon.add(_torso, Toon.tube(0.056, 0.06, 0.12, 20), _skin, Transform3D(Basis(), Vector3(0, h + 0.03, 0)), "Neck")
	if not look.hood:
		# A plain round collar.
		Toon.add(_torso, _ring_path(0.066, h + 0.002, 0.011), Toon.mat(look.top, 3.0, 0.0, 0.0, 0.1))
		return
	# The hood, lying down behind the neck: a fat roll that thins out to the
	# front, with the bag of it hanging at the back.
	var top := Toon.mat(look.top, 3.5, 0.0, 0.0, 0.1)
	var pts := PackedVector3Array()
	var radii: Array = []
	for i in 25:
		var az := lerpf(-150.0, 150.0, i / 24.0)   # (0 = straight back)
		var back := cos(deg_to_rad(az)) * 0.5 + 0.5
		var r := lerpf(0.074, 0.1, back)
		pts.append(Vector3(sin(deg_to_rad(az)) * r, h + lerpf(-0.012, 0.028, back), cos(deg_to_rad(az)) * r))
		radii.append(0.0 if i in [0, 24] else lerpf(0.012, 0.042, back))
	Toon.add(_torso, Toon.sweep(pts, radii, 14), top, Transform3D.IDENTITY, "Hood")
	Toon.add(_torso, Toon.soft_box(Vector3(0.21, 0.19, 0.1), 2.4), top, Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, h - 0.045, a * 0.72 + 0.02)), "HoodBag")
	# The front pocket.
	var line := Toon.mat(look.line, 0.0, 0.0, 0.0, 0.0)
	var px := a * 0.62
	_draw(_torso, [Vector2(-px, 0.035), Vector2(-px * 0.72, 0.035 + h * 0.23), Vector2(px * 0.72, 0.035 + h * 0.23), Vector2(px, 0.035), Vector2(-px, 0.035)], 0.006, line, _on_sweater, false)


func _build_arms() -> void:
	var sleeve := Toon.mat(look.top, 3.5, 0.0, 0.0, 0.1)
	for side: float in [-1.0, 1.0]:
		var arm := DevArm.new()
		arm.name = "Arm%s" % ("R" if side > 0.0 else "L")
		var len: float = look.torso * 0.94
		arm.upper_len = len * 0.5
		arm.fore_len = len * 0.5
		arm.radius = look.shoulder * 0.31
		_torso.add_child(arm)
		arm.build(sleeve)
		Toon.add(arm.hand, Toon.ball(0.047, 12, 20), _skin, Transform3D(Basis(), Vector3(0, 0, -0.022)))
		_arms.append(arm)


# --- The five heads ----------------------------------------------------------------

func _jojo() -> void:
	# Hair parted in front: chin length down their right side and the back, ends
	# flicking out, short over their left; a tuft standing up.
	_shell(0.022, func(az: float) -> float:
		if az < 0.0:
			return _curve(-az, [[0, 0.115], [12, 0.1], [35, 0.07], [66, 0.035], [80, -0.005], [105, -0.035], [125, -0.16], [180, -0.178]])
		return _curve(az, [[0, 0.115], [12, 0.1], [35, 0.07], [66, 0.035], [74, -0.1], [85, -0.16], [180, -0.178]]), 0.985, 0.035)
	# (the lock by that ear, pointing at the cheek)
	_tuft([Vector3(0.168, 0.04, -0.02), Vector3(0.17, -0.02, -0.045), Vector3(0.148, -0.058, -0.1)], [0.0, 0.026, 0.0])
	_part()
	_tuft([Vector3(-0.005, 0.14, -0.06), Vector3(-0.015, 0.2, -0.075), Vector3(-0.05, 0.25, -0.07)], [0.06, 0.036, 0.0])
	# The cowlick, floating clear of his head.
	var lick := Node3D.new()
	lick.name = "Cowlick"
	lick.position = Vector3(0.14, 0.25, 0.13)
	_head.add_child(lick)
	var drop := PackedVector3Array()
	var radii: Array = []
	for i in 17:
		var p := i / 16.0
		drop.append(Vector3(-0.07, -0.075, -0.05) * (p - 0.35))
		radii.append(0.04 * sin(PI * sqrt(p)) * (0.75 + 0.25 * p) if i < 16 else 0.0)
	Toon.add(lick, Toon.sweep(drop, radii, 16), _hair)
	_nose(-0.052)
	_mustache(-0.078, 0.047, 0.0125)
	_shell_band(0.014, 34.0, func(az: float) -> Vector2: return Vector2(-0.165, -0.126 - 0.022 * pow(absf(az) / 34.0, 2.0)))


func _nai() -> void:
	# Hair combed flat from the part, back into a ponytail. It always shows on
	# the same side with its flick pointing out, whatever the camera (the user's
	# idea, like Mickey's ears).
	_shell(0.014, func(az: float) -> float:
		return _curve(absf(az), [[0, 0.125], [12, 0.108], [40, 0.07], [75, 0.045], [120, -0.03], [180, -0.1]]), 0.0, 0.0)
	_part()
	var tail := _tuft([Vector3(0.1, 0.1, 0.06), Vector3(0.165, 0.137, 0.06), Vector3(0.235, 0.1, 0.06), Vector3(0.255, 0.0, 0.06), Vector3(0.25, -0.1, 0.06), Vector3(0.325, -0.16, 0.06)],
		[0.03, 0.04, 0.05, 0.053, 0.046, 0.0])
	_tail = tail
	tail.name = "Ponytail"
	tail.extra_cull_margin = 0.4
	var m: ShaderMaterial = _hair.duplicate()
	m.next_pass = m.next_pass.duplicate()
	for pass_mat: ShaderMaterial in [m, m.next_pass]:
		pass_mat.set_shader_parameter("face_camera", true)
		pass_mat.set_shader_parameter("face_camera_swing", PONYTAIL_SWINGS)
	tail.material_override = m
	for side: float in [-1.0, 1.0]:
		# A lash flicking off each outer corner.
		_draw(_head, [Vector2(side * 0.098, 0.05), Vector2(side * 0.122, 0.068)], [0.0085, 0.003], _ink, _on_face)
	_nose(-0.062)


func _twan() -> void:
	# Short ginger curls, a beard round the jaw, and a mustache that doesn't meet it.
	_shell(0.026, func(az: float) -> float:
		return _curve(absf(az), [[0, 0.082], [45, 0.078], [66, 0.06], [80, -0.015], [98, -0.08], [180, -0.125]]), 0.0, 0.0, 0.017)
	_shell_band(0.013, 98.0, func(az: float) -> Vector2:
		var a := absf(az)
		return Vector2(_curve(a, [[0, -0.163], [60, -0.155], [98, -0.1]]), _curve(a, [[0, -0.135], [22, -0.12], [50, -0.07], [75, -0.015], [98, 0.02]])))
	_mustache(-0.068, 0.055, 0.0125)
	_nose(-0.04)
	for side: float in [-1.0, 1.0]:
		var f := Vector2(side * 0.066, -0.012)   # (the frame; the eyes in it are part of the face)
		_draw(_head, [f + Vector2(0.05, 0.0), f + Vector2(0.05, 0.05), f + Vector2(-0.05, 0.05), f + Vector2(-0.05, 0.0), f + Vector2(0.05, 0.0)], 0.0085, _ink, _on_glasses, false)
		# The arms of his glasses, back to his ears.
		var arm := PackedVector3Array()
		for i in 7:
			var p := _on_face(Vector2(0.118, 0.018), 0.009)
			arm.append(Vector3(side * lerpf(p.x, look.head.x + 0.012, sqrt(i / 6.0)), 0.018, lerpf(p.z, 0.02, i / 6.0)))
		Toon.add(_head, Toon.sweep(arm, _same(0.0075, 7), 8), _ink)
	_draw(_head, [Vector2(-0.016, 0.016), Vector2(0.016, 0.016)], 0.008, _ink, _on_glasses)


func _hendrix() -> void:
	# Smooth hair down to the neck, parted in the middle.
	_shell(0.024, func(az: float) -> float:
		var a := absf(az)
		if a < 70.0:
			return _curve(a, [[0, 0.112], [12, 0.098], [40, 0.062], [70, 0.04]])
		return _curve(a, [[70, 0.04], [77, -0.12], [82, -0.165], [104, -0.165], [108, -0.205], [180, -0.205]]), 0.94, 0.0)
	_part()
	_nose(-0.032)


func _elec() -> void:
	# Bald under a red cap. Beard up to the cap; the mustache stands alone.
	var red := Toon.mat(Color("d8262c"), 3.5, 0.0, 0.0, 0.12)
	_shell(0.02, func(_az: float) -> float: return 0.056, 0.0, 0.0, 0.0, red)
	var brim := Toon.soft_box(Vector3(0.29, 0.024, 0.27), 2.3).surface_get_arrays(0)
	var verts: PackedVector3Array = brim[Mesh.ARRAY_VERTEX]
	for i in verts.size():   # (its sides curve down)
		verts[i].y -= verts[i].x * verts[i].x * 1.5
	brim[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, brim)
	Toon.add(_head, mesh, red, Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.078, -0.185)), "Brim")
	Toon.add(_head, Toon.ball(0.012, 8, 12), red, Transform3D(Basis(), Vector3(0, look.head.y + 0.02, 0)))
	var white := Toon.mat(Color.WHITE, 0.0, 0.0, 0.0, 0.0)
	for i in 3:   # 777
		var x := (1 - i) * 0.058   # (+X is the viewer's left)
		_draw(_head, [Vector2(x + 0.021, 0.152), Vector2(x - 0.019, 0.152), Vector2(x + 0.006, 0.105)], 0.0075, white, _on_cap, false)
	_shell_band(0.012, 100.0, func(az: float) -> Vector2:
		var a := absf(az)
		return Vector2(_curve(a, [[0, -0.166], [60, -0.158], [100, -0.1]]), _curve(a, [[0, -0.128], [25, -0.112], [48, -0.07], [64, 0.0], [72, 0.058], [100, 0.058]])))
	_nose(-0.034)
	_mustache(-0.058, 0.055, 0.0135)
	# The G on his chest.
	var g: Array = []
	var m := Vector2(0, look.torso * 0.62)
	for i in 19:
		var a := deg_to_rad(lerpf(45.0, 318.0, i / 18.0))
		g.append(m + Vector2(-cos(a) * 0.052, sin(a) * 0.058))
	g.append(m + Vector2(-0.044, -0.006))
	g.append(m + Vector2(-0.006, -0.006))
	var logo := Toon.mat(Color("e0282e"), 0.0, 0.0, 0.0, 0.0)
	_draw(_torso, g, 0.0105, logo, _on_sweater, false)
	for spur: Array in [[Vector2(-0.044, 0.056), Vector2(-0.044, 0.026)], [Vector2(-0.044, -0.006), Vector2(-0.044, -0.058)]]:
		_draw(_torso, spur.map(func(p: Vector2) -> Vector2: return m + p), 0.0105, logo, _on_sweater, false)


# --- Parts of a face ---------------------------------------------------------------

func _nose(y: float) -> void:
	Toon.add(_head, Toon.ball(0.015, 10, 16), Toon.mat(SKIN.darkened(0.08), 3.0, 0.0, 0.0, 0.0), Transform3D(Basis(), _on_face(Vector2(0, y), 0.006)), "Nose")


## Full in the middle, drooping to thin ends.
func _mustache(y: float, half: float, r: float) -> void:
	_draw(_head, [Vector2(-half, y - 0.008), Vector2(-half * 0.5, y + 0.001), Vector2(0, y + 0.003), Vector2(half * 0.5, y + 0.001), Vector2(half, y - 0.008)],
		[r * 0.35, r * 0.95, r, r * 0.95, r * 0.35], Toon.mat(look.hair, 2.0, 0.0, 0.0, 0.0), _on_face)


## The parting: a short curved stroke up from the fringe.
func _part() -> void:
	_draw(_head, [Vector2(0.0, 0.108), Vector2(-0.006, 0.128), Vector2(-0.026, 0.146)], [0.008, 0.007, 0.004], _ink, _on_hair)


func _hair_flat() -> Material:
	return Toon.mat((look.hair as Color).darkened(0.25), 0.0, 0.0, 0.0, 0.0)


## A tapering lock of hair along a curve.
func _tuft(ctrl: Array, radii: Array) -> MeshInstance3D:
	var path := Toon.smooth_path(PackedVector3Array(ctrl), 6)
	return Toon.add(_head, Toon.sweep(path, _spread(radii, path.size()), 14), _hair)


# --- Drawing on curved surfaces ------------------------------------------------------

## A point on the front of the head, `off` above the skin.
func _on_face(p: Vector2, off: float) -> Vector3:
	return _front(p, look.head, off)


func _on_hair(p: Vector2, off: float) -> Vector3:
	return _front(p, look.head + Vector3.ONE * (0.014 if who == "nai" else 0.022), off)


func _on_cap(p: Vector2, off: float) -> Vector3:
	return _front(p, look.head + Vector3.ONE * 0.02, off)


## (glasses stand a little off the face, and flatter)
func _on_glasses(p: Vector2, off: float) -> Vector3:
	var q := _front(p, look.head, off + 0.012)
	q.z = minf(q.z, -look.head.z * 0.8)
	return q


static func _front(p: Vector2, half: Vector3, off: float) -> Vector3:
	var k := clampf(1.0 - pow(p.x / half.x, 2.0) - pow(p.y / half.y, 2.0), 0.0, 1.0)
	var q := Vector3(p.x, p.y, -sqrt(k) * half.z)
	return q + (q / (half * half)).normalized() * off


## A point on the front of the sweater.
func _on_sweater(p: Vector2, off: float) -> Vector3:
	for i in _rings.size() - 1:
		var a: Array = _rings[i]
		var b: Array = _rings[i + 1]
		if p.y <= b[0] or i == _rings.size() - 2:
			var f := clampf((p.y - a[0]) / (b[0] - a[0]), 0.0, 1.0)
			var w := lerpf(a[1], b[1], f)
			var d := lerpf(a[2], b[2], f)
			return Vector3(p.x, p.y, -d * pow(maxf(1.0 - pow(absf(p.x) / w, 2.4), 0.0), 1.0 / 2.4) - off)
	return Vector3(p.x, p.y, 0)


## An ink stroke through `ctrl` (2D, front view; +x = their right).
## `r`: one radius, or a list spread along it.
func _draw(parent: Node3D, ctrl: Array, r: Variant, m: Material, surf: Callable, curved := true) -> void:
	var flat := PackedVector3Array()
	for p: Vector2 in ctrl:
		flat.append(Vector3(p.x, p.y, 0))
	if curved and flat.size() < 10:
		flat = Toon.smooth_path(flat, 6)
	else:   # (straight runs still need points, to follow the surface)
		var dense := PackedVector3Array()
		for i in flat.size() - 1:
			for k in 5:
				dense.append(flat[i].lerp(flat[i + 1], k / 5.0))
		dense.append(flat[-1])
		flat = dense
	var path := PackedVector3Array()
	for p in flat:
		path.append(surf.call(Vector2(p.x, p.y), 0.002))
	var radii := _spread(r if r is Array else [r, r], path.size())
	Toon.add(parent, Toon.sweep(path, radii, 10), m)
	for e: int in [0, path.size() - 1]:   # round ends
		Toon.add(parent, Toon.ball(radii[e], 6, 10), m, Transform3D(Basis(), path[e]))


## Fill a 2D outline, laid on a surface.
func _fill(parent: Node3D, outline: Array, m: Material, surf: Callable, off: float) -> void:
	var dense: Array = []   # (short edges, so it follows the curve)
	for i in outline.size():
		for k in 6:
			dense.append((outline[i] as Vector2).lerp(outline[(i + 1) % outline.size()], k / 6.0))
	outline = dense
	var mid := Vector2.ZERO
	for p: Vector2 in outline:
		mid += p / outline.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := outline.size()
	for i in n:
		for k in 4:
			var a := mid.lerp(outline[i], k / 4.0)
			var b := mid.lerp(outline[(i + 1) % n], k / 4.0)
			var c := mid.lerp(outline[(i + 1) % n], (k + 1) / 4.0)
			var d := mid.lerp(outline[i], (k + 1) / 4.0)
			for tri: Array in ([[a, c, d]] if k == 0 else [[a, b, c], [a, c, d]]):
				var v: Array = tri.map(func(p: Vector2) -> Vector3: return surf.call(p, off))
				if (v[2] - v[0]).cross(v[1] - v[0]).z > 0.0:   # (front faces are clockwise)
					v.reverse()
				for q: Vector3 in v:
					st.add_vertex(q)
	st.generate_normals()
	Toon.add(parent, st.commit(), m)


## Hair (or a cap) over the head down to edge(azimuth) -> y; azimuth in
## degrees, 0 = front, + = their right. Where it goes below the widest part
## of the head it hangs at `hang` x the head's width (0 = hugs the skull),
## flaring by `flick` at the ends. `curl` = bumps.
func _shell(thick: float, edge: Callable, hang: float, flick: float, curl := 0.0, m: Material = null) -> void:
	var half: Vector3 = look.head
	var segs := 120
	var rows: Array = []   # rows of points, inside top -> edge -> outside top
	for row in 34:
		var line := PackedVector3Array()
		for i in segs:
			var az := 360.0 * i / segs - 180.0
			var low: float = edge.call(az)
			var dir := Vector2(sin(deg_to_rad(az)), -cos(deg_to_rad(az)))
			if row < 8:
				var y := lerpf(maxf(low, half.y * 0.4), low, row / 7.0)
				var k := maxf(_width(y, half.y), hang) * 0.93
				line.append(Vector3(dir.x * half.x * k, y, dir.y * half.z * k))
				continue
			var f := (row - 8) / 25.0
			var h2 := half + Vector3.ONE * thick
			var phi := lerpf(asin(clampf(low / h2.y, -1.0, 1.0)), PI * 0.5, f)
			var y2 := sin(phi) * h2.y if low > -h2.y * 0.8 else lerpf(low, h2.y, f)
			var k2 := maxf(_width(y2, h2.y), hang if y2 < 0.0 else 0.0)
			var out := flick * pow(clampf((-y2 - half.y * 0.45) / (half.y * 0.6), 0.0, 1.0), 2.0)
			out += curl * absf(sin(deg_to_rad(az) * 7.0 + row * 0.55)) * absf(sin(f * 13.0 + 0.6)) * minf((1.0 - f) * 4.0, 1.0)
			var p := Vector3(dir.x * (h2.x * k2 + out), y2, dir.y * (h2.z * k2 + out))
			line.append(p)
		rows.append(line)
	Toon.add(_head, _grid(rows, true), m if m else _hair)


static func _width(y: float, b: float) -> float:
	return sqrt(maxf(1.0 - pow(clampf(y / b, -1.0, 1.0), 2.0), 0.0))


## Beard: a raised band from azimuth -reach..reach between heights
## range(azimuth) -> (low, high).
func _shell_band(thick: float, reach: float, span: Callable) -> void:
	var half: Vector3 = look.head
	var rows: Array = []
	for row in 15:
		var line := PackedVector3Array()
		for i in 61:
			var az := lerpf(-reach, reach, i / 60.0)
			var s: Vector2 = span.call(az)
			var f := clampf((row - 1) / 12.0, 0.0, 1.0)
			var y := lerpf(s.x, s.y, f)
			var edge := row == 0 or row == 14
			var up := -0.01 if edge else thick * (0.55 + 0.45 * sin(PI * f)) * minf((1.0 - absf(az) / reach) * 8.0 + 0.15, 1.0)
			var k := _width(y, half.y)
			var q := Vector3(sin(deg_to_rad(az)) * half.x * k, y, -cos(deg_to_rad(az)) * half.z * k)
			line.append(q + (q / (half * half)).normalized() * up)
		rows.append(line)
	Toon.add(_head, _grid(rows, false), _hair)


static func _grid(rows: Array, closed: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = rows[0].size()
	for line: PackedVector3Array in rows:
		for p in line:
			st.add_vertex(p)
	for j in rows.size() - 1:
		for i in (n if closed else n - 1):
			var a := j * n + i
			var b := j * n + (i + 1) % n
			var c := (j + 1) * n + (i + 1) % n
			var d := (j + 1) * n + i
			for k: int in [a, b, c, a, c, d]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


static func _curve(x: float, keys: Array) -> float:
	for i in keys.size() - 1:
		if x <= keys[i + 1][0]:
			return lerpf(keys[i][1], keys[i + 1][1], smoothstep(keys[i][0], keys[i + 1][0], x) * 0.5 + 0.5 * clampf(inverse_lerp(keys[i][0], keys[i + 1][0], x), 0.0, 1.0))
	return keys[-1][1]


static func _same(r: float, n: int) -> Array:
	return _spread([r, r], n)


## `keys` spread evenly over `n` values.
static func _spread(keys: Array, n: int) -> Array:
	var out: Array = []
	for i in n:
		var f := float(i) / maxi(n - 1, 1) * (keys.size() - 1)
		var k := mini(int(f), keys.size() - 2)
		out.append(lerpf(keys[k], keys[k + 1], f - k))
	return out


static func _ring_path(r: float, y: float, thick: float) -> ArrayMesh:
	var p := PackedVector3Array()
	for i in 33:
		p.append(Vector3(sin(TAU * i / 32.0) * r, y, cos(TAU * i / 32.0) * r))
	return Toon.sweep(p, _same(thick, 33), 10)

# --- Faces -------------------------------------------------------------------------------

## Their eyes: [side offset, height, half width, full height, style].
## Styles: arch (round, open), low (flatter, sleepy), half (lid halfway
## down, and running out past the eye), glasses (no lid: the frame is there).
const EYES := {
	"jojo": [0.062, -0.002, 0.042, 0.072, "arch"],
	"nai": [0.064, -0.01, 0.044, 0.088, "arch"],
	"twan": [0.066, -0.012, 0.05, 0.05, "glasses"],
	"hendrix": [0.066, 0.0, 0.046, 0.046, "half"],
	"elec": [0.058, -0.004, 0.04, 0.05, "low"],
}
## Middle of the mouth.
const MOUTH_Y := {"jojo": -0.106, "nai": -0.106, "twan": -0.1, "hendrix": -0.08, "elec": -0.093}
## expression -> [eyes, mouth, brow tilt (only Twan has brows: 1 = scowl)].
const FACES := {
	"neutral": ["own", "own", 1.0],
	"determined": ["angry", "flat", 1.3],
	"smug": ["squint", "smirk", 0.9],
	"happy": ["happy", "grin", 0.2],
	"excited": ["wide", "grin", -0.2],
	"angry": ["angry", "grit", 1.6],
	"wince": ["shut", "grit", 1.0],
	"shocked": ["wide", "o", -0.6],
	"dizzy": ["dizzy", "wavy", -0.2],
	"sad": ["sad", "frown", -0.8],
	"yawn": ["shut_soft", "yawn", 0.0],
}
## Where someone's own character says otherwise.
const OWN_FACES := {
	# Never takes his eyes off the race.
	"twan": {"excited": ["own", "smirk", 1.3], "happy": ["own", "grin", 1.0], "smug": ["own", "smirk", 0.8]},
	# Getting mad would mean losing: a raised lid, then the smirk is back.
	"hendrix": {"determined": ["own", "own", 0.0], "smug": ["squint", "smirk", 0.0], "excited": ["own", "own", 0.0],
		"happy": ["squint", "smirk", 0.0], "angry": ["raised", "flat", 0.0], "shocked": ["raised", "flat", 0.0], "wince": ["squint", "flat", 0.0]},
	# Nothing bothers him much.
	"elec": {"determined": ["own", "own", 0.0], "smug": ["squint", "own", 0.0], "excited": ["happy", "own", 0.0],
		"angry": ["squint", "flat", 0.0], "shocked": ["own", "o", 0.0]},
}

var _faces := {}          # expression -> its node (made the first time it's needed)
var _face: Node3D
## A face held by a move (tricks, poses); "" = whatever the race says.
var held_face := ""


func _show_face(expr: String) -> void:
	if not _faces.has(expr):
		_faces[expr] = _make_face(expr)
	if _face == _faces[expr]:
		return
	if _face:
		_face.visible = false
	_face = _faces[expr]
	_face.visible = true


func _make_face(expr: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Face_" + expr
	_head.add_child(n)
	var f: Array = (OWN_FACES.get(who, {}) as Dictionary).get(expr, FACES.get(expr, FACES["neutral"]))
	for side: float in [-1.0, 1.0]:
		_eye(n, side, f[0] if f[0] != "raised" else ("wide" if side > 0.0 else "own"))
		if who == "twan":   # (brows, dug in toward the glasses)
			var tilt: float = f[2]
			_draw(n, [Vector2(side * 0.022, 0.046 - 0.018 * tilt), Vector2(side * 0.07, 0.046), Vector2(side * 0.108, 0.048 + 0.014 * tilt)], [0.0125, 0.0125, 0.006], _hair_flat(), _on_glasses)
	_mouth(n, f[1])
	return n


func _eye(n: Node3D, side: float, mode: String) -> void:
	var e: Array = EYES[who]
	var c := Vector2(side * e[0], e[1])
	var w: float = e[2]
	var h: float = e[3]
	var style: String = e[4]
	var framed := style == "glasses"
	var at := func(p: Vector2, off: float) -> Vector3: return _on_face(c + p, off)
	var r := 0.0095
	match mode:
		"happy":   # ^ ^
			var arc: Array = []
			for i in 9:
				arc.append(Vector2(cos(PI * i / 8.0) * w * (0.8 if framed else 0.95), h * 0.2 + sin(PI * i / 8.0) * h * 0.5))
			_draw(n, arc, r, _ink, at)
			return
		"shut":   # > <
			_draw(n, [Vector2(side * w * 0.75, h * 0.8), Vector2(-side * w * 0.55, h * 0.48), Vector2(side * w * 0.75, h * 0.16)], r * 0.9, _ink, at, false)
			return
		"shut_soft":
			_draw(n, [Vector2(-w * 0.85, h * 0.5), Vector2(0, h * 0.3), Vector2(w * 0.85, h * 0.5)], r, _ink, at)
			return
		"dizzy":
			var spiral: Array = []
			for i in 26:
				var a := TAU * 2.0 * i / 25.0
				spiral.append(Vector2(cos(a), sin(a) * side) * lerpf(0.003, minf(w, maxf(h * 0.55, 0.033)), i / 25.0) + Vector2(0, h * 0.5))
			_draw(n, spiral, 0.0065, _ink, at)
			return
	var inner := 1.0    # how open the lid is at the nose side / the outside
	var outer := 1.0
	var pupil := 1.0
	var round_lid := style in ["arch", "low"]
	match mode:
		"wide":
			w *= 1.06
			h *= 1.12 if framed or who == "nai" else 1.3
			pupil = 0.75
			round_lid = not framed
		"angry":
			inner = 0.5
			outer = 0.92
			round_lid = false
		"sad":
			inner = 0.92
			outer = 0.5
			round_lid = false
		"squint":
			inner = 0.62
			outer = 0.62
			round_lid = false
	if framed and mode != "angry" and mode != "sad":
		w = minf(w, 0.05)
		h = minf(h, 0.05)
	var lid: Array = []
	if round_lid:
		var square := 0.62 if style == "low" else 1.0
		for i in 13:
			var a := PI * i / 12.0
			lid.append(Vector2(signf(cos(a)) * pow(absf(cos(a)), square) * w, pow(sin(a), square) * h))
	else:
		var right := outer if side > 0.0 else inner
		var left := inner if side > 0.0 else outer
		lid = [Vector2(w * 0.97, 0.0), Vector2(w, h * right * 0.5), Vector2(w * 0.97, h * right), Vector2(0, h * (right + left) * 0.5), Vector2(-w * 0.97, h * left), Vector2(-w, h * left * 0.5), Vector2(-w * 0.97, 0.0)]
	_fill(n, lid, Toon.mat(Color("fffdf8"), 0.0, 0.0, 0.0, 0.0), at, 0.0025)
	var mid := h * minf((inner + outer) * 0.5, 1.0)
	var y := mid * (0.66 if style == "half" and mode == "own" else 0.45)
	var dot: Vector3 = at.call(Vector2(-0.006, y), 0.004)
	Toon.add(n, Toon.ball(0.0165 * pupil, 10, 16), _ink, Transform3D(Basis().scaled(Vector3(0.95, 1.1, 0.35)), dot), "Pupil")
	if framed:
		if mode in ["angry", "sad"]:
			_draw(n, lid.slice(2, 5), r * 0.8, _ink, at)
		return
	_draw(n, lid, r, _ink, at, round_lid)
	if who == "nai":   # (a lash flicking off each outer corner)
		_draw(n, [Vector2(side * w * 0.78, h * 0.68 * outer), Vector2(side * (w + 0.016), h * 0.9 * outer)], [0.0085, 0.003], _ink, at)
	if style == "half" and not round_lid:   # (the lid runs out past the eye)
		_draw(n, [Vector2(side * w * 0.6, h * outer), Vector2(side * (w + 0.022), h * outer + 0.002)], [r, 0.005], _ink, at)


func _mouth(n: Node3D, mode: String) -> void:
	var m := Vector2(0, MOUTH_Y[who])
	var line: Array = []
	var r: Variant = 0.0085
	match mode:
		"own":
			match who:
				"jojo":
					line = [Vector2(-0.013, 0), Vector2(0.013, 0)]
				"nai":
					line = [Vector2(-0.028, 0.008), Vector2(-0.016, -0.003), Vector2(0.0, -0.007), Vector2(0.016, -0.003), Vector2(0.028, 0.008)]
				"twan":   # (a cocky grin, up on one side)
					line = [Vector2(-0.026, 0), Vector2(-0.01, -0.006), Vector2(0.01, -0.004), Vector2(0.026, 0.006), Vector2(0.035, 0.017)]
					r = [0.0065, 0.0085, 0.0085, 0.008, 0.006]
				"hendrix":   # (the smirk)
					line = [Vector2(0.034, 0.018), Vector2(0.018, 0.0), Vector2(-0.018, -0.006)]
					r = [0.0095, 0.009, 0.007]
				"elec":   # (an easy smile)
					line = [Vector2(-0.032, 0.01), Vector2(-0.018, -0.001), Vector2(0, -0.005), Vector2(0.018, -0.001), Vector2(0.032, 0.01)]
					r = [0.006, 0.0085, 0.009, 0.0085, 0.006]
		"smirk":
			line = [Vector2(0.04, 0.018), Vector2(0.024, 0.002), Vector2(-0.002, -0.004), Vector2(-0.022, -0.003)]
		"flat":
			line = [Vector2(-0.022, 0), Vector2(0.022, 0)]
		"frown":
			line = [Vector2(-0.026, -0.008), Vector2(0, 0.004), Vector2(0.026, -0.008)]
		"grit":
			line = [Vector2(-0.03, -0.004), Vector2(-0.015, 0.005), Vector2(0, -0.004), Vector2(0.015, 0.005), Vector2(0.03, -0.004)]
			r = 0.007
		"wavy":
			line = [Vector2(-0.034, 0.0), Vector2(-0.018, 0.007), Vector2(0, -0.005), Vector2(0.018, 0.007), Vector2(0.034, 0.0)]
	if not line.is_empty():
		_draw(n, line.map(func(p: Vector2) -> Vector2: return m + p), r, _ink, _on_face)
		return
	# Open mouths: a dark shape with an ink edge.
	var shape: Array = []
	match mode:
		"grin":
			for i in 13:
				var a := PI + PI * i / 12.0
				shape.append(m + Vector2(cos(a) * 0.034, 0.009 + sin(a) * 0.026))
		_:   # o, yawn
			var size := Vector2(0.013, 0.016) if mode == "o" else Vector2(0.026, 0.036)
			for i in 16:
				shape.append(m + Vector2(cos(TAU * i / 16.0) * size.x, sin(TAU * i / 16.0) * size.y - (0.012 if mode == "yawn" else 0.0)))
	var proud := func(p: Vector2, off: float) -> Vector3: return _on_face(p, off + 0.012)   # (over any beard)
	_fill(n, shape, Toon.mat(Color("5c1f2b"), 0.0, 0.0, 0.0, 0.0), proud, 0.002)
	shape.append(shape[0])
	_draw(n, shape, 0.0062, _ink, proud, false)


# --- Driving -----------------------------------------------------------------------------

## How much bigger than the drawings' scale they sit in a kart.
const SEATED := 1.15
## Shared pose for this frame, filled by drive() and changed by each one's
## moves (_act): angles in radians, places in the sweater's own space.
var pitch := 0.0             # + = leaning back
var side := 0.0              # + = leaning to their left
var head := Vector3.ZERO     # head turn (x + = chin up, y + = left, z + = tipped left)
var lift := 0.0              # out of the seat (m)
var hang := 0.0              # legs: 0 = sitting, 1 = hanging down
var spread := 0.0            # legs apart
var _hand: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _pole: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## How lively they are: the idle bounce.
var energy := 1.0
var _pitch_now := 0.0
var _side_now := 0.0
var _side_v := 0.0
var _head_now := Vector3.ZERO
var _jolt := 0.0
var _gloat_t := 0.0
var _tail: MeshInstance3D
var _tail_now := 0.0
var _tail_v := 0.0


func drive(state: Dictionary, delta: float) -> void:
	super.drive(state, delta)
	var steer: float = state.get("steer", 0.0)
	pitch = 0.07 + 0.015 * energy * sin(t * 3.0)
	side = -steer * 0.1
	head = Vector3(0.0, -steer * 0.4, steer * 0.05)
	lift = 0.0
	hang = 0.0
	spread = 0.0
	held_face = ""
	if state.get("drifting", false):
		side -= float(state.drift_dir) * 0.16
		head.z += float(state.drift_dir) * 0.12
	if state.get("boosting", false):
		pitch += 0.16
		head.x -= 0.08
	if state.get("airborne", false):
		lift += 0.03 * energy
		pitch -= 0.06
	for e: String in state.get("events", []):
		if e in ["land", "hop", "bump"]:
			_jolt = 1.0 if e != "hop" else 0.5
	_jolt = move_toward(_jolt, 0.0, delta * 4.0)
	_gloat_t = maxf(_gloat_t - delta, 0.0)
	# Hands on the wheel, unless a move says otherwise.
	var inv := (_root.transform * _torso.transform).affine_inverse()
	var grips := grip_points()
	for i in 2:
		_hand[i] = inv * grips[i] + Vector3(0, 0.008, 0.035)
		_pole[i] = Vector3(-0.8 if i == 0 else 0.8, -0.7, 0.35)
	if state.get("spinning", false):
		side += sin(t * 13.0) * 0.18
		head += Vector3(0.0, sin(t * 11.0) * 0.4, sin(t * 13.0 + 1.0) * 0.25)
		for i in 2:
			_hand[i] = _by_shoulder(i, Vector3(0.22, 0.2 + sin(t * 19.0 + i * 2.0) * 0.1, -0.06))
	else:
		_act(state, delta)
	# Springy: they settle into each lean with a little overshoot.
	var k := minf(delta * 11.0, 1.0)
	_pitch_now = lerpf(_pitch_now, pitch, k)
	_side_v += ((side - _side_now) * 130.0 - _side_v * 13.0) * minf(delta, 0.03)
	_side_now += _side_v * minf(delta, 0.03)
	_head_now = _head_now.lerp(head, minf(delta * 13.0, 1.0))
	var sq := 1.0 - 0.07 * sin(_jolt * PI)
	_root.position = Vector3(0, 0.02 + lift, SIT_Z.get(who, -0.04))
	_torso.transform = Transform3D(Basis.from_euler(Vector3(_pitch_now, 0, _side_now)).scaled_local(Vector3(1.0, sq, 1.0)), Vector3.ZERO)
	_head.rotation = _head_now
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_hips[i].rotation = Vector3(lerpf(1.42, 0.15, hang), 0.0, s * (0.08 + spread))
		_arms[i].bend_to(Vector3(s * look.shoulder * 0.8, look.torso * 0.84, -0.012), _hand[i], _pole[i])
	if _tail:   # her ponytail swings behind what her head does
		_tail_v += ((-steer * 0.25 - _side_v * 0.12 + _jolt * 0.5 + lift * 2.0 - _tail_now) * 70.0 - _tail_v * 5.0) * minf(delta, 0.03)
		_tail_now = clampf(_tail_now + _tail_v * minf(delta, 0.03), -0.9, 0.9)
		var m: ShaderMaterial = _tail.material_override
		m.set_shader_parameter("dangle", _tail_now)
		(m.next_pass as ShaderMaterial).set_shader_parameter("dangle", _tail_now)
	_after(state, delta)
	_show_face(held_face if held_face != "" else expression)


## Each one's own moves: change the shared pose. Override.
func _act(_state: Dictionary, _delta: float) -> void:
	pass


## Anything that has to follow the finished pose. Override.
func _after(_state: Dictionary, _delta: float) -> void:
	pass


## A spot measured from shoulder `i` (x = outward).
func _by_shoulder(i: int, off: Vector3) -> Vector3:
	var s := -1.0 if i == 0 else 1.0
	return Vector3(s * (look.shoulder * 0.8 + off.x), look.torso * 0.84 + off.y, off.z)


## Move hand `i` toward `to` by `w` (0..1).
func _reach(i: int, to: Vector3, w: float, pole := Vector3.ZERO) -> void:
	_hand[i] = _hand[i].lerp(to, w)
	if pole != Vector3.ZERO:
		_pole[i] = _pole[i].lerp(pole, w)


## 0 -> 1 -> 0: in from a to b, out from c to d.
static func _hold(p: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, p) * (1.0 - smoothstep(c, d, p)) if p >= 0.0 else 0.0


## A heart (her tricks): puffy, inked, always facing the camera.
static func heart(size: float, color: Color) -> MeshInstance3D:
	var rows: Array = []
	for row in 9:
		var f := 1.0 - row / 8.0 * 2.0   # front middle .. edge .. back middle
		var s := sqrt(1.0 - f * f) if absf(f) < 1.0 else 0.0
		var line := PackedVector3Array()
		for i in 32:
			var a := TAU * i / 32.0
			line.append(Vector3(16.0 * pow(sin(a), 3.0) * s, (13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) * s, -f * 6.0) / 17.0 * size)
		rows.append(line)
	var mi := MeshInstance3D.new()
	mi.mesh = _grid(rows, true)
	var m: ShaderMaterial = Toon.mat(color, 3.0, 0.5, 0.15, 0.2).duplicate()
	m.next_pass = m.next_pass.duplicate()
	m.set_shader_parameter("face_camera", true)
	(m.next_pass as ShaderMaterial).set_shader_parameter("face_camera", true)
	mi.material_override = m
	return mi


## Your item got someone: how they enjoy it (see ItemSystem._gloat).
func gloat() -> void:
	_gloat_t = 1.3


## A wide sweater sleeve, opening toward the cuff.
class DevArm extends ToonArm:
	## reach(), but in the parent's own space (so it works at any scale).
	func bend_to(shoulder: Vector3, target: Vector3, pole: Vector3) -> void:
		var to := target - shoulder
		var k := clampf(to.length() / (upper_len + fore_len) * 1.02, 1.0, 1.3)   # (a cartoon stretch when it's a little too far)
		var a := upper_len * k
		var b := fore_len * k
		var dist := clampf(to.length(), 0.05, (a + b) * 0.999)
		var dir := to.normalized()
		var cos_s := clampf((a * a + dist * dist - b * b) / (2.0 * a * dist), -1.0, 1.0)
		var perp := (pole - dir * pole.dot(dir)).normalized()
		var elbow := shoulder + (dir * cos_s + perp * sqrt(1.0 - cos_s * cos_s)) * a
		var wrist := shoulder + dir * dist
		_point(_upper, shoulder, elbow, k)
		_point(_fore, elbow, wrist, k)
		_point(hand, wrist, wrist * 2.0 - elbow)

	func _point(n: Node3D, from: Vector3, to: Vector3, k := 1.0) -> void:
		var d := (to - from).normalized()
		n.transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.BACK).scaled_local(Vector3(1.0, 1.0, k)), from)

	func reach(shoulder: Vector3, target: Vector3, pole: Vector3) -> void:
		var inv := (get_parent() as Node3D).global_transform.affine_inverse()
		bend_to(inv * shoulder, inv * target, inv.basis * pole)

	func build(sleeve: Material, _cuff: Material = null) -> void:
		_upper = Node3D.new()
		add_child(_upper)
		Toon.add(_upper, Toon.sweep(PackedVector3Array([Vector3(0, 0, radius * 0.95), Vector3(0, 0, radius * 0.6), Vector3.ZERO, Vector3(0, 0, -upper_len), Vector3(0, 0, -upper_len - radius * 0.6), Vector3(0, 0, -upper_len - radius * 0.95)]),
			[0.0, radius * 0.7, radius * 0.95, radius * 1.04, radius * 0.7, 0.0], 18), sleeve)
		_fore = Node3D.new()
		add_child(_fore)
		Toon.add(_fore, Toon.sweep(PackedVector3Array([Vector3(0, 0, radius * 0.95), Vector3(0, 0, radius * 0.6), Vector3.ZERO, Vector3(0, 0, -fore_len + 0.008), Vector3(0, 0, -fore_len), Vector3(0, 0, -fore_len + 0.003)]),
			[0.0, radius * 0.7, radius * 1.03, radius * 1.2, radius * 1.1, 0.0], 18), sleeve)
		hand = Node3D.new()
		add_child(hand)
