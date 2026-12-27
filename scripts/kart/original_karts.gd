class_name OriginalKarts
extends RefCounted
## Kart bodies that aren't a nod to anything (names and stats in
## KartParts.BODIES). Same space and rules as KartParts.build_body: the seat
## at (0, 0.58, 0.3) and the steering wheel at (0, 0.8, -0.14) are added
## later, so leave the driver room. The wheels' inner faces are at x = +-0.43.

const FRONT_Z := -0.62
const REAR_Z := 0.58
const AXLE_Y := 0.29


static func _c(color: Color, gloss := 0.3, emission := 0.0) -> ShaderMaterial:
	return Toon.mat(color, 3.0, gloss, emission)


static func _xf(at: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), at)


## A soft block.
static func _sb(c: Node3D, size: Vector3, power: float, mat: Material, at: Vector3, rot := Vector3.ZERO, node_name := "Block") -> MeshInstance3D:
	return Toon.add(c, Toon.soft_box(size, power), mat, _xf(at, rot), node_name)


## A plain box.
static func _bx(c: Node3D, size: Vector3, mat: Material, at: Vector3, rot := Vector3.ZERO, node_name := "Box") -> MeshInstance3D:
	return Toon.add(c, Toon.box(size), mat, _xf(at, rot), node_name)


## A stretched ball.
static func _egg(c: Node3D, half: Vector3, mat: Material, at: Vector3, node_name := "Egg") -> MeshInstance3D:
	var b := Toon.add(c, Toon.ball(1.0, 16, 28), mat, _xf(at), node_name)
	b.scale = half
	return b


## A disc facing along Z (lamps, badges, dials).
static func _dial(c: Node3D, r: float, deep: float, mat: Material, at: Vector3, tilt := 0.0, node_name := "Dial") -> void:
	Toon.add(c, Toon.tube(r, r, deep, 18), mat, _xf(at, Vector3(PI * 0.5 + tilt, 0, 0)), node_name)


## A lamp: chrome rim and a bright lens, facing forward.
static func _lamp(c: Node3D, m: Dictionary, r: float, at: Vector3) -> void:
	_egg(c, Vector3(r, r, r * 1.3), m.chrome, at + Vector3(0, 0, r * 0.5), "LampShell")
	_dial(c, r * 0.84, 0.03, _c(Color("fff4c0"), 0.4, 0.9), at + Vector3(0, 0, -r * 0.62), 0.0, "Lamp")


static func _tail_lamp(c: Node3D, r: float, at: Vector3) -> void:
	_dial(c, r, 0.04, _c(Color("ff3b30"), 0.5, 0.8), at, 0.0, "TailLamp")


## A mudguard arched over the wheel on side `s` at axle z.
static func _arch(c: Node3D, s: float, z: float, mat: Material, from_deg := -80.0, to_deg := 80.0, r := 0.38, wide := 0.3, x := 0.57) -> void:
	var pts := 12
	var path := PackedVector3Array()
	for i in pts + 1:
		var a := deg_to_rad(lerpf(from_deg, to_deg, i / float(pts)))
		path.append(Vector3(0, cos(a) * r, sin(a) * r))
	var radii: Array = []
	for i in path.size():
		radii.append(0.0 if i == 0 or i == path.size() - 1 else 0.045)
	var mi := Toon.add(c, Toon.sweep(path, radii, 10), mat, _xf(Vector3(s * x, AXLE_Y, z)), "Mudguard")
	mi.scale = Vector3(wide / 0.09, 1, 1)


## The two brackets that carry a bumper: from it (z) back to the body.
static func _irons(c: Node3D, m: Dictionary, y: float, z: float, to_z: float) -> void:
	for s: float in [-1.0, 1.0]:
		_bx(c, Vector3(0.05, 0.05, absf(to_z - z)), m.metal, Vector3(s * 0.2, y, (z + to_z) * 0.5), Vector3.ZERO, "Bracket")


