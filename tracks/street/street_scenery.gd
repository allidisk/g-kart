extends Node3D
## Main Street's town, in Arena Cards' look: its photo textures (ambientCG,
## CC0) on boxy buildings, an overcast sky with a low warm sun. Concrete
## barriers line the kerbs (the track's walls are invisible, just behind
## them), sidewalks with lamps and townsfolk behind; the shops, the hotel and
## bank and hardware store, the Town Hall's clock tower, the sky bridge over the
## start, the laundromat, the diner, the bus depot's school buses, the church
## and the garage; the back alleys (deep: trash and puddles), the dug-up street
## and its digger, the fountain plaza.
##
## Everything's built into a few big meshes (one per texture) so it draws fast;
## every building has a box to stop you (named Bldg*: the traffic checks the
## start line can't see a car through them).

const T := "res://tracks/street/tex/%s.png"
const PEOPLE := ["Adventurer", "BusinessMan", "Casual", "Farmer", "Hoodie", "Punk"]
const STOREY := 3.6
const KERB := 0.16
## Buildings: [name, x0, z0, x1, z1, floors, texture, sign]. (Map metres.)
const BUILDINGS := [
	["Apartments", 2, 12, 54, 42, 3, "siding_dark", ""],
	["Bank", 60, 16, 110, 42, 2, "stone", "BANK"],
	["Hardware", 116, 18, 176, 42, 2, "brick", "HARDWARE"],
	["Deli", 132, -12, 177, -4, 2, "plaster", "DELI"],
	["OfficesN", 190, -44, 240, -8, 4, "concrete", ""],
	["Warehouse", 246, -40, 300, -8, 2, "roof_metal", ""],
	["TownHall", 207, 22, 283, 47, 3, "stone", "TOWN HALL"],
	["ParkingDeck", 207, 64, 283, 130, 3, "concrete", "PARKING"],
	["FeedStore", 313, 4, 352, 48, 2, "siding_red", "FEED & SEED"],
	["GarageE", 313, 56, 352, 92, 1, "roof_metal", ""],
	["Laundry", 313, 121, 331, 131, 1, "teal_paint", "LAUNDRY"],
	["Motel", 362, 88, 400, 164, 2, "plaster", "MOTEL"],
	["Cinema", 262, 160, 332, 200, 2, "brick", "CINEMA"],
	["Diner", 203, 220, 240, 240, 1, "siding_red", "DINER"],
	["Church", 116, 299, 170, 320, 2, "plaster", ""],
	["Garage", 182, 299, 250, 320, 1, "roof_metal", "GARAGE"],
	["Houses", 114, 266, 170, 288, 2, "siding_red", ""],
	["Hotel", 74, 70, 124, 93, 3, "stone", "HOTEL"],
	["Shops", 130, 70, 182, 95, 2, "brick", "BOOKS"],
	["Offices", 118, 108, 176, 146, 3, "concrete", ""],
	["Arcade", 74, 108, 108, 146, 2, "plaster", "ARCADE"],
	["AptsS", 182, 108, 226, 190, 3, "siding_dark", ""],
	["Bakery", -46, 40, -6, 100, 2, "siding_red", "BAKERY"],
	["HouseW", -34, 132, 8, 160, 2, "plaster", ""],
	["WarehouseS", 100, 350, 200, 382, 2, "roof_metal", ""],
	["WarehouseS2", 212, 350, 300, 378, 2, "rust_plates", ""],
	["Storage", 322, 242, 362, 330, 1, "roof_metal", "STORAGE"],
	["Shed", 8, 300, 40, 322, 1, "siding_red", ""],
]
## Ground areas that aren't the usual lot concrete: [x0, z0, x1, z1, texture].
const GROUNDS := [
	[23, 70, 47, 92, "grass"],
	[-40, 118, 30, 238, "grass"],
	[-60, 262, 84, 400, "gravel"],
	[72, 154, 176, 238, "asphalt"],
	[202, 244, 262, 272, "asphalt"],
]

var track: StreetTrack
var _st := {}
var _mats := {}
var _people: Array[AnimationPlayer] = []


func build(t: StreetTrack) -> void:
	track = t
	_ground()
	_sidewalks_and_barriers()
	_alleys()
	_pit()
	for b: Array in BUILDINGS:
		_building(b)
	_landmarks()
	_lamps()
	_parked()
	_commit()
	_trees()
	_people_out()


func attach(_race: Node) -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			# Arena Cards' sky: overcast, a little haze, warm light.
			var env := (n as WorldEnvironment).environment
			var sm := ProceduralSkyMaterial.new()
			sm.sky_top_color = Color(0.52, 0.58, 0.66)
			sm.sky_horizon_color = Color(0.82, 0.8, 0.76)
			sm.ground_horizon_color = Color(0.82, 0.8, 0.76)
			sm.ground_bottom_color = Color(0.55, 0.53, 0.5)
			if env.sky:
				env.sky.sky_material = sm
			env.ambient_light_color = Color(0.86, 0.84, 0.8)
			env.ambient_light_energy = 0.55
			env.fog_enabled = true
			env.fog_light_color = Color(0.78, 0.77, 0.74)
			env.fog_density = 0.0025
			env.fog_sky_affect = 0.3
		elif n is DirectionalLight3D:
			var sun := n as DirectionalLight3D
			sun.light_color = Color(1.0, 0.93, 0.82)
			sun.light_energy = 1.05
			sun.rotation_degrees = Vector3(-55, 35, 0)


