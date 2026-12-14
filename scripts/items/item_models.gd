class_name ItemModels
extends RefCounted
## 3D toon models for items out on the track (projectiles, traps, props over
## karts). Colours and shapes follow each item's icon, but in the world they
## are proper 3D models like the karts; only the HUD icons are 2D in their
## home game's style.

const INK := Color("1d1d26")


static func _m(c: Color, outline := 3.0, gloss := 0.3, emission := 0.0) -> ShaderMaterial:
	return Toon.mat(c, outline, gloss, emission)


static func _cone(radius: float, height: float, sides := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	return c


## The top half of a ball (flat side down).
static func _half(radius: float) -> SphereMesh:
	var s := Toon.ball(radius)
	s.is_hemisphere = true
	return s


## Points +Y along `dir`.
static func _along(dir: Vector3, at: Vector3) -> Transform3D:
	var d := dir.normalized()
	var axis := Vector3.UP.cross(d)
	var b := Basis()
	if axis.length() > 0.001:
		b = Basis(axis.normalized(), Vector3.UP.angle_to(d))
	elif d.y < 0.0:
		b = Basis(Vector3.RIGHT, PI)
	return Transform3D(b, at)


# --- Bingit Hockey -----------------------------------------------------------------

## Black ball covered in pale teal spikes.
static func spikeball() -> Node3D:
	var n := Node3D.new()
	Toon.add(n, Toon.ball(0.42), _m(Color("26262c"), 3.0, 0.6))
	var spike := _cone(0.13, 0.36)
	var mat := _m(Color("9fd6d4"), 2.5, 0.4)
	var count := 18
	for i in count:
		# Even spread over the ball (Fibonacci sphere).
		var y := 1.0 - (i + 0.5) / count * 2.0
		var r := sqrt(1.0 - y * y)
		var a := i * 2.39996
		var d := Vector3(cos(a) * r, y, sin(a) * r)
		Toon.add(n, spike, mat, _along(d, d * 0.5))
	return n


## Bingit's homing bomb: a blue dome on a dark band, grey wings, glowing red belly.
static func homing_bomb() -> Node3D:
	var n := Node3D.new()
	var dome := Toon.add(n, Toon.ball(0.55), _m(Color("3f78c8"), 3.5, 0.7))
	dome.scale = Vector3(1.0, 0.75, 1.0)
	dome.position.y = 0.08
	Toon.add(n, Toon.tube(0.58, 0.5, 0.18), _m(Color("2b2f3a"), 3.0, 0.3), Transform3D(Basis(), Vector3(0, -0.05, 0)))
	var belly := Toon.add(n, Toon.ball(0.34), _m(Color("c0284a"), 3.0, 0.2, 0.9))
	belly.scale = Vector3(1.0, 0.6, 1.0)
	belly.position.y = -0.2
	for side in [-1.0, 1.0]:
		var wing := Toon.add(n, Toon.soft_box(Vector3(0.5, 0.12, 0.42)), _m(Color("8a8f9c"), 3.0, 0.5))
		wing.position = Vector3(side * 0.72, 0.05, 0.05)
		wing.rotation = Vector3(0, 0, side * -0.25)
	# A little shine spot on the dome.
	Toon.add(n, Toon.ball(0.09), _m(Color("e6f2ff"), 0.0, 0.0, 0.6), Transform3D(Basis(), Vector3(-0.18, 0.42, -0.2)))
	return n


# --- Share Simulator ---------------------------------------------------------------

## One crinkly orange crisp, lying flat.
static func chip() -> Node3D:
	var n := Node3D.new()
	var c := Toon.add(n, Toon.ball(0.3, 8, 14), _m(Color("ffb13b"), 2.5, 0.25))
	c.scale = Vector3(1.0, 0.16, 0.8)
	c.rotation = Vector3(0.18, 0.0, 0.12)   # a bit of curl
	for p: Vector3 in [Vector3(0.1, 0.045, 0.05), Vector3(-0.12, 0.04, -0.06), Vector3(0.02, 0.05, -0.12)]:
		var s := Toon.add(n, Toon.ball(0.04, 4, 6), _m(Color("e08a1e"), 0.0))
		s.position = p
	return n


# --- Project Seedling --------------------------------------------------------------

## The dropped bait: an orange lure on a little stick in a dirt mound.
static func lure() -> Node3D:
	var n := Node3D.new()
	var mound := Toon.add(n, Toon.ball(0.45, 8, 16), _m(Color("7a5230"), 3.0, 0.1))
	mound.scale = Vector3(1.0, 0.3, 1.0)
	Toon.add(n, Toon.tube(0.035, 0.035, 0.6), _m(Color("8a5a2b"), 2.5), Transform3D(Basis(), Vector3(0, 0.35, 0)))
	var drop := Node3D.new()
	drop.name = "drop"
	drop.position.y = 0.72
	n.add_child(drop)
	Toon.add(drop, Toon.ball(0.17), _m(Color("ffa42e"), 3.0, 0.6, 0.15))
	Toon.add(drop, _cone(0.15, 0.25), _m(Color("ffa42e"), 3.0, 0.6, 0.15), Transform3D(Basis(), Vector3(0, 0.17, 0)))
	Toon.add(drop, Toon.ball(0.045), _m(Color("ffe2b0"), 0.0, 0.0, 0.5), Transform3D(Basis(), Vector3(-0.07, 0.06, -0.12)))
	return n


## The snapping plant. Children "upper" (the top jaw, hinged at the back,
## rotate x to open) and "lower". Faces -Z. About 1.8 m tall.
static func snapper() -> Node3D:
	var n := Node3D.new()
	var green := _m(Color("6cc24a"), 3.5, 0.3)
	var light := _m(Color("86dc5c"), 3.5, 0.3)
	var pink := _m(Color("e8567a"), 0.0, 0.2)
	var tooth := _cone(0.07, 0.18, 6)
	var white := _m(Color("ffffff"), 2.0, 0.2)
	# Stem and leaves.
	Toon.add(n, Toon.sweep(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.05, 0.4, 0.05), Vector3(-0.03, 0.8, 0)]), [0.12, 0.1, 0.11]), _m(Color("4f9a34"), 3.0))
	for side in [-1.0, 1.0]:
		var leaf := Toon.add(n, Toon.ball(0.3, 8, 12), green)
		leaf.scale = Vector3(1.0, 0.18, 0.45)
		leaf.position = Vector3(side * 0.32, 0.3, 0.0)
		leaf.rotation = Vector3(0, 0, side * 0.35)
	var head := Node3D.new()
	head.position.y = 1.0
	n.add_child(head)
	# Lower jaw: a bowl, pink inside, teeth round the rim.
	var lower := Node3D.new()
	lower.name = "lower"
	head.add_child(lower)
	var bowl := Toon.add(lower, _half(0.6), green)
	bowl.basis = Basis(Vector3.RIGHT, PI).scaled(Vector3(1.0, 0.55, 1.0))   # open side up
	var mouth := Toon.add(lower, Toon.tube(0.5, 0.46, 0.04), pink, Transform3D(Basis(), Vector3(0, 0.02, 0)))
	mouth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Upper jaw: hinged at the back (+Z), dome with eyes on top.
	var upper := Node3D.new()
	upper.name = "upper"
	upper.position = Vector3(0, 0.04, 0.5)
	head.add_child(upper)
	var cap := Toon.add(upper, _half(0.62), light)
	cap.scale = Vector3(1.0, 0.62, 1.0)
	cap.position = Vector3(0, 0.0, -0.5)
	var roof := Toon.add(upper, Toon.tube(0.5, 0.5, 0.04), pink, Transform3D(Basis(), Vector3(0, 0.0, -0.5)))
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 8:
		var a := PI * (0.12 + 0.76 * i / 7.0)   # front half of the rim
		var rim := Vector3(cos(a) * 0.5, 0.0, -sin(a) * 0.5)
		Toon.add(lower, tooth, white, Transform3D(Basis(), rim + Vector3(0, 0.1, 0)))
		Toon.add(upper, tooth, white, Transform3D(Basis(Vector3.RIGHT, PI), rim + Vector3(0, -0.09, -0.5)))
	for side in [-1.0, 1.0]:
		var eye := Toon.add(upper, Toon.ball(0.12), _m(Color("222222"), 0.0, 0.6))
		eye.scale = Vector3(0.8, 1.1, 0.6)
		eye.position = Vector3(side * 0.2, 0.3, -0.86)
		Toon.add(upper, Toon.ball(0.035), _m(Color.WHITE, 0.0, 0.0, 0.8), Transform3D(Basis(), Vector3(side * 0.2 + 0.03, 0.35, -0.95)))
	return n


