class_name SeedlingScenery
extends Node3D
## Everything you see round the rocket track, in Project Seedling's look:
## - the ground: a patchwork of the game's biome colours (BIOME_GROUND),
## - the fences: the game's barricades along both edges (wooden stakes and
##   rails; ore barricades in the rocky highlands; the electric fence round
##   the fire vent and the marsh),
## - props from the game per biome (flowers, stumps, mushrooms, boulders,
##   reeds, cacti, pines, giant flowers and pots),
## - the landing site: the Captain's seed-pod ship on its pad by the start,
## - the fire vent that launches you, and the marsh you jump.
## Colours and shapes copied from the game's toon.gd / props.gd / ship.gd /
## structure.gd / breakable.gd (only the numbers: nothing there is changed).

const GROUND := {
	"meadow": Color(0.38, 0.68, 0.27),
	"forest": Color(0.2, 0.52, 0.34),
	"rocky": Color(0.82, 0.7, 0.46),
	"marsh": Color(0.4, 0.46, 0.26),
	"desert": Color(0.95, 0.8, 0.5),
	"snow": Color(0.9, 1.0, 0.9),
	"garden": Color(0.36, 0.74, 0.34),
}
const WOOD := Color(0.86, 0.5, 0.24)
const ROCK := Color(0.66, 0.6, 0.56)
const ROCK_ALT := Color(0.54, 0.56, 0.68)
const CORAL := Color(1.0, 0.5, 0.42)
const SKY_TEAL := Color(0.35, 0.75, 0.9)
const CREAM := Color(1.0, 0.95, 0.84)
const GRASS_DARK := Color(0.33, 0.64, 0.25)
const GRASS_LIGHT := Color(0.42, 0.72, 0.29)
const MUD := Color(0.36, 0.29, 0.17)
const FLOWERS := [Color(1.0, 0.35, 0.55), Color(1.0, 0.85, 0.2), Color(1.0, 1.0, 1.0), Color(0.6, 0.45, 1.0), Color(1.0, 0.55, 0.2)]
const WIRE := Color(0.78, 0.65, 1.0)
## Ground grid cell (m).
const CELL := 4.0

var track: SeedlingTrack
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _multi := {}   # "mesh|color" -> [Mesh, Material, Array[Transform3D]]
var _vent_fire: Array[CPUParticles3D] = []


func build(t: SeedlingTrack) -> void:
	track = t
	_rng.seed = 2611
	_noise.seed = 31
	_noise.frequency = 0.012
	_ground()
	_pebbles()
	_fences()
	_props()
	_landing_site()
	_vent()
	_marsh()
	_sky_clouds()
	_flush()


# --- Ground ------------------------------------------------------------------------

func _ground() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in track.points:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	lo -= Vector2(90, 90)
	hi += Vector2(90, 90)
	var nx := int((hi.x - lo.x) / CELL) + 1
	var nz := int((hi.y - lo.y) / CELL) + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz:
		for i in nx:
			var x := lo.x + i * CELL
			var z := lo.y + j * CELL
			var c := _ground_color(x, z)
			st.set_color(c)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(x, -0.02, z))
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			for v in [a, a + 1, a + nx + 1, a, a + nx + 1, a + nx]:
				st.add_index(v)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	# Beyond the patchwork: meadow to the horizon.
	var far := PlaneMesh.new()
	far.size = Vector2(1600, 1600)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = GROUND.meadow
	fm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	fm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var fmi := MeshInstance3D.new()
	fmi.mesh = far
	fmi.material_override = fm
	fmi.position = Vector3((lo.x + hi.x) * 0.5, -0.06, (lo.y + hi.y) * 0.5)
	add_child(fmi)


func _ground_color(x: float, z: float) -> Color:
	var w := _noise.get_noise_2d(x, z) * 60.0
	var b := SeedlingTrack.biome_at(SeedlingTrack.to_napkin(Vector3(x, 0, z)), w)
	var c: Color = GROUND[b]
	# Gentle mottling, like the game's terrain.
	return c.lightened(maxf(_noise.get_noise_2d(x * 3.0, z * 3.0), 0.0) * 0.12).darkened(maxf(-_noise.get_noise_2d(x * 3.0 + 50.0, z * 3.0), 0.0) * 0.1)


# --- Pebbles -------------------------------------------------------------------------

