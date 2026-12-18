class_name Trophy
extends Node3D
## A Grand Prix trophy in the game's toon look: a shiny two-handled cup on a
## stem, standing on a navy plinth with a plaque. place 0 = gold (the
## biggest, with a lid and a star on top), 1 = silver, 2 = bronze.
## About 2.2 m tall for gold; origin at the bottom of the plinth.

const METAL := [Color("e0a418"), Color("9eacc0"), Color("c97a3e")]
const SHINE := [Color("ffe07a"), Color("e2e9f3"), Color("f2b27a")]
const NAMES := ["GOLD", "SILVER", "BRONZE"]
const RAINBOW := [Color("f0353f"), Color("ff8a1f"), Color("ffd91f"), Color("35c759"), Color("2f8cff"), Color("9a4dff")]

var place := 0
var topper := "star"


## topper: what makes this cup its own ("hand" for The Handy Cup, "rainbow" for
## the Rainbow Cup, "remote" for The Clicker Cup, "star" otherwise).
static func make(p: int, cup_name := "", topper := "star") -> Trophy:
	var t := Trophy.new()
	t.place = clampi(p, 0, 2)
	t.topper = topper
	t._build(cup_name)
	return t


func _build(cup_name: String) -> void:
	var metal := Toon.mat(METAL[place], 3.0, 0.85, 0.0, 0.4)
	var shine := Toon.mat(SHINE[place], 3.0, 1.0, 0.1, 0.45)
	var navy := Toon.mat(UIStyle.NAVY.lightened(0.12), 3.0, 0.3)
	var s: float = [1.0, 0.88, 0.78][place]   # gold is the biggest
	var root := Node3D.new()
	root.scale = Vector3.ONE * s
	add_child(root)
	# Plinth: two navy steps with a metal plaque on the front.
	Toon.add(root, Toon.soft_box(Vector3(1.2, 0.36, 1.2), 6.0), navy, Transform3D(Basis(), Vector3(0, 0.18, 0)))
	Toon.add(root, Toon.soft_box(Vector3(0.95, 0.24, 0.95), 6.0), navy, Transform3D(Basis(), Vector3(0, 0.48, 0)))
	Toon.add(root, Toon.box(Vector3(0.7, 0.2, 0.03)), shine, Transform3D(Basis(), Vector3(0, 0.2, -0.61)))
	var plaque := Label3D.new()
	plaque.text = str(place + 1)
	plaque.font = UIStyle.num_font()
	plaque.font_size = 64
	plaque.pixel_size = 0.0032
	plaque.modulate = UIStyle.NAVY
	plaque.outline_size = 0
	plaque.position = Vector3(0, 0.2, -0.63)
	plaque.rotation.y = PI
	root.add_child(plaque)
	if cup_name != "":
		plaque.text = cup_name.to_upper()
		plaque.font = UIStyle.small_font()
		plaque.font_size = 40
		plaque.pixel_size = 0.0016
		plaque.width = 420.0
		plaque.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Stem: a flared foot, a knob, a thin neck.
	Toon.add(root, Toon.loft([[0.6, 0.0, 0.0, 0.0], [0.6, 0.42, 0.42, 0.0], [0.68, 0.36, 0.36, 0.0], [0.74, 0.2, 0.2, 0.0], [0.95, 0.11, 0.11, 0.0], [1.0, 0.0, 0.0, 0.0]], 2.0, 32), metal)
	Toon.add(root, Toon.ball(0.17, 10, 20), shine, Transform3D(Basis().scaled(Vector3(1, 0.75, 1)), Vector3(0, 0.98, 0)))
	Toon.add(root, Toon.tube(0.08, 0.1, 0.22, 16), metal, Transform3D(Basis(), Vector3(0, 1.12, 0)))
	# The bowl: a deep rounded cup with a rolled rim.
	var bowl := [
		[1.18, 0.0, 0.0, 0.0], [1.2, 0.22, 0.22, 0.0], [1.3, 0.42, 0.42, 0.0], [1.45, 0.55, 0.55, 0.0],
		[1.65, 0.6, 0.6, 0.0], [1.85, 0.6, 0.6, 0.0], [1.98, 0.64, 0.64, 0.0], [2.02, 0.0, 0.0, 0.0],
	]
	Toon.add(root, Toon.loft(bowl, 2.0, 40), metal)
	Toon.add(root, Toon.loft([[1.94, 0.6, 0.6, 0.0], [1.97, 0.69, 0.69, 0.0], [2.02, 0.69, 0.69, 0.0], [2.05, 0.6, 0.6, 0.0]], 2.0, 40), shine)
	# A band round the middle.
	Toon.add(root, Toon.tube(0.615, 0.6, 0.08, 40), shine, Transform3D(Basis(), Vector3(0, 1.6, 0)))
	if topper == "rainbow":
		_rainbow(root, metal, shine)
		return
	# Two curly handles.
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector3Array([
			Vector3(side * 0.56, 1.88, 0), Vector3(side * 0.86, 1.92, 0), Vector3(side * 0.98, 1.72, 0),
			Vector3(side * 0.84, 1.5, 0), Vector3(side * 0.6, 1.4, 0), Vector3(side * 0.46, 1.38, 0),
		])
		var path := Toon.smooth_path(pts, 5)
		var radii: Array = []
		radii.resize(path.size())
		radii.fill(0.07)
		Toon.add(root, Toon.sweep(path, radii, 10), metal)
	if topper == "hand":
		# The Handy Cup: every tier is crowned with a metal hand, raised
		# for a high five, on a little lid.
		Toon.add(root, Toon.loft([[2.02, 0.62, 0.62, 0.0], [2.08, 0.55, 0.55, 0.0], [2.16, 0.3, 0.3, 0.0], [2.2, 0.0, 0.0, 0.0]], 2.0, 40), metal)
		_hand(root, metal, shine)
	elif topper == "beanbag":
		# The Chill Cup: a slouchy beanbag chair in the cup's own metal.
		Toon.add(root, Toon.loft([[2.02, 0.62, 0.62, 0.0], [2.08, 0.55, 0.55, 0.0], [2.16, 0.3, 0.3, 0.0], [2.2, 0.0, 0.0, 0.0]], 2.0, 40), metal)
		_beanbag(root, metal, shine)
	elif topper == "remote":
		# The Clicker Cup: a TV remote in the cup's own metal.
		Toon.add(root, Toon.loft([[2.02, 0.62, 0.62, 0.0], [2.08, 0.55, 0.55, 0.0], [2.16, 0.3, 0.3, 0.0], [2.2, 0.0, 0.0, 0.0]], 2.0, 40), metal)
		_remote(root, metal, shine)
	elif place == 0:
		# The winner's cup has a lid with a star on top.
		Toon.add(root, Toon.loft([[2.02, 0.62, 0.62, 0.0], [2.1, 0.55, 0.55, 0.0], [2.22, 0.3, 0.3, 0.0], [2.3, 0.0, 0.0, 0.0]], 2.0, 40), metal)
		Toon.add(root, _star(), shine, Transform3D(Basis(), Vector3(0, 2.52, 0)))
	else:
		# The others: the open cup's shine.
		Toon.add(root, Toon.ball(0.5, 8, 24), shine, Transform3D(Basis().scaled(Vector3(1.15, 0.06, 1.15)), Vector3(0, 2.02, 0)))