## A Seedling sprout: a pale green bean with a two-leaf shoot, dot eyes, pink
## cheeks and little feet ("foot_l" / "foot_r" step). Faces -Z, ~0.7 m tall.
static func sprout() -> Node3D:
	var n := Node3D.new()
	var body := Node3D.new()
	body.name = "body"
	n.add_child(body)
	var bean := Toon.add(body, Toon.ball(0.3), _m(Color("b5e27a"), 3.0, 0.3))
	bean.scale = Vector3(1.0, 0.95, 0.9)
	bean.position.y = 0.36
	Toon.add(body, Toon.tube(0.025, 0.03, 0.2), _m(Color("4f9a34"), 2.0), Transform3D(Basis(), Vector3(0, 0.72, 0)))
	for side in [-1.0, 1.0]:
		var leaf := Toon.add(body, Toon.ball(0.13, 6, 10), _m(Color("6cc24a") if side < 0 else Color("86dc5c"), 2.5))
		leaf.scale = Vector3(1.0, 0.22, 0.55)
		leaf.position = Vector3(side * 0.12, 0.82, 0)
		leaf.rotation = Vector3(0, 0, side * 0.4)
		var eye := Toon.add(body, Toon.ball(0.045), _m(Color("222222"), 0.0, 0.6))
		eye.scale = Vector3(0.8, 1.2, 0.6)
		eye.position = Vector3(side * 0.1, 0.42, -0.26)
		var cheek := Toon.add(body, Toon.ball(0.045), _m(Color("f4a0a0"), 0.0))
		cheek.scale = Vector3(1.2, 0.7, 0.4)
		cheek.position = Vector3(side * 0.19, 0.34, -0.22)
		var foot := Toon.add(n, Toon.ball(0.1, 6, 10), _m(Color("4f7a34"), 2.5))
		foot.name = "foot_l" if side < 0 else "foot_r"
		foot.scale = Vector3(0.9, 0.5, 1.2)
		foot.position = Vector3(side * 0.13, 0.05, -0.03)
	return n