# --- Mesh building ------------------------------------------------------------------------

func _tex_mat(name: String) -> Material:
	if _mats.has(name):
		return _mats[name]
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var scales := {"road": 0.125, "asphalt": 0.125, "brick": 0.33, "stone": 0.3, "grass": 0.2, "gravel": 0.25, "lot_concrete": 0.15, "sidewalk": 0.33, "roof_metal": 0.35, "siding_red": 0.3, "siding_dark": 0.3, "plaster": 0.25, "concrete": 0.25, "stained_concrete": 0.2, "teal_paint": 0.3, "rust_plates": 0.3, "planks": 0.4, "painted_rust": 0.4, "tiles_beige": 0.4}
	if ResourceLoader.exists(T % name):
		m.albedo_texture = load(T % name)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		var s: float = scales.get(name, 0.3)
		m.uv1_scale = Vector3(s, s, s)
	else:
		var colors := {"glass": Color("2c3a4c"), "frame": Color("e9e4d6"), "dark": Color("2b2c30"), "awning_r": Color("c0392b"), "awning_g": Color("2f7a4a"), "awning_b": Color("2f5f9a"), "awning_y": Color("e0a020"), "white": Color("f2efe6"), "dirt": Color("7a5a3a"), "yellow": Color("f0b31c"), "orange": Color("ff7a1a"), "lamp": Color("fff3c8"), "water": Color("5fa8d0"), "clock": Color("f6f2e4")}
		m.albedo_color = colors.get(name, Color.MAGENTA)
		if name in ["lamp", "clock"]:
			m.emission_enabled = true
			m.emission = m.albedo_color
			m.emission_energy_multiplier = 0.6 if name == "lamp" else 0.25
		if name == "glass":
			m.metallic_specular = 0.8
			m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
			m.roughness = 0.15
	_mats[name] = m
	return m


func _surface(key: String) -> SurfaceTool:
	if not _st.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[key] = st
	return _st[key]


func _quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var st := _surface(key)
	var n := (b - a).cross(c - a).normalized()
	for v: Vector3 in [a, c, b, a, d, c]:   # (Godot: clockwise is the front)
		st.set_normal(n)
		st.add_vertex(v)


## An axis-aligned box (no bottom), in map metres.
func _box(key: String, lo: Vector3, hi: Vector3, top_key := "") -> void:
	var x0 := lo.x
	var x1 := hi.x
	var y0 := lo.y
	var y1 := hi.y
	var z0 := lo.z
	var z1 := hi.z
	_quad(key, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1))   # south (+z)
	_quad(key, Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0))   # north
	_quad(key, Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1))   # east
	_quad(key, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0))   # west
	_quad(top_key if top_key != "" else key, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0))


## A box along a line (walls, barriers): from a to b, `thick` wide, lo..hi up.
func _slab(key: String, a: Vector3, b: Vector3, thick: float, lo: float, hi: float) -> void:
	var d := b - a
	d.y = 0.0
	var s := Vector3(-d.z, 0, d.x).normalized() * thick * 0.5
	var A := Vector3(a.x, lo, a.z)
	var B := Vector3(b.x, lo, b.z)
	var up := Vector3.UP * (hi - lo)
	_quad(key, A - s, B - s, B - s + up, A - s + up)
	_quad(key, B + s, A + s, A + s + up, B + s + up)
	_quad(key, A - s + up, B - s + up, B + s + up, A + s + up)
	_quad(key, A + s, A - s, A - s + up, A + s + up)
	_quad(key, B - s, B + s, B + s + up, B - s + up)


func _solid(name: String, centre: Vector3, size: Vector3, surface := "wall", yaw := 0.0) -> void:
	var body := StaticBody3D.new()
	body.name = name
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	body.transform = Transform3D(Basis(Vector3.UP, yaw), centre)
	add_child(body)


func _commit() -> void:
	for key: String in _st:
		var st: SurfaceTool = _st[key]
		var mesh := st.commit()
		var mi := Toon.add(self, mesh, _tex_mat(key.trim_prefix("g_")), Transform3D.IDENTITY, key.capitalize())
		if key.begins_with("g_"):
			var body := StaticBody3D.new()
			body.set_meta("surface", "offroad")
			var cs := CollisionShape3D.new()
			cs.shape = mesh.create_trimesh_shape()
			body.add_child(cs)
			mi.add_child(body)
	_st.clear()


# --- Ground ---------------------------------------------------------------------------------

