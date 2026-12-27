class_name OriginalBikes
extends RefCounted
## Bike bodies that aren't a nod to anything (names and stats in
## KartParts.BODIES). Same space and rules as BikeParts, which this uses for
## the shared bits: slim and low between the knees, axles at AXLE_Y.

const AXLE_Y := BikeParts.AXLE_Y
const REAR_Z := BikeParts.REAR_Z
const SEAT := BikeParts.SEAT
const HEAD := BikeParts.HEAD


static func _c(color: Color, gloss := 0.3, emission := 0.0) -> ShaderMaterial:
	return Toon.mat(color, 3.0, gloss, emission)


static func _rod(c: Node3D, pts: Array, r: float, mat: Material, node_name := "Rod", smooth := false) -> void:
	BikeParts.rod(c, pts, r, mat, node_name, smooth)


## An engine: a crankcase with a finned barrel leaning on it.
static func _engine(c: Node3D, m: Dictionary, at: Vector3, lean := -0.25, size := 1.0) -> void:
	OriginalKarts._sb(c, Vector3(0.2, 0.17, 0.32) * size, 4.0, m.metal, at, Vector3.ZERO, "Crankcase")
	var barrel := Node3D.new()
	barrel.position = at + Vector3(0, 0.06, -0.04) * size
	barrel.rotation.x = lean
	c.add_child(barrel)
	for i in 4:
		Toon.add(barrel, Toon.soft_box(Vector3(0.17, 0.022, 0.17) * size, 5.0), m.chrome, Transform3D(Basis(), Vector3(0, (0.03 + i * 0.038) * size, 0)), "Fin")
	Toon.add(barrel, Toon.soft_box(Vector3(0.12, 0.16, 0.12) * size, 4.0), m.dark, Transform3D(Basis(), Vector3(0, 0.08 * size, 0)), "Barrel")


## The two rear stays down to the axle.
static func _stays(c: Node3D, from: Vector3, mat: Material, r := 0.022) -> void:
	for s: float in [-1.0, 1.0]:
		_rod(c, [from + Vector3(s * 0.05, 0, 0), Vector3(s * 0.14, AXLE_Y, REAR_Z)], r, mat, "Stay")


## A bicycle's pedals and chainwheel, at `at`.
static func _pedals(c: Node3D, m: Dictionary, at: Vector3, disc: Material) -> void:
	Toon.add(c, Toon.tube(0.1, 0.1, 0.02, 20), disc, Transform3D(Basis(Vector3.BACK, PI * 0.5), at + Vector3(-0.07, 0, 0)), "Chainwheel")
	for s: float in [-1.0, 1.0]:
		_rod(c, [at + Vector3(s * 0.09, 0, 0), at + Vector3(s * 0.1, -s * 0.1, -s * 0.05)], 0.016, m.chrome, "Crank")
		Toon.add(c, Toon.soft_box(Vector3(0.11, 0.03, 0.09), 5.0), m.dark, Transform3D(Basis(), at + Vector3(s * 0.16, -s * 0.1, -s * 0.05)), "Pedal")


## A round race number on each side.
static func _roundels(c: Node3D, text: String, at: Vector3, r := 0.09) -> void:
	for s: float in [-1.0, 1.0]:
		Toon.add(c, Toon.tube(r, r, 0.012, 20), _c(Color("fffaf0"), 0.1), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * at.x, at.y, at.z)), "Roundel")
		var num := Label3D.new()
		num.text = text
		num.font_size = 64
		num.pixel_size = r * 0.027
		num.modulate = Color("22222b")
		num.outline_size = 0
		num.transform = Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * (at.x + 0.01), at.y, at.z))
		c.add_child(num)