## The Rainbow Cup is the pot at the end of the rainbow: heaped with coins (of
## its own metal), under a rainbow that lands in a cloud on either side, where
## the handles would be.
func _rainbow(root: Node3D, metal: Material, shine: Material) -> void:
	for i in RAINBOW.size():
		var r := 1.14 - i * 0.07
		var arch := PackedVector3Array()
		for j in 41:
			var a := lerpf(-0.12, PI + 0.12, j / 40.0)
			arch.append(Vector3(cos(a) * r, 1.82 + sin(a) * r * 0.9, 0.0))
		var radii: Array = []
		radii.resize(arch.size())
		radii.fill(0.042)
		Toon.add(root, Toon.sweep(arch, radii, 12), Toon.mat(RAINBOW[i], 2.0, 0.7, 0.12, 0.3))
	var cloud := Toon.mat(Color("fbfdff"), 3.0, 0.0, 0.12, 0.0)
	for side: float in [-1.0, 1.0]:
		# Puffs: [out, up, front, size]
		for p: Array in [[0.95, 1.66, 0.0, 0.25], [0.72, 1.62, -0.06, 0.18], [1.2, 1.63, -0.02, 0.17], [0.86, 1.78, -0.1, 0.16], [1.06, 1.79, -0.06, 0.15]]:
			Toon.add(root, Toon.ball(float(p[3]), 14, 22), cloud, Transform3D(Basis().scaled(Vector3(1.0, 0.86, 0.9)), Vector3(side * float(p[0]), p[1], p[2])))
	# The heap, then loose coins lying on it every which way.
	Toon.add(root, Toon.ball(0.56, 12, 28), metal, Transform3D(Basis().scaled(Vector3(1.0, 0.5, 1.0)), Vector3(0, 2.0, 0)))
	var coin := Toon.tube(0.135, 0.135, 0.045, 20)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for ring: Array in [[0.5, 11], [0.33, 8], [0.15, 4], [0.0, 1]]:
		for i in int(ring[1]):
			var a: float = TAU * (i + float(ring[0]) * 3.0) / float(ring[1])
			var out: float = ring[0]
			var up := 2.01 + 0.28 * sqrt(maxf(1.0 - pow(out / 0.56, 2.0), 0.0))
			var lie := Basis.from_euler(Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35)))
			var slope := Basis(Vector3(sin(a), 0, -cos(a)), -out * 1.5)
			Toon.add(root, coin, shine if (i + int(out * 10.0)) % 3 else metal, Transform3D(slope * lie, Vector3(cos(a) * out, up, sin(a) * out)))