## The town's ground (the road lies on top of it): 6 m cells, lot concrete,
## grass, gravel or asphalt by area, a hole where the street's dug up.
func _ground() -> void:
	const CELL := 6.0
	for gz in range(-12, 70):
		for gx in range(-12, 72):
			var x0 := gx * CELL
			var z0 := gz * CELL
			var mid := Vector2(x0 + CELL * 0.5, z0 + CELL * 0.5)
			if pit_hole(mid):
				continue
			var key := "lot_concrete"
			for g: Array in GROUNDS:
				if mid.x > float(g[0]) and mid.x < float(g[2]) and mid.y > float(g[1]) and mid.y < float(g[3]):
					key = g[4]
			_quad("g_" + key, Vector3(x0, 0, z0 + CELL), Vector3(x0 + CELL, 0, z0 + CELL), Vector3(x0 + CELL, 0, z0), Vector3(x0, 0, z0))


## The pit itself: where the ground's missing (a little narrower than the gap
## in the road's walls, so the hoardings stand on solid ground).
func pit_hole(q: Vector2) -> bool:
	var a := track._corner_v[StreetTrack.PIT_SEG]
	var b := track._corner_v[StreetTrack.PIT_SEG + 1]
	var ab := b - a
	var t := (q - a).dot(ab) / ab.length_squared()
	var lat := absf((q - a).dot(ab.normalized().orthogonal()))
	return t > StreetTrack.PIT_T.x + 0.01 and t < StreetTrack.PIT_T.y - 0.01 and lat < 9.6


# --- Kerbs ----------------------------------------------------------------------------------

## Concrete barriers along the kerb wherever the road has a wall, with the
## sidewalk behind them (raised a kerb's height).
func _sidewalks_and_barriers() -> void:
	var m := track.points.size()
	var half := track.road_width * 0.5
	for i in m:
		var k := (i + 1) % m
		if track.is_gap(i) or track.is_gap(k):
			continue
		for side in [1, 2]:
			if not (track.walls[i] & side) or not (track.walls[k] & side):
				continue
			var s := -1.0 if side == 1 else 1.0
			# Barrier: a jersey shape (wider at the foot), painted stripes every few.
			var a0 := track.edge(i, s, half + 0.2)
			var b0 := track.edge(k, s, half + 0.2)
			var a1 := track.edge(i, s, half + 0.85)
			var b1 := track.edge(k, s, half + 0.85)
			var am := track.edge(i, s, half + 0.38)
			var bm := track.edge(k, s, half + 0.38)
			var an := track.edge(i, s, half + 0.67)
			var bn := track.edge(k, s, half + 0.67)
			var key := "white" if (i / 4) % 2 == 0 else "concrete"
			var up := Vector3.UP
			if s > 0.0:
				_quad(key, a0, b0, bm + up * 1.05, am + up * 1.05)
				_quad(key, am + up * 1.05, bm + up * 1.05, bn + up * 1.05, an + up * 1.05)
				_quad(key, bn + up * 1.05, b1, a1, an + up * 1.05)
			else:
				_quad(key, b0, a0, am + up * 1.05, bm + up * 1.05)
				_quad(key, bm + up * 1.05, am + up * 1.05, an + up * 1.05, bn + up * 1.05)
				_quad(key, an + up * 1.05, a1, b1, bn + up * 1.05)
			# Sidewalk behind it, and its kerb face.
			var c0 := track.edge(i, s, half + 0.85)
			var d0 := track.edge(k, s, half + 0.85)
			var c1 := track.edge(i, s, half + 5.0)
			var d1 := track.edge(k, s, half + 5.0)
			var y := Vector3.UP * KERB
			if s > 0.0:
				_quad("sidewalk", c0 + y, d0 + y, d1 + y, c1 + y)
				_quad("concrete", c1 + y, d1 + y, d1, c1)
			else:
				_quad("sidewalk", d0 + y, c0 + y, c1 + y, d1 + y)
				_quad("concrete", d1 + y, c1 + y, c1, d1)


# --- Alleys ---------------------------------------------------------------------------------