## The captain's whistle: a yellow whistle with a brown pea showing. Faces -X
## (mouthpiece) so it reads side-on to a camera behind the kart.
static func whistle() -> Node3D:
	var n := Node3D.new()
	var gold := _m(Color("f2c04a"), 3.5, 0.7)
	var chamber := Toon.add(n, Toon.tube(0.28, 0.28, 0.3), gold, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.12, 0, 0)))
	chamber.name = "chamber"
	Toon.add(n, Toon.soft_box(Vector3(0.62, 0.22, 0.3)), gold, Transform3D(Basis(), Vector3(-0.26, 0.06, 0)))
	Toon.add(n, Toon.ball(0.1), _m(Color("8a5a2b"), 2.5, 0.3), Transform3D(Basis(), Vector3(0.12, 0.0, -0.16)))
	Toon.add(n, Toon.ball(0.1), _m(Color("8a5a2b"), 2.5, 0.3), Transform3D(Basis(), Vector3(0.12, 0.0, 0.16)))
	return n


# --- Tingot Clicker ----------------------------------------------------------------

## A red stopwatch with a cream face; "hand" ticks round. Face points -Z.
static func stopwatch() -> Node3D:
	var n := Node3D.new()
	var red := _m(Color("e8453c"), 3.5, 0.5)
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	Toon.add(n, Toon.tube(0.42, 0.42, 0.16), red, Transform3D(face, Vector3.ZERO))
	Toon.add(n, Toon.tube(0.34, 0.34, 0.04), _m(Color("fbf3e2"), 0.0, 0.1), Transform3D(face, Vector3(0, 0, -0.08)))
	Toon.add(n, Toon.tube(0.07, 0.07, 0.12), red, Transform3D(Basis(), Vector3(0, 0.48, 0)))
	Toon.add(n, Toon.box(Vector3(0.22, 0.07, 0.1)), red, Transform3D(Basis(), Vector3(0, 0.56, 0)))
	var ink := _m(INK, 0.0)
	Toon.add(n, Toon.box(Vector3(0.05, 0.2, 0.02)), ink, Transform3D(Basis(), Vector3(0, 0.1, -0.11)))
	var hand := Node3D.new()
	hand.name = "hand"
	hand.position = Vector3(0, 0, -0.11)
	n.add_child(hand)
	Toon.add(hand, Toon.box(Vector3(0.04, 0.26, 0.02)), _m(Color("e8453c"), 0.0), Transform3D(Basis(), Vector3(0, 0.12, 0)))
	Toon.add(n, Toon.ball(0.04), ink, Transform3D(Basis(), Vector3(0, 0, -0.12)))
	return n