## The game's path stones (path_view.gd: flat 9-sided stepping stones in
## lightened rock), a bit bigger, lining both edges of the trail with a few
## strays scattered in the dirt.
func _pebbles() -> void:
	var stone := CylinderMesh.new()
	stone.top_radius = 0.26
	stone.bottom_radius = 0.3
	stone.height = 0.08
	stone.radial_segments = 9
	stone.rings = 1
	var shades: Array[Color] = []
	for k in 4:
		shades.append(ROCK.lightened(0.15 + k * 0.06))
	var m := track.points.size()
	var half := track.road_width * 0.5
	for i in m:
		if track.is_gap(i) or track.is_gap((i + 1) % m):
			continue
		var a := track.points[i]
		var b := track.points[(i + 1) % m]
		var seg := a.distance_to(b)
		var n := maxi(int(seg / 0.75), 1)
		for s in n:
			var t := (s + _rng.randf()) / n
			var c := a.lerp(b, t)
			var r := track.rights[i].lerp(track.rights[(i + 1) % m], t)
			for side: float in [-1.0, 1.0]:
				var lane := side * (half - 0.35 - _rng.randf() * 0.7)
				_stone(stone, shades, c + r * lane, 1.8)
		if _rng.randf() < 0.35:
			_stone(stone, shades, a + track.rights[i] * _rng.randf_range(-half + 2.0, half - 2.0), 1.1)


func _stone(mesh: Mesh, shades: Array[Color], p: Vector3, size: float) -> void:
	var sc := size * _rng.randf_range(0.85, 1.15)
	var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, 1.0, sc * 0.85))
	_put("stone", mesh, shades[_rng.randi() % shades.size()], Transform3D(basis, p + Vector3.UP * 0.05))


# --- Fences --------------------------------------------------------------------------

## Along both edges: per sample, a run of the zone's barricade.
func _fences() -> void:
	var m := track.points.size()
	var half := track.road_width * 0.5 + 0.5
	for i in m:
		var k := (i + 1) % m
		if track.walls[i] == 0 or track.walls[k] == 0 or track.is_gap(i) or track.is_gap(k):
			continue
		var zone := track.zones[i]
		var near_gap := absf(float(i) / m * track.length() - track.gap_from) < 40.0 or absf(float(i) / m * track.length() - track.gap_to) < 25.0
		for s: float in [-1.0, 1.0]:
			var a := track.points[i] + track.rights[i] * half * s
			var b := track.points[k] + track.rights[k] * half * s
			if near_gap or zone == "launch":
				_electric(a, b, i)
			elif zone == "rocky":
				_barricade(a, b, i, Color(0.5, 0.48, 0.5), Color(0.85, 0.5, 0.25))
			else:
				_barricade(a, b, i, WOOD.darkened(0.15), WOOD.lightened(0.1))


## The game's barricade: sharpened stakes of two heights, two rails.
func _barricade(a: Vector3, b: Vector3, i: int, stake: Color, rail: Color) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.01:
		return
	var yaw := atan2(d.x, d.z)
	var steps := maxi(int(round(len / 0.52)), 1)
	for s in steps:
		var p := a.lerp(b, (s + 0.5) / steps)
		var tall := (i * 3 + s) % 2 == 1
		var h := 1.43 if tall else 1.25
		var tilt := 0.06 - ((i + s) % 3) * 0.06
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, tilt)
		_put("stake", Toon.tube(0.06, 0.16, 1.0, 8), stake, Transform3D(basis.scaled(Vector3(1, h, 1)), p + Vector3.UP * h * 0.5))
	for y: float in [0.4, 0.85]:
		var basis := Basis(Vector3.UP, yaw)
		_put("rail", Toon.box(Vector3(0.2, 0.16, 1.0)), rail, Transform3D(basis.scaled(Vector3(1, 1, len + 0.05)), (a + b) * 0.5 + Vector3.UP * y))


## The game's electric fence: posts every ~1.4 m and three glowing wires.
func _electric(a: Vector3, b: Vector3, i: int) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.01:
		return
	var yaw := atan2(d.x, d.z)
	if i % 1 == 0:
		_put("post", Toon.tube(0.08, 0.1, 1.0, 8), Color(0.42, 0.36, 0.3), Transform3D(Basis().scaled(Vector3(1, 1.5, 1)), a + Vector3.UP * 0.75))
	for level: float in [0.45, 0.85, 1.2]:
		_put("wire", Toon.box(Vector3(0.05, 0.05, 1.0)), WIRE, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1, 1, len + 0.02)), (a + b) * 0.5 + Vector3.UP * level), true)