## Each alley: deep ground (stained concrete, puddles, trash), brick walls both
## sides where it's off the road, dumpsters and bags tucked along the walls.
func _alleys() -> void:
	var n := 0
	for al: Array in StreetTrack.ALLEYS:
		var a: Vector2 = al[0]
		var b: Vector2 = al[1]
		var w: float = al[2]
		var d := (b - a).normalized()
		var side := d.orthogonal()
		var len := a.distance_to(b)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var steps := int(len / 2.0)
		for k in steps:
			var p0 := a + d * (len * k / steps)
			var p1 := a + d * (len * (k + 1) / steps)
			var v := [p0 - side * w, p1 - side * w, p1 + side * w, p0 + side * w]
			var nrm := Vector3.UP
			for idx: int in [0, 2, 1, 0, 3, 2]:
				st.set_normal(nrm)
				var q: Vector2 = v[idx]
				st.add_vertex(Vector3(q.x, 0.015, q.y))
		var mesh := st.commit()
		var mi := Toon.add(self, mesh, _tex_mat("stained_concrete"), Transform3D.IDENTITY, "Alley%d" % n)
		var body := StaticBody3D.new()
		body.set_meta("surface", "deep")
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
		# Walls both sides, only where they're clear of the road and its kerbs.
		for s: float in [-1.0, 1.0]:
			var run_from := -1.0
			var f := 0.0
			while f <= len + 0.01:
				var q := a + d * f + side * s * (w + 0.3)
				var clear := _off_road(q, 1.2)
				if clear and run_from < 0.0:
					run_from = f
				if (not clear or f + 1.0 > len) and run_from >= 0.0:
					var e := f if not clear else len
					if e - run_from > 1.0:
						var p0 := a + d * run_from + side * s * (w + 0.3)
						var p1 := a + d * e + side * s * (w + 0.3)
						_slab("brick", Vector3(p0.x, 0, p0.y), Vector3(p1.x, 0, p1.y), 0.6, 0.0, 4.2)
						var mid := (p0 + p1) * 0.5
						_solid("AlleyWall", Vector3(mid.x, 2.1, mid.y), Vector3(0.6, 4.2, p0.distance_to(p1)), "wall", atan2(d.x, d.y))
					run_from = -1.0
				f += 1.0
		# Puddles and clutter along the edges (drive-through: no collision).
		var rng := RandomNumberGenerator.new()
		rng.seed = 77 + n
		var f2 := 6.0
		while f2 < len - 6.0:
			var q := a + d * f2 + side * rng.randf_range(-w + 1.0, w - 1.0)
			if _off_road(q, 0.5):
				var r := rng.randf_range(0.8, 1.6)
				_quad("water", Vector3(q.x - r, 0.03, q.y + r), Vector3(q.x + r, 0.03, q.y + r), Vector3(q.x + r, 0.03, q.y - r), Vector3(q.x - r, 0.03, q.y - r))
				var e := a + d * (f2 + 2.0) + side * (w - 0.7) * (1.0 if rng.randf() < 0.5 else -1.0)
				if _off_road(e, 0.5):
					_box("dark", Vector3(e.x - 0.4, 0, e.y - 0.4), Vector3(e.x + 0.4, 0.7, e.y + 0.4))
			f2 += rng.randf_range(7.0, 11.0)
		n += 1


## Is a map point clear of the road and its kerbs (by `margin` m)?
func _off_road(q: Vector2, margin: float) -> bool:
	var p := track.curve.get_closest_point(Vector3(q.x, 0, q.y))
	return Vector2(p.x - q.x, p.z - q.y).length() > track.road_width * 0.5 + 0.85 + margin


# --- The road works ---------------------------------------------------------------------------

func _pit() -> void:
	var a := track._corner_v[StreetTrack.PIT_SEG]
	var b := track._corner_v[StreetTrack.PIT_SEG + 1]
	var ab := b - a
	var d := ab.normalized()
	var side := d.orthogonal()
	var p0 := a + ab * (StreetTrack.PIT_T.x + 0.01)
	var p1 := a + ab * (StreetTrack.PIT_T.y - 0.01)
	var w := 9.6
	var depth := -StreetTrack.PIT_DEPTH
	var c := [p0 - side * w, p1 - side * w, p1 + side * w, p0 + side * w]
	# Floor (dirt, solid) and the four earth sides.
	var fl := PackedVector3Array()
	for q: Vector2 in c:
		fl.append(Vector3(q.x, depth, q.y))
	_quad("dirt", fl[3], fl[2], fl[1], fl[0])
	var floor_body := StaticBody3D.new()
	floor_body.set_meta("surface", "offroad")
	var fcs := CollisionShape3D.new()
	var fshape := BoxShape3D.new()
	fshape.size = Vector3(w * 2.0 + 4.0, 1.0, p0.distance_to(p1) + 4.0)
	fcs.shape = fshape
	floor_body.add_child(fcs)
	var mid := (p0 + p1) * 0.5
	floor_body.transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(mid.x, depth - 0.5, mid.y))
	add_child(floor_body)
	for i in 4:
		var u: Vector2 = c[i]
		var v: Vector2 = c[(i + 1) % 4]
		_quad("dirt", Vector3(u.x, 0, u.y), Vector3(v.x, 0, v.y), Vector3(v.x, depth, v.y), Vector3(u.x, depth, u.y))
	# Dirt mounds and pipes down in it.
	for k in 6:
		var q: Vector2 = p0.lerp(p1, (k + 0.5) / 6.0) + side * sin(k * 2.3) * 5.0
		_box("dirt", Vector3(q.x - 1.6, depth, q.y - 1.6), Vector3(q.x + 1.6, depth + 1.2, q.y + 1.6))
	var pipe := Toon.mat(Color("3d6a8a"), 2.5, 0.2)
	for k in 2:
		var q: Vector2 = p0.lerp(p1, 0.3 + k * 0.4)
		Toon.add(self, Toon.tube(0.7, 0.7, w * 1.6, 14), pipe, Transform3D(Basis(Vector3.FORWARD, PI * 0.5).rotated(Vector3.UP, atan2(d.x, d.y)), Vector3(q.x, depth + 0.7, q.y)))
	# Hoardings both sides of the open stretch (plywood, yellow-black ends).
	var h0 := a + ab * (StreetTrack.PIT_T.x - 0.06)
	var h1 := a + ab * (StreetTrack.PIT_T.y + 0.06)
	for s: float in [-1.0, 1.0]:
		var u := h0 + side * s * 10.2
		var v := h1 + side * s * 10.2
		_slab("planks", Vector3(u.x, 0, u.y), Vector3(v.x, 0, v.y), 0.3, 0.0, 2.8)
		_solid("Hoarding", Vector3((u.x + v.x) * 0.5, 1.4, (u.y + v.y) * 0.5), Vector3(0.3, 2.8, u.distance_to(v)), "wall", atan2(d.x, d.y))
		for e: Vector2 in [u, v]:
			_box("yellow", Vector3(e.x - 0.35, 0, e.y - 0.35), Vector3(e.x + 0.35, 3.2, e.y + 0.35))
	# ROAD WORK signs before it, and the digger beside it.
	var sign_at := a + ab * (StreetTrack.PIT_T.x - 0.12)
	for s: float in [-1.0, 1.0]:
		var q := sign_at + side * s * 7.8
		_sign_board(Vector3(q.x, 0, q.y), "ROAD WORK", Color("ff8a1a"), atan2(-d.x, -d.y))
	_digger(a + ab * 0.5 + side * 22.0, atan2(-side.x, -side.y))


