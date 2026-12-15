class_name StreetCar
extends RefCounted
## Main Street's traffic models (also parked in the lots): a sedan, a pickup,
## a yellow school bus and a garbage truck, cartoon-boxy like Arena Cards'
## cars. Each faces -Z with +X its right, and has headlights, tail lights that
## brighten when it brakes, and four blinkers.

const BLINK := 0.38   # s on, s off


static func make(kind: String, paint: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Car"
	var body := Toon.mat(paint, 2.5, 0.35)
	var glass := Toon.mat(Color("2a3442"), 2.0, 0.6)
	var dark := Toon.mat(Color("26272b"), 2.0)
	var chrome := Toon.mat(Color("c9ccd2"), 2.0, 0.5)
	var L := 4.4
	var W := 2.0
	match kind:
		"sedan":
			Toon.add(root, Toon.soft_box(Vector3(W, 0.6, L), 6.0), body, Transform3D(Basis(), Vector3(0, 0.68, 0)))
			Toon.add(root, Toon.soft_box(Vector3(W * 0.86, 0.62, 2.2), 5.0), body, Transform3D(Basis(), Vector3(0, 1.2, 0.25)))
			Toon.add(root, Toon.soft_box(Vector3(W * 0.88, 0.46, 2.0), 5.0), glass, Transform3D(Basis(), Vector3(0, 1.22, 0.25)))
		"pickup":
			L = 5.0
			W = 2.1
			Toon.add(root, Toon.soft_box(Vector3(W, 0.7, L), 6.0), body, Transform3D(Basis(), Vector3(0, 0.78, 0)))
			Toon.add(root, Toon.soft_box(Vector3(W * 0.9, 0.7, 1.8), 5.0), body, Transform3D(Basis(), Vector3(0, 1.4, -0.5)))
			Toon.add(root, Toon.soft_box(Vector3(W * 0.92, 0.5, 1.6), 5.0), glass, Transform3D(Basis(), Vector3(0, 1.45, -0.5)))
			Toon.add(root, Toon.box(Vector3(W * 0.84, 0.12, 1.9)), dark, Transform3D(Basis(), Vector3(0, 1.08, 1.3)))
		"bus":
			L = 10.5
			W = 2.5
			var yel := Toon.mat(Color("f0b31c"), 2.5, 0.3)
			Toon.add(root, Toon.soft_box(Vector3(W, 2.5, L), 8.0), yel, Transform3D(Basis(), Vector3(0, 1.75, 0)))
			for s: float in [-1.0, 1.0]:
				Toon.add(root, Toon.box(Vector3(0.06, 0.8, L - 2.6)), glass, Transform3D(Basis(), Vector3(s * (W * 0.5 + 0.01), 2.25, 0.4)))
				Toon.add(root, Toon.box(Vector3(0.05, 0.12, L - 0.6)), dark, Transform3D(Basis(), Vector3(s * (W * 0.5 + 0.02), 1.35, 0)))
			Toon.add(root, Toon.box(Vector3(W * 0.8, 0.9, 0.06)), glass, Transform3D(Basis(), Vector3(0, 2.2, -L * 0.5 - 0.01)))
			Toon.add(root, Toon.box(Vector3(W * 0.9, 0.3, 0.3)), dark, Transform3D(Basis(), Vector3(0, 0.55, -L * 0.5)))
			Toon.add(root, Toon.box(Vector3(W * 0.9, 0.3, 0.3)), dark, Transform3D(Basis(), Vector3(0, 0.55, L * 0.5)))
		"garbage":
			L = 8.0
			W = 2.5
			var green := Toon.mat(Color("3f7a46"), 2.5, 0.2)
			var white := Toon.mat(Color("e8e6de"), 2.5, 0.2)
			Toon.add(root, Toon.soft_box(Vector3(W, 2.1, 2.2), 6.0), white, Transform3D(Basis(), Vector3(0, 1.55, -L * 0.5 + 1.1)))
			Toon.add(root, Toon.box(Vector3(W * 0.9, 0.8, 0.06)), glass, Transform3D(Basis(), Vector3(0, 1.95, -L * 0.5 - 0.01)))
			Toon.add(root, Toon.soft_box(Vector3(W, 2.6, L - 2.4), 6.0), green, Transform3D(Basis(), Vector3(0, 1.85, 1.2)))
			Toon.add(root, Toon.box(Vector3(W * 1.02, 0.25, L - 2.4)), dark, Transform3D(Basis(), Vector3(0, 0.6, 1.2)))
	# Wheels.
	var axle := L * 0.5 - (1.6 if kind in ["bus", "garbage"] else 0.85)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var w := Toon.add(root, Toon.tube(0.42, 0.42, 0.34, 14), dark, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx * (W * 0.5 - 0.1), 0.42, sz * axle)))
			Toon.add(w, Toon.tube(0.2, 0.2, 0.36, 10), chrome)
	# Lights: their own materials, so each car blinks on its own.
	var head := _glow(Color("fff6d8"), 0.8)
	var tail := _glow(Color("c81e1e"), 0.5)
	var bl := _glow(Color("ff9a1a"), 0.0)
	var br := _glow(Color("ff9a1a"), 0.0)
	var y := 0.85 if kind in ["sedan", "pickup"] else 0.95
	for sx: float in [-1.0, 1.0]:
		Toon.add(root, Toon.box(Vector3(0.42, 0.2, 0.08)), head, Transform3D(Basis(), Vector3(sx * (W * 0.5 - 0.42), y, -L * 0.5 - 0.02)))
		Toon.add(root, Toon.box(Vector3(0.36, 0.2, 0.08)), tail, Transform3D(Basis(), Vector3(sx * (W * 0.5 - 0.42), y, L * 0.5 + 0.02)))
		var bm := bl if sx < 0.0 else br
		for sz: float in [-1.0, 1.0]:
			Toon.add(root, Toon.box(Vector3(0.2, 0.16, 0.1)), bm, Transform3D(Basis(), Vector3(sx * (W * 0.5 - 0.1), y, sz * (L * 0.5 + 0.03))))
		Toon.add(root, Toon.box(Vector3(0.06, 0.12, 0.3)), bm, Transform3D(Basis(), Vector3(sx * (W * 0.5 + 0.02), y + 0.05, -L * 0.5 + 0.8)))
	root.set_meta("lights", [bl, br, tail])
	root.set_meta("len", L)
	root.set_meta("wide", W)
	return root


static func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c.darkened(0.45) if energy <= 0.0 else c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.set_meta("on", c)
	return m


## blink: -1 left, 1 right, 0 off; t: a clock (the blinkers flash on it).
static func lights(car: Node3D, blink: int, t: float, brake: bool) -> void:
	var l: Array = car.get_meta("lights", [])
	if l.is_empty():
		return
	var on := fmod(t, BLINK * 2.0) < BLINK
	for i in 2:
		var m: StandardMaterial3D = l[i]
		var lit := on and blink == (-1 if i == 0 else 1)
		var c: Color = m.get_meta("on")
		m.albedo_color = c if lit else c.darkened(0.45)
		m.emission_energy_multiplier = 2.2 if lit else 0.0
	var tail: StandardMaterial3D = l[2]
	tail.emission_energy_multiplier = 2.0 if brake else 0.5
