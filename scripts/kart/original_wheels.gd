class_name OriginalWheels
extends RefCounted
## Wheels that aren't a nod to anything: thin ones, tiny ones and a few fat
## ones (their names and stats are in KartParts.WHEELS). Drawn like
## KartParts.build_wheel: into `w`, which spins about X; radius r, width wide.

## Cylinders and rings lie along X.
const SIDE := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))


static func _c(color: Color, gloss := 0.3, outline := 3.0, emission := 0.0) -> ShaderMaterial:
	return Toon.mat(color, outline, gloss, emission)


## A disc (cylinder) across the wheel.
static func _disc(w: Node3D, r: float, wide: float, mat: Material, node_name: String, sides := 28) -> MeshInstance3D:
	return Toon.add(w, Toon.tube(r, r, wide, sides), mat, Transform3D(SIDE, Vector3.ZERO), node_name)


## A round-section tyre: outer radius r, `thick` deep, `wide` across.
static func _tyre(w: Node3D, r: float, thick: float, wide: float, mat: Material, node_name := "Tyre", x := 0.0) -> void:
	var t := TorusMesh.new()
	t.outer_radius = r
	t.inner_radius = r - thick
	t.rings = 32
	t.ring_segments = 12
	Toon.add(w, t, mat, Transform3D(SIDE * Basis.from_scale(Vector3(1, wide / thick, 1)), Vector3(x, 0, 0)), node_name)


## `n` bars across the whole wheel, evenly turned.
static func _bars(w: Node3D, n: int, size: Vector3, mat: Material, node_name := "Spoke", turn := 0.0) -> void:
	for i in n:
		Toon.add(w, Toon.box(size), mat, Transform3D(Basis(Vector3.RIGHT, turn + PI * i / n), Vector3.ZERO), node_name)