func _sign_board(at: Vector3, text: String, c: Color, yaw: float) -> void:
	var root := Node3D.new()
	root.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(root)
	var post := Toon.mat(Color("3a3b40"), 2.0)
	Toon.add(root, Toon.box(Vector3(0.12, 1.6, 0.12)), post, Transform3D(Basis(), Vector3(0, 0.8, 0)))
	Toon.add(root, Toon.box(Vector3(1.3, 1.3, 0.08)), Toon.mat(c, 2.5), Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(0, 2.0, 0)))
	var l := Label3D.new()
	l.text = text.replace(" ", "\n")
	l.font_size = 40
	l.pixel_size = 0.006
	l.modulate = Color("1b1b1b")
	l.outline_size = 0
	l.position = Vector3(0, 2.0, 0.06)
	l.rotation.y = PI
	root.add_child(l)
	var l2 := l.duplicate() as Label3D
	l2.position = Vector3(0, 2.0, -0.06)
	l2.rotation.y = 0.0
	root.add_child(l2)


## A yellow digger (out of the way; no collision needed back there).
func _digger(at: Vector2, yaw: float) -> void:
	var root := Node3D.new()
	root.name = "Digger"
	root.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, 0, at.y))
	add_child(root)
	var yel := Toon.mat(Color("f2b01e"), 3.0, 0.2)
	var dark := Toon.mat(Color("2a2b2f"), 2.5)
	var glass := Toon.mat(Color("2c3a4c"), 2.0, 0.6)
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.soft_box(Vector3(0.9, 1.0, 5.0), 4.0), dark, Transform3D(Basis(), Vector3(s * 1.6, 0.5, 0)))
	Toon.add(root, Toon.soft_box(Vector3(3.4, 1.4, 3.6), 5.0), yel, Transform3D(Basis(), Vector3(0, 1.7, 0.3)))
	Toon.add(root, Toon.soft_box(Vector3(1.8, 1.8, 1.8), 5.0), yel, Transform3D(Basis(), Vector3(-0.6, 3.3, 0.6)))
	Toon.add(root, Toon.box(Vector3(1.82, 1.2, 1.4)), glass, Transform3D(Basis(), Vector3(-0.6, 3.4, 0.6)))
	var boom := Node3D.new()
	boom.position = Vector3(0.6, 2.4, -1.2)
	boom.rotation.x = 0.7
	root.add_child(boom)
	Toon.add(boom, Toon.box(Vector3(0.6, 0.6, 5.0)), yel, Transform3D(Basis(), Vector3(0, 0, -2.5)))
	var arm := Node3D.new()
	arm.position = Vector3(0, 0, -5.0)
	arm.rotation.x = -1.6
	boom.add_child(arm)
	Toon.add(arm, Toon.box(Vector3(0.5, 0.5, 3.6)), yel, Transform3D(Basis(), Vector3(0, 0, -1.8)))
	Toon.add(arm, Toon.soft_box(Vector3(1.4, 1.0, 1.0), 4.0), dark, Transform3D(Basis(), Vector3(0, -0.3, -3.7)))


# --- Buildings --------------------------------------------------------------------------------