## Queue a mesh instance for a shared MultiMesh (one per mesh + colour).
func _put(key: String, mesh: Mesh, col: Color, xf: Transform3D, glow := false) -> void:
	var id := "%s|%s" % [key, col.to_html()]
	if not _multi.has(id):
		var mat: Material
		if glow:
			var g := StandardMaterial3D.new()
			g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			g.albedo_color = col
			mat = g
		else:
			mat = Toon.mat(col, 2.0)
		_multi[id] = [mesh, mat, []]
	(_multi[id][2] as Array).append(xf)


func _flush() -> void:
	for id: String in _multi:
		var e: Array = _multi[id]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = e[0]
		var xfs: Array = e[2]
		mm.instance_count = xfs.size()
		for n in xfs.size():
			mm.set_instance_transform(n, xfs[n])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = id.get_slice("|", 0).capitalize()
		mmi.multimesh = mm
		mmi.material_override = e[1]
		add_child(mmi)
	_multi.clear()


# --- Props ---------------------------------------------------------------------------

func _props() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in track.points:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	lo -= Vector2(70, 70)
	hi += Vector2(70, 70)
	var ship := _ship_spot()
	var placed := 0
	var tries := 0
	while placed < 1100 and tries < 14000:
		tries += 1
		var x := _rng.randf_range(lo.x, hi.x)
		var z := _rng.randf_range(lo.y, hi.y)
		var p := Vector3(x, 0, z)
		if _track_dist(p) < track.road_width * 0.5 + 3.5:
			continue
		if Vector2(x - ship.x, z - ship.z).length() < 16.0:
			continue
		var b := SeedlingTrack.biome_at(SeedlingTrack.to_napkin(p), _noise.get_noise_2d(x, z) * 60.0)
		if b == "marsh" and _in_marsh_pool(p):
			continue
		_prop(b, p)
		placed += 1


func _track_dist(p: Vector3) -> float:
	var best := INF
	for q in track.points:
		best = minf(best, Vector2(p.x - q.x, p.z - q.z).length_squared())
	return sqrt(best)


func _prop(biome: String, p: Vector3) -> void:
	var r := _rng.randf()
	var yaw := _rng.randf() * TAU
	match biome:
		"meadow":
			if r < 0.75:
				_flower(p, _rng.randf_range(0.8, 1.6))
			else:
				_boulder(p, _rng.randf_range(0.8, 1.8))
		"forest":
			if r < 0.4:
				_mushroom(p, _rng.randf_range(0.5, 1.0))
			elif r < 0.75:
				_stump(p, _rng.randf_range(0.8, 1.6))
			else:
				_log(p, yaw)
		"rocky":
			_boulder(p, _rng.randf_range(1.0, 3.2))
		"marsh":
			_reeds(p)
		"desert":
			if r < 0.6:
				_cactus(p, _rng.randf_range(0.45, 0.8))
			else:
				_rock(p, _rng.randf_range(1.0, 2.2), true)
		"snow":
			if r < 0.65:
				_pine(p, _rng.randf_range(5.0, 9.0))
			else:
				_rock(p, _rng.randf_range(1.0, 2.0), false)
		"garden":
			if r < 0.7:
				_giant_flower(p, _rng.randf_range(5.0, 9.0))
			else:
				_pot(p, _rng.randf_range(1.6, 2.6))


func _mesh(mesh: Mesh, col: Color, xf: Transform3D) -> void:
	_put("p%d" % mesh.get_instance_id(), mesh, col, xf)


## Shared prop meshes (MultiMesh keys go by mesh, so reuse them).
var _meshes := {}
func _m(key: String, make: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = make.call()
	return _meshes[key]


func _flower(p: Vector3, s: float) -> void:
	var stem := _m("fstem", func() -> Mesh: return Toon.tube(0.04, 0.05, 1.0, 6))
	var head := _m("fhead", func() -> Mesh: return Toon.ball(0.22, 6, 10))
	for k in 3:
		var q := p + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
		var h := s * _rng.randf_range(0.7, 1.1)
		_mesh(stem, GRASS_DARK, Transform3D(Basis().scaled(Vector3(1, h, 1)), q + Vector3.UP * h * 0.5))
		_mesh(head, FLOWERS[_rng.randi() % FLOWERS.size()], Transform3D(Basis().scaled(Vector3(1, 0.6, 1) * s), q + Vector3.UP * h))


func _boulder(p: Vector3, r: float) -> void:
	var m := _m("boulder", func() -> Mesh: return Toon.ball(1.0, 8, 14))
	var c := ROCK.lerp(ROCK_ALT, _rng.randf())
	_mesh(m, c, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(r, r * 0.8, r)), p + Vector3.UP * r * 0.45))