## Tingot's coin: thick gold disc with a "?" on both faces. Faces -Z.
static func coin() -> Node3D:
	var n := Node3D.new()
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	Toon.add(n, Toon.tube(0.5, 0.5, 0.1, 32), _m(Color("f5c635"), 3.5, 0.8), Transform3D(face, Vector3.ZERO))
	Toon.add(n, Toon.tube(0.4, 0.4, 0.12, 32), _m(Color("ffdc5a"), 0.0, 0.8), Transform3D(face, Vector3.ZERO))
	for side in [-1.0, 1.0]:
		var q := Label3D.new()
		q.text = "?"
		q.font = UIStyle.num_font()
		q.font_size = 128
		q.pixel_size = 0.005
		q.modulate = Color("b7861c")
		q.outline_size = 0
		q.shaded = true
		q.double_sided = false
		q.position = Vector3(0, 0, side * 0.07)
		q.rotation.y = PI if side < 0 else 0.0   # text reads facing out
		n.add_child(q)
	return n


# --- Project Hop -------------------------------------------------------------------

## A paper-white metronome with a blue case and a swinging "arm". Faces -Z.
static func metronome() -> Node3D:
	var n := Node3D.new()
	var body := CylinderMesh.new()
	body.top_radius = 0.12
	body.bottom_radius = 0.38
	body.height = 0.9
	body.radial_segments = 4
	body.rings = 1
	Toon.add(n, body, _m(Color("2f6fd8"), 3.5, 0.4), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 0.45, 0)))
	var panel := CylinderMesh.new()
	panel.top_radius = 0.07
	panel.bottom_radius = 0.26
	panel.height = 0.7
	panel.radial_segments = 4
	panel.rings = 1
	Toon.add(n, panel, _m(Color("fbf8ef"), 0.0, 0.0), Transform3D(Basis(Vector3.UP, PI * 0.25).scaled(Vector3(1.0, 1.0, 0.3)), Vector3(0, 0.42, -0.2)))
	var arm := Node3D.new()
	arm.name = "arm"
	arm.position = Vector3(0, 0.12, -0.27)
	n.add_child(arm)
	Toon.add(arm, Toon.box(Vector3(0.04, 0.85, 0.03)), _m(INK, 0.0), Transform3D(Basis(), Vector3(0, 0.42, 0)))
	Toon.add(arm, Toon.soft_box(Vector3(0.14, 0.12, 0.08)), _m(Color("3ad6a0"), 2.5, 0.4), Transform3D(Basis(), Vector3(0, 0.62, 0)))
	return n


