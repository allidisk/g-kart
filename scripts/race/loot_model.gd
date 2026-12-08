class_name LootModel
extends RefCounted
## Hot Loot's prize: Project Echo's Golden Mask (one of its museum
## exhibits), glossy and gold, with a little glow so it reads from afar.

static func make() -> Node3D:
	var root := Node3D.new()
	var gold := Toon.mat(Color(0.95, 0.76, 0.2), 3.0, 0.9, 0.25)
	var dark := Toon.mat(Color(0.12, 0.08, 0.04), 0.0, 0.2)
	var ruby := Toon.mat(Color(0.85, 0.1, 0.2), 2.0, 0.9, 0.3)
	var face := Toon.add(root, Toon.ball(0.85), gold)
	face.scale = Vector3(1.0, 1.2, 0.5)
	for s: float in [-1.0, 1.0]:
		var eye := Toon.add(root, Toon.ball(0.2), dark, Transform3D(Basis.IDENTITY, Vector3(s * 0.32, 0.18, 0.36)))
		eye.scale = Vector3(1.3, 0.75, 0.5)
		var ear := Toon.add(root, Toon.ball(0.22), gold, Transform3D(Basis.IDENTITY, Vector3(s * 0.88, 0.05, 0.0)))
		ear.scale = Vector3(0.6, 1.2, 0.6)
	var mouth := Toon.add(root, Toon.ball(0.16), dark, Transform3D(Basis.IDENTITY, Vector3(0, -0.45, 0.36)))
	mouth.scale = Vector3(1.6, 0.45, 0.5)
	Toon.add(root, Toon.ball(0.13), ruby, Transform3D(Basis.IDENTITY, Vector3(0, 0.62, 0.34)))
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.85, 0.4)
	glow.light_energy = 1.6
	glow.omni_range = 6.0
	glow.shadow_enabled = false
	root.add_child(glow)
	return root


## The Rink's prize: a golden puck, Bingit size (bigger than a game puck).
static func golden_puck() -> Node3D:
	var root := Node3D.new()
	var gold := Toon.mat(Color(0.95, 0.76, 0.2), 3.0, 0.9, 0.25)
	var puck := Toon.add(root, Toon.tube(0.95, 0.95, 0.55, 28), gold)
	puck.rotation.x = PI * 0.5   # (stood on edge, so it reads as a coin from the side)
	Toon.add(puck, Toon.tube(0.97, 0.97, 0.18, 28), Toon.mat(Color(1, 1, 1), 0.0, 0.5, 0.2))
	_glow(root)
	return root


## The Basement's prize: the TV remote (Share Simulator's retro TV), oversized
## next to a toy kart, so whoever's hogging it waves it about.
static func tv_remote() -> Node3D:
	var root := Node3D.new()
	var body := Toon.mat(Color("2b2b33"), 3.0, 0.3)
	var shell := Toon.add(root, Toon.box(Vector3(1.1, 0.45, 3.2)), body)
	shell.rotation.x = -0.35
	var red := Toon.mat(Color("e0281e"), 2.0, 0.4, 0.3)
	var grey := Toon.mat(Color("d8d8de"), 2.0, 0.3)
	Toon.add(shell, Toon.tube(0.2, 0.2, 0.14, 14), red, Transform3D(Basis(), Vector3(0, 0.27, -1.1)))
	for r in 4:
		for c in 3:
			Toon.add(shell, Toon.tube(0.11, 0.11, 0.12, 10), grey, Transform3D(Basis(), Vector3((c - 1) * 0.3, 0.26, -0.4 + r * 0.34)))
	_glow(root)
	return root


static func _glow(root: Node3D) -> void:
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.85, 0.4)
	glow.light_energy = 1.6
	glow.omni_range = 6.0
	glow.shadow_enabled = false
	root.add_child(glow)


## The skate park's prize: the host's golden microphone (Tingot's game show),
## a big gold mic with a sparkly grille and a pink band.
static func golden_mic() -> Node3D:
	var root := Node3D.new()
	var gold := Toon.mat(Color(0.95, 0.76, 0.2), 3.0, 0.9, 0.25)
	var grille := Toon.mat(Color(0.98, 0.9, 0.6), 3.0, 1.0, 0.35)
	var pink := Toon.mat(Color("ff5aa8"), 2.0, 0.6, 0.3)
	var mic := Node3D.new()
	mic.rotation.z = 0.35   # (tipped, so it reads as a mic from the side)
	root.add_child(mic)
	Toon.add(mic, Toon.tube(0.22, 0.14, 1.5, 16), gold, Transform3D(Basis(), Vector3(0, -0.45, 0)))
	Toon.add(mic, Toon.tube(0.3, 0.3, 0.2, 16), pink, Transform3D(Basis(), Vector3(0, 0.35, 0)))
	Toon.add(mic, Toon.ball(0.55, 12, 18), grille, Transform3D(Basis(), Vector3(0, 0.85, 0)))
	Toon.add(mic, Toon.tube(0.57, 0.57, 0.08, 20), gold, Transform3D(Basis(), Vector3(0, 0.85, 0)))
	_glow(root)
	return root