func _stump(p: Vector3, r: float) -> void:
	var m := _m("stump", func() -> Mesh: return Toon.tube(0.9, 1.0, 1.0, 14))
	var top := _m("stumptop", func() -> Mesh: return Toon.tube(1.0, 1.0, 1.0, 14))
	var h := r * 0.9
	_mesh(m, WOOD, Transform3D(Basis().scaled(Vector3(r, h, r)), p + Vector3.UP * h * 0.5))
	_mesh(top, WOOD.lightened(0.3), Transform3D(Basis().scaled(Vector3(r * 0.85, 0.06, r * 0.85)), p + Vector3.UP * (h + 0.01)))


func _mushroom(p: Vector3, r: float) -> void:
	var stem := _m("mstem", func() -> Mesh: return Toon.tube(0.8, 1.0, 1.0, 12))
	var cap := _m("mcap", func() -> Mesh: return Toon.ball(1.0, 8, 16))
	var h := r * 3.0
	_mesh(stem, Color(0.96, 0.92, 0.8), Transform3D(Basis().scaled(Vector3(r, h, r)), p + Vector3.UP * h * 0.5))
	var cr := r * 3.2
	_mesh(cap, Color(0.95, 0.35, 0.3), Transform3D(Basis().scaled(Vector3(cr, cr * 0.45, cr)), p + Vector3.UP * h))


func _log(p: Vector3, yaw: float) -> void:
	var m := _m("log", func() -> Mesh: return Toon.tube(1.0, 1.0, 1.0, 12))
	var r := _rng.randf_range(0.5, 0.8)
	var l := _rng.randf_range(3.0, 5.0)
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI * 0.5)
	_mesh(m, WOOD.darkened(0.15), Transform3D(b.scaled(Vector3(r, l, r)), p + Vector3.UP * r * 0.8))


func _reeds(p: Vector3) -> void:
	var m := _m("reed", func() -> Mesh: return Toon.tube(0.03, 0.05, 1.0, 6))
	var tip := _m("reedtip", func() -> Mesh: return Toon.ball(1.0, 6, 8))
	var h := _rng.randf_range(1.6, 2.6)
	for k in 3:
		var q := p + Vector3(cos(k * 2.1) * 0.3, 0, sin(k * 2.1) * 0.3)
		var hk := h * (1.0 - k * 0.15)
		_mesh(m, Color(0.42, 0.5, 0.24), Transform3D(Basis(Vector3.FORWARD, 0.12 * (k - 1)).scaled(Vector3(1, hk, 1)), q + Vector3.UP * hk * 0.5))
		_mesh(tip, Color(0.45, 0.3, 0.18), Transform3D(Basis().scaled(Vector3(0.12, 0.35, 0.12)), q + Vector3.UP * hk))


func _cactus(p: Vector3, r: float) -> void:
	var body := _m("cactus", func() -> Mesh: return Toon.tube(0.85, 1.0, 1.0, 12))
	var ball := _m("cactustop", func() -> Mesh: return Toon.ball(1.0, 8, 12))
	var h := r * 5.0
	var g := Color(0.36, 0.62, 0.36)
	_mesh(body, g, Transform3D(Basis().scaled(Vector3(r, h, r)), p + Vector3.UP * h * 0.5))
	_mesh(ball, g, Transform3D(Basis().scaled(Vector3.ONE * r * 0.86), p + Vector3.UP * h))
	for side: float in [-1.0, 1.0]:
		_mesh(ball, Color(0.42, 0.68, 0.4), Transform3D(Basis().scaled(Vector3(r * 0.5, r * 1.3, r * 0.5)), p + Vector3(side * r * 1.2, h * (0.55 if side > 0 else 0.4), 0)))