# --- Arena Cards -------------------------------------------------------------------

## A steel grappling hook: a shank, three curved prongs and a purple collar
## (the colour of an Epic card). Points -Z; the rope ties on at the origin.
static func grapple() -> Node3D:
	var n := Node3D.new()
	var steel := _m(Color("c3ccd8"), 3.0, 0.8)
	var back := Basis(Vector3.RIGHT, PI * 0.5)
	Toon.add(n, Toon.tube(0.07, 0.07, 0.6), steel, Transform3D(back, Vector3(0, 0, -0.3)))
	Toon.add(n, Toon.tube(0.12, 0.12, 0.14), _m(Color("b45cff"), 3.0, 0.5, 0.25), Transform3D(back, Vector3(0, 0, -0.1)))
	for i in 3:
		var arm := Node3D.new()
		arm.rotation.z = TAU * i / 3.0 + PI * 0.5
		n.add_child(arm)
		# Out from the tip of the shank, then curling back.
		var curve := Toon.smooth_path(PackedVector3Array([Vector3(0, 0, -0.56), Vector3(0.2, 0, -0.62), Vector3(0.38, 0, -0.42), Vector3(0.42, 0, -0.16)]))
		var radii := []
		for k in curve.size():
			radii.append(lerpf(0.07, 0.015, pow(float(k) / (curve.size() - 1), 2.0)))
		Toon.add(arm, Toon.sweep(curve, radii, 8), steel)
	return n


# --- Small Round World -------------------------------------------------------------

const CRYSTAL := preload("res://shaders/cosmic_crystal.gdshader")


## One Star Piece: an uneven chunk of rainbow crystal with a small second
## shard, `size` across; `shape` picks the shape and shade. (Its own game's
## Toon.crystal and StarPiece.chunk, plus the ink line things have here.)
static func star_piece(size := 0.3, shape := 0) -> Node3D:
	var n := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape * 7919 + 13
	for part in 2:
		var m := ShaderMaterial.new()
		m.shader = CRYSTAL
		m.set_shader_parameter("hue_shift", rng.randf())
		m.next_pass = Toon.mat(INK, 2.5).next_pass
		var mi := Toon.add(n, _crystal(size if part == 0 else size * 0.5, rng), m)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part == 1:
			mi.position = Vector3(size * 0.55, -size * 0.3, 0.0)
			mi.rotation.z = -0.8
	return n


static func _crystal(size: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var sides := rng.randi_range(5, 7)
	var ring: Array[Vector3] = []
	for i in sides:
		var a := TAU * (i + rng.randf_range(-0.25, 0.25)) / sides
		var r := size * rng.randf_range(0.55, 0.85)
		ring.append(Vector3(cos(a) * r, rng.randf_range(-0.2, 0.2) * size, sin(a) * r))
	var top := Vector3(rng.randf_range(-0.2, 0.2) * size, size * rng.randf_range(1.0, 1.4), rng.randf_range(-0.2, 0.2) * size)
	var low := Vector3(rng.randf_range(-0.2, 0.2) * size, -size * rng.randf_range(0.7, 1.0), rng.randf_range(-0.2, 0.2) * size)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in sides:
		var a := ring[i]
		var b := ring[(i + 1) % sides]
		for v: Vector3 in [top, a, b, low, b, a]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## A plump golden Leap Star lying flat (to ride on), two dot eyes up on its
## front point. About 3 m across.
static func leap_star() -> Node3D:
	var n := Node3D.new()
	var star := Toon.add(n, SoftToon.star(1.6, 0.8, 0.42), _m(Color("ffd24d"), 3.5, 0.5, 0.45))
	star.rotation.x = -PI * 0.5   # (a point forward, -Z)
	for side: float in [-1.0, 1.0]:
		Toon.add(n, Toon.ball(0.09), _m(Color("5a3b0c"), 0.0), Transform3D(Basis().scaled(Vector3(1, 1.3, 1)), Vector3(side * 0.2, 0.2, -0.8)))
	return n