## The mosh pit's prize: an all-access backstage pass (Hop's concert) on a
## lanyard, oversized, gold-edged, with a big star.
static func backstage_pass() -> Node3D:
	var root := Node3D.new()
	var card := Toon.mat(Color("ff5aa8"), 3.0, 0.5, 0.25)
	var gold := Toon.mat(Color(0.95, 0.76, 0.2), 2.0, 0.9, 0.25)
	var white := Toon.mat(Color(1, 1, 1), 0.0, 0.3)
	var badge := Toon.add(root, Toon.box(Vector3(1.4, 1.9, 0.12)), card)
	Toon.add(badge, Toon.box(Vector3(1.55, 2.05, 0.08)), gold)
	Toon.add(badge, Toon.box(Vector3(1.1, 0.34, 0.14)), white, Transform3D(Basis(), Vector3(0, -0.55, 0)))
	# A star on both faces.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [1.0, -1.0]:
		for k in 10:
			var a0 := TAU * k / 10.0
			var a1 := TAU * (k + 1) / 10.0
			var r0 := 0.42 if k % 2 == 0 else 0.18
			var r1 := 0.18 if k % 2 == 0 else 0.42
			var z := 0.075 * s
			st.add_vertex(Vector3(0, 0.25, z))
			if s > 0.0:
				st.add_vertex(Vector3(sin(a0) * r0, 0.25 + cos(a0) * r0, z))
				st.add_vertex(Vector3(sin(a1) * r1, 0.25 + cos(a1) * r1, z))
			else:
				st.add_vertex(Vector3(sin(a1) * r1, 0.25 + cos(a1) * r1, z))
				st.add_vertex(Vector3(sin(a0) * r0, 0.25 + cos(a0) * r0, z))
	st.generate_normals()
	Toon.add(badge, st.commit(), Toon.mat(Color(1.0, 0.86, 0.25), 0.0, 0.9))
	# The lanyard loop over the top.
	var strap := Toon.add(root, Toon.tube(0.08, 0.08, 1.3, 8), Toon.mat(Color("6a3fb0"), 2.0, 0.3))
	strap.position = Vector3(-0.35, 1.45, 0)
	strap.rotation.z = -0.5
	var strap2 := Toon.add(root, Toon.tube(0.08, 0.08, 1.3, 8), Toon.mat(Color("6a3fb0"), 2.0, 0.3))
	strap2.position = Vector3(0.35, 1.45, 0)
	strap2.rotation.z = 0.5
	_glow(root)
	return root


## The Landing Zone's prize: a seed pod (Project Seedling's), a fat glowing
## green pod with a leafy cap.
static func seed_pod() -> Node3D:
	var root := Node3D.new()
	var pod := Toon.add(root, Toon.ball(0.8, 12, 18), Toon.mat(Color("7ad04a"), 3.0, 0.6, 0.3))
	pod.scale = Vector3(1.0, 1.3, 1.0)
	for k in 4:
		var a := TAU * k / 4.0
		var stripe := Toon.add(root, Toon.ball(0.3, 8, 10), Toon.mat(Color("c8f070"), 0.0, 0.5, 0.4), Transform3D(Basis(), Vector3(cos(a) * 0.62, 0.1, sin(a) * 0.62)))
		stripe.scale = Vector3(0.5, 2.2, 0.5)
	for k in 3:
		var a := TAU * k / 3.0
		var leaf := Toon.add(root, Toon.ball(0.35, 8, 10), Toon.mat(Color("2f9e4e"), 2.0, 0.4))
		leaf.position = Vector3(cos(a) * 0.3, 1.05, sin(a) * 0.3)
		leaf.scale = Vector3(1.4, 0.35, 0.7)
		leaf.rotation.y = -a
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.6, 1.0, 0.5)
	glow.light_energy = 1.6
	glow.omni_range = 6.0
	glow.shadow_enabled = false
	root.add_child(glow)
	return root