## An open hand standing up from the lid, palm to the front (-Z): a cuff,
## the palm, four fingers fanned a little and the thumb out to the side.
func _hand(root: Node3D, metal: Material, shine: Material) -> void:
	var hand := Node3D.new()
	hand.position = Vector3(0, 2.18, 0)
	hand.rotation.z = 0.12   # a jaunty tilt
	root.add_child(hand)
	Toon.add(hand, Toon.tube(0.15, 0.17, 0.16, 20), shine, Transform3D(Basis(), Vector3(0, 0.08, 0)))
	Toon.add(hand, Toon.tube(0.13, 0.14, 0.14, 20), metal, Transform3D(Basis(), Vector3(0, 0.22, 0)))
	Toon.add(hand, Toon.soft_box(Vector3(0.4, 0.38, 0.15), 3.0), metal, Transform3D(Basis(), Vector3(0, 0.46, 0)))
	# Fingers: [x, length, splay]
	for f: Array in [[-0.14, 0.27, 0.16], [-0.047, 0.32, 0.05], [0.047, 0.3, -0.05], [0.14, 0.24, -0.16]]:
		var len: float = f[1]
		var b := Basis(Vector3.BACK, float(f[2]))
		Toon.add(hand, Toon.capsule(0.06, len), metal, Transform3D(b, Vector3(float(f[0]), 0.62, 0) + b * Vector3(0, len * 0.5, 0)))
	var tb := Basis(Vector3.BACK, -0.95)
	Toon.add(hand, Toon.capsule(0.065, 0.24), metal, Transform3D(tb, Vector3(0.2, 0.4, -0.01) + tb * Vector3(0, 0.1, 0)))


## A TV remote standing on its end, buttons to the front (-Z): the power
## button, the channel ring, rows of number keys and the little bulb on top.
func _remote(root: Node3D, metal: Material, shine: Material) -> void:
	var r := Node3D.new()
	r.position = Vector3(0, 2.14, 0)
	r.rotation = Vector3(0.0, 0.0, -0.14)   # (a jaunty tilt)
	root.add_child(r)
	var dark := Toon.mat(METAL[place].darkened(0.45), 2.0, 0.5, 0.0, 0.3)
	Toon.add(r, Toon.tube(0.2, 0.24, 0.1, 24), shine, Transform3D(Basis(), Vector3(0, 0.05, 0)))
	Toon.add(r, Toon.soft_box(Vector3(0.44, 1.06, 0.2), 5.0), metal, Transform3D(Basis(), Vector3(0, 0.6, 0)))
	Toon.add(r, Toon.soft_box(Vector3(0.36, 0.96, 0.06), 6.0), dark, Transform3D(Basis(), Vector3(0, 0.6, -0.085)))
	Toon.add(r, Toon.ball(0.065, 10, 16), shine, Transform3D(Basis().scaled(Vector3(1.5, 0.8, 1.0)), Vector3(0, 1.13, 0)))
	var flat := Basis(Vector3.RIGHT, PI * 0.5)   # (round keys face the front)
	var z := -0.125
	Toon.add(r, Toon.tube(0.045, 0.05, 0.05, 18), shine, Transform3D(flat, Vector3(-0.1, 0.99, z)))
	Toon.add(r, Toon.box(Vector3(0.12, 0.04, 0.04)), shine, Transform3D(Basis(), Vector3(0.07, 0.99, z)))
	Toon.add(r, Toon.tube(0.125, 0.13, 0.04, 26), shine, Transform3D(flat, Vector3(0, 0.79, z)))
	Toon.add(r, Toon.tube(0.085, 0.085, 0.05, 22), dark, Transform3D(flat, Vector3(0, 0.79, z - 0.004)))
	Toon.add(r, Toon.tube(0.05, 0.055, 0.07, 18), shine, Transform3D(flat, Vector3(0, 0.79, z - 0.01)))
	for row in 4:
		for col in 3:
			Toon.add(r, Toon.soft_box(Vector3(0.075, 0.055, 0.05), 4.0), shine, Transform3D(Basis(), Vector3((col - 1) * 0.105, 0.57 - row * 0.1, z)))


