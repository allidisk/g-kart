class_name HeistScenery
extends Node3D
## Everything you see on Heist Highway, in Project Echo's museum look
## (its Frutiger Aero shaders and colours, copied into tracks/heist/echo):
## - the road per zone (tiles indoors, steel ramp, roof deck, lot tarmac),
## - the museum: tiled floor, glossy ceiling, aqua-swoosh hall walls with
##   glowing skirting, ceiling lamps, exhibits in glass bubbles on stands,
##   paintings; the outside walls with aurora windows and the doors,
## - the rooftop: glass railings, air-con units, skylights, an antenna and
##   two sweeping searchlights,
## - the parking lot: tarmac, lamp posts, parked cars in their bays,
##   barriers,
## - a night sky (moon, stars, aurora) and night lighting.

const ROAD := preload("res://tracks/heist/heist_road.gdshader")
const SKY := preload("res://tracks/heist/heist_sky.gdshader")
const WALL := preload("res://tracks/heist/echo/aero_wall.gdshader")
const FLOOR := preload("res://tracks/heist/echo/aero_floor.gdshader")
const WINDOW := preload("res://tracks/heist/echo/aero_window.gdshader")
const STYLE := {"hall": 0, "ramp": 1, "roof": 2, "lot": 3}
## Echo's palette (aero.gd / decor.gd).
const AQUA := Color(0.25, 0.85, 0.95)
const LEAF := Color(0.35, 0.78, 0.2)
const WHITE := Color(0.96, 1.0, 1.0)
const GOLD := Color(1.0, 0.76, 0.2)
const DEEP := Color(0.03, 0.16, 0.3)
const CEILING := Color(0.8, 0.93, 1.0)
## Sizes of the plain boxes the artifacts become to sonar (crown, mask, egg,
## chalice, gem, bust; as in Project Echo, where the blind only ever "see" an
## exhibit as its plain stand-in shape).
const SONAR_BOXES := [Vector3(0.95, 0.6, 0.95), Vector3(0.8, 1.0, 0.45), Vector3(0.75, 0.95, 0.75),
	Vector3(0.65, 0.8, 0.65), Vector3(0.8, 1.05, 0.8), Vector3(0.85, 1.05, 0.85)]
## Exhibit colours (exhibit.gd).
const GEMS := [Color(1.0, 0.8, 0.2), Color(0.3, 0.85, 0.45), Color(0.9, 0.15, 0.25), Color(0.82, 0.88, 0.92),
	Color(0.95, 0.92, 0.8), Color(0.85, 0.95, 1.0), Color(0.62, 0.4, 0.2), Color(0.6, 0.85, 1.0)]
const CAR_COLORS := [Color(0.2, 0.55, 0.95), Color(0.95, 0.3, 0.3), Color(0.96, 0.96, 0.98), Color(0.25, 0.25, 0.3),
	Color(0.35, 0.78, 0.2), Color(1.0, 0.76, 0.2), Color(0.6, 0.62, 0.68), Color(0.25, 0.85, 0.95)]
## Floor / roof grid cell (m).
const CELL := 2.0
## Space between the road edge and the hall walls (m).
const HALL_SIDE := HeistTrack.HALL_SIDE

var track: HeistTrack
var _rng := RandomNumberGenerator.new()
var _grid := {}        # Vector2i -> Array[int] of sample indices (8 m cells)
var _multi := {}       # MultiMesh batches: id -> [mesh, material, Array[Transform3D]]
var _blink: Array[MeshInstance3D] = []
var _beams: Array[Node3D] = []
var _t := 0.0
## Sonar easter egg: the artifacts, their plain stand-in boxes, and which is showing.
var _artifacts: Array[Node3D] = []
var _boxes: Array[MeshInstance3D] = []
var _box_mat: Material
var _sonar_on := false


func build(t: HeistTrack) -> void:
	track = t
	_rng.seed = 7311
	add_to_group("sonar_swap")   # (ItemFx: the artifacts-to-boxes easter egg)
	_index()
	_environment()
	_roads()
	_floor_and_roof()
	_facade()
	_halls()
	_exhibits()
	_rooftop()
	_lot()
	_city()
	_flush()


# --- Helpers ---------------------------------------------------------------------------

func _index() -> void:
	for i in track.points.size():
		var p := track.points[i]
		var key := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
		if not _grid.has(key):
			_grid[key] = []
		(_grid[key] as Array).append(i)


## Nearest sample to `p` (flat distance) within ~16 m: [index, distance].
## zone_filter: only samples in these zones ([] = any).
func _nearest(p: Vector3, zone_filter: Array = []) -> Array:
	var key := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
	var best := -1
	var bd := INF
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var k := key + Vector2i(dx, dz)
			if not _grid.has(k):
				continue
			for i: int in _grid[k]:
				if not zone_filter.is_empty() and not zone_filter.has(track.zones[i]):
					continue
				var q := track.points[i]
				var d := Vector2(p.x - q.x, p.z - q.z).length()
				if d < bd:
					bd = d
					best = i
	return [best, bd]


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv := false) -> void:
	var n := (d - a).cross(b - a).normalized()   # (Godot: clockwise faces front)
	var vs := [a, b, c, a, c, d]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
	for k in 6:
		st.set_normal(n)
		if uv:
			st.set_uv(uvs[k])
		st.add_vertex(vs[k])


func _commit(st: SurfaceTool, mat: Material, node_name: String) -> MeshInstance3D:
	var mesh := st.commit()
	if mesh.get_surface_count() == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	# (No shadows from the building's big surfaces: the moon's shadow map is
	# far too coarse over the whole museum, and blocks across karts and floor.)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _shader(s: Shader, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