func _rock(p: Vector3, r: float, sandy: bool) -> void:
	var m := _m("srock", func() -> Mesh: return Toon.ball(1.0, 8, 12))
	_mesh(m, Color(0.86, 0.6, 0.38) if sandy else Color(0.6, 0.66, 0.78), Transform3D(Basis().scaled(Vector3(r, r * (1.3 if sandy else 0.8), r * 0.85)), p + Vector3.UP * r * 0.5))
	if not sandy:
		_mesh(m, Color(0.95, 0.97, 1.0), Transform3D(Basis().scaled(Vector3(r * 0.8, r * 0.35, r * 0.7)), p + Vector3.UP * r * 1.05))


func _pine(p: Vector3, h: float) -> void:
	var trunk := _m("ptrunk", func() -> Mesh: return Toon.tube(0.8, 1.0, 1.0, 8))
	var cone := _m("pcone", func() -> Mesh: return Toon.tube(0.05, 1.0, 1.0, 12))
	_mesh(trunk, WOOD.darkened(0.3), Transform3D(Basis().scaled(Vector3(0.35, h * 0.4, 0.35)), p + Vector3.UP * h * 0.2))
	for k in 3:
		var cr := h * (0.34 - k * 0.07)
		var col := Color(0.24, 0.45, 0.4).lerp(Color(0.92, 0.96, 1.0), 0.15 + k * 0.28)
		_mesh(cone, col, Transform3D(Basis().scaled(Vector3(cr, h * 0.34, cr)), p + Vector3.UP * h * (0.42 + k * 0.21)))


func _giant_flower(p: Vector3, h: float) -> void:
	var stem := _m("gstem", func() -> Mesh: return Toon.tube(0.7, 1.0, 1.0, 10))
	var petal := _m("gpetal", func() -> Mesh: return Toon.ball(1.0, 8, 14))
	_mesh(stem, Color(0.3, 0.62, 0.28), Transform3D(Basis().scaled(Vector3(0.35, h, 0.35)), p + Vector3.UP * h * 0.5))
	var col: Color = FLOWERS[_rng.randi() % FLOWERS.size()]
	var s := h * 0.32
	for k in 6:
		var a := TAU * k / 6.0
		_mesh(petal, col, Transform3D(Basis(Vector3.UP, -a).scaled(Vector3(1.0, 0.14, 0.7) * s), p + Vector3(cos(a) * 1.2 * s, h, sin(a) * 1.2 * s)))
	_mesh(petal, Color(1.0, 0.82, 0.3), Transform3D(Basis().scaled(Vector3(0.8, 0.22, 0.8) * s), p + Vector3.UP * (h + 0.04)))


func _pot(p: Vector3, r: float) -> void:
	var m := _m("pot", func() -> Mesh: return Toon.tube(1.25, 1.0, 1.0, 16))
	var rim := _m("potrim", func() -> Mesh: return Toon.tube(1.0, 1.0, 1.0, 16))
	var h := r * 2.0
	_mesh(m, Color(0.8, 0.45, 0.32), Transform3D(Basis().scaled(Vector3(r, h, r)), p + Vector3.UP * h * 0.5))
	_mesh(rim, Color(0.86, 0.52, 0.38), Transform3D(Basis().scaled(Vector3(r * 1.35, 0.5, r * 1.35)), p + Vector3.UP * h))


# --- Landing site --------------------------------------------------------------------

## Where the ship stands: just off the left of the start line (outside the loop).
func _ship_spot() -> Vector3:
	var t := track.transform_at(8.0)
	var left := -(track.to_local(t.origin + t.basis.x) - track.to_local(t.origin)).normalized()
	return track.to_local(t.origin) + left * (track.road_width * 0.5 + 9.0)