## Draws wheel `id`. False = not one of these.
static func build(id: String, w: Node3D, r: float, wide: float, m: Dictionary) -> bool:
	match id:
		"wire":
			# Tall and thin: a slim tyre, a chrome rim and a fan of wire spokes.
			_tyre(w, r, 0.055, wide, m.tyre)
			_tyre(w, r - 0.045, 0.025, wide * 0.7, m.chrome, "Rim")
			_bars(w, 8, Vector3(0.014, (r - 0.05) * 2.0, 0.014), _c(Color("e6ebf3"), 1.0, 1.0))
			_disc(w, 0.045, wide + 0.05, m.hub, "Hub", 14)
		"razors":
			# Thin solid racing discs, swept slots cut in the face.
			_disc(w, r, wide * 0.7, m.tyre, "Tyre", 36)
			_disc(w, r * 0.86, wide, m.paint, "Disc", 36)
			for i in 6:
				var a := TAU * i / 6.0
				Toon.add(w, Toon.box(Vector3(wide + 0.012, r * 0.42, 0.028)), m.dark, Transform3D(Basis(Vector3.RIGHT, a + 0.55), Vector3(0, cos(a), sin(a)) * r * 0.52), "Slot")
			_disc(w, r * 0.16, wide + 0.04, m.chrome, "Hub", 14)
		"wagon":
			# Wooden cartwheels: an iron band, a wooden rim, eight fat spokes.
			var wood := _c(Color("b9783e"), 0.0)
			_tyre(w, r, 0.03, wide, _c(Color("4a4d57"), 0.6), "Band")
			_tyre(w, r - 0.02, 0.055, wide * 0.9, wood, "Rim")
			_bars(w, 4, Vector3(wide * 0.45, (r - 0.05) * 2.0, 0.036), _c(Color("d89a58"), 0.0, 2.0))
			_disc(w, r * 0.24, wide + 0.02, wood, "Hub", 16)
			_disc(w, r * 0.1, wide + 0.06, m.metal, "Cap", 12)
		"buttons":
			# Coat buttons: a rolled lip, a dished face, four holes and the thread.
			_disc(w, r * 0.9, wide * 0.8, m.paint, "Button")
			_tyre(w, r, r * 0.3, wide, m.paint, "Lip")
			_disc(w, r * 0.7, wide * 0.84, m.hub, "Dish")
			for i in 4:
				var a := PI * 0.25 + PI * 0.5 * i
				Toon.add(w, Toon.tube(r * 0.13, r * 0.13, wide * 0.9, 12), _c(Color("22222b"), 0.0, 0.0), Transform3D(SIDE, Vector3(0, cos(a), sin(a)) * r * 0.32), "Hole")
			_bars(w, 2, Vector3(wide * 0.95, r * 0.72, r * 0.11), _c(Color("fff4dc"), 0.0, 1.0), "Thread", PI * 0.25)
		"mints":
			# Peppermints: round-edged white sweets with a red swirl.
			_disc(w, r * 0.92, wide * 0.9, _c(Color("fff8f2"), 0.8), "Mint")
			_tyre(w, r, r * 0.5, wide * 0.9, _c(Color("fff8f2"), 0.8), "Edge")
			var red := _c(Color("e8303c"), 0.8, 0.0)
			for i in 6:
				var a := TAU * i / 6.0
				# Each stripe bends as it goes out, so the face looks swirled.
				for k in 3:
					var f := 0.24 + k * 0.23
					var b := a + k * 0.24
					Toon.add(w, Toon.box(Vector3(wide * 0.96, r * 0.32, r * (0.13 + k * 0.08))), red, Transform3D(Basis(Vector3.RIGHT, b + 0.4), Vector3(0, cos(b), sin(b)) * r * f), "Swirl")
		"skate":
			# Little urethane skate wheels: see-the-bearing hubs, paint-bright tyres.
			_tyre(w, r, r * 0.5, wide * 0.5, m.paint, "TyreL", -wide * 0.25)
			_tyre(w, r, r * 0.5, wide * 0.5, m.paint, "TyreR", wide * 0.25)
			_disc(w, r, wide * 0.5, m.paint, "Tread", 24)
			_disc(w, r * 0.62, wide * 0.9, _c(Color("fff6e6"), 0.4), "Core", 20)
			_disc(w, r * 0.36, wide * 0.94, m.chrome, "Bearing", 16)
			_bars(w, 2, Vector3(wide * 0.97, r * 0.3, r * 0.3), m.dark, "Nut", 0.0)
		"knobbly":
			# Dirt tyres: rows of rubber studs, a painted rim.
			_disc(w, r * 0.88, wide, m.tyre, "Tyre", 22)
			for row in 3:
				for i in 11:
					var a := TAU * (i + (0.5 if row == 1 else 0.0)) / 11.0
					Toon.add(w, Toon.box(Vector3(wide * 0.26, r * 0.2, r * 0.24)), m.tyre, Transform3D(Basis(Vector3.RIGHT, a), Vector3((row - 1) * wide * 0.36, cos(a) * r * 0.9, sin(a) * r * 0.9)), "Knob")
			_disc(w, r * 0.52, wide + 0.02, m.paint, "Rim", 20)
			_bars(w, 3, Vector3(wide + 0.035, r * 0.8, 0.045), m.metal)
			_disc(w, r * 0.16, wide + 0.06, m.dark, "Hub", 12)
		"whitewall":
			# Boulevard tyres: a broad white band and a domed chrome cap.
			_disc(w, r, wide * 0.8, m.tyre, "Tyre")
			_tyre(w, r, r * 0.36, wide * 0.98, m.tyre, "Wall")
			_disc(w, r * 0.8, wide + 0.01, _c(Color("fbf6ea"), 0.2, 2.0), "White")
			_disc(w, r * 0.56, wide + 0.02, m.paint, "Rim")
			var cap := Toon.add(w, Toon.ball(r * 0.4, 10, 20), m.chrome, Transform3D.IDENTITY, "Cap")
			cap.scale = Vector3((wide * 0.5 + 0.045) / (r * 0.4), 1.0, 1.0)
			_bars(w, 1, Vector3(wide + 0.1, r * 0.3, 0.03), m.dark, "Badge")
		"turbofan":
			# Racing turbofans: a paint dish of angled blades with a gold centre nut.
			_disc(w, r, wide, m.tyre, "Tyre")
			_disc(w, r * 0.8, wide + 0.012, m.dark, "Well")
			for i in 10:
				var a := TAU * i / 10.0
				Toon.add(w, Toon.box(Vector3(wide + 0.03, r * 0.5, r * 0.17)), m.paint, Transform3D(Basis(Vector3.RIGHT, a + 0.5), Vector3(0, cos(a), sin(a)) * r * 0.5), "Blade")
			_disc(w, r * 0.27, wide + 0.05, _c(Color("ffc93a"), 1.0), "Nut", 6)
		"donuts":
			# Ring donuts, iced and sprinkled.
			_tyre(w, r, r * 0.68, wide, _c(Color("dc9a50"), 0.1), "Dough")
			var icing := _c(Color("ff8fc4"), 0.8, 2.0)
			var bits := [Color("fff27a"), Color("7fe3ff"), Color("ffffff"), Color("9be86a")]
			for s: float in [-1.0, 1.0]:
				_tyre(w, r * 0.93, r * 0.54, wide * 0.8, icing, "Icing", s * wide * 0.14)
				for i in 10:
					var a := TAU * i / 10.0
					var at := Vector3(s * wide * 0.53, cos(a) * r * (0.6 + 0.12 * (i % 3 - 1)), sin(a) * r * (0.6 + 0.12 * (i % 3 - 1)))
					Toon.add(w, Toon.box(Vector3(0.016, 0.05, 0.018)), _c(bits[i % 4], 0.2, 0.0), Transform3D(Basis(Vector3.RIGHT, i * 1.9), at), "Sprinkle")
			_disc(w, r * 0.2, wide * 0.6, m.metal, "Hub", 12)
		_:
			return false
	return true