func _building(b: Array) -> void:
	var nm: String = b[0]
	var x0 := float(b[1])
	var z0 := float(b[2])
	var x1 := float(b[3])
	var z1 := float(b[4])
	var floors := int(b[5])
	var tex: String = b[6]
	var sign: String = b[7]
	var h := floors * STOREY + 0.6
	_box(tex, Vector3(x0, 0, z0), Vector3(x1, h, z1), "roof_metal")
	# Parapet and cornice.
	_box("concrete", Vector3(x0 - 0.25, h, z0 - 0.25), Vector3(x1 + 0.25, h + 0.5, z0 + 0.25))
	_box("concrete", Vector3(x0 - 0.25, h, z1 - 0.25), Vector3(x1 + 0.25, h + 0.5, z1 + 0.25))
	_box("concrete", Vector3(x0 - 0.25, h, z0), Vector3(x0 + 0.25, h + 0.5, z1))
	_box("concrete", Vector3(x1 - 0.25, h, z0), Vector3(x1 + 0.25, h + 0.5, z1))
	_solid("Bldg" + nm, Vector3((x0 + x1) * 0.5, h * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, h, z1 - z0))
	# Each face: the one nearest the road gets a shopfront; all get windows.
	var faces := [
		[Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(0, 0, 1)],
		[Vector3(x1, 0, z0), Vector3(x0, 0, z0), Vector3(0, 0, -1)],
		[Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(1, 0, 0)],
		[Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(-1, 0, 0)],
	]
	var best := -1
	var best_d := INF
	for i in 4:
		var mid: Vector3 = (faces[i][0] + faces[i][1]) * 0.5 + faces[i][2] * 6.0
		var p := track.curve.get_closest_point(mid)
		var dd := Vector2(p.x - mid.x, p.z - mid.z).length()
		if dd < best_d:
			best_d = dd
			best = i
	for i in 4:
		var a: Vector3 = faces[i][0]
		var c: Vector3 = faces[i][1]
		var out: Vector3 = faces[i][2]
		var front := i == best and best_d < 30.0
		_facade(a, c, out, floors, front, sign if front else "", nm)


## Windows up a face (a to c, facing `out`); a shopfront on the ground floor if `front`.
func _facade(a: Vector3, c: Vector3, out: Vector3, floors: int, front: bool, sign: String, nm: String) -> void:
	var along := (c - a)
	var len := along.length()
	var d := along / len
	var n := int(len / 4.2)
	if n < 1:
		return
	var pad := (len - n * 4.2) * 0.5
	for f in floors:
		if f == 0 and front:
			continue
		for k in n:
			var m := a + d * (pad + 2.1 + k * 4.2) + out * 0.05
			var y0 := f * STOREY + 1.1
			_window(m, d, out, y0, 1.6, 1.5)
	if not front:
		return
	# Shopfront: big windows either side of a door, an awning and a sign.
	var cols := ["awning_r", "awning_g", "awning_b", "awning_y"]
	var aw: String = cols[absi(hash(nm)) % cols.size()]
	var mid := a + d * len * 0.5 + out * 0.05
	var shop_w := minf(len - 2.0, 16.0)
	_window(mid - d * (shop_w * 0.25 + 0.9), d, out, 0.6, shop_w * 0.5 - 2.2, 2.2)
	_window(mid + d * (shop_w * 0.25 + 0.9), d, out, 0.6, shop_w * 0.5 - 2.2, 2.2)
	var door := mid + out * 0.02
	_quad("dark", door - d * 0.8, door + d * 0.8, door + d * 0.8 + Vector3.UP * 2.6, door - d * 0.8 + Vector3.UP * 2.6)
	# Awning: sloping out from the wall.
	var a0 := mid - d * shop_w * 0.5 + Vector3.UP * 3.3
	var a1 := mid + d * shop_w * 0.5 + Vector3.UP * 3.3
	var o := out * 1.8 + Vector3.DOWN * 0.7
	_quad(aw, a0, a1, a1 + o, a0 + o)
	_quad(aw, a1, a0, a0 + o, a1 + o)
	if sign != "":
		var l := Label3D.new()
		l.text = sign
		l.font_size = 120
		l.pixel_size = 0.011
		l.outline_size = 24
		l.modulate = Color("fff4d8")
		l.outline_modulate = Color("3a2418")
		l.double_sided = false
		var at := mid + out * 0.15 + Vector3.UP * 4.4
		l.transform = Transform3D(Basis.looking_at(-out, Vector3.UP), at)
		add_child(l)


func _window(m: Vector3, d: Vector3, out: Vector3, y0: float, w: float, h: float) -> void:
	var lo := m - d * w * 0.5 + Vector3.UP * y0
	var hi := m + d * w * 0.5 + Vector3.UP * y0
	var up := Vector3.UP * h
	var f := 0.14
	_quad("frame", lo - d * f - Vector3.UP * f, hi + d * f - Vector3.UP * f, hi + d * f + up + Vector3.UP * f, lo - d * f + up + Vector3.UP * f)
	var o := out * 0.03
	_quad("glass", lo + o, hi + o, hi + up + o, lo + up + o)


# --- Landmarks ------------------------------------------------------------------------------