static func _screen(c: Node3D, size: Vector2, at: Vector3, tilt: float, tint := Color(0.75, 0.93, 1.0, 0.35)) -> void:
	var g := _sb(c, Vector3(size.x, size.y, 0.03), 6.0, KartParts._glass(tint), at, Vector3(tilt, 0, 0), "Windscreen")
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Draws body `id`. False = not one of these.
static func build(id: String, c: Node3D, m: Dictionary) -> bool:
	var p: Material = m.paint
	var d: Material = m.dark
	match id:
		"roadster":
			# An open two-seater from way back: long bonnet, swooping mudguards,
			# a tall chrome grille, a boat tail.
			var cream := _c(Color("fff3da"), 0.4)
			_sb(c, Vector3(0.84, 0.32, 1.9), 3.6, p, Vector3(0, 0.38, 0.1), Vector3.ZERO, "Tub")
			_sb(c, Vector3(0.56, 0.32, 1.0), 4.0, p, Vector3(0, 0.48, -0.62), Vector3(0.03, 0, 0), "Bonnet")
			_egg(c, Vector3(0.36, 0.2, 0.42), p, Vector3(0, 0.48, 0.82), "BoatTail")
			_bx(c, Vector3(0.03, 0.02, 0.86), m.chrome, Vector3(0, 0.645, -0.6), Vector3(0.03, 0, 0), "BonnetTrim")
			_sb(c, Vector3(0.4, 0.4, 0.12), 3.0, m.chrome, Vector3(0, 0.46, -1.1), Vector3.ZERO, "Grille")
			_sb(c, Vector3(0.32, 0.32, 0.08), 3.0, d, Vector3(0, 0.46, -1.14), Vector3.ZERO, "GrilleWell")
			for i in 5:
				_bx(c, Vector3(0.016, 0.28, 0.02), m.chrome, Vector3((i - 2) * 0.052, 0.46, -1.19), Vector3.ZERO, "GrilleBar")
			for s: float in [-1.0, 1.0]:
				_arch(c, s, FRONT_Z, cream, -72.0, 96.0)
				_arch(c, s, REAR_Z, cream, -96.0, 84.0)
				_sb(c, Vector3(0.2, 0.05, 0.66), 5.0, d, Vector3(s * 0.55, 0.26, -0.02), Vector3.ZERO, "RunningBoard")
				_lamp(c, m, 0.1, Vector3(s * 0.31, 0.6, -0.98))
				for i in 4:   # bonnet louvres
					_bx(c, Vector3(0.02, 0.12, 0.03), d, Vector3(s * 0.282, 0.52, -0.82 + i * 0.09), Vector3(0.25, 0, 0), "Louvre")
				_tail_lamp(c, 0.045, Vector3(s * 0.3, 0.4, 1.07))
			_screen(c, Vector2(0.6, 0.24), Vector3(0, 0.74, -0.42), 0.3)
			Toon.add(c, Toon.tube(0.018, 0.018, 0.62, 8), m.chrome, _xf(Vector3(0, 0.85, -0.385), Vector3(0, 0, PI * 0.5)), "ScreenRim")
			Toon.add(c, Toon.tube(0.035, 0.035, 1.0, 12), m.chrome, _xf(Vector3(0, 0.27, -1.14), Vector3(0, 0, PI * 0.5)), "Bumper")
			_irons(c, m, 0.27, -1.14, -0.7)
		"buggy":
			# A dune buggy: a stubby shell on tall coil springs, a roll hoop
			# with a row of spotlights, the engine hung out behind.
			var yellow := _c(Color("ffd23a"), 0.4)
			_sb(c, Vector3(0.78, 0.26, 1.34), 4.0, p, Vector3(0, 0.38, 0.02), Vector3.ZERO, "Shell")
			_sb(c, Vector3(0.66, 0.24, 0.66), 3.0, p, Vector3(0, 0.47, -0.74), Vector3(-0.16, 0, 0), "Nose")
			_sb(c, Vector3(0.34, 0.03, 0.4), 5.0, d, Vector3(0, 0.6, -0.72), Vector3(-0.22, 0, 0), "NoseVent")
			var hoop := [Vector3(-0.38, 0.4, 0.66), Vector3(-0.36, 1.02, 0.7), Vector3(-0.24, 1.24, 0.72), Vector3(0.24, 1.24, 0.72), Vector3(0.36, 1.02, 0.7), Vector3(0.38, 0.4, 0.66)]
			BikeParts.rod(c, hoop, 0.036, d, "Hoop", true)
			for s: float in [-1.0, 1.0]:
				BikeParts.rod(c, [Vector3(s * 0.33, 1.08, 0.7), Vector3(s * 0.32, 0.46, 1.12)], 0.028, d, "Brace")
				BikeParts.rod(c, [Vector3(s * 0.4, 0.42, 0.6), Vector3(s * 0.42, 0.62, 0.2), Vector3(s * 0.41, 0.6, -0.3), Vector3(s * 0.32, 0.42, -0.62)], 0.028, d, "SideBar", true)
				_lamp(c, m, 0.075, Vector3(s * 0.21, 0.52, -1.04))
				for z: float in [FRONT_Z, REAR_Z]:   # coil springs and wishbones
					var foot := Vector3(s * 0.45, AXLE_Y, z)
					var top := Vector3(s * 0.3, 0.74 if z > 0.0 else 0.62, z)
					BikeParts.rod(c, [Vector3(s * 0.2, 0.3, z), foot], 0.03, m.metal, "Wishbone")
					var coil := []
					for i in 33:
						var f := i / 32.0
						coil.append(foot.lerp(top, f) + Vector3(cos(f * TAU * 5.0), 0, sin(f * TAU * 5.0)) * 0.055)
					BikeParts.rod(c, coil, 0.014, yellow, "Spring")
			for i in 4:
				_dial(c, 0.07, 0.07, d, Vector3(-0.21 + i * 0.14, 1.33, 0.7), 0.0, "Spot")
				_dial(c, 0.056, 0.02, _c(Color("fff4c0"), 0.4, 0.9), Vector3(-0.21 + i * 0.14, 1.33, 0.66), 0.0, "SpotLens")
			_sb(c, Vector3(0.5, 0.28, 0.34), 5.0, m.metal, Vector3(0, 0.5, 0.86), Vector3.ZERO, "Engine")
			_egg(c, Vector3(0.12, 0.09, 0.12), yellow, Vector3(0, 0.7, 0.88), "AirFilter")
			BikeParts.rod(c, [Vector3(-0.3, 0.26, -0.98), Vector3(-0.26, 0.36, -1.18), Vector3(0.26, 0.36, -1.18), Vector3(0.3, 0.26, -0.98)], 0.03, m.metal, "BullBar", true)
			_irons(c, m, 0.33, -1.15, -0.8)
		"wedge":
			# A poster-on-the-wall supercar: one straight line from the ground
			# to the engine deck, pop-up lamps, slats and a big wing.
			Toon.add(c, Toon.loft([[0.17, 0.0, 0.0, 0.0], [0.18, 0.44, 1.08, 0.02], [0.3, 0.47, 1.12, 0.02], [0.5, 0.42, 0.74, 0.36], [0.52, 0.0, 0.0, 0.36]], 9.0, 40), p, Transform3D.IDENTITY, "Wedge")
			_bx(c, Vector3(0.96, 0.05, 2.1), d, Vector3(0, 0.27, 0.04), Vector3.ZERO, "Waistline")
			_sb(c, Vector3(0.74, 0.22, 0.52), 8.0, p, Vector3(0, 0.6, 0.86), Vector3(0.12, 0, 0), "Deck")
			for i in 4:
				_bx(c, Vector3(0.58, 0.03, 0.07), d, Vector3(0, 0.725 - i * 0.014, 0.7 + i * 0.11), Vector3(-0.3, 0, 0), "Slat")
			for s: float in [-1.0, 1.0]:
				_sb(c, Vector3(0.12, 0.2, 0.44), 6.0, d, Vector3(s * 0.43, 0.46, 0.1), Vector3(0, -s * 0.18, 0), "Intake")
				_sb(c, Vector3(0.2, 0.11, 0.14), 6.0, p, Vector3(s * 0.27, 0.48, -0.62), Vector3.ZERO, "PopUp")
				_bx(c, Vector3(0.15, 0.07, 0.02), _c(Color("fff4c0"), 0.4, 0.9), Vector3(s * 0.27, 0.485, -0.695), Vector3.ZERO, "Lamp")
				_bx(c, Vector3(0.24, 0.07, 0.03), _c(Color("ff3b30"), 0.5, 0.8), Vector3(s * 0.25, 0.4, 1.12), Vector3.ZERO, "TailLamp")
				_sb(c, Vector3(0.05, 0.34, 0.16), 6.0, d, Vector3(s * 0.34, 0.8, 1.06), Vector3(0.25, 0, 0), "WingPost")
				_sb(c, Vector3(0.04, 0.16, 0.34), 6.0, p, Vector3(s * 0.56, 0.99, 1.12), Vector3.ZERO, "WingEnd")
			_sb(c, Vector3(1.12, 0.05, 0.28), 5.0, p, Vector3(0, 0.98, 1.12), Vector3(0.12, 0, 0), "Wing")
			_bx(c, Vector3(0.1, 0.012, 0.76), _c(Color("ffffff"), 0.3), Vector3(0, 0.427, -0.6), Vector3(0.28, 0, 0), "Stripe")
			_sb(c, Vector3(0.94, 0.05, 0.2), 6.0, d, Vector3(0, 0.17, -1.1), Vector3.ZERO, "Splitter")
		"open_wheeler":
			# A single-seater: needle nose, wings front and back, everything
			# else as narrow as it goes.
			var white := _c(Color("f7f8fb"), 0.5)
			_sb(c, Vector3(0.62, 0.3, 1.5), 4.0, p, Vector3(0, 0.36, 0.2), Vector3.ZERO, "Tub")
			Toon.add(c, Toon.tube(0.05, 0.25, 1.0, 24), p, _xf(Vector3(0, 0.38, -0.88), Vector3(-PI * 0.5 - 0.06, 0, 0)), "Nose")
			_egg(c, Vector3(0.07, 0.06, 0.09), white, Vector3(0, 0.31, -1.38), "NoseTip")
			_sb(c, Vector3(1.24, 0.04, 0.24), 5.0, white, Vector3(0, 0.2, -1.22), Vector3(-0.1, 0, 0), "FrontWing")
			_sb(c, Vector3(1.2, 0.03, 0.12), 5.0, p, Vector3(0, 0.27, -1.08), Vector3(-0.4, 0, 0), "FrontFlap")
			for s: float in [-1.0, 1.0]:
				_sb(c, Vector3(0.035, 0.18, 0.36), 6.0, p, Vector3(s * 0.62, 0.23, -1.16), Vector3.ZERO, "EndPlate")
				_sb(c, Vector3(0.22, 0.28, 0.6), 4.0, p, Vector3(s * 0.39, 0.36, 0.0), Vector3(0, -s * 0.06, 0), "SidePod")
				_sb(c, Vector3(0.16, 0.18, 0.05), 5.0, d, Vector3(s * 0.4, 0.38, -0.29), Vector3.ZERO, "PodMouth")
				for z: float in [FRONT_Z, REAR_Z]:
					for dz: float in [-0.12, 0.12]:
						BikeParts.rod(c, [Vector3(s * 0.16, 0.38, z + dz), Vector3(s * 0.46, AXLE_Y, z)], 0.02, d, "Arm")
				_sb(c, Vector3(0.04, 0.5, 0.34), 6.0, p, Vector3(s * 0.48, 0.88, 1.08), Vector3.ZERO, "RearPlate")
				BikeParts.rod(c, [Vector3(s * 0.13, 0.44, 0.9), Vector3(s * 0.13, 0.98, 1.08)], 0.022, d, "WingStay")
			_sb(c, Vector3(0.96, 0.05, 0.24), 5.0, white, Vector3(0, 1.0, 1.08), Vector3(0.15, 0, 0), "RearWing")
			_sb(c, Vector3(0.96, 0.04, 0.12), 5.0, p, Vector3(0, 1.1, 1.18), Vector3(0.45, 0, 0), "RearFlap")
			_sb(c, Vector3(0.24, 0.36, 0.46), 3.4, p, Vector3(0, 0.72, 0.8), Vector3(-0.2, 0, 0), "Airbox")
			_dial(c, 0.13, 0.01, white, Vector3(0, 0.6, -0.72), -PI * 0.5 + 0.14, "Roundel")
		"pickup":
			# A little old pickup: round bonnet, fat mudguards, a slatted
			# wooden bed with a toolbox and a coil of rope in it.
			var cream := _c(Color("fff0cf"), 0.4)
			var wood := _c(Color("b97b45"), 0.0)
			_sb(c, Vector3(0.84, 0.3, 1.94), 6.0, p, Vector3(0, 0.38, 0.12), Vector3.ZERO, "Frame")
			_sb(c, Vector3(0.66, 0.4, 0.74), 3.0, p, Vector3(0, 0.53, -0.7), Vector3.ZERO, "Bonnet")
			_sb(c, Vector3(0.5, 0.26, 0.1), 4.0, m.chrome, Vector3(0, 0.46, -1.04), Vector3.ZERO, "Grille")
			for i in 3:
				_bx(c, Vector3(0.42, 0.03, 0.03), d, Vector3(0, 0.39 + i * 0.07, -1.095), Vector3.ZERO, "Slot")
			_bx(c, Vector3(0.86, 0.06, 1.0), cream, Vector3(0, 0.46, 0.02), Vector3.ZERO, "TwoTone")
			for s: float in [-1.0, 1.0]:
				_arch(c, s, FRONT_Z, p, -88.0, 88.0, 0.39, 0.34)
				_arch(c, s, REAR_Z, p, -88.0, 88.0, 0.39, 0.34)
				_lamp(c, m, 0.1, Vector3(s * 0.36, 0.56, -0.97))
				_tail_lamp(c, 0.05, Vector3(s * 0.38, 0.4, 1.12))
				for i in 2:
					_bx(c, Vector3(0.04, 0.1, 0.56), wood, Vector3(s * 0.42, 0.78 + i * 0.14, 0.92), Vector3.ZERO, "BedRail")
				for z: float in [0.68, 1.16]:
					_bx(c, Vector3(0.055, 0.46, 0.055), d, Vector3(s * 0.42, 0.74, z), Vector3.ZERO, "BedPost")
			_bx(c, Vector3(0.84, 0.05, 0.6), wood, Vector3(0, 0.56, 0.92), Vector3.ZERO, "BedFloor")
			_bx(c, Vector3(0.84, 0.1, 0.04), wood, Vector3(0, 0.92, 0.68), Vector3.ZERO, "HeadRail")
			_sb(c, Vector3(0.36, 0.2, 0.24), 8.0, _c(Color("e8413a"), 0.5), Vector3(-0.16, 0.68, 0.84), Vector3(0, 0.12, 0), "Toolbox")
			BikeParts.rod(c, [Vector3(-0.26, 0.78, 0.83), Vector3(-0.24, 0.85, 0.83), Vector3(-0.08, 0.85, 0.85), Vector3(-0.06, 0.78, 0.85)], 0.016, m.chrome, "ToolboxHandle")
			for i in 3:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.07
				ring.outer_radius = 0.13
				Toon.add(c, ring, _c(Color("e6c98d"), 0.0), _xf(Vector3(0.2, 0.62 + i * 0.05, 0.86)), "Rope")
			Toon.add(c, Toon.tube(0.045, 0.045, 1.02, 12), m.chrome, _xf(Vector3(0, 0.27, -1.1), Vector3(0, 0, PI * 0.5)), "FrontBumper")
			_irons(c, m, 0.27, -1.1, -0.7)
			Toon.add(c, Toon.tube(0.045, 0.045, 1.0, 12), m.chrome, _xf(Vector3(0, 0.27, 1.16), Vector3(0, 0, PI * 0.5)), "RearBumper")
			_irons(c, m, 0.27, 1.16, 0.9)
		"bubble_car":
			# A tiny round runabout: an egg in two colours with big eyes, a
			# wraparound screen and a suitcase strapped on the back.
			var cream := _c(Color("fff3da"), 0.6)
			_egg(c, Vector3(0.52, 0.3, 1.0), cream, Vector3(0, 0.36, 0.04), "Lower")
			_egg(c, Vector3(0.5, 0.31, 0.97), p, Vector3(0, 0.42, 0.04), "Upper")
			var trim := PackedVector3Array()
			for i in 33:
				var a := TAU * i / 32.0
				trim.append(Vector3(cos(a) * 0.515, 0.385, 0.04 + sin(a) * 0.99))
			var tr: Array = []
			tr.resize(33)
			tr.fill(0.016)
			Toon.add(c, Toon.sweep(trim, tr, 8), m.chrome, Transform3D.IDENTITY, "Trim")
			for s: float in [-1.0, 1.0]:
				_lamp(c, m, 0.12, Vector3(s * 0.25, 0.56, -0.74))
				_dial(c, 0.035, 0.03, _c(Color("ffa63a"), 0.5, 0.6), Vector3(s * 0.2, 0.36, -0.9), 0.0, "Indicator")
				_tail_lamp(c, 0.055, Vector3(s * 0.26, 0.46, 0.92))
				_arch(c, s, FRONT_Z, p, -70.0, 70.0, 0.36, 0.26)
				_arch(c, s, REAR_Z, p, -70.0, 70.0, 0.37, 0.28)
			_dial(c, 0.075, 0.03, m.chrome, Vector3(0, 0.44, -0.94), 0.2, "Badge")
			_screen(c, Vector2(0.62, 0.3), Vector3(0, 0.78, -0.42), 0.4)
			for y: float in [0.24]:
				BikeParts.rod(c, [Vector3(-0.42, y, -0.84), Vector3(-0.2, y, -1.04), Vector3(0.2, y, -1.04), Vector3(0.42, y, -0.84)], 0.03, m.chrome, "Bumper", true)
				_irons(c, m, y, -1.02, -0.7)
			var tan := _c(Color("b9703a"), 0.2)
			_bx(c, Vector3(0.5, 0.025, 0.32), m.chrome, Vector3(0, 0.74, 0.76), Vector3.ZERO, "Rack")
			_sb(c, Vector3(0.48, 0.18, 0.28), 8.0, tan, Vector3(0, 0.85, 0.76), Vector3.ZERO, "Suitcase")
			for s: float in [-1.0, 1.0]:
				_bx(c, Vector3(0.045, 0.19, 0.29), _c(Color("6b3f22"), 0.1), Vector3(s * 0.14, 0.85, 0.76), Vector3.ZERO, "Strap")
				BikeParts.rod(c, [Vector3(s * 0.2, 0.74, 0.76), Vector3(s * 0.2, 0.6, 0.72)], 0.014, m.chrome, "RackLeg")
		"bare_bones":
			# Just enough kart: painted tubes, a floor plate, a pull-start motor.
			for s: float in [-1.0, 1.0]:
				BikeParts.rod(c, [Vector3(s * 0.2, 0.26, -1.06), Vector3(s * 0.32, 0.26, -0.8), Vector3(s * 0.34, 0.26, 0.2), Vector3(s * 0.34, 0.3, 0.98)], 0.042, p, "Rail", true)
				BikeParts.rod(c, [Vector3(s * 0.34, 0.26, -0.3), Vector3(s * 0.56, 0.27, -0.22), Vector3(s * 0.56, 0.27, 0.14), Vector3(s * 0.34, 0.26, 0.24)], 0.034, p, "SideHoop", true)
				BikeParts.rod(c, [Vector3(s * 0.33, 0.27, 0.6), Vector3(s * 0.25, 0.62, 0.62)], 0.028, p, "SeatStay")
				# Pedals.
				BikeParts.rod(c, [Vector3(s * 0.15, 0.27, -0.72), Vector3(s * 0.15, 0.48, -0.82)], 0.018, m.metal, "PedalArm")
				_sb(c, Vector3(0.1, 0.13, 0.03), 6.0, _c(Color("e8413a") if s < 0 else Color("4fbf4a"), 0.3), Vector3(s * 0.15, 0.5, -0.83), Vector3(0.4, 0, 0), "Pedal")
			for z: float in [FRONT_Z, REAR_Z]:
				Toon.add(c, Toon.tube(0.032, 0.032, 0.94, 10), m.chrome, _xf(Vector3(0, AXLE_Y, z), Vector3(0, 0, PI * 0.5)), "Axle")
			BikeParts.rod(c, [Vector3(-0.2, 0.26, -1.06), Vector3(-0.32, 0.4, -1.16), Vector3(0.32, 0.4, -1.16), Vector3(0.2, 0.26, -1.06)], 0.038, d, "Bumper", true)
			_bx(c, Vector3(0.6, 0.025, 1.3), m.metal, Vector3(0, 0.24, -0.24), Vector3.ZERO, "Floor")
			for i in 4:
				_bx(c, Vector3(0.5, 0.012, 0.03), d, Vector3(0, 0.257, -0.72 + i * 0.12), Vector3.ZERO, "Grip")
			_sb(c, Vector3(0.36, 0.1, 0.42), 5.0, d, Vector3(0, 0.42, 0.26), Vector3.ZERO, "SeatBox")
			# The motor, with its fins, tank and pull cord.
			_sb(c, Vector3(0.46, 0.24, 0.34), 6.0, m.metal, Vector3(0, 0.42, 0.84), Vector3.ZERO, "Motor")
			for i in 4:
				_bx(c, Vector3(0.3, 0.022, 0.32), m.chrome, Vector3(-0.08, 0.56 + i * 0.045, 0.82), Vector3.ZERO, "Fin")
			_sb(c, Vector3(0.18, 0.2, 0.28), 4.0, _c(Color("e8413a"), 0.5), Vector3(0.24, 0.62, 0.82), Vector3.ZERO, "FuelTank")
			Toon.add(c, Toon.tube(0.04, 0.04, 0.03, 12), d, _xf(Vector3(0.24, 0.73, 0.82)), "Cap")
			Toon.add(c, Toon.tube(0.12, 0.12, 0.05, 18), d, _xf(Vector3(-0.26, 0.46, 0.84), Vector3(0, 0, PI * 0.5)), "PullStart")
			_bx(c, Vector3(0.03, 0.03, 0.1), _c(Color("fff4dc"), 0.1), Vector3(-0.3, 0.54, 0.84), Vector3.ZERO, "CordGrip")
		"soapbox":
			# Built in the shed: planks and nails, a pointed nose, a rope to
			# steer with, a number painted by hand.
			var wood := _c(Color("cf9355"), 0.0)
			var dark_wood := _c(Color("8c5a30"), 0.0)
			_bx(c, Vector3(0.74, 0.06, 1.8), dark_wood, Vector3(0, 0.25, 0.06), Vector3.ZERO, "Floor")
			for s: float in [-1.0, 1.0]:
				for i in 2:
					_bx(c, Vector3(0.05, 0.145, 1.36), wood if i == 0 else p, Vector3(s * 0.385, 0.35 + i * 0.15, 0.3), Vector3(0, 0, (i - 0.5) * 0.03), "SidePlank")
					# The nose planks run in to meet at the front.
					_bx(c, Vector3(0.05, 0.145, 0.96), wood if i == 0 else p, Vector3(s * 0.21, 0.35 + i * 0.15, -0.79), Vector3(0, s * 0.385, 0), "NosePlank")
				for z: float in [-0.3, 0.2, 0.9]:
					_bx(c, Vector3(0.04, 0.34, 0.07), dark_wood, Vector3(s * 0.42, 0.42, z), Vector3.ZERO, "Batten")
					for y: float in [0.35, 0.5]:
						_egg(c, Vector3(0.014, 0.014, 0.014), m.metal, Vector3(s * 0.443, y, z), "Nail")
				_dial(c, 0.1, 0.012, _c(Color("fffaf0"), 0.0), Vector3(s * 0.418, 0.43, -0.05), 0.0, "Roundel")
				(c.get_child(-1) as Node3D).transform = _xf(Vector3(s * 0.414, 0.43, -0.05), Vector3(0, 0, PI * 0.5))
				var num := Label3D.new()
				num.text = "8"
				num.font_size = 64
				num.pixel_size = 0.0026
				num.modulate = Color("22222b")
				num.outline_size = 0
				num.transform = _xf(Vector3(s * 0.424, 0.43, -0.05), Vector3(0, s * PI * 0.5, 0))
				c.add_child(num)
				BikeParts.rod(c, [Vector3(s * 0.1, 0.74, -0.3), Vector3(s * 0.2, 0.62, -0.6), Vector3(s * 0.44, 0.35, -0.64)], 0.018, _c(Color("f3e2b8"), 0.0), "Rope")
			_bx(c, Vector3(0.05, 0.36, 0.05), dark_wood, Vector3(0, 0.42, -1.24), Vector3.ZERO, "NosePost")
			Toon.add(c, Toon.loft([[0.565, 0.0, 0.0, 0.0], [0.57, 0.34, 0.1, 0.36], [0.59, 0.34, 0.1, 0.36], [0.595, 0.0, 0.0, 0.0]], 6.0), wood, _xf(Vector3(0, 0, -0.8)), "Dash")
			for z: float in [FRONT_Z, REAR_Z]:
				_bx(c, Vector3(0.94, 0.08, 0.13), dark_wood, Vector3(0, AXLE_Y, z), Vector3.ZERO, "AxleBeam")
			_bx(c, Vector3(0.8, 0.3, 0.05), wood, Vector3(0, 0.42, 0.98), Vector3.ZERO, "Back")
			_bx(c, Vector3(0.2, 0.14, 0.02), _c(Color("ffd23a"), 0.0), Vector3(0.18, 0.44, 1.01), Vector3(0, 0, 0.2), "Patch")
			# A tin-can headlamp and a hand brake.
			Toon.add(c, Toon.tube(0.08, 0.08, 0.16, 16), m.chrome, _xf(Vector3(0, 0.63, -1.12), Vector3(PI * 0.5, 0, 0)), "TinCan")
			_dial(c, 0.066, 0.02, _c(Color("fff4c0"), 0.3, 0.9), Vector3(0, 0.63, -1.205), 0.0, "Lamp")
			BikeParts.rod(c, [Vector3(0.47, 0.36, 0.1), Vector3(0.5, 0.76, 0.2)], 0.022, dark_wood, "Brake")
			_egg(c, Vector3(0.04, 0.04, 0.04), _c(Color("e8413a"), 0.4), Vector3(0.5, 0.78, 0.2), "BrakeKnob")
		"bathtub":
			# A clawfoot bath, full: taps at the front, foam to the brim, a
			# rubber duck on lookout.
			var enamel := _c(Color("fbfcff"), 0.9)
			var brass := Toon.mat(Color("f0b93a"), 3.0, 1.0, 0.1)
			Toon.add(c, Toon.loft([[0.2, 0.0, 0.0, 0.0], [0.21, 0.28, 0.66, 0.02], [0.3, 0.39, 0.82, 0.02], [0.46, 0.44, 0.94, 0.02], [0.6, 0.46, 1.0, 0.02], [0.61, 0.0, 0.0, 0.02]], 2.5, 40), p, Transform3D.IDENTITY, "Tub")
			var rim := PackedVector3Array()
			var rr: Array = []
			for i in 41:
				var a := TAU * i / 40.0
				var e := 2.0 / 2.5
				rim.append(Vector3(signf(cos(a)) * pow(absf(cos(a)), e) * 0.48, 0.61, 0.02 + signf(sin(a)) * pow(absf(sin(a)), e) * 1.02))
				rr.append(0.05)
			Toon.add(c, Toon.sweep(rim, rr, 10), enamel, Transform3D.IDENTITY, "Rim")
			var foam := _c(Color("eefaff"), 0.4)
			for i in 26:   # foam round the edge, heaped front and back
				var a := TAU * i / 26.0
				var r := 0.09 + 0.03 * ((i * 7) % 4) / 3.0
				if absf(sin(a)) > 0.5:
					r += 0.035
				_egg(c, Vector3(r, r * 0.8, r), foam, Vector3(cos(a) * 0.35, 0.63, 0.02 + sin(a) * 0.84), "Foam")
			for q: Array in [[-0.12, 0.7, 0.8, 0.13], [0.12, 0.72, 0.82, 0.12], [0.0, 0.78, 0.8, 0.11], [-0.14, 0.66, -0.7, 0.12], [0.13, 0.66, -0.68, 0.13]]:
				_egg(c, Vector3.ONE * q[3], foam, Vector3(q[0], q[1], q[2]), "Foam")
			for q: Array in [[0.3, 0.86, 0.72, 0.05], [-0.3, 0.8, 0.86, 0.04], [0.24, 0.8, -0.5, 0.035]]:
				Toon.add(c, Toon.ball(q[3], 10, 16), KartParts._glass(Color(0.75, 0.93, 1.0, 0.5)), _xf(Vector3(q[0], q[1], q[2])), "Bubble")
			# Taps and spout on the front rim.
			BikeParts.rod(c, [Vector3(0, 0.6, -1.0), Vector3(0, 0.9, -1.0), Vector3(0, 0.94, -0.92), Vector3(0, 0.86, -0.8)], 0.036, brass, "Spout", true)
			for s: float in [-1.0, 1.0]:
				Toon.add(c, Toon.tube(0.025, 0.03, 0.16, 10), brass, _xf(Vector3(s * 0.17, 0.7, -0.96)), "Tap")
				for r: float in [0.0, PI * 0.5]:
					_sb(c, Vector3(0.13, 0.03, 0.035), 4.0, brass, Vector3(s * 0.17, 0.79, -0.96), Vector3(0, r, 0), "TapHandle")
				_egg(c, Vector3(0.022, 0.018, 0.022), _c(Color("e8413a") if s < 0 else Color("3d8bf0"), 0.5), Vector3(s * 0.17, 0.81, -0.96), "TapDot")
				for z: float in [-0.34, 0.24]:   # clawed feet, between the wheels
					BikeParts.rod(c, [Vector3(s * 0.33, 0.32, z), Vector3(s * 0.43, 0.24, z), Vector3(s * 0.42, 0.17, z)], 0.04, brass, "Leg", true)
					_egg(c, Vector3(0.055, 0.045, 0.06), brass, Vector3(s * 0.43, 0.16, z), "Claw")
			# The duck.
			var duck := Node3D.new()
			duck.position = Vector3(-0.29, 0.73, -0.72)
			duck.rotation.y = 0.25
			c.add_child(duck)
			var yellow := _c(Color("ffd62e"), 0.5)
			_egg(duck, Vector3(0.085, 0.065, 0.11), yellow, Vector3.ZERO, "Duck")
			_egg(duck, Vector3(0.06, 0.06, 0.06), yellow, Vector3(0, 0.1, -0.06), "DuckHead")
			_egg(duck, Vector3(0.035, 0.014, 0.035), _c(Color("ff8a2a"), 0.3), Vector3(0, 0.09, -0.12), "Beak")
			_egg(duck, Vector3(0.03, 0.03, 0.04), yellow, Vector3(0, 0.045, 0.1), "DuckTail")
			for s: float in [-1.0, 1.0]:
				_egg(duck, Vector3(0.011, 0.013, 0.011), _c(Color("1c1c22"), 0.6), Vector3(s * 0.035, 0.12, -0.105), "DuckEye")
		"toaster":
			# A chrome kitchen toaster, two slices up behind the driver.
			var steel := _c(Color("dfe6ef"), 1.0)
			var black := _c(Color("24252d"), 0.4)
			_sb(c, Vector3(0.86, 0.1, 1.9), 8.0, black, Vector3(0, 0.23, 0.06), Vector3.ZERO, "Base")
			_sb(c, Vector3(0.84, 0.34, 1.84), 5.0, steel, Vector3(0, 0.41, 0.06), Vector3.ZERO, "Shell")
			_sb(c, Vector3(0.87, 0.1, 1.88), 6.0, p, Vector3(0, 0.38, 0.06), Vector3.ZERO, "Band")
			_sb(c, Vector3(0.84, 0.52, 0.58), 5.0, steel, Vector3(0, 0.7, 0.86), Vector3.ZERO, "Slots")
			_sb(c, Vector3(0.62, 0.22, 0.34), 3.4, p, Vector3(0, 0.53, -0.66), Vector3.ZERO, "Cowl")
			var crust := _c(Color("b06a2c"), 0.0)
			var crumb := _c(Color("f0c987"), 0.0)
			for i in 2:
				var z := 0.76 + i * 0.2
				_bx(c, Vector3(0.62, 0.012, 0.11), black, Vector3(0, 0.957, z), Vector3.ZERO, "Slot")
				var t := Node3D.new()
				t.position = Vector3(0, 1.0 + i * 0.06, z)
				t.rotation.z = 0.05 - i * 0.1
				c.add_child(t)
				# A slice: a square with a puffed top, crust round the edge.
				_sb(t, Vector3(0.46, 0.4, 0.07), 8.0, crust, Vector3.ZERO, Vector3.ZERO, "Crust")
				_sb(t, Vector3(0.52, 0.18, 0.07), 3.0, crust, Vector3(0, 0.16, 0), Vector3.ZERO, "CrustTop")
				_sb(t, Vector3(0.38, 0.34, 0.08), 8.0, crumb, Vector3(0, 0.0, 0), Vector3.ZERO, "Crumb")
				_sb(t, Vector3(0.43, 0.12, 0.08), 3.0, crumb, Vector3(0, 0.155, 0), Vector3.ZERO, "CrumbTop")
			# The lever in its slot, the browning dial, the flex and its plug.
			_bx(c, Vector3(0.02, 0.32, 0.05), black, Vector3(0.42, 0.72, 0.86), Vector3.ZERO, "LeverSlot")
			_sb(c, Vector3(0.12, 0.06, 0.14), 4.0, black, Vector3(0.48, 0.64, 0.86), Vector3.ZERO, "Lever")
			_dial(c, 0.13, 0.05, black, Vector3(0, 0.42, -0.88), 0.0, "DialRing")
			_dial(c, 0.1, 0.06, m.chrome, Vector3(0, 0.42, -0.9), 0.0, "Dial")
			_bx(c, Vector3(0.02, 0.08, 0.02), _c(Color("e8413a"), 0.3), Vector3(0.02, 0.45, -0.935), Vector3(0, 0, -0.5), "Pointer")
			for s: float in [-1.0, 1.0]:
				_dial(c, 0.07, 0.05, _c(Color("ff9a3a"), 0.4, 0.9), Vector3(s * 0.28, 0.42, -0.86), 0.0, "Lamp")
			BikeParts.rod(c, [Vector3(-0.3, 0.34, 1.0), Vector3(-0.36, 0.3, 1.16), Vector3(-0.44, 0.42, 1.2), Vector3(-0.4, 0.62, 1.16), Vector3(-0.42, 0.78, 1.14)], 0.02, black, "Flex", true)
			_sb(c, Vector3(0.1, 0.09, 0.07), 5.0, black, Vector3(-0.42, 0.82, 1.14), Vector3.ZERO, "Plug")
			for s: float in [-1.0, 1.0]:
				_bx(c, Vector3(0.014, 0.07, 0.014), m.chrome, Vector3(-0.42 + s * 0.025, 0.89, 1.14), Vector3.ZERO, "Prong")
		_:
			return false
	return true
