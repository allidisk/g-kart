class_name BikeParts
extends RefCounted
## Bike bodies (they sit in the kart builder's Body slot: see KartParts.BODIES,
## "bike": "inside" or "outside"). KartBody gives every bike the same two
## wheels in line, a fork that turns with the bars, the bars and the saddle;
## this draws each bike's own frame and bodywork round them.
##
## Bike space (chassis space, like the karts): forward is -Z, the wheels'
## axles at height AXLE_Y, the front one at FRONT_Z (a bike can set its own,
## "front" in its BODIES entry: choppers rake out) and the rear at REAR_Z.
## The rider sits at SEAT (hips) with hands on the bar grips at BAR +- GRIP_X:
## the same reach as a kart's seat and steering wheel, so every driver fits.
## Their legs stick forward at about seat height, either side of the frame,
## so keep the bodywork between the knees slim (under ~0.22 m wide) and low.

const AXLE_Y := 0.29
const FRONT_Z := -0.82
const REAR_Z := 0.72
const SEAT := Vector3(0, 0.6, 0.3)
const BAR := Vector3(0, 0.84, -0.16)
const GRIP_X := 0.26
## Where the head tube (top of the fork) is: the bars' pivot.
const HEAD := Vector3(0, 0.82, -0.36)


## The front axle's z for a bike body.
static func front_z(id: String) -> float:
	return float(KartParts.BODIES.get(id, {}).get("front", FRONT_Z))


## A round rod through `pts` (closed ends), radius r.
static func rod(c: Node3D, pts: Array, r: float, mat: Material, node_name := "Rod", smooth := false) -> MeshInstance3D:
	var p := PackedVector3Array(pts)
	if smooth:
		p = Toon.smooth_path(p, 6)
	var path := PackedVector3Array()
	var radii := []
	var d0 := (p[1] - p[0]).normalized() * minf(r * 0.5, 0.01)
	var d1 := (p[p.size() - 1] - p[p.size() - 2]).normalized() * minf(r * 0.5, 0.01)
	path.append(p[0] - d0)
	radii.append(0.0)
	for q in p:
		path.append(q)
		radii.append(r)
	path.append(p[p.size() - 1] + d1)
	radii.append(0.0)
	return Toon.add(c, Toon.sweep(path, radii, 10), mat, Transform3D.IDENTITY, node_name)


static func _xf(at: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), at)


static func _c(color: Color, gloss := 0.3, emission := 0.0) -> ShaderMaterial:
	return Toon.mat(color, 3.0, gloss, emission)


## The shared saddle (most bikes; some draw their own seat).
static func saddle(c: Node3D, mat: Material, at := SEAT + Vector3(0, -0.06, 0.04), size := Vector3(0.26, 0.1, 0.42)) -> void:
	Toon.add(c, Toon.soft_box(size, 4.0), mat, _xf(at), "Saddle")


## A headlight facing forward.
static func headlight(c: Node3D, at: Vector3, r := 0.07) -> void:
	Toon.add(c, Toon.tube(r, r * 1.15, 0.06, 16), _c(Color("2b2f3a")), _xf(at + Vector3(0, 0, 0.03), Vector3(PI * 0.5, 0, 0)), "LampRim")
	Toon.add(c, Toon.tube(r * 0.85, r * 0.85, 0.02, 16), _c(Color("fff4c0"), 0.4, 0.9), _xf(at + Vector3(0, 0, -0.01), Vector3(PI * 0.5, 0, 0)), "Lamp")


## A mudguard arc over a wheel at axle z `z` (radius `r` out from the axle).
static func fender(c: Node3D, z: float, r: float, from_deg: float, to_deg: float, mat: Material, wide := 0.16) -> void:
	var n := 9
	for i in n:
		var a := deg_to_rad(lerpf(from_deg, to_deg, (i + 0.5) / n))
		var step := deg_to_rad(absf(to_deg - from_deg) / n) * r * 1.15
		# Angle 0 = straight up, + = toward the back (+Z).
		Toon.add(c, Toon.box(Vector3(wide, 0.03, step)), mat, Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, AXLE_Y + cos(a) * r, z + sin(a) * r)), "Fender")