func _landmarks() -> void:
	# Town Hall's clock tower and steps.
	_box("stone", Vector3(238, 0, 22), Vector3(252, 20, 34), "roof_metal")
	_box("concrete", Vector3(237, 20, 21), Vector3(253, 21, 35))
	_box("roof_metal", Vector3(240, 21, 24), Vector3(250, 25, 32))
	for s: float in [0.0]:
		var c := Toon.add(self, Toon.tube(3.0, 3.0, 0.3, 32), _tex_mat("clock"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(245, 16, 34.2 + s)))
		c.name = "Clock"
		var hands := Toon.mat(Color("1b1b1b"), 0.0)
		Toon.add(self, Toon.box(Vector3(0.25, 2.2, 0.1)), hands, Transform3D(Basis(Vector3.BACK, 0.4), Vector3(245, 16.8, 34.45)))
		Toon.add(self, Toon.box(Vector3(0.25, 1.5, 0.1)), hands, Transform3D(Basis(Vector3.BACK, -1.8), Vector3(245.6, 15.8, 34.45)))
	for k in 3:
		_box("concrete", Vector3(232 - k, 0, 47 + k * 0.0), Vector3(258 + k, 0.35 * (3 - k), 48.5 - k * 0.0))
	# Flags either side of the steps.
	for x: float in [228.0, 262.0]:
		_box("dark", Vector3(x - 0.1, 0, 49.5), Vector3(x + 0.1, 9, 49.7))
	# Church steeple.
	_box("plaster", Vector3(137, 0, 304), Vector3(149, 13, 316), "roof_metal")
	var spire := Toon.add(self, Toon.tube(0.0, 6.0, 10.0, 4), _tex_mat("roof_metal"), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(143, 18, 310)))
	spire.name = "Spire"
	_box("dark", Vector3(142.8, 23, 309.8), Vector3(143.2, 26, 310.2))
	_box("dark", Vector3(141.8, 24.6, 309.8), Vector3(144.2, 25.0, 310.2))
	_solid("BldgSteeple", Vector3(143, 6.5, 310), Vector3(12, 13, 12))
	# Sky bridge over the start, from the bank to the hotel.
	_box("rust_plates", Vector3(86, 6.2, 42), Vector3(94, 6.6, 70))
	_box("glass", Vector3(86.1, 6.6, 42), Vector3(93.9, 8.4, 70), "roof_metal")
	_box("roof_metal", Vector3(85.8, 8.4, 42), Vector3(94.2, 8.7, 70))
	var banner := Label3D.new()
	banner.text = "MAIN STREET"
	banner.font_size = 140
	banner.pixel_size = 0.012
	banner.outline_size = 26
	banner.modulate = Color("ffd24d")
	banner.outline_modulate = Color("23201c")
	banner.transform = Transform3D(Basis.looking_at(Vector3.RIGHT, Vector3.UP), Vector3(85.7, 7.5, 56))
	add_child(banner)
	# The plaza: fountain, benches.
	_box("stone", Vector3(30, 0, 76), Vector3(40, 0.7, 86))
	_box("water", Vector3(30.6, 0.0, 76.6), Vector3(39.4, 0.55, 85.4))
	_box("stone", Vector3(34.4, 0, 80.4), Vector3(35.6, 2.4, 81.6))
	for p: Vector2 in [Vector2(27, 73), Vector2(43, 89)]:
		_box("planks", Vector3(p.x - 1.2, 0.4, p.y - 0.3), Vector3(p.x + 1.2, 0.5, p.y + 0.3))
	# Bus shelter on Main Street (south side).
	_box("roof_metal", Vector3(140, 2.7, 71.2), Vector3(148, 2.9, 74))
	_box("glass", Vector3(140, KERB, 73.6), Vector3(148, 2.7, 73.8))
	# The bus depot: parked school buses down the hairpin's middle, and its sign.
	for k in 3:
		var bus := StreetCar.make("bus", Color("f0b31c"))
		bus.transform = Transform3D(Basis(Vector3.UP, PI if k % 2 else 0.0), Vector3(290, 0, 258 + k * 20))
		add_child(bus)
		StreetCar.lights(bus, 0, 0.0, false)
	_box("roof_metal", Vector3(284, 4.2, 248), Vector3(296, 4.5, 318))
	for z: float in [250.0, 284.0, 316.0]:
		_box("dark", Vector3(285, 0, z - 0.15), Vector3(285.3, 4.2, z + 0.15))
		_box("dark", Vector3(294.7, 0, z - 0.15), Vector3(295, 4.2, z + 0.15))
	# The gas station's canopy by the depot.
	_box("white", Vector3(256, 4.6, 300), Vector3(284, 5.2, 318))
	for p: Vector2 in [Vector2(262, 305), Vector2(278, 305), Vector2(262, 313), Vector2(278, 313)]:
		_box("concrete", Vector3(p.x - 0.3, 0, p.y - 0.3), Vector3(p.x + 0.3, 4.6, p.y + 0.3))
		_box("awning_r", Vector3(p.x - 0.5, 0, p.y + 1.0), Vector3(p.x + 0.5, 1.6, p.y + 1.6))
	# Fences round the back lots.
	for f: Array in [[Vector2(-40, 262), Vector2(83, 262)], [Vector2(-40, 262), Vector2(-40, 360)], [Vector2(-40, 360), Vector2(83, 360)]]:
		var a: Vector2 = f[0]
		var b: Vector2 = f[1]
		_slab("dark", Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), 0.08, 1.9, 2.0)
		_slab("dark", Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), 0.08, 0.9, 1.0)
		var steps := int(a.distance_to(b) / 3.0)
		for k in steps + 1:
			var q := a.lerp(b, float(k) / steps)
			_box("dark", Vector3(q.x - 0.06, 0, q.y - 0.06), Vector3(q.x + 0.06, 2.1, q.y + 0.06))