## A beanbag chair slumped on the lid: a fat pear of a bag leaning back,
## a sat-in hollow at the front (-Z), seams running up it and a little
## tag at the base.
func _beanbag(root: Node3D, metal: Material, shine: Material) -> void:
	var b := Node3D.new()
	b.position = Vector3(0, 2.12, 0)
	b.rotation.y = 0.75   # (turned side-on a little, so you see it's a chair)
	root.add_child(b)
	# The bag (rings of [height, half-width, half-depth, lean back +Z]): a
	# fat lip at the front, a sat-in ledge behind it, and the slumped back
	# rising to a soft round top.
	var rings := [[0.0, 0.0, 0.0, 0.0], [0.03, 0.55, 0.55, 0.0], [0.16, 0.62, 0.6, 0.0], [0.3, 0.6, 0.58, 0.0],
		[0.38, 0.56, 0.42, 0.16], [0.5, 0.52, 0.32, 0.3], [0.66, 0.45, 0.27, 0.36], [0.8, 0.33, 0.21, 0.38],
		[0.89, 0.18, 0.13, 0.38], [0.93, 0.0, 0.0, 0.38]]
	Toon.add(b, Toon.loft(rings, 2.0, 36), metal)
	# The seat: a soft, shiny cushion filling the ledge.
	Toon.add(b, Toon.ball(0.3, 12, 24), shine, Transform3D(Basis().scaled(Vector3(1.55, 0.3, 1.05)), Vector3(0, 0.33, -0.22)))
	# Seams over the back.
	for x: float in [-0.22, 0.22]:
		var pts := PackedVector3Array()
		for r: Array in rings.slice(3, rings.size() - 1):
			var hw: float = r[1]
			var off := x * hw / 0.6
			pts.append(Vector3(off, float(r[0]), float(r[3]) + float(r[2]) * sqrt(maxf(1.0 - pow(off / maxf(hw, 0.01), 2.0), 0.0)) * 1.03))
		var path := Toon.smooth_path(pts, 3)
		Toon.add(b, Toon.sweep(path, _fill(path.size(), 0.017), 6), shine)
	Toon.add(b, Toon.box(Vector3(0.1, 0.07, 0.02)), shine, Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.36, 0.08, -0.36)))



func _fill(n: int, v: float) -> Array:
	var a: Array = []
	a.resize(n)
	a.fill(v)
	return a

## A chunky five-pointed star standing upright (facing -Z).
func _star() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer := 0.24
	var inner := 0.11
	var depth := 0.07
	var rim: Array[Vector2] = []
	for i in 10:
		var a := PI * 0.5 + TAU * i / 10.0
		var r := outer if i % 2 == 0 else inner
		rim.append(Vector2(cos(a), sin(a)) * r)
	for i in 10:
		var a := rim[i]
		var b := rim[(i + 1) % 10]
		for z: float in [-depth, depth]:
			var c := Vector3(0, 0, z * 1.6)
			var p := Vector3(a.x, a.y, 0)
			var q := Vector3(b.x, b.y, 0)
			if z < 0.0:
				st.add_vertex(c)
				st.add_vertex(p)
				st.add_vertex(q)
			else:
				st.add_vertex(c)
				st.add_vertex(q)
				st.add_vertex(p)
	st.generate_normals()
	return st.commit()