## Draws bike `id`. False = not one of these.
static func build(id: String, c: Node3D, m: Dictionary) -> bool:
	var p: Material = m.paint
	var d: Material = m.dark
	var fz := BikeParts.front_z(id)
	match id:
		"cafe":
			# A stripped-down cafe racer: long slim tank, one round lamp, a
			# humped seat with a number on it.
			var cream := _c(Color("fff0d2"), 0.4)
			_rod(c, [HEAD, Vector3(0, 0.4, -0.34), Vector3(0, 0.27, -0.12), Vector3(0, 0.27, 0.24), Vector3(0, 0.54, 0.42)], 0.028, d, "Frame", true)
			OriginalKarts._sb(c, Vector3(0.21, 0.19, 0.5), 3.0, p, Vector3(0, 0.64, -0.12), Vector3(-0.06, 0, 0), "Tank")
			OriginalKarts._bx(c, Vector3(0.05, 0.012, 0.4), cream, Vector3(0, 0.735, -0.12), Vector3(-0.06, 0, 0), "TankStripe")
			_engine(c, m, Vector3(0, 0.36, 0.0))
			BikeParts.saddle(c, _c(Color("7a4526"), 0.2), SEAT + Vector3(0, -0.07, 0.04), Vector3(0.24, 0.09, 0.44))
			OriginalKarts._sb(c, Vector3(0.24, 0.2, 0.32), 2.8, p, Vector3(0, 0.62, 0.72), Vector3(0.15, 0, 0), "Hump")
			_roundels(c, "3", Vector3(0.118, 0.62, 0.7), 0.07)
			_stays(c, Vector3(0, 0.52, 0.44), m.chrome)
			_stays(c, Vector3(0, 0.3, 0.24), d)
			_rod(c, [Vector3(0.11, 0.42, -0.14), Vector3(0.16, 0.26, -0.1), Vector3(0.17, 0.24, 0.5)], 0.026, m.chrome, "Header", true)
			BikeParts.headlight(c, HEAD + Vector3(0, -0.02, -0.12), 0.1)
			BikeParts.fender(c, fz, 0.34, -35.0, 45.0, m.chrome, 0.12)
			BikeParts.fender(c, REAR_Z, 0.35, 10.0, 80.0, m.chrome, 0.12)
		"bobber":
			# Low and fat: a peanut tank, a sprung saddle on its own, a chopped
			# rear mudguard and a saddlebag.
			var tan := _c(Color("b06a34"), 0.2)
			_rod(c, [HEAD, Vector3(0, 0.6, -0.1), Vector3(0, 0.44, 0.3), Vector3(0, AXLE_Y, REAR_Z - 0.02)], 0.032, d, "Backbone", true)
			_rod(c, [HEAD, Vector3(0, 0.34, -0.4), Vector3(0, 0.24, -0.2), Vector3(0, 0.24, 0.3), Vector3(0, AXLE_Y, REAR_Z - 0.02)], 0.032, d, "Cradle", true)
			_stays(c, Vector3(0, 0.44, 0.3), d, 0.026)
			OriginalKarts._sb(c, Vector3(0.23, 0.17, 0.38), 2.5, p, Vector3(0, 0.68, -0.18), Vector3(-0.3, 0, 0), "Tank")
			_engine(c, m, Vector3(0, 0.34, 0.02), -0.45, 1.1)
			_engine(c, m, Vector3(0, 0.34, 0.06), 0.45, 1.0)
			for s: float in [-1.0, 1.0]:   # saddle springs
				var coil := []
				for i in 25:
					var f := i / 24.0
					coil.append(Vector3(s * 0.09 + cos(f * TAU * 4.0) * 0.03, 0.42 + f * 0.1, 0.44 + sin(f * TAU * 4.0) * 0.03))
				_rod(c, coil, 0.009, m.chrome, "Spring")
				_rod(c, [Vector3(s * 0.12, 0.3, -0.1), Vector3(s * 0.17, 0.22, 0.1), Vector3(s * 0.17, 0.24, 0.86)], 0.032, m.chrome, "Pipe", true)
			OriginalKarts._sb(c, Vector3(0.3, 0.09, 0.36), 2.6, tan, SEAT + Vector3(0, -0.06, 0.06), Vector3.ZERO, "Saddle")
			BikeParts.fender(c, REAR_Z, 0.37, -45.0, 85.0, p, 0.24)
			OriginalKarts._sb(c, Vector3(0.12, 0.24, 0.32), 4.0, tan, Vector3(0.24, 0.46, 0.68), Vector3.ZERO, "Saddlebag")
			OriginalKarts._bx(c, Vector3(0.13, 0.04, 0.33), d, Vector3(0.24, 0.53, 0.68), Vector3.ZERO, "BagStrap")
			BikeParts.headlight(c, HEAD + Vector3(0, -0.08, -0.14), 0.085)
			OriginalKarts._tail_lamp(c, 0.045, Vector3(0, 0.56, 1.06))
		"cruiser":
			# A beach bicycle: swoopy tubes, cream mudguards, a wicker basket
			# of flowers.
			var cream := _c(Color("fff0d2"), 0.4)
			var wicker := _c(Color("d9a662"), 0.0)
			var crank := Vector3(0, 0.3, 0.06)
			_rod(c, [HEAD + Vector3(0, -0.02, 0), Vector3(0, 0.68, -0.12), Vector3(0, 0.5, 0.18), Vector3(0, 0.42, 0.34)], 0.034, p, "TopTube", true)
			_rod(c, [HEAD + Vector3(0, -0.14, 0), Vector3(0, 0.46, -0.2), crank], 0.034, p, "DownTube", true)
			_rod(c, [crank, Vector3(0, 0.56, 0.36)], 0.03, p, "SeatTube")
			_stays(c, Vector3(0, 0.44, 0.32), p, 0.02)
			_stays(c, crank, p, 0.02)
			_pedals(c, m, crank, m.chrome)
			OriginalKarts._sb(c, Vector3(0.03, 0.13, 0.6), 3.0, cream, Vector3(-0.12, 0.31, 0.38), Vector3.ZERO, "ChainGuard")
			BikeParts.fender(c, fz, 0.35, -45.0, 85.0, cream, 0.15)
			BikeParts.fender(c, REAR_Z, 0.35, -50.0, 100.0, cream, 0.15)
			OriginalKarts._sb(c, Vector3(0.32, 0.1, 0.36), 2.4, _c(Color("9a5a30"), 0.2), SEAT + Vector3(0, -0.05, 0.08), Vector3.ZERO, "Saddle")
			Toon.add(c, Toon.tube(0.2, 0.15, 0.22, 20), wicker, Transform3D(Basis.from_scale(Vector3(1, 1, 0.8)), Vector3(0, 0.82, -0.6)), "Basket")
			for y: float in [0.75, 0.82, 0.89]:
				Toon.add(c, Toon.tube(0.195 + (y - 0.82) * 0.25, 0.19 + (y - 0.82) * 0.25, 0.02, 20), _c(Color("b07c3e"), 0.0), Transform3D(Basis.from_scale(Vector3(1, 1, 0.82)), Vector3(0, y, -0.6)), "Weave")
			var blooms := [Color("ff6f91"), Color("ffd23a"), Color("ffffff"), Color("ff9a3a"), Color("b07cff")]
			for i in 7:
				var a := TAU * i / 6.0
				var at := Vector3(cos(a) * 0.11, 0.98 + 0.02 * (i % 2), -0.6 + sin(a) * 0.08) if i < 6 else Vector3(0, 1.02, -0.6)
				OriginalKarts._egg(c, Vector3(0.08, 0.05, 0.07), _c(Color("57a84a"), 0.1), at + Vector3(0, -0.05, 0), "Leaf")
				OriginalKarts._egg(c, Vector3(0.05, 0.038, 0.05), _c(blooms[i % 5], 0.1), at, "Bloom")
				OriginalKarts._egg(c, Vector3(0.02, 0.02, 0.02), _c(Color("8a5a1e"), 0.0), at + Vector3(0, 0.032, 0), "Eye")
		"bmx":
			# A stunt bike: a tight little frame, a padded top tube, pegs.
			var pad := _c(Color("ffd23a"), 0.1)
			var crank := Vector3(0, 0.29, 0.02)
			_rod(c, [HEAD + Vector3(0, -0.06, 0), Vector3(0, 0.5, 0.26)], 0.036, p, "TopTube")
			_rod(c, [HEAD + Vector3(0, -0.14, 0), crank], 0.042, p, "DownTube")
			_rod(c, [crank, Vector3(0, 0.56, 0.32)], 0.032, p, "SeatTube")
			_stays(c, Vector3(0, 0.48, 0.28), p)
			_stays(c, crank, p)
			_rod(c, [Vector3(0, 0.7, -0.22), Vector3(0, 0.57, 0.08)], 0.062, pad, "Pad")
			_rod(c, [Vector3(0, 0.655, -0.115), Vector3(0, 0.615, -0.025)], 0.066, d, "PadBand")
			_pedals(c, m, crank, m.paint)
			OriginalKarts._sb(c, Vector3(0.2, 0.08, 0.4), 3.0, d, SEAT + Vector3(0, -0.05, 0.08), Vector3(0.12, 0, 0), "Saddle")
			for s: float in [-1.0, 1.0]:   # pegs on the back axle
				Toon.add(c, Toon.tube(0.034, 0.034, 0.14, 12), m.chrome, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 0.24, AXLE_Y, REAR_Z)), "Peg")
			# Bar pad and a plate up front.
			OriginalKarts._sb(c, Vector3(0.22, 0.18, 0.03), 4.0, pad, Vector3(0, 0.88, -0.44), Vector3(-0.2, 0, 0), "Plate")
			OriginalKarts._bx(c, Vector3(0.05, 0.16, 0.012), d, Vector3(0.0, 0.88, -0.462), Vector3(-0.2, 0, 0.5), "Bolt")
		"mini_bike":
			# A pull-start minibike: one bent-tube frame, a big square seat pad,
			# a lawnmower motor buzzing in the middle.
			for s: float in [-1.0, 1.0]:
				_rod(c, [Vector3(s * 0.04, 0.8, -0.36), Vector3(s * 0.1, 0.46, -0.32), Vector3(s * 0.12, 0.22, -0.16), Vector3(s * 0.12, 0.22, 0.4), Vector3(s * 0.13, AXLE_Y, REAR_Z)], 0.03, p, "LowerRail", true)
				_rod(c, [Vector3(s * 0.04, 0.74, -0.36), Vector3(s * 0.09, 0.56, -0.05), Vector3(s * 0.11, 0.5, 0.5), Vector3(s * 0.13, AXLE_Y, REAR_Z)], 0.03, p, "UpperRail", true)
			OriginalKarts._sb(c, Vector3(0.3, 0.12, 0.66), 5.0, d, SEAT + Vector3(0, -0.05, 0.1), Vector3.ZERO, "Seat")
			OriginalKarts._bx(c, Vector3(0.31, 0.02, 0.6), _c(Color("fff0d2"), 0.1), SEAT + Vector3(0, -0.07, 0.1), Vector3.ZERO, "SeatPiping")
			OriginalKarts._sb(c, Vector3(0.24, 0.22, 0.28), 5.0, _c(Color("e8413a"), 0.5), Vector3(0, 0.36, 0.06), Vector3.ZERO, "Motor")
			Toon.add(c, Toon.tube(0.1, 0.1, 0.04, 18), m.chrome, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.14, 0.37, 0.06)), "PullStart")
			OriginalKarts._bx(c, Vector3(0.03, 0.03, 0.08), _c(Color("fff4dc"), 0.1), Vector3(0.17, 0.44, 0.0), Vector3.ZERO, "CordGrip")
			for i in 3:
				OriginalKarts._bx(c, Vector3(0.18, 0.02, 0.2), m.metal, Vector3(0, 0.3 + i * 0.05, -0.12), Vector3.ZERO, "Fin")
			BikeParts.fender(c, fz, 0.35, -40.0, 40.0, p, 0.2)
			BikeParts.fender(c, REAR_Z, 0.35, -10.0, 60.0, p, 0.2)
			OriginalKarts._sb(c, Vector3(0.22, 0.2, 0.03), 4.0, _c(Color("fff0d2"), 0.2), Vector3(0, 0.8, -0.46), Vector3(-0.2, 0, 0), "FrontPlate")
			OriginalKarts._tail_lamp(c, 0.045, Vector3(0, 0.55, 0.9))
		"drag":
			# A drag bike: stretched out and lying flat, a blower on top, bars
			# behind to stop it going over backwards.
			Toon.add(c, Toon.loft([[0.3, 0.0, 0.0, 0.0], [0.32, 0.1, 0.5, 0.0], [0.46, 0.13, 0.62, -0.06], [0.6, 0.1, 0.42, -0.1], [0.64, 0.0, 0.0, -0.1]], 2.8), p, OriginalKarts._xf(Vector3(0, 0.02, -0.28)), "Body")
			OriginalKarts._bx(c, Vector3(0.27, 0.06, 0.9), _c(Color("ffd23a"), 0.3), Vector3(0, 0.46, -0.34), Vector3.ZERO, "Flash")
			_rod(c, [HEAD, Vector3(0, 0.56, -0.5), Vector3(0, 0.34, -0.2), Vector3(0, AXLE_Y, REAR_Z)], 0.034, d, "Frame")
			OriginalKarts._sb(c, Vector3(0.28, 0.24, 0.44), 5.0, m.metal, Vector3(0, 0.36, 0.0), Vector3.ZERO, "Engine")
			for s: float in [-1.0, 1.0]:
				for i in 4:   # stub pipes
					_rod(c, [Vector3(s * 0.13, 0.4, -0.15 + i * 0.09), Vector3(s * 0.22, 0.4, -0.11 + i * 0.09), Vector3(s * 0.25, 0.48, -0.06 + i * 0.09)], 0.024, m.chrome, "Stub", true)
				_rod(c, [Vector3(s * 0.13, 0.26, REAR_Z), Vector3(s * 0.09, 0.36, 1.46)], 0.018, m.chrome, "WheelieBar")
				_rod(c, [Vector3(s * 0.12, 0.46, 0.76), Vector3(s * 0.09, 0.36, 1.46)], 0.018, m.chrome, "WheelieStay")
				Toon.add(c, Toon.tube(0.07, 0.07, 0.04, 14), d, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 0.12, 0.35, 1.48)), "BarWheel")
			OriginalKarts._sb(c, Vector3(0.18, 0.14, 0.2), 4.0, m.chrome, Vector3(0, 0.68, -0.56), Vector3.ZERO, "Blower")
			OriginalKarts._sb(c, Vector3(0.14, 0.09, 0.03), 4.0, _c(Color("e8413a"), 0.4), Vector3(0, 0.69, -0.665), Vector3.ZERO, "Scoop")
			BikeParts.saddle(c, d, SEAT + Vector3(0, -0.08, 0.04), Vector3(0.26, 0.08, 0.4))
			OriginalKarts._sb(c, Vector3(0.24, 0.2, 0.42), 3.0, p, Vector3(0, 0.6, 0.74), Vector3(-0.25, 0, 0), "Tail")
			BikeParts.headlight(c, Vector3(0, 0.56, -0.9), 0.05)
		"tourer":
			# Built to cross a country: a big fairing and a tall screen, hard
			# cases both sides, a top box to lean on.
			var cream := _c(Color("fff0d2"), 0.5)
			Toon.add(c, Toon.loft([[0.4, 0.0, 0.0, 0.0], [0.42, 0.2, 0.18, 0.0], [0.62, 0.28, 0.24, -0.04], [0.86, 0.24, 0.2, -0.08], [0.94, 0.0, 0.0, -0.08]], 3.0), p, OriginalKarts._xf(Vector3(0, 0, -0.46)), "Fairing")
			OriginalKarts._screen(c, Vector2(0.42, 0.42), Vector3(0, 1.06, -0.5), 0.4)
			OriginalKarts._sb(c, Vector3(0.24, 0.2, 0.42), 4.0, p, Vector3(0, 0.6, -0.08), Vector3.ZERO, "Tank")
			_engine(c, m, Vector3(0, 0.34, 0.0), 0.0, 1.15)
			_stays(c, Vector3(0, 0.44, 0.36), d, 0.026)
			for s: float in [-1.0, 1.0]:
				BikeParts.headlight(c, Vector3(s * 0.1, 0.7, -0.74), 0.065)
				OriginalKarts._sb(c, Vector3(0.18, 0.32, 0.5), 5.0, p, Vector3(s * 0.27, 0.5, 0.72), Vector3.ZERO, "Case")
				OriginalKarts._sb(c, Vector3(0.19, 0.04, 0.51), 6.0, m.chrome, Vector3(s * 0.27, 0.56, 0.72), Vector3.ZERO, "CaseTrim")
				OriginalKarts._sb(c, Vector3(0.05, 0.05, 0.12), 3.0, cream, Vector3(s * 0.3, 0.92, -0.42), Vector3.ZERO, "Mirror")
				_rod(c, [Vector3(s * 0.2, 0.84, -0.46), Vector3(s * 0.3, 0.92, -0.42)], 0.014, m.chrome, "MirrorArm")
				_rod(c, [Vector3(s * 0.12, 0.24, -0.1), Vector3(s * 0.17, 0.22, 0.3), Vector3(s * 0.17, 0.24, 1.0)], 0.034, m.chrome, "Pipe", true)
			BikeParts.saddle(c, _c(Color("7a4526"), 0.2), SEAT + Vector3(0, -0.04, 0.08), Vector3(0.3, 0.12, 0.5))
			OriginalKarts._sb(c, Vector3(0.44, 0.28, 0.32), 5.0, p, Vector3(0, 0.84, 0.84), Vector3.ZERO, "TopBox")
			OriginalKarts._sb(c, Vector3(0.45, 0.04, 0.33), 6.0, m.chrome, Vector3(0, 0.88, 0.84), Vector3.ZERO, "TopTrim")
			OriginalKarts._sb(c, Vector3(0.32, 0.18, 0.07), 3.5, _c(Color("7a4526"), 0.2), Vector3(0, 0.84, 0.67), Vector3.ZERO, "Backrest")
			_rod(c, [Vector3(0, 0.6, 0.82), Vector3(0, 0.72, 0.84)], 0.05, d, "BoxMount")
			BikeParts.fender(c, fz, 0.35, -50.0, 60.0, p, 0.18)
			for s: float in [-1.0, 1.0]:
				OriginalKarts._tail_lamp(c, 0.045, Vector3(s * 0.27, 0.46, 0.975))
		"scrambler":
			# Half road bike, half goat: a high pipe down one side, a ribbed tan
			# seat, a bedroll strapped on the back.
			var tan := _c(Color("c98a4c"), 0.1)
			_rod(c, [HEAD, Vector3(0, 0.4, -0.32), Vector3(0, 0.28, -0.08), Vector3(0, 0.28, 0.24), Vector3(0, 0.52, 0.42)], 0.03, d, "Frame", true)
			_stays(c, Vector3(0, 0.54, 0.5), m.chrome)
			_stays(c, Vector3(0, 0.32, 0.24), d, 0.026)
			_engine(c, m, Vector3(0, 0.37, 0.0))
			OriginalKarts._sb(c, Vector3(0.23, 0.2, 0.38), 3.0, p, Vector3(0, 0.64, -0.14), Vector3(-0.12, 0, 0), "Tank")
			for s: float in [-1.0, 1.0]:
				OriginalKarts._sb(c, Vector3(0.02, 0.1, 0.2), 4.0, _c(Color("fff0d2"), 0.2), Vector3(s * 0.112, 0.64, -0.12), Vector3(-0.12, 0, 0), "KneePad")
			OriginalKarts._sb(c, Vector3(0.25, 0.1, 0.7), 5.0, tan, SEAT + Vector3(0, -0.06, 0.12), Vector3.ZERO, "Seat")
			for i in 7:
				OriginalKarts._bx(c, Vector3(0.255, 0.012, 0.016), _c(Color("8c5a30"), 0.0), SEAT + Vector3(0, -0.015, -0.14 + i * 0.09), Vector3.ZERO, "Rib")
			_rod(c, [Vector3(0.1, 0.46, -0.1), Vector3(0.19, 0.42, -0.16), Vector3(0.2, 0.46, 0.1), Vector3(0.19, 0.56, 0.9)], 0.034, m.chrome, "HighPipe", true)
			OriginalKarts._sb(c, Vector3(0.02, 0.07, 0.3), 5.0, d, Vector3(0.235, 0.49, 0.34), Vector3(-0.12, 0, 0), "HeatShield")
			OriginalKarts._sb(c, Vector3(0.17, 0.045, 0.5), 4.0, p, Vector3(0, 0.72, -0.76), Vector3(0.16, 0, 0), "FrontGuard")
			OriginalKarts._sb(c, Vector3(0.17, 0.045, 0.46), 4.0, p, Vector3(0, 0.64, 0.9), Vector3(-0.15, 0, 0), "RearGuard")
			Toon.add(c, Toon.tube(0.085, 0.085, 0.44, 18), _c(Color("6f8f4e"), 0.0), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.76, 0.82)), "Bedroll")
			for s: float in [-1.0, 1.0]:
				Toon.add(c, Toon.tube(0.091, 0.091, 0.03, 18), _c(Color("7a4526"), 0.1), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 0.12, 0.76, 0.82)), "Strap")
			BikeParts.headlight(c, HEAD + Vector3(0, 0.04, -0.12), 0.09)
			for x: float in [-0.035, 0.035]:
				OriginalKarts._bx(c, Vector3(0.012, 0.16, 0.012), d, HEAD + Vector3(x, 0.04, -0.15), Vector3.ZERO, "LampGuard")
		"torpedo":
			# A record breaker: a bullet-shaped shell over the front wheel, a
			# little screen, a long pointed tail.
			var silver := _c(Color("dfe6ef"), 1.0)
			Toon.add(c, Toon.loft([[0.26, 0.0, 0.0, 0.0], [0.27, 0.15, 0.4, 0.05], [0.34, 0.2, 0.48, 0.02], [0.43, 0.222, 0.53, 0.0], [0.53, 0.226, 0.54, 0.0], [0.63, 0.212, 0.5, 0.01], [0.73, 0.18, 0.42, 0.04], [0.82, 0.13, 0.31, 0.08], [0.88, 0.07, 0.18, 0.12], [0.9, 0.0, 0.0, 0.14]], 2.2, 36), p, OriginalKarts._xf(Vector3(0, 0, -0.72)), "Shell")
			BikeParts.headlight(c, Vector3(0, 0.5, -1.26), 0.075)
			OriginalKarts._screen(c, Vector2(0.24, 0.24), Vector3(0, 0.94, -0.5), 0.75)
			OriginalKarts._sb(c, Vector3(0.22, 0.3, 0.7), 4.0, p, Vector3(0, 0.4, -0.02), Vector3.ZERO, "Belly")
			OriginalKarts._bx(c, Vector3(0.226, 0.05, 0.6), silver, Vector3(0, 0.42, 0.0), Vector3.ZERO, "BellyTrim")
			OriginalKarts._sb(c, Vector3(0.2, 0.14, 0.34), 3.5, silver, Vector3(0, 0.6, -0.12), Vector3.ZERO, "Tank")
			BikeParts.saddle(c, d, SEAT + Vector3(0, -0.07, 0.03), Vector3(0.24, 0.08, 0.36))
			Toon.add(c, Toon.tube(0.0, 0.16, 0.66, 24), p, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.1) * Basis.from_scale(Vector3(0.9, 1, 1)), Vector3(0, 0.64, 0.86)), "Tail")
			OriginalKarts._egg(c, Vector3(0.144, 0.16, 0.12), p, Vector3(0, 0.61, 0.54), "TailRoot")
			_stays(c, Vector3(0, 0.36, 0.26), m.metal, 0.028)
			_roundels(c, "1", Vector3(0.224, 0.54, -0.66), 0.115)
		"volt":
			# Electric: a smooth shell with nothing to see but light. Glowing
			# strips, a battery core, a split tail.
			var glow := Toon.mat(Color("5ef2ff"), 2.0, 0.4, 1.0)
			var shell := _c(Color("20232e"), 0.8)
			Toon.add(c, Toon.loft([[0.3, 0.0, 0.0, 0.1], [0.32, 0.11, 0.42, 0.06], [0.46, 0.13, 0.52, 0.0], [0.6, 0.1, 0.42, -0.08], [0.64, 0.0, 0.0, -0.1]], 4.0, 32), shell, OriginalKarts._xf(Vector3(0, 0, -0.02)), "Core")
			OriginalKarts._sb(c, Vector3(0.21, 0.2, 0.58), 3.0, p, Vector3(0, 0.66, -0.34), Vector3(-0.22, 0, 0), "Nose")
			OriginalKarts._sb(c, Vector3(0.17, 0.045, 0.5), 4.0, p, Vector3(0, 0.67, -0.78), Vector3(0.12, 0, 0), "Beak")
			OriginalKarts._bx(c, Vector3(0.2, 0.02, 0.02), glow, Vector3(0, 0.69, -0.64), Vector3.ZERO, "LightBar")
			for s: float in [-1.0, 1.0]:
				_rod(c, [Vector3(s * 0.1, 0.74, -0.5), Vector3(s * 0.135, 0.54, -0.2), Vector3(s * 0.135, 0.42, 0.2), Vector3(s * 0.15, 0.4, 0.56)], 0.016, glow, "Strip", true)
				OriginalKarts._sb(c, Vector3(0.05, 0.1, 0.62), 3.5, p, Vector3(s * 0.15, AXLE_Y + 0.05, 0.46), Vector3(0.12, 0, 0), "Swingarm")
				OriginalKarts._sb(c, Vector3(0.06, 0.07, 0.6), 3.0, p, Vector3(s * 0.09, 0.68, 0.8), Vector3(-0.28, 0, 0), "TailFin")
				OriginalKarts._bx(c, Vector3(0.04, 0.03, 0.02), _c(Color("ff3b52"), 0.4, 1.0), Vector3(s * 0.09, 0.762, 1.09), Vector3(-0.28, 0, 0), "TailLamp")
				for i in 3:
					OriginalKarts._bx(c, Vector3(0.012, 0.09, 0.03), glow, Vector3(s * 0.128, 0.42, -0.24 + i * 0.07), Vector3(0.35, 0, 0), "Cell")
			BikeParts.saddle(c, d, SEAT + Vector3(0, -0.05, 0.06), Vector3(0.24, 0.08, 0.46))
		_:
			return false
	return true