## The Captain's ship as the game builds it (ship.gd), twice the size: a
## cream seed-pod capsule with a coral band and a porthole, three splayed
## legs and a sprout antenna, on its landing pad.
func _landing_site() -> void:
	var root := Node3D.new()
	root.name = "Ship"
	add_child(root)
	root.position = _ship_spot()
	root.rotation.y = _rng.randf() * TAU
	root.scale = Vector3.ONE * 2.0
	Toon.add(root, Toon.tube(3.2, 3.3, 0.14, 40), Toon.mat(Color(0.62, 0.66, 0.74), 2.0), Transform3D(Basis(), Vector3(0, 0.07, 0)))
	Toon.add(root, Toon.capsule(1.35, 4.2), Toon.mat(CREAM), Transform3D(Basis(), Vector3(0, 2.9, 0)))
	Toon.add(root, Toon.tube(1.39, 1.39, 0.45, 24), Toon.mat(CORAL), Transform3D(Basis(), Vector3(0, 2.3, 0)))
	Toon.add(root, Toon.ball(0.5), Toon.mat(SKY_TEAL.lightened(0.2), 2.0, 0.6), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(1.2, 3.5, 0)))
	for i in 3:
		var a := TAU * float(i) / 3.0 + PI / 3.0
		var dir := Vector3(cos(a), 0, sin(a))
		Toon.add(root, Toon.tube(0.14, 0.2, 2.0, 10), Toon.mat(Color(0.5, 0.52, 0.6)),
			Transform3D(Basis(dir.cross(Vector3.UP).normalized(), 0.45), dir * 1.6 + Vector3.UP * 0.95))
	Toon.add(root, Toon.tube(0.06, 0.1, 0.9, 8), Toon.mat(GRASS_DARK), Transform3D(Basis(), Vector3(0, 5.6, 0)))
	for side: float in [-1.0, 1.0]:
		var leaf := Toon.ball(0.4, 8, 12)
		Toon.add(root, leaf, Toon.mat(GRASS_LIGHT), Transform3D(Basis(Vector3.BACK, -side * 0.5).scaled(Vector3(1, 0.4, 1)), Vector3(side * 0.35, 6.1, 0)))
	# The landing pad doesn't move karts; the hull is solid.
	var body := StaticBody3D.new()
	body.set_meta("surface", "wall")
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.5
	cyl.height = 5.5
	cs.shape = cyl
	cs.position.y = 2.75
	body.add_child(cs)
	root.add_child(body)


# --- Fire vent and marsh -------------------------------------------------------------

## The fire vent on the road before the jump (the rocky highlands' vents):
## a ring of rocks round a glowing mouth across the road.
func _vent() -> void:
	var off := track.gap_from - SeedlingTrack.VENT_BACK + SeedlingTrack.VENT_LEN * 0.5
	var t := track.global_transform.affine_inverse() * track.transform_at(off)
	var root := Node3D.new()
	root.name = "Vent"
	root.transform = t
	root.position.y = track.point_at(off).y
	add_child(root)
	var w := track.road_width
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.55, 0.15)
	Toon.add(root, Toon.box(Vector3(w - 2.0, 0.06, SeedlingTrack.VENT_LEN - 1.6)), glow, Transform3D(Basis(), Vector3(0, -0.2, 0)))
	var crack := StandardMaterial3D.new()
	crack.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crack.albedo_color = Color(1.0, 0.85, 0.3)
	for k in 5:
		Toon.add(root, Toon.box(Vector3(w - 3.0, 0.08, 0.25)), crack, Transform3D(Basis(), Vector3(0, -0.15, -2.0 + k)))
	var rock := Toon.mat(Color(0.48, 0.42, 0.4), 2.0)
	for k in 22:
		var a := TAU * k / 22.0
		var p := Vector3(cos(a) * (w * 0.5 - 0.6), 0.1, sin(a) * (SeedlingTrack.VENT_LEN * 0.5 - 0.3))
		if absf(p.x) < w * 0.5 - 1.8 and absf(p.z) < 1.0:
			continue
		Toon.add(root, Toon.ball(0.45, 6, 8), rock, Transform3D(Basis().scaled(Vector3(1, 0.45, 1)), p))
	# Fire, puffing a little all the time and roaring when it launches someone.
	for side: float in [-1.0, 0.0, 1.0]:
		var f := CPUParticles3D.new()
		f.amount = 40
		f.lifetime = 0.9
		f.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		f.emission_box_extents = Vector3(2.0, 0.1, 1.6)
		f.direction = Vector3.UP
		f.spread = 12.0
		f.initial_velocity_min = 2.0
		f.initial_velocity_max = 4.0
		f.gravity = Vector3(0, 2.0, 0)
		f.scale_amount_min = 0.6
		f.scale_amount_max = 1.2
		var curve := Curve.new()
		curve.add_point(Vector2(0, 1))
		curve.add_point(Vector2(1, 0))
		f.scale_amount_curve = curve
		var grad := Gradient.new()
		grad.set_color(0, Color(1.0, 0.82, 0.3))
		grad.set_color(1, Color(1.0, 0.3, 0.1, 0.0))
		f.color_ramp = grad
		var ball := Toon.ball(0.35, 6, 8)
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.vertex_color_use_as_albedo = true
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ball.material = pm
		f.mesh = ball
		f.position = Vector3(side * (w * 0.3), 0, 0)
		root.add_child(f)
		_vent_fire.append(f)