## Draw bike `id` into chassis `c`. `m`: KartParts.mats().
static func build(id: String, c: Node3D, m: Dictionary) -> void:
	var p: Material = m.paint
	var d: Material = m.dark
	var fz := front_z(id)
	OriginalBikes.build(id, c, m)
	match id:
		"scooter", "pizza_scooter":
			# Step-through: a front shield up to the bars, a low floorboard for
			# the feet, a fat rounded cowl over the back wheel under the seat.
			Toon.add(c, Toon.soft_box(Vector3(0.34, 0.08, 0.7), 4.0), d, _xf(Vector3(0, 0.34, -0.12)), "Floor")
			Toon.add(c, Toon.soft_box(Vector3(0.4, 0.58, 0.1), 4.0), p, _xf(Vector3(0, 0.6, -0.5), Vector3(-0.3, 0, 0)), "Shield")
			Toon.add(c, Toon.loft([[0.3, 0.0, 0.0, 0.0], [0.32, 0.17, 0.36, 0.0], [0.5, 0.22, 0.42, 0.02], [0.58, 0.2, 0.38, 0.04], [0.62, 0.0, 0.0, 0.04]], 2.4), p, _xf(Vector3(0, 0.0, 0.58)), "Cowl")
			fender(c, fz, 0.36, -60.0, 50.0, p, 0.16)
			headlight(c, HEAD + Vector3(0, 0.08, -0.1), 0.08)
			saddle(c, d, SEAT + Vector3(0, -0.03, 0.12), Vector3(0.28, 0.1, 0.5))
			if id == "pizza_scooter":
				# Share Simulator's Cold Pizza: the delivery warmer box on a rack
				# behind the seat, a slice painted on each side.
				Toon.add(c, Toon.box(Vector3(0.34, 0.03, 0.4)), m.metal, _xf(Vector3(0, 0.66, 0.86)), "Rack")
				var red := _c(Color("d8392b"), 0.3)
				Toon.add(c, Toon.soft_box(Vector3(0.48, 0.36, 0.46), 6.0), red, _xf(Vector3(0, 0.86, 0.88)), "Warmer")
				Toon.add(c, Toon.soft_box(Vector3(0.5, 0.06, 0.48), 6.0), _c(Color("f3efe2")), _xf(Vector3(0, 1.05, 0.88)), "Lid")
				var crust := _c(Color("e0a04a"), 0.2)
				var cheese := _c(Color("ffd25a"), 0.2)
				var pep := _c(Color("b3261e"), 0.3)
				for s: float in [-1.0, 1.0]:
					var face := Node3D.new()
					face.transform = Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 0.245, 0.86, 0.88))
					c.add_child(face)
					# A slice: a triangle point-down, a crust along the top, two pepperoni.
					var tri := PrismMesh.new()
					tri.size = Vector3(0.26, 0.24, 0.02)
					Toon.add(face, tri, cheese, Transform3D(Basis(Vector3.BACK, PI), Vector3(0, -0.01, 0)), "Slice")
					Toon.add(face, Toon.box(Vector3(0.28, 0.05, 0.03)), crust, _xf(Vector3(0, 0.12, 0)), "Crust")
					for q: Vector2 in [Vector2(-0.05, 0.05), Vector2(0.04, 0.0)]:
						Toon.add(face, Toon.tube(0.028, 0.028, 0.03, 12), pep, _xf(Vector3(q.x, q.y, 0.0), Vector3(PI * 0.5, 0, 0)), "Pepperoni")
			else:
				Toon.add(c, Toon.box(Vector3(0.3, 0.03, 0.3)), m.metal, _xf(Vector3(0, 0.64, 0.86)), "Rack")
		"sport":
			# Sharp nose fairing round the head, a smoked screen, a tank, a
			# pointy tail kicked up, and a belly pan under it all.
			Toon.add(c, Toon.loft([[0.42, 0.0, 0.0, 0.0], [0.46, 0.16, 0.2, -0.02], [0.66, 0.2, 0.28, -0.08], [0.86, 0.14, 0.2, -0.14], [0.92, 0.0, 0.0, -0.2]], 2.6), p, _xf(Vector3(0, 0, -0.42)), "Fairing")
			var screen := Toon.add(c, Toon.soft_box(Vector3(0.24, 0.02, 0.22), 3.0), KartParts._glass(Color(0.3, 0.35, 0.45, 0.6)), _xf(Vector3(0, 0.94, -0.42), Vector3(-0.7, 0, 0)), "Screen")
			screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Toon.add(c, Toon.soft_box(Vector3(0.22, 0.18, 0.36), 4.0), p, _xf(Vector3(0, 0.62, -0.06)), "Tank")
			Toon.add(c, Toon.soft_box(Vector3(0.2, 0.3, 0.6), 4.0), d, _xf(Vector3(0, 0.38, 0.0)), "Engine")
			Toon.add(c, Toon.loft([[0.46, 0.0, 0.0, 0.0], [0.48, 0.13, 0.3, 0.0], [0.62, 0.12, 0.3, 0.06], [0.74, 0.0, 0.0, 0.2]], 2.6), p, _xf(Vector3(0, 0.02, 0.62)), "Tail")
			rod(c, [Vector3(0, 0.5, 0.2), Vector3(0, AXLE_Y, REAR_Z)], 0.04, m.metal, "Swingarm")
			headlight(c, Vector3(0, 0.6, -0.92), 0.06)
			saddle(c, d, SEAT + Vector3(0, -0.04, 0.06), Vector3(0.24, 0.08, 0.38))
			fender(c, fz, 0.35, -40.0, 30.0, d, 0.14)
		"chopper":
			# Raked-out fork, a teardrop tank, a chrome V-twin, a low seat with a
			# sissy bar, a long rear fender. (Its front wheel sits well forward.)
			Toon.add(c, Toon.loft([[0.56, 0.0, 0.0, 0.0], [0.58, 0.1, 0.18, 0.04], [0.66, 0.12, 0.22, 0.0], [0.72, 0.0, 0.0, -0.08]], 2.2), p, _xf(Vector3(0, 0.0, -0.22)), "Tank")
			rod(c, [Vector3(0, 0.3, -0.42), Vector3(0, 0.62, -0.42), HEAD], 0.035, m.chrome, "Downtube")
			rod(c, [Vector3(0, 0.3, -0.42), Vector3(0, 0.3, 0.3), Vector3(0, AXLE_Y, REAR_Z)], 0.035, m.chrome, "Frame")
			for s: float in [-1.0, 1.0]:
				Toon.add(c, Toon.tube(0.07, 0.08, 0.24, 14), m.chrome, _xf(Vector3(0, 0.44, -0.12 + s * 0.12), Vector3(s * 0.5, 0, 0)), "Cylinder")
			Toon.add(c, Toon.soft_box(Vector3(0.2, 0.16, 0.3), 4.0), m.metal, _xf(Vector3(0, 0.32, -0.12)), "Crankcase")
			fender(c, REAR_Z, 0.36, -80.0, 75.0, p, 0.2)
			saddle(c, d, SEAT + Vector3(0, -0.08, 0.02), Vector3(0.3, 0.08, 0.42))
			rod(c, [Vector3(-0.14, 0.52, 0.62), Vector3(-0.14, 1.02, 0.66), Vector3(0.14, 1.02, 0.66), Vector3(0.14, 0.52, 0.62)], 0.02, m.chrome, "SissyBar")
			headlight(c, HEAD + Vector3(0, -0.04, -0.12), 0.08)
		"dirt":
			# Tall and skinny: a beak fender under the bars, a number plate, a
			# long flat seat over side panels, a high rear fender.
			rod(c, [HEAD, Vector3(0, 0.46, -0.08), Vector3(0, 0.42, 0.2), Vector3(0, AXLE_Y, REAR_Z)], 0.035, m.metal, "Frame")
			Toon.add(c, Toon.soft_box(Vector3(0.18, 0.22, 0.3), 4.0), d, _xf(Vector3(0, 0.36, -0.08)), "Engine")
			Toon.add(c, Toon.soft_box(Vector3(0.24, 0.16, 0.3), 4.0), p, _xf(Vector3(0, 0.62, -0.12)), "Tank")
			Toon.add(c, Toon.soft_box(Vector3(0.24, 0.08, 0.74), 4.0), d, _xf(Vector3(0, 0.62, 0.32)), "Seat")
			for s: float in [-1.0, 1.0]:
				Toon.add(c, Toon.soft_box(Vector3(0.03, 0.2, 0.34), 4.0), p, _xf(Vector3(s * 0.13, 0.5, 0.42)), "SidePanel")
			Toon.add(c, Toon.soft_box(Vector3(0.18, 0.05, 0.6), 4.0), p, _xf(Vector3(0, 0.66, 0.92), Vector3(-0.25, 0, 0)), "RearFender")
			Toon.add(c, Toon.soft_box(Vector3(0.18, 0.05, 0.46), 4.0), p, _xf(Vector3(0, 0.74, -0.7), Vector3(0.2, 0, 0)), "Beak")
			Toon.add(c, Toon.soft_box(Vector3(0.26, 0.22, 0.03), 4.0), _c(Color("f4f1e6")), _xf(Vector3(0, 0.92, -0.42), Vector3(-0.3, 0, 0)), "NumberPlate")
			var num := Label3D.new()
			num.text = "7"
			num.font_size = 64
			num.pixel_size = 0.004
			num.modulate = Color("1b1b1b")
			num.outline_size = 0
			num.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.3), Vector3(0, 0.92, -0.44))
			c.add_child(num)
		"stick_bike":
			# Bingit Hockey: the frame is one giant hockey stick, taped grip at
			# the back, shaft running down to the front wheel where its blade
			# turns along the wheel as the fork. A puck for a seat, a little
			# goal net on the back.
			var wood := _c(Color("e9c27a"), 0.2)
			var tape := _c(Color("1c1c22"), 0.1)
			var heel := Vector3(-0.15, 0.1, fz - 0.06)
			rod(c, [Vector3(0, 0.82, 0.98), Vector3(0, 0.56, 0.2), Vector3(-0.15, 0.5, -0.3), heel], 0.05, wood, "Shaft")
			rod(c, [Vector3(0, 0.82, 0.98), Vector3(0, 0.74, 0.8)], 0.056, tape, "Tape")
			Toon.add(c, Toon.ball(0.06), tape, _xf(Vector3(0, 0.83, 1.0)), "Knob")
			# The blade: from the heel forward along the ground past the front
			# wheel, taped black, curving up a touch at the toe.
			Toon.add(c, Toon.soft_box(Vector3(0.05, 0.13, 0.5), 3.0), wood, _xf(heel + Vector3(0, -0.01, -0.26), Vector3(-0.06, 0, 0)), "Blade")
			Toon.add(c, Toon.soft_box(Vector3(0.056, 0.09, 0.3), 3.0), tape, _xf(heel + Vector3(0, -0.01, -0.3), Vector3(-0.06, 0, 0)), "BladeTape")
			# Upright from the shaft to the bars, and the rear stay to the axle.
			rod(c, [Vector3(0, 0.46, -0.1), HEAD], 0.035, wood, "Upright")
			rod(c, [Vector3(0, 0.56, 0.36), Vector3(0, AXLE_Y, REAR_Z)], 0.03, m.metal, "Stay")
			var puck := Toon.add(c, Toon.tube(0.2, 0.2, 0.09, 24), _c(Color("15151a"), 0.5), _xf(SEAT + Vector3(0, -0.06, 0.06)), "PuckSeat")
			puck.scale = Vector3(1.0, 1.0, 1.25)
			# Goal net: red posts and crossbar, white mesh.
			var red := _c(Color("d82a2a"), 0.5)
			for s: float in [-1.0, 1.0]:
				rod(c, [Vector3(s * 0.2, 0.62, 0.66), Vector3(s * 0.2, 0.96, 0.66)], 0.022, red, "Post")
			rod(c, [Vector3(-0.2, 0.96, 0.66), Vector3(0.2, 0.96, 0.66)], 0.022, red, "Crossbar")
			var net := Toon.add(c, Toon.soft_box(Vector3(0.4, 0.32, 0.24), 3.0), _c(Color("f2f4f8"), 0.1), _xf(Vector3(0, 0.79, 0.8)), "Net")
			net.transparency = 0.25
		"patrol_moped":
			# Echo's museum security, Frutiger Aero glossy: a white moped with an
			# aqua skirt, a clear screen, a gold badge on the shield and a light
			# bar on a post at the back.
			var gloss_white := Toon.mat(Color("f4fbff"), 3.0, 1.0, 0.0, 0.6)
			var aqua := Toon.mat(Color("40d8f2"), 3.0, 1.0, 0.1, 0.6)
			Toon.add(c, Toon.soft_box(Vector3(0.32, 0.08, 0.66), 4.0), aqua, _xf(Vector3(0, 0.34, -0.1)), "Floor")
			Toon.add(c, Toon.soft_box(Vector3(0.38, 0.56, 0.1), 5.0), gloss_white, _xf(Vector3(0, 0.6, -0.5), Vector3(-0.28, 0, 0)), "Shield")
			Toon.add(c, Toon.tube(0.06, 0.06, 0.02, 6), Toon.mat(Color("ffcf3a"), 3.0, 1.0, 0.2), _xf(Vector3(0, 0.62, -0.57), Vector3(PI * 0.5 - 0.28, 0, 0)), "Badge")
			var screen := Toon.add(c, Toon.soft_box(Vector3(0.36, 0.02, 0.3), 3.0), KartParts._glass(Color(0.7, 0.95, 1.0, 0.4)), _xf(Vector3(0, 1.04, -0.42), Vector3(-0.5, 0, 0)), "Screen")
			screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Toon.add(c, Toon.loft([[0.3, 0.0, 0.0, 0.0], [0.32, 0.16, 0.36, 0.0], [0.5, 0.2, 0.42, 0.02], [0.6, 0.0, 0.0, 0.04]], 2.4), gloss_white, _xf(Vector3(0, 0.0, 0.58)), "Cowl")
			Toon.add(c, Toon.box(Vector3(0.36, 0.05, 0.5)), aqua, _xf(Vector3(0, 0.42, 0.6)), "Stripe")
			fender(c, fz, 0.36, -60.0, 50.0, gloss_white, 0.16)
			saddle(c, Toon.mat(Color("082a4d"), 3.0, 0.8, 0.0, 0.4), SEAT + Vector3(0, -0.03, 0.12), Vector3(0.28, 0.1, 0.5))
			rod(c, [Vector3(0, 0.64, 0.86), Vector3(0, 1.12, 0.9)], 0.022, m.metal, "Post")
			Toon.add(c, Toon.soft_box(Vector3(0.34, 0.08, 0.1), 3.0), Toon.mat(Color("27c4ff"), 2.0, 1.0, 0.9), _xf(Vector3(0, 1.16, 0.9)), "LightBar")
			headlight(c, HEAD + Vector3(0, 0.08, -0.1), 0.08)
		"broom":
			# Hop: the janitor's broom is the frame. The handle runs from the
			# bars back to the bristles, which fan out over the back wheel;
			# thin wooden struts hold the wheels on. Flat paper-ish colours.
			var wood := _c(Color("c98a4a"), 0.1)
			var straw := _c(Color("f0cf63"), 0.1)
			var band := _c(Color("d8392b"), 0.1)
			rod(c, [Vector3(0, 0.88, -0.62), Vector3(0, 0.62, 0.1), Vector3(0, 0.52, 0.5)], 0.045, wood, "Handle")
			Toon.add(c, Toon.tube(0.07, 0.07, 0.1, 14), band, _xf(Vector3(0, 0.51, 0.56), Vector3(PI * 0.5 - 0.25, 0, 0)), "Band")
			Toon.add(c, Toon.tube(0.07, 0.3, 0.62, 20), straw, _xf(Vector3(0, 0.44, 0.92), Vector3(PI * 0.5 - 0.25, 0, 0)), "Bristles")
			for k in 5:
				var a := (k - 2) * 0.12
				Toon.add(c, Toon.box(Vector3(0.012, 0.012, 0.5)), _c(Color("b88e2e"), 0.0), _xf(Vector3(a * 1.2, 0.44 + absf(a) * 0.2, 0.96), Vector3(-0.25, a, 0)), "Straw")
			rod(c, [Vector3(0, 0.56, 0.36), Vector3(0, AXLE_Y, REAR_Z)], 0.025, wood, "RearStrut")
			saddle(c, _c(Color("3a5fa8")), SEAT + Vector3(0, -0.05, 0.02), Vector3(0.24, 0.1, 0.34))
		"jet_skiff":
			# Seedling: a jet ski in the crew's boat colours (planked brown hull,
			# cream deck stripe), riding up on its wheels, with a little patched
			# sail on a mast at the bow and the boat's lamp.
			var hull := _c(Color("8a5a34"), 0.2)
			var cream := _c(Color("f3e6c4"), 0.1)
			Toon.add(c, Toon.loft([[0.36, 0.0, 0.0, 0.1], [0.38, 0.12, 0.62, 0.06], [0.5, 0.2, 0.78, -0.02], [0.58, 0.22, 0.8, -0.04], [0.6, 0.0, 0.0, -0.04]], 2.6), hull, _xf(Vector3(0, 0, 0.0)), "Hull")
			for k in 3:
				Toon.add(c, Toon.box(Vector3(0.44, 0.012, 1.2)), _c(Color("6d4527"), 0.1), _xf(Vector3(0, 0.42 + k * 0.05, -0.04)), "Plank")
			Toon.add(c, Toon.soft_box(Vector3(0.36, 0.04, 1.1), 4.0), cream, _xf(Vector3(0, 0.6, 0.0)), "Deck")
			Toon.add(c, Toon.soft_box(Vector3(0.22, 0.2, 0.3), 4.0), hull, _xf(Vector3(0, 0.66, -0.4)), "Console")
			rod(c, [Vector3(0, 0.6, -0.74), Vector3(0, 1.28, -0.78)], 0.022, _c(Color("6d4527")), "Mast")
			var sail := PrismMesh.new()
			sail.size = Vector3(0.36, 0.5, 0.015)
			sail.left_to_right = 0.0
			Toon.add(c, sail, cream, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 1.02, -0.92)), "Sail")
			Toon.add(c, Toon.box(Vector3(0.017, 0.1, 0.1)), _c(Color("7ab05a"), 0.1), _xf(Vector3(0, 0.95, -0.9)), "Patch")
			Toon.add(c, Toon.tube(0.04, 0.05, 0.1, 10), _c(Color("ffd56a"), 0.3, 0.8), _xf(Vector3(0, 1.32, -0.78)), "BoatLamp")
			saddle(c, cream, SEAT + Vector3(0, -0.02, 0.06), Vector3(0.26, 0.1, 0.5))
			Toon.add(c, Toon.tube(0.06, 0.08, 0.14, 14), d, _xf(Vector3(0, 0.46, 0.82), Vector3(PI * 0.5, 0, 0)), "Jet")
		"boom_mic":
			# Tingot Clicker's TV studio: the boom pole is the frame (telescoping
			# grey sections with collars), the fuzzy windshield mic out front
			# hanging over the front wheel, the cable coiled down the pole.
			var grey := _c(Color("5d6470"), 0.5)
			var black := _c(Color("23232b"), 0.2)
			rod(c, [Vector3(0, 0.52, 0.98), Vector3(0, 0.66, 0.2)], 0.05, grey, "Pole1")
			rod(c, [Vector3(0, 0.66, 0.2), Vector3(0, 0.82, -0.62)], 0.04, grey, "Pole2")
			rod(c, [Vector3(0, 0.82, -0.62), Vector3(0, 0.9, -1.04)], 0.03, grey, "Pole3")
			for z: float in [0.2, -0.62]:
				Toon.add(c, Toon.tube(0.06, 0.06, 0.06, 14), black, _xf(Vector3(0, 0.66 if z > 0.0 else 0.82, z), Vector3(PI * 0.5 - 0.2, 0, 0)), "Collar")
			# The mic in its fluffy grey windshield, hung from the tip.
			rod(c, [Vector3(0, 0.9, -1.04), Vector3(0, 0.78, -1.08)], 0.015, black, "Hanger")
			var fluff := Toon.add(c, Toon.capsule(0.11, 0.42), _c(Color("9aa0a8"), 0.0), _xf(Vector3(0, 0.72, -1.16), Vector3(PI * 0.5, 0, 0)), "Windshield")
			fluff.scale = Vector3(1.0, 1.0, 1.0)
			for k in 8:
				var a := TAU * k / 8.0
				Toon.add(c, Toon.ball(0.035), _c(Color("b4bac2"), 0.0), _xf(Vector3(cos(a) * 0.11, 0.72 + sin(a) * 0.11, -1.16 + (k % 3 - 1) * 0.12)), "Fuzz")
			# Cable spiralling down the pole.
			var pts := []
			for k in 25:
				var f := k / 24.0
				var at := Vector3(0, 0.52, 0.98).lerp(Vector3(0, 0.82, -0.62), f)
				pts.append(at + Vector3(cos(f * 30.0) * 0.07, sin(f * 30.0) * 0.07, 0))
			rod(c, pts, 0.012, black, "Cable")
			rod(c, [Vector3(0, 0.62, 0.36), Vector3(0, AXLE_Y, REAR_Z)], 0.03, m.metal, "Stay")
			rod(c, [Vector3(0, 0.66, 0.0), Vector3(0, 0.4, -0.1), Vector3(0, 0.36, 0.3), Vector3(0, AXLE_Y, REAR_Z)], 0.03, m.metal, "Frame")
			Toon.add(c, Toon.soft_box(Vector3(0.2, 0.2, 0.3), 4.0), black, _xf(Vector3(0, 0.36, 0.06)), "Recorder")
			Toon.add(c, Toon.tube(0.02, 0.02, 0.02, 8), _c(Color("ff2a2a"), 0.3, 1.0), _xf(Vector3(0.1, 0.44, 0.06), Vector3(0, 0, PI * 0.5)), "RecLight")
			saddle(c, d)
		"swat_moto":
			# Arena Cards' Swat: a heavy navy police bike, armour plates bolted
			# on, hard panniers either side, a light bar on a pole at the back.
			var navy := _c(Color("1d2a44"), 0.4)
			var plate := _c(Color("4a5058"), 0.5)
			Toon.add(c, Toon.loft([[0.4, 0.0, 0.0, 0.0], [0.42, 0.22, 0.22, -0.02], [0.66, 0.26, 0.3, -0.06], [0.92, 0.18, 0.22, -0.1], [0.98, 0.0, 0.0, -0.12]], 2.8), navy, _xf(Vector3(0, 0, -0.44)), "Fairing")
			Toon.add(c, Toon.soft_box(Vector3(0.26, 0.2, 0.4), 5.0), navy, _xf(Vector3(0, 0.6, -0.06)), "Tank")
			Toon.add(c, Toon.soft_box(Vector3(0.24, 0.32, 0.62), 5.0), plate, _xf(Vector3(0, 0.38, 0.0)), "Engine")
			for s: float in [-1.0, 1.0]:
				Toon.add(c, Toon.soft_box(Vector3(0.03, 0.26, 0.36), 6.0), plate, _xf(Vector3(s * 0.2, 0.62, -0.5), Vector3(0, s * 0.25, 0)), "Armour")
				for b: Vector2 in [Vector2(-0.1, 0.08), Vector2(0.1, 0.08), Vector2(-0.1, -0.08), Vector2(0.1, -0.08)]:
					Toon.add(c, Toon.ball(0.016), m.chrome, _xf(Vector3(s * 0.22, 0.62 + b.y, -0.5 + b.x)), "Bolt")
				Toon.add(c, Toon.soft_box(Vector3(0.18, 0.3, 0.46), 6.0), navy, _xf(Vector3(s * 0.3, 0.5, 0.66)), "Pannier")
				Toon.add(c, Toon.box(Vector3(0.012, 0.06, 0.44)), _c(Color("f4f4f4"), 0.2), _xf(Vector3(s * 0.392, 0.54, 0.66)), "PannierStripe")
			saddle(c, d, SEAT + Vector3(0, -0.04, 0.06), Vector3(0.3, 0.1, 0.46))
			rod(c, [Vector3(0, 0.6, 0.84), Vector3(0, 1.16, 0.88)], 0.022, m.metal, "Pole")
			Toon.add(c, Toon.soft_box(Vector3(0.18, 0.08, 0.1), 3.0), _c(Color("ff2a2a"), 0.3, 0.9), _xf(Vector3(-0.1, 1.2, 0.88)), "LightRed")
			Toon.add(c, Toon.soft_box(Vector3(0.18, 0.08, 0.1), 3.0), _c(Color("2a6bff"), 0.3, 0.9), _xf(Vector3(0.1, 1.2, 0.88)), "LightBlue")
			headlight(c, Vector3(0, 0.62, -0.96), 0.08)
			fender(c, REAR_Z, 0.36, -30.0, 70.0, navy, 0.2)
		"crook":
			# Small Round World: a shepherd's crook is the frame. Its shaft runs
			# from the back wheel up to the front, then the hook curls up and
			# back over the front wheel and its top makes the bars. A woolly
			# saddle on top.
			var wood := _c(Color("a8743e"), 0.2)
			var pts := [Vector3(0, AXLE_Y + 0.08, REAR_Z + 0.06), Vector3(0, 0.46, 0.2)]
			# The hook: a curl from the shaft's tip, up and back toward the rider.
			var centre := Vector3(0, 0.84, -0.42)
			for k in range(1, 12):
				var a := lerpf(0.0, PI * 1.35, k / 11.0)   # (0 = bottom, then forward, over the top and back down)
				pts.append(centre + Vector3(0, -cos(a), -sin(a)) * 0.22)
			rod(c, pts, 0.045, wood, "Crook", true)
			var wool := _c(Color("f7f3ea"), 0.0)
			for k in 7:
				var q := Vector3((k % 3 - 1) * 0.08, 0.56 + (k % 2) * 0.05, 0.16 + (k / 3) * 0.12)
				Toon.add(c, Toon.ball(0.1), wool, _xf(q), "Wool")
	# (Every bike: a chain-side cover over the hub, for the drive chain look.)
	if id != "jet_skiff":
		Toon.add(c, Toon.tube(0.07, 0.07, 0.05, 14), d, _xf(Vector3(-0.09, AXLE_Y, REAR_Z), Vector3(0, 0, PI * 0.5)), "Sprocket")