func _glow(c: Color, energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * energy
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _glass(c: Color, alpha := 0.22) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.03
	m.metallic_specular = 0.9
	m.rim_enabled = true
	m.rim = 1.0
	m.rim_tint = 0.1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Queue an instance for a shared MultiMesh (one per mesh + colour).
func _put(key: String, mesh: Mesh, mat: Material, xf: Transform3D) -> void:
	var id := "%s|%d" % [key, mat.get_instance_id()]
	if not _multi.has(id):
		_multi[id] = [mesh, mat, []]
	(_multi[id][2] as Array).append(xf)


func _flush() -> void:
	for id: String in _multi:
		var e: Array = _multi[id]
		var xfs: Array = e[2]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = e[0]
		mm.instance_count = xfs.size()
		for n in xfs.size():
			mm.set_instance_transform(n, xfs[n])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = id.get_slice("|", 0).capitalize()
		mmi.multimesh = mm
		mmi.material_override = e[1]
		add_child(mmi)
	_multi.clear()


# --- Night -----------------------------------------------------------------------------

func _environment() -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			if env and env.sky:
				env.sky.sky_material = _shader(SKY)
			env.ambient_light_color = Color(0.42, 0.5, 0.68)
			env.ambient_light_energy = 0.65
			env.glow_enabled = true
			env.glow_intensity = 0.35
			env.glow_bloom = 0.0
			env.glow_hdr_threshold = 1.2
		elif n is DirectionalLight3D:
			# Moonlight: cool and dim. Kept steep like the other tracks' sun (a low
			# light grazes the karts' round shapes and their shadows go blocky);
			# the moon drawn in the sky needn't match it exactly.
			var moon := n as DirectionalLight3D
			moon.light_color = Color(0.6, 0.7, 1.0)
			moon.light_energy = 0.42
			moon.rotation_degrees = Vector3(-60, 150, 0)
			moon.shadow_normal_bias = 2.0
			moon.shadow_blur = 1.5


# --- Roads -----------------------------------------------------------------------------

func _roads() -> void:
	var sts := {}
	var m := track.points.size()
	var half := track.road_width * 0.5
	var along := 0.0
	var cross := HeistTrack.napkin(HeistTrack.CROSSING.x, HeistTrack.CROSSING.y)
	for i in m:
		var k := (i + 1) % m
		var seg := track.points[i].distance_to(track.points[k])
		if track.is_gap(i) or track.is_gap(k):
			along += seg
			continue
		var z := track.zones[i]
		if z == "hall":
			along += seg
			continue   # (the halls draw their own square floor)
		if not STYLE.has(z):
			z = "roof"
		if not sts.has(z):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			sts[z] = st
		var s: SurfaceTool = sts[z]
		# (At the crossroads the north-south road sits a hair higher: no flicker.)
		var lift := PackedFloat32Array([0.03, 0.03])
		for e in 2:
			var j := i if e == 0 else k
			var p := track.points[j]
			if Vector2(p.x - cross.x, p.z - cross.z).length() < half + 4.0:
				var fwd := track.points[(j + 1) % m] - track.points[(j - 1 + m) % m]
				if absf(fwd.z) > absf(fwd.x):
					lift[e] = 0.05
		var a := track.points[i] + Vector3.UP * lift[0]
		var b := track.points[k] + Vector3.UP * lift[1]
		var ri := track.rights[i] * half
		var rk := track.rights[k] * half
		var vs := [a - ri, b - rk, b + rk, a - ri, b + rk, a + ri]
		var uvs := [Vector2(0, along), Vector2(0, along + seg), Vector2(1, along + seg), Vector2(0, along), Vector2(1, along + seg), Vector2(1, along)]
		for v in 6:
			s.set_normal(Vector3.UP)
			s.set_uv(uvs[v])
			s.add_vertex(vs[v])
		along += seg
	for z: String in sts:
		var mi := _commit(sts[z], _shader(ROAD, {"style": STYLE[z], "road_width": track.road_width}), "Road_" + z)
		if mi:
			mi.material_override.render_priority = 1 if z == "ramp" else 0


# --- Museum floor, ceiling and roof ----------------------------------------------------------

func _bounds() -> Rect2:
	var r := Rect2()
	var first := true
	for b: Rect2 in HeistTrack.BUILDING:
		var a := HeistTrack.napkin(b.position.x, b.position.y)
		var c := HeistTrack.napkin(b.end.x, b.end.y)
		var m := Rect2(Vector2(a.x, a.z), Vector2(c.x - a.x, c.z - a.z))
		r = m if first else r.merge(m)
		first = false
	return r


func _inside(x: float, z: float) -> bool:
	return HeistTrack.in_building(HeistTrack.to_napkin(Vector3(x, 0, z)))


## Where the ramp comes up through the roof: no slab over it.
func _opening(x: float, z: float) -> bool:
	var n := _nearest(Vector3(x, 0, z), ["ramp", "hall"])
	if n[0] < 0 or float(n[1]) > track.road_width * 0.5 + HALL_SIDE + 0.5:
		return false
	var nr := _nearest(Vector3(x, 0, z), ["ramp"])
	return nr[0] >= 0 and float(nr[1]) < track.road_width * 0.5 + HALL_SIDE + 0.5 and track.points[nr[0]].y > 0.3


func _floor_and_roof() -> void:
	var b := _bounds()
	var floor_st := SurfaceTool.new()
	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top_st := SurfaceTool.new()
	top_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ceil_st := SurfaceTool.new()
	ceil_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roof := HeistTrack.ROOF
	var nx := int(b.size.x / CELL) + 1
	var nz := int(b.size.y / CELL) + 1
	for j in nz:
		for i in nx:
			var x := b.position.x + i * CELL
			var z := b.position.y + j * CELL
			if not _inside(x + CELL * 0.5, z + CELL * 0.5):
				continue
			var a := Vector3(x, 0.005, z)
			_quad(floor_st, a, a + Vector3(0, 0, CELL), a + Vector3(CELL, 0, CELL), a + Vector3(CELL, 0, 0))
			if _opening(x + CELL * 0.5, z + CELL * 0.5):
				continue
			var t := Vector3(x, roof - 0.01, z)
			_quad(top_st, t, t + Vector3(0, 0, CELL), t + Vector3(CELL, 0, CELL), t + Vector3(CELL, 0, 0))
			var c := Vector3(x, roof - 0.45, z)
			_quad(ceil_st, c, c + Vector3(CELL, 0, 0), c + Vector3(CELL, 0, CELL), c + Vector3(0, 0, CELL))
	_commit(floor_st, _shader(FLOOR), "MuseumFloor")
	var deck := StandardMaterial3D.new()
	deck.albedo_color = Color(0.46, 0.5, 0.58)
	deck.roughness = 0.9
	_commit(top_st, deck, "RoofDeck")
	var ceil_mat := StandardMaterial3D.new()
	ceil_mat.albedo_color = CEILING
	ceil_mat.roughness = 0.15
	ceil_mat.clearcoat_enabled = true
	ceil_mat.rim_enabled = true
	ceil_mat.rim = 0.5
	_commit(ceil_st, ceil_mat, "Ceiling")


## The museum's outside walls (glossy aqua swooshes, aurora windows), with
## the front doors where the road comes in and no parapet where the roof
## road runs off the edge.
func _facade() -> void:
	var b := _bounds()
	var roof := HeistTrack.ROOF
	var wall_st := SurfaceTool.new()
	wall_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var win_st := SurfaceTool.new()
	win_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trim_st := SurfaceTool.new()
	trim_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow_st := SurfaceTool.new()
	glow_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := int(b.size.x / CELL) + 1
	var nz := int(b.size.y / CELL) + 1
	var half := track.road_width * 0.5
	var count := 0
	for j in range(-1, nz + 1):
		for i in range(-1, nx + 1):
			var x := b.position.x + i * CELL
			var z := b.position.y + j * CELL
			if not _inside(x + CELL * 0.5, z + CELL * 0.5):
				continue
			# [neighbour offset, edge start, edge end, outward]
			for e: Array in [[Vector2(1, 0), Vector2(CELL, 0), Vector2(CELL, CELL), Vector3.RIGHT],
					[Vector2(-1, 0), Vector2(0, CELL), Vector2(0, 0), Vector3.LEFT],
					[Vector2(0, 1), Vector2(CELL, CELL), Vector2(0, CELL), Vector3.BACK],
					[Vector2(0, -1), Vector2(0, 0), Vector2(CELL, 0), Vector3.FORWARD]]:
				var o: Vector2 = e[0]
				if _inside(x + CELL * (0.5 + o.x), z + CELL * (0.5 + o.y)):
					continue
				var s2: Vector2 = e[1]
				var e2: Vector2 = e[2]
				var a := Vector3(x + s2.x, 0, z + s2.y)
				var c := Vector3(x + e2.x, 0, z + e2.y)
				var out: Vector3 = e[3]
				var mid := (a + c) * 0.5
				var near := _nearest(mid)
				var bottom := 0.0
				var top := roof + 1.2
				if near[0] >= 0 and float(near[1]) < half + 2.0:
					var zn := track.zones[near[0]]
					if zn == "hall" or zn == "lot":
						bottom = 5.6   # the doors: only the lintel
					else:
						top = roof     # the roof road runs off here: no parapet
				_quad(wall_st, a + Vector3.UP * bottom, c + Vector3.UP * bottom, c + Vector3.UP * top, a + Vector3.UP * top)
				# Parapet cap and a glowing aqua strip low down.
				if top > roof:
					var cap := out * 0.25
					_quad(trim_st, a + Vector3.UP * top, c + Vector3.UP * top, c + Vector3.UP * top + cap, a + Vector3.UP * top + cap)
				if bottom == 0.0:
					var g := out * 0.03
					_quad(glow_st, a + g + Vector3.UP * 0.25, c + g + Vector3.UP * 0.25, c + g + Vector3.UP * 0.4, a + g + Vector3.UP * 0.4)
					# Windows on every third stretch.
					count += 1
					if count % 3 == 0:
						var w := out * 0.04
						_quad(win_st, a + w + Vector3.UP * 1.6, c + w + Vector3.UP * 1.6, c + w + Vector3.UP * 5.2, a + w + Vector3.UP * 5.2, true)
	_commit(wall_st, _double(WALL, {"wall_scale": 3.0}), "Facade")
	_commit(win_st, _double(WINDOW, {}), "Windows")
	_commit(trim_st, Toon.mat(WHITE, 2.0), "Parapet")
	_commit(glow_st, _glow(AQUA, 1.4), "FacadeGlow")
	# The sign over the doors.
	var door := HeistTrack.napkin(1185, 155)
	var sign := Label3D.new()
	sign.text = "MUSEUM"
	sign.font = UIStyle.num_font()
	sign.font_size = 200
	sign.pixel_size = 0.012
	sign.modulate = WHITE
	sign.outline_size = 36
	sign.outline_modulate = Color(0.1, 0.6, 0.95)
	sign.position = door + Vector3(0.4, 6.6, 0)
	sign.rotation.y = PI * 0.5
	add_child(sign)
	var lamp := OmniLight3D.new()
	lamp.position = door + Vector3(4.0, 5.0, 0)
	lamp.light_color = Color(0.7, 0.95, 1.0)
	lamp.light_energy = 2.0
	lamp.omni_range = 18.0
	add_child(lamp)


## A copy of a shader material drawn on both sides.
func _double(s: Shader, params: Dictionary) -> ShaderMaterial:
	var code := s.code
	if not code.contains("cull_disabled"):
		if code.contains("render_mode"):
			code = code.replace("render_mode ", "render_mode cull_disabled, ")
		else:
			code = code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;")
	var sh := Shader.new()
	sh.code = code
	return _shader(sh, params)


# --- Halls -------------------------------------------------------------------------------

## The halls: square corridors straight off the drawing (walls, floor and
## guide stripes all mitred from HeistTrack.HALL, so every corner is a sharp
## 90°), in Echo's look: aqua-swoosh walls, white skirting with a glowing
## strip, a glowing cornice, polished tiles, lamps on the ceiling.
func _halls() -> void:
	var half := track.road_width * 0.5
	var wall_lat := half + HeistTrack.HALL_SIDE
	var top := HeistTrack.ROOF - 0.45
	var wall_st := SurfaceTool.new()
	wall_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skirt_st := SurfaceTool.new()
	skirt_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow_st := SurfaceTool.new()
	glow_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		var line := HeistTrack.hall_side(wall_lat * s)
		var face := HeistTrack.hall_side((wall_lat - 0.03) * s)
		for k in line.size() - 1:
			_quad(wall_st, _v(line[k], 0.0), _v(line[k + 1], 0.0), _v(line[k + 1], top), _v(line[k], top))
			_quad(skirt_st, _v(face[k], 0.0), _v(face[k + 1], 0.0), _v(face[k + 1], 0.22), _v(face[k], 0.22))
			var g := HeistTrack.hall_side((wall_lat - 0.05) * s)
			_quad(glow_st, _v(g[k], 0.08), _v(g[k + 1], 0.08), _v(g[k + 1], 0.16), _v(g[k], 0.16))
			_quad(glow_st, _v(g[k], top - 0.3), _v(g[k + 1], top - 0.3), _v(g[k + 1], top - 0.2), _v(g[k], top - 0.2))
	_commit(wall_st, _double(WALL, {"wall_scale": 2.7}), "HallWalls")
	_commit(skirt_st, Toon.mat(WHITE, 0.0), "Skirting")
	_commit(glow_st, _glow(AQUA, 1.5), "HallGlow")
	# Floor: one square-cornered polygon of Echo tiles.
	var poly := HeistTrack.hall_poly(wall_lat + 0.5)
	var tris := Geometry2D.triangulate_polygon(poly)
	var fst := SurfaceTool.new()
	fst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(0, tris.size(), 3):
		var a := poly[tris[k]]
		var b := poly[tris[k + 1]]
		var c := poly[tris[k + 2]]
		if (b - a).cross(c - a) < 0.0:   # (wind it to face up)
			var sw := b
			b = c
			c = sw
		for q: Vector2 in [a, b, c]:
			fst.set_normal(Vector3.UP)
			fst.set_uv(Vector2(0.5, 0.0))
			fst.add_vertex(_v(q, 0.06))   # (above the lot road where they overlap in the doorway)
	_commit(fst, _shader(ROAD, {"style": 0, "road_width": track.road_width}), "HallFloor")
	# Guide stripes along the road's edges, square at the corners too:
	# white edge lines and a glowing aqua strip just inside.
	var line_st := SurfaceTool.new()
	line_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strip_st := SurfaceTool.new()
	strip_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		var a := HeistTrack.hall_side(half * s, true)
		var b := HeistTrack.hall_side((half - 0.15) * s, true)
		var c := HeistTrack.hall_side((half - 0.35) * s, true)
		var d := HeistTrack.hall_side((half - 0.6) * s, true)
		for k in a.size() - 1:
			_flat_quad(line_st, a[k], a[k + 1], b[k + 1], b[k], 0.075)
			_flat_quad(strip_st, c[k], c[k + 1], d[k + 1], d[k], 0.075)
	_commit(line_st, _glow(WHITE, 0.95), "HallLines")
	_commit(strip_st, _glow(AQUA, 1.6), "HallStrips")
	# Lamps down each corridor and a square one in every corner.
	var hall := HeistTrack.hall_line(true)
	var lamp_disc := Toon.tube(1.25, 1.25, 0.05, 24)
	var lamp_ring := Toon.tube(1.5, 1.5, 0.04, 24)
	var lamp_sq := Toon.box(Vector3(3.2, 0.05, 3.2))
	var lamp_glow := _glow(Color(0.85, 0.97, 1.0), 1.3)
	var ring_mat := _glow(AQUA, 1.2)
	var since_light := 14.0
	for k in hall.size() - 1:
		var a2 := hall[k]
		var b2 := hall[k + 1]
		var d2 := (b2 - a2).normalized()
		var length := a2.distance_to(b2)
		var along := 9.0
		while along < length - 7.0:
			var p := a2 + d2 * along
			_put("lamp", lamp_disc, lamp_glow, Transform3D(Basis(), _v(p, top - 0.05)))
			_put("lampring", lamp_ring, ring_mat, Transform3D(Basis(), _v(p, top - 0.03)))
			since_light += 12.0
			if since_light > 30.0:
				since_light = 0.0
				_light(_v(p, top - 1.0))
			along += 12.0
		if k > 0:
			_put("lampsq", lamp_sq, lamp_glow, Transform3D(Basis(Vector3.UP, atan2(d2.x, d2.y)), _v(a2, top - 0.05)))


func _light(at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(0.92, 0.98, 1.0)
	l.light_energy = 1.0
	l.omni_range = 20.0
	l.omni_attenuation = 0.8
	add_child(l)


func _v(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## A flat quad at height y, facing up whichever way round it was given.
func _flat_quad(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2, y: float) -> void:
	var pa := _v(a, y)
	var pb := _v(b, y)
	var pc := _v(c, y)
	var pd := _v(d, y)
	if (b - a).cross(c - a) < 0.0:
		_quad(st, pa, pd, pc, pb)
	else:
		_quad(st, pa, pb, pc, pd)


## Exhibits on stands against the hall walls (in glass bubbles, like the
## game's), solid to bump into, and paintings on the walls opposite.
func _exhibits() -> void:
	var wall_lat := track.road_width * 0.5 + HeistTrack.HALL_SIDE
	var plinth := Toon.soft_box(Vector3(1.1, 1.5, 1.1), 6.0)
	var cap := Toon.box(Vector3(1.25, 0.1, 1.25))
	var band := Toon.box(Vector3(1.14, 0.08, 1.14))
	var bubble := Toon.ball(0.72, 16, 28)
	var white := Toon.mat(WHITE, 2.0, 0.6)
	var aqua := _glow(AQUA, 1.5)
	var glass := _glass(Color(0.75, 0.97, 1.0), 0.14)
	var frame := Toon.box(Vector3(4.2, 2.8, 0.2))
	var gold := Toon.mat(GOLD, 2.0, 0.7)
	var hall := HeistTrack.hall_line(true)
	var body := StaticBody3D.new()
	body.name = "ExhibitBodies"
	body.set_meta("surface", "wall")
	add_child(body)
	var side := 1.0
	var n := 0
	for k in hall.size() - 1:
		var a := hall[k]
		var b := hall[k + 1]
		var d := (b - a).normalized()
		var r := Vector2(-d.y, d.x)
		var length := a.distance_to(b)
		var along := 16.0
		while along < length - 14.0:
			side = -side
			n += 1
			var p := a + d * along
			var at := _v(p + r * side * (wall_lat - 0.8))
			_put("plinth", plinth, white, Transform3D(Basis(), at + Vector3.UP * 0.75))
			_put("cap", cap, white, Transform3D(Basis(), at + Vector3.UP * 1.53))
			_put("band", band, aqua, Transform3D(Basis(), at + Vector3.UP * 1.2))
			_exhibit(at + Vector3.UP * 2.2, n)
			_put("bubble", bubble, glass, Transform3D(Basis(), at + Vector3.UP * 2.25))
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.2, 3.0, 1.2)
			cs.shape = box
			cs.position = at + Vector3.UP * 1.5
			body.add_child(cs)
			if n % 2 == 0:
				var wall := _v(p - r * side * (wall_lat - 0.12), 3.4)
				var basis := Basis.looking_at(_v(r * side), Vector3.UP)
				_put("frame", frame, gold, Transform3D(basis, wall))
				_painting(Transform3D(basis, wall + _v(r * side) * 0.12), n)
			along += 22.0


## One of Echo's exhibits (simplified): crown, mask, egg, chalice, gem, bust.
## Easter egg: each also has the plain box it is to Echo's sonar, hidden; while
## you're blinded by a Sonar Pulse the artifacts turn into their boxes (see
## set_sonar).
func _exhibit(at: Vector3, n: int) -> void:
	var art := Node3D.new()
	art.name = "Artifact"
	add_child(art)
	_artifacts.append(art)
	var col: Color = GEMS[n % GEMS.size()]
	var mat := Toon.mat(col, 2.0, 0.8, 0.15)
	match n % 6:
		0:   # crown
			Toon.add(art, Toon.tube(0.42, 0.36, 0.35, 16), mat, Transform3D(Basis(), at))
			for k in 5:
				var a := TAU * k / 5.0
				Toon.add(art, Toon.ball(0.09, 6, 8), Toon.mat(Color(0.9, 0.15, 0.25), 2.0, 0.9), Transform3D(Basis(), at + Vector3(cos(a) * 0.4, 0.25, sin(a) * 0.4)))
		1:   # golden mask
			Toon.add(art, Toon.ball(0.45, 10, 16), Toon.mat(GOLD, 2.0, 0.9, 0.15), Transform3D(Basis().scaled(Vector3(0.85, 1.1, 0.4)), at))
		2:   # egg
			Toon.add(art, Toon.ball(0.36, 10, 16), mat, Transform3D(Basis().scaled(Vector3(1, 1.3, 1)), at))
		3:   # chalice
			Toon.add(art, Toon.tube(0.3, 0.08, 0.4, 14), Toon.mat(Color(0.82, 0.88, 0.92), 2.0, 0.9), Transform3D(Basis(), at + Vector3.UP * 0.15))
			Toon.add(art, Toon.tube(0.06, 0.22, 0.35, 10), Toon.mat(Color(0.82, 0.88, 0.92), 2.0, 0.9), Transform3D(Basis(), at - Vector3.UP * 0.2))
		4:   # gem
			var gem := Toon.ball(0.4, 3, 6)
			Toon.add(art, gem, Toon.mat(col, 2.0, 1.0, 0.35), Transform3D(Basis().scaled(Vector3(1, 1.3, 1)), at))
		_:   # bust
			Toon.add(art, Toon.ball(0.3, 10, 16), Toon.mat(Color(0.95, 0.92, 0.85), 2.0), Transform3D(Basis(), at + Vector3.UP * 0.2))
			Toon.add(art, Toon.tube(0.22, 0.4, 0.4, 14), Toon.mat(Color(0.95, 0.92, 0.85), 2.0), Transform3D(Basis(), at - Vector3.UP * 0.25))
	# Its sonar stand-in: a plain box round it.
	var size: Vector3 = SONAR_BOXES[n % SONAR_BOXES.size()]
	var plain := Toon.add(self, Toon.box(size), _sonar_box_mat(), Transform3D(Basis(), at))
	plain.name = "SonarBox"
	plain.visible = false
	_boxes.append(plain)


## Echo's plain stand-ins: flat, light, no detail at all (one material for all).
func _sonar_box_mat() -> Material:
	if _box_mat == null:
		_box_mat = Toon.mat(Color(0.86, 0.9, 0.94), 2.0)
	return _box_mat


## Sonar Pulse easter egg: while the player's blinded, the artifacts are
## just plain boxes, the way Project Echo's blind players perceive them.
func set_sonar(on: bool) -> void:
	if on == _sonar_on:
		return
	_sonar_on = on
	for a in _artifacts:
		a.visible = not on
	for b in _boxes:
		b.visible = on
	# (Their glass bubbles are for eyes only in Echo too: sonar never shows them.)
	var bubbles := get_node_or_null("Bubble") as Node3D
	if bubbles:
		bubbles.visible = not on


## A simple bright painting: sky, hills and a sun (or a portrait blob).
func _painting(xf: Transform3D, n: int) -> void:
	var sky := Toon.mat([Color(0.35, 0.7, 1.0), Color(1.0, 0.6, 0.4), Color(0.12, 0.2, 0.45)][n % 3], 0.0)
	var hill := Toon.mat([LEAF, Color(0.3, 0.55, 0.3), Color(0.2, 0.75, 0.6)][n % 3], 0.0)
	var dot := Toon.mat([Color(1.0, 0.9, 0.4), Color(1.0, 1.0, 1.0), Color(0.95, 0.4, 0.5)][n % 3], 0.0)
	Toon.add(self, Toon.box(Vector3(3.8, 2.4, 0.04)), sky, xf)
	Toon.add(self, Toon.ball(1.4, 8, 16), hill, xf * Transform3D(Basis().scaled(Vector3(1.3, 0.45, 0.02)), Vector3(-0.6, -1.0, 0.03)))
	Toon.add(self, Toon.ball(0.35, 8, 12), dot, xf * Transform3D(Basis().scaled(Vector3(1, 1, 0.05)), Vector3(1.1, 0.5, 0.04)))


# --- Rooftop ---------------------------------------------------------------------------

func _rooftop() -> void:
	var roof := HeistTrack.ROOF
	var half := track.road_width * 0.5 + 0.4
	var m := track.points.size()
	var post := Toon.tube(0.05, 0.05, 1.0, 8)
	var rail := Toon.box(Vector3(0.08, 0.08, 1.0))
	var pane := Toon.box(Vector3(0.03, 1.0, 1.0))
	var white := Toon.mat(WHITE, 2.0, 0.5)
	var glass := _glass(Color(0.6, 0.95, 1.0), 0.25)
	var glowm := _glow(AQUA, 1.4)
	# Glass railings along the roof road (and the top of the ramp).
	for i in m:
		var k := (i + 1) % m
		var z := track.zones[i]
		if z != "roof" or track.is_gap(k):
			continue
		for side: int in [1, 2]:
			if (track.walls[i] & side) == 0 or (track.walls[k] & side) == 0:
				continue
			var s := -1.0 if side == 1 else 1.0
			var a := track.points[i] + track.rights[i] * half * s
			var b := track.points[k] + track.rights[k] * half * s
			var d := b - a
			var len := d.length()
			if len < 0.01:
				continue
			var basis := Basis(Vector3.UP, atan2(d.x, d.z))
			var mid := (a + b) * 0.5
			_put("rpost", post, white, Transform3D(Basis().scaled(Vector3(1, 1.15, 1)), a + Vector3.UP * 0.575))
			_put("rrail", rail, white, Transform3D(basis.scaled(Vector3(1, 1, len + 0.02)), mid + Vector3.UP * 1.15))
			_put("rpane", pane, glass, Transform3D(basis.scaled(Vector3(1, 0.95, len)), mid + Vector3.UP * 0.6))
			_put("rglow", rail, glowm, Transform3D(basis.scaled(Vector3(0.6, 0.6, len + 0.02)), mid + Vector3.UP * 0.08))
	# Air-con units, vents and skylights on the deck, clear of the road.
	var b := _bounds()
	var unit := Toon.soft_box(Vector3(3.2, 1.8, 2.4), 5.0)
	var fan := Toon.tube(0.9, 0.9, 0.08, 20)
	var vent := Toon.tube(0.35, 0.45, 1.6, 12)
	var grey := Toon.mat(Color(0.7, 0.74, 0.8), 2.0, 0.3)
	var dark := Toon.mat(Color(0.2, 0.22, 0.27), 2.0)
	var sky_mat := _double(WINDOW, {"hills": false})
	var placed := 0
	var tries := 0
	while placed < 60 and tries < 3000:
		tries += 1
		var x := _rng.randf_range(b.position.x, b.end.x)
		var z := _rng.randf_range(b.position.y, b.end.y)
		if not _inside(x, z) or not _inside(x + 4, z + 4) or not _inside(x - 4, z - 4) or _opening(x, z):
			continue
		var nr := _nearest(Vector3(x, 0, z), ["roof", "ramp", "gap"])
		if nr[0] >= 0 and float(nr[1]) < half + 4.0:
			continue
		var p := Vector3(x, roof, z)
		placed += 1
		match placed % 4:
			0, 1:
				var yaw := Basis(Vector3.UP, _rng.randi_range(0, 3) * PI * 0.5)
				_put("acunit", unit, grey, Transform3D(yaw, p + Vector3.UP * 0.9))
				_put("acfan", fan, dark, Transform3D(Basis(), p + Vector3.UP * 1.82))
			2:
				_put("vent", vent, grey, Transform3D(Basis(), p + Vector3.UP * 0.8))
				_put("ventcap", fan, grey, Transform3D(Basis().scaled(Vector3(0.6, 1, 0.6)), p + Vector3.UP * 1.62))
			_:
				# Skylight: a glowing aurora pane in a white frame.
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				var w := 3.0
				_quad(st, p + Vector3(-w, 0.12, -w * 0.6), p + Vector3(-w, 0.12, w * 0.6), p + Vector3(w, 0.12, w * 0.6), p + Vector3(w, 0.12, -w * 0.6), true)
				_commit(st, sky_mat, "Skylight")
				Toon.add(self, Toon.box(Vector3(w * 2 + 0.3, 0.2, w * 1.2 + 0.3)), white, Transform3D(Basis(), p + Vector3.UP * 0.05))
	# An antenna with a blinking red light.
	var ant := HeistTrack.napkin(300, 420, roof)
	Toon.add(self, Toon.tube(0.12, 0.25, 12.0, 10), Toon.mat(Color(0.75, 0.78, 0.85), 2.0), Transform3D(Basis(), ant + Vector3.UP * 6.0))
	var bulb := Toon.add(self, Toon.ball(0.35, 8, 12), _glow(Color(1.0, 0.15, 0.1), 1.6), Transform3D(Basis(), ant + Vector3.UP * 12.2))
	_blink.append(bulb)
	# Searchlights sweeping the sky from two corners of the roof.
	for at: Vector2 in [Vector2(1480, 470), Vector2(120, 960)]:
		_searchlight(HeistTrack.napkin(at.x, at.y, roof))


func _searchlight(at: Vector3) -> void:
	var base := Toon.add(self, Toon.tube(0.8, 1.0, 1.0, 16), Toon.mat(Color(0.3, 0.32, 0.38), 2.0), Transform3D(Basis(), at + Vector3.UP * 0.5))
	base.name = "SearchlightBase"
	var pivot := Node3D.new()
	pivot.position = at + Vector3.UP * 1.4
	add_child(pivot)
	var head := Node3D.new()
	head.rotation.x = deg_to_rad(65.0)   # tipped up toward the sky
	pivot.add_child(head)
	Toon.add(head, Toon.tube(0.7, 0.55, 1.2, 16), Toon.mat(Color(0.35, 0.37, 0.44), 2.0), Transform3D(Basis(), Vector3.ZERO))
	Toon.add(head, Toon.tube(0.62, 0.62, 0.05, 16), _glow(Color(1.0, 0.98, 0.85), 2.0), Transform3D(Basis(), Vector3.UP * 0.62))
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.albedo_color = Color(0.9, 0.95, 1.0, 0.06)
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beam := Toon.tube(7.0, 0.6, 160.0, 24)
	Toon.add(head, beam, beam_mat, Transform3D(Basis(), Vector3.UP * 80.6))
	pivot.rotation.y = _rng.randf() * TAU
	_beams.append(pivot)


func _process(delta: float) -> void:
	_t += delta
	for b in _blink:
		b.visible = fmod(_t, 1.4) < 0.5
	for i in _beams.size():
		_beams[i].rotation.y += delta * (0.35 if i % 2 == 0 else -0.28)


# --- Parking lot ---------------------------------------------------------------------------

func _lot() -> void:
	# Tarmac all round the museum, grass beyond.
	var lot := StandardMaterial3D.new()
	lot.albedo_color = Color(0.16, 0.16, 0.18)
	lot.roughness = 0.9
	var lb := _bounds().grow(110.0)
	var plane := PlaneMesh.new()
	plane.size = lb.size
	Toon.add(self, plane, lot, Transform3D(Basis(), Vector3(lb.get_center().x, -0.01, lb.get_center().y)))
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.1, 0.2, 0.12)
	grass.roughness = 1.0
	var far := PlaneMesh.new()
	far.size = Vector2(2400, 2400)
	Toon.add(self, far, grass, Transform3D(Basis(), Vector3(lb.get_center().x, -0.04, lb.get_center().y)))
	var kerb := Toon.mat(Color(0.86, 0.86, 0.82), 0.0)   # (no outline: it's huge)
	var kerb_mi := Toon.add(self, Toon.box(Vector3(lb.size.x + 0.6, 0.18, lb.size.y + 0.6)), kerb, Transform3D(Basis(), Vector3(lb.get_center().x, -0.12, lb.get_center().y)))
	kerb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lot_barriers()
	_lot_lamps(lb)
	_parked_cars(lb)


## Low concrete barriers with yellow reflectors along the lot road.
func _lot_barriers() -> void:
	var m := track.points.size()
	var half := track.road_width * 0.5 + 0.45
	var block := Toon.soft_box(Vector3(0.6, 0.9, 1.0), 5.0)
	var stripe := Toon.box(Vector3(0.62, 0.12, 1.0))
	var concrete := Toon.mat(Color(0.78, 0.78, 0.76), 2.0)
	var yellow := Toon.mat(Color(1.0, 0.8, 0.15), 2.0, 0.0, 0.4)
	for i in m:
		var k := (i + 1) % m
		if track.zones[i] != "lot" or track.zones[k] != "lot":
			continue
		for s: float in [-1.0, 1.0]:
			var a := track.points[i] + track.rights[i] * half * s
			var b := track.points[k] + track.rights[k] * half * s
			var d := b - a
			var len := d.length()
			if len < 0.01:
				continue
			var basis := Basis(Vector3.UP, atan2(d.x, d.z)).scaled(Vector3(1, 1, len + 0.05))
			var mid := (a + b) * 0.5
			_put("jersey", block, concrete, Transform3D(basis, mid + Vector3.UP * 0.45))
			_put("jstripe", stripe, yellow, Transform3D(basis, mid + Vector3.UP * 0.62))


## Lamp posts along the lot road and among the parked cars.
func _lot_lamps(lb: Rect2) -> void:
	var m := track.points.size()
	var half := track.road_width * 0.5 + 2.5
	var since := 30.0
	var side := 1.0
	for i in m:
		if track.zones[i] != "lot":
			continue
		since += track.points[i].distance_to(track.points[(i + 1) % m])
		if since < 42.0:
			continue
		since = 0.0
		side = -side
		_lamp_post(track.points[i] + track.rights[i] * side * half, -track.rights[i] * side)
	for k in 10:
		var p := Vector3(_rng.randf_range(lb.position.x, lb.end.x), 0, _rng.randf_range(lb.position.y, lb.end.y))
		if _inside(p.x, p.z):
			continue
		var nr := _nearest(p)
		if nr[0] >= 0 and float(nr[1]) < track.road_width:
			continue
		_lamp_post(p, Vector3.FORWARD)


func _lamp_post(at: Vector3, facing: Vector3) -> void:
	at.y = 0.0
	var pole := Toon.mat(Color(0.32, 0.35, 0.42), 2.0)
	var dir := Vector3(facing.x, 0, facing.z).normalized()
	Toon.add(self, Toon.tube(0.14, 0.2, 8.0, 10), pole, Transform3D(Basis(), at + Vector3.UP * 4.0))
	var head := at + Vector3.UP * 8.0 + dir * 1.4
	Toon.add(self, Toon.box(Vector3(0.18, 0.18, 1.6)), pole, Transform3D(Basis.looking_at(dir, Vector3.UP), at + Vector3.UP * 8.0 + dir * 0.7))
	Toon.add(self, Toon.soft_box(Vector3(1.0, 0.3, 0.6), 5.0), pole, Transform3D(Basis.looking_at(dir, Vector3.UP), head))
	Toon.add(self, Toon.box(Vector3(0.8, 0.04, 0.45)), _glow(Color(1.0, 0.88, 0.6), 1.8), Transform3D(Basis.looking_at(dir, Vector3.UP), head - Vector3.UP * 0.16))
	var l := OmniLight3D.new()
	l.position = head - Vector3.UP * 0.8
	l.light_color = Color(1.0, 0.86, 0.62)
	l.light_energy = 2.2
	l.omni_range = 24.0
	l.omni_attenuation = 0.9
	add_child(l)


## Rows of parking bays round the lot, most of them taken.
func _parked_cars(lb: Rect2) -> void:
	var body := Toon.soft_box(Vector3(1.9, 0.75, 4.2), 5.0)
	var cabin := Toon.soft_box(Vector3(1.6, 0.6, 2.2), 4.0)
	var wheel := Toon.tube(0.36, 0.36, 0.26, 12)
	var line := Toon.box(Vector3(0.12, 0.02, 4.8))
	var paint := Toon.mat(Color(0.95, 0.95, 0.9), 0.0)
	var tyre := Toon.mat(Color(0.08, 0.08, 0.1), 2.0)
	var glass := Toon.mat(Color(0.12, 0.25, 0.42), 2.0, 0.9)
	var half := track.road_width * 0.5
	var bay_w := 2.8
	var z := lb.position.y + 6.0
	while z < lb.end.y - 6.0:
		var x := lb.position.x + 4.0
		while x < lb.end.x - 4.0:
			var p := Vector3(x, 0, z)
			x += bay_w
			if _inside(p.x, p.z) or _inside(p.x, p.z + 3.0) or _inside(p.x, p.z - 3.0):
				continue
			var nr := _nearest(p)
			if nr[0] >= 0 and float(nr[1]) < half + 4.5:
				continue
			_put("bayline", line, paint, Transform3D(Basis(), p + Vector3(-bay_w * 0.5, 0.01, 0)))
			if _rng.randf() > 0.62:
				continue
			var flip := Basis(Vector3.UP, PI if _rng.randf() < 0.5 else 0.0)
			var col: Color = CAR_COLORS[_rng.randi() % CAR_COLORS.size()]
			_put("car", body, _car_mat(col), Transform3D(flip, p + Vector3.UP * 0.7))
			_put("cabin", cabin, glass, Transform3D(flip, p + flip * Vector3(0, 1.3, 0.3)))
			for wx: float in [-0.95, 0.95]:
				for wz: float in [-1.35, 1.35]:
					_put("wheel", wheel, tyre, Transform3D(Basis(Vector3.BACK, PI * 0.5), p + Vector3(wx, 0.36, wz)))
		z += 13.0


var _car_mats := {}


func _car_mat(c: Color) -> Material:
	if not _car_mats.has(c):
		_car_mats[c] = Toon.mat(c, 2.0, 0.6)
	return _car_mats[c]


# --- The city -----------------------------------------------------------------------------

const CITY := preload("res://tracks/heist/city.gdshader")

## A skyline all round, well past the parking lot: plain boxes with lit
## windows (city.gdshader), a few towers with blinking red lights on top.
## Only to look at: no collision.
func _city() -> void:
	var c := _bounds().get_center()
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = box
	var xfs: Array[Transform3D] = []
	var seeds: Array[float] = []
	var a := 0.0
	while a < TAU:
		var w := _rng.randf_range(18.0, 45.0)
		var r := _rng.randf_range(470.0, 720.0)
		var h := _rng.randf_range(25.0, 70.0)
		if _rng.randf() < 0.15:
			h = _rng.randf_range(90.0, 150.0)   # a tower
		var d := _rng.randf_range(18.0, 40.0)
		var at := Vector3(c.x + cos(a) * r, h * 0.5, c.y + sin(a) * r)
		var basis := Basis(Vector3.UP, -a).scaled(Vector3(d, h, w))
		xfs.append(Transform3D(basis, at))
		seeds.append(_rng.randf())
		if h > 90.0:
			var bulb := Toon.add(self, Toon.ball(1.2, 6, 8), _glow(Color(1.0, 0.15, 0.1), 1.6), Transform3D(Basis(), at + Vector3.UP * (h * 0.5 + 1.0)))
			_blink.append(bulb)
		a += w / r * _rng.randf_range(0.9, 1.6)
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_custom_data(i, Color(seeds[i], 0, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "City"
	mmi.multimesh = mm
	mmi.material_override = _shader(CITY)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