## Someone's been launched: the vent roars.
func vent_burst() -> void:
	for f in _vent_fire:
		f.initial_velocity_min = 9.0
		f.initial_velocity_max = 15.0
		f.amount = 40
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(func() -> void:
		for f in _vent_fire:
			f.initial_velocity_min = 2.0
			f.initial_velocity_max = 4.0)


## The marsh between the two flames: a sunk pool of mud and murky water.
func _marsh() -> void:
	var a := track.point_at(track.gap_from - 2.0)
	var b := track.point_at(track.gap_to + 2.0)
	var mid := (a + b) * 0.5
	var along := Vector2(b.x - a.x, b.z - a.z)
	var basis := Basis(Vector3.UP, atan2(along.x, along.y))
	var mud := Toon.mat(MUD, 0.0)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.32, 0.4, 0.26, 0.85)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.metallic_specular = 0.7
	water.roughness = 0.15
	var size := Vector3(track.road_width + 26.0, 0.05, along.length() + 6.0)
	Toon.add(self, Toon.box(size), mud, Transform3D(basis, mid + Vector3.UP * 0.0))
	Toon.add(self, Toon.box(size * Vector3(0.8, 1.0, 0.86)), water, Transform3D(basis, mid + Vector3.UP * 0.03))
	_marsh_pool = [mid, basis, size]


var _marsh_pool: Array = []
func _in_marsh_pool(p: Vector3) -> bool:
	if _marsh_pool.is_empty():
		var a := track.point_at(track.gap_from - 2.0)
		var b := track.point_at(track.gap_to + 2.0)
		var along := Vector2(b.x - a.x, b.z - a.z)
		_marsh_pool = [(a + b) * 0.5, Basis(Vector3.UP, atan2(along.x, along.y)), Vector3(track.road_width + 26.0, 0.05, along.length() + 6.0)]
	var local: Vector3 = (_marsh_pool[1] as Basis).inverse() * (p - (_marsh_pool[0] as Vector3))
	var s: Vector3 = _marsh_pool[2]
	return absf(local.x) < s.x * 0.5 + 1.0 and absf(local.z) < s.z * 0.5 + 1.0


# --- Clouds --------------------------------------------------------------------------

var _clouds: Node3D

## Big puffy toon clouds in a ring well beyond the track (the sky shader has
## thinner ones higher up): clusters of balls with flat-ish bottoms, white on
## top and lavender underneath, that drift slowly round.
func _sky_clouds() -> void:
	_clouds = Node3D.new()
	_clouds.name = "Clouds"
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in track.points:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	var mid := (lo + hi) * 0.5
	_clouds.position = Vector3(mid.x, 0, mid.y)
	add_child(_clouds)
	var top := Toon.mat(Color(1.0, 1.0, 1.0), 4.0, 0.0, 0.15, 0.2)
	var under := Toon.mat(Color(0.84, 0.87, 0.98), 4.0, 0.0, 0.1, 0.2)
	var ball := Toon.ball(1.0, 10, 18)
	var count := 16
	for c in count:
		var a := TAU * (c + _rng.randf_range(-0.3, 0.3)) / count
		var r := _rng.randf_range(420.0, 600.0)
		var cloud := Node3D.new()
		cloud.position = Vector3(cos(a) * r, _rng.randf_range(95.0, 190.0), sin(a) * r)
		cloud.rotation.y = -a + PI * 0.5   # long side faces the track
		var s := _rng.randf_range(1.4, 2.5)
		cloud.scale = Vector3.ONE * s
		_clouds.add_child(cloud)
		var puffs := _rng.randi_range(5, 8)
		var width := puffs * 9.0
		for k in puffs:
			var t := (k + 0.5) / puffs - 0.5
			var pr := (1.0 - absf(t) * 1.3) * _rng.randf_range(13.0, 19.0)   # biggest in the middle
			var p := Vector3(t * width, pr * 0.35 + _rng.randf_range(-1.5, 2.5), _rng.randf_range(-5.0, 5.0))
			Toon.add(cloud, ball, top, Transform3D(Basis().scaled(Vector3.ONE * pr), p))
		# The flat lavender underside.
		Toon.add(cloud, ball, under, Transform3D(Basis().scaled(Vector3(width * 0.62, 5.0, 12.0)), Vector3(0, 0, 0)))


func _process(delta: float) -> void:
	if _clouds:
		_clouds.rotation.y += delta * 0.004