## Street lamps along the sidewalks, every 30 m, sides staggered.
func _lamps() -> void:
	var m := track.points.size()
	var half := track.road_width * 0.5
	var step := track.length() / m
	var every := int(30.0 / step)
	for i in range(0, m, every):
		var s := 1.0 if (i / every) % 2 == 0 else -1.0
		var side := 2 if s > 0.0 else 1
		if not (track.walls[i] & side) or track.is_gap(i):
			continue
		var base := track.edge(i, s, half + 3.6)
		var tip := track.edge(i, s, half + 1.8)
		_box("dark", base + Vector3(-0.1, 0, -0.1), base + Vector3(0.1, 6.0, 0.1))
		_slab("dark", base + Vector3.UP * 5.9, tip + Vector3.UP * 5.9, 0.12, 5.9, 6.05)
		_box("lamp", tip + Vector3(-0.3, 5.6, -0.3), tip + Vector3(0.3, 5.9, 0.3))


## Parked cars in the lots (the same models as the traffic).
func _parked() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var paints := ["3a5fa8", "c23b30", "e4dcc2", "4c7d4a", "2d2f36", "e8a22e", "7a8a96"]
	var spots: Array = []
	for i in 8:
		for j in 2:
			spots.append([Vector2(80 + i * 12.5, 172 + j * 44), 0.0])
	for i in 5:
		spots.append([Vector2(208 + i * 11, 256), 0.0])
	for p: Array in spots:
		if rng.randf() < 0.25:
			continue
		var car := StreetCar.make("sedan" if rng.randf() < 0.75 else "pickup", Color(paints[rng.randi_range(0, paints.size() - 1)]))
		var at: Vector2 = p[0]
		car.transform = Transform3D(Basis(Vector3.UP, (PI if rng.randf() < 0.5 else 0.0) + rng.randf_range(-0.05, 0.05)), Vector3(at.x, 0, at.y))
		add_child(car)
		StreetCar.lights(car, 0, 0.0, false)
		# Parking bay lines.
		_quad("white", Vector3(at.x - 2.9, 0.02, at.y + 3.0), Vector3(at.x - 2.7, 0.02, at.y + 3.0), Vector3(at.x - 2.7, 0.02, at.y - 3.0), Vector3(at.x - 2.9, 0.02, at.y - 3.0))


func _trees() -> void:
	var kinds := ["tree_round", "tree_broad", "tree_tall", "tree_autumn", "tree_dark"]
	var spots := [Vector2(26, 89), Vector2(44, 73), Vector2(-20, 180), Vector2(-5, 210), Vector2(10, 128), Vector2(-28, 222),
		Vector2(20, 196), Vector2(0, 280), Vector2(60, 300), Vector2(300, 90), Vector2(105, 290), Vector2(176, 275), Vector2(-50, 20), Vector2(320, 300)]
	for i in spots.size():
		var q: Vector2 = spots[i]
		var scene := load("res://tracks/street/trees/%s.glb" % kinds[i % kinds.size()]) as PackedScene
		if scene == null:
			continue
		var tr := scene.instantiate() as Node3D
		var s := 1.3 + 0.3 * sin(i * 1.7)
		tr.transform = Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3.ONE * s), Vector3(q.x, 0, q.y))
		add_child(tr)


## Townsfolk on the sidewalks (Arena Cards' people), mostly along Main Street
## and the plaza, idling and watching.
func _people_out() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var m := track.points.size()
	var half := track.road_width * 0.5
	var spots: Array = []
	for i in m:
		var z := track.zones[i]
		var o := float(i) / m * track.length()
		if not (z in ["main", "plaza", "hall", "church"]):
			continue
		if rng.randf() > (0.18 if z == "main" else 0.05):
			continue
		var s := 1.0 if rng.randf() < 0.5 else -1.0
		if not (track.walls[i] & (2 if s > 0.0 else 1)):
			continue
		var at := track.edge(i, s, half + rng.randf_range(1.6, 4.0))
		var look := track.point_at(o)
		spots.append([at, look])
	for n in spots.size():
		var scene := load("res://tracks/street/people/%s.glb" % PEOPLE[n % PEOPLE.size()]) as PackedScene
		if scene == null:
			continue
		var p := scene.instantiate() as Node3D
		var at: Vector3 = spots[n][0]
		var look: Vector3 = spots[n][1]
		var dir := Vector3(look.x - at.x, 0, look.z - at.z).normalized()
		p.transform = Transform3D(Basis.looking_at(-dir, Vector3.UP).scaled(Vector3.ONE * 1.0), at + Vector3.UP * KERB)
		add_child(p)
		var ap := p.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap:
			var names := ap.get_animation_list()
			var pick := ""
			for want: String in ["Wave", "Yes", "Idle", "Idle_Neutral"]:
				for a: String in names:
					if a.ends_with(want) and pick == "":
						pick = a
			if pick == "" and names.size() > 0:
				pick = names[0]
			if pick != "":
				ap.get_animation(pick).loop_mode = Animation.LOOP_LINEAR
				ap.play(pick)
				ap.seek(rng.randf() * 2.0, true)
				ap.speed_scale = rng.randf_range(0.85, 1.15)
				_people.append(ap)
