extends Node3D
## Everything you see round G-Kart Circuit (the track's own collision is in
## GkcTrack): the festival ground at sunset, each land's road, barriers and
## buildings, its fans, and the finale's grandstands, parade floats, confetti
## and fireworks.

const FLOOR := preload("res://tracks/gkc/gkc_floor.gdshader")
const SIGN_FONT := preload("res://fonts/kenney_future/KenneyFuture.ttf")
## Each game's colour (banners, floats, the arch).
const GAME_COLS := [Color("ff8c12"), Color("3fd0ff"), Color("ff5aa8"), Color("8fe04a"), Color("ffd23a"), Color("a66bff")]
## Road surface per zone: [style (see gkc_floor), colour].
const ROAD_STYLE := {
	"plaza": [4, Color("4a4466")], "blvd": [4, Color("4a4466")], "ice": [1, Color("e6f4ff")],
	"concert": [0, Color("3a3346")], "garden": [2, Color("b8875a")], "street": [3, Color("4d505c")],
	"yard": [5, Color("cdbb98")],
}
## The halls' look per segment: [left, right] wall tops (positive: metres
## above the floor; negative: that height above 0) and the floor style.
const VIS := {
	"museum": [[[-6, -6], 9], [[-12, -12], 8], [[-12, -12], 8], [[-12, -12], 8], [[1.5, -12], 8], [[1.2, -12], 12], [[1.2, 1.2], 12]],
	"house": [[[-15, -15], 9], [[-15, -15], 9], [[-6, -6], 9], [[1.3, -6], 10], [[1.3, -6], 10], [[1.3, -6], 10], [[1.2, 1.2], 5]],
	"studio": [[[-12, -12], 11], [[-24, 1.2], 11], [[-24, 1.2], 11], [[1.2, 1.2], 11], [[1.2, -24], 11], [[1.2, -24], 11]],
}
const FLOOR_COL := {8: Color("e9eef6"), 9: Color("7a7f8e"), 10: Color("b98a6c"), 11: Color("2a2140"), 12: Color("a7a4ad"), 5: Color("cdbb98")}
const WALL_IN := {"museum": Color("f2f6fb"), "house": Color("e6cfae"), "studio": Color("231c3a")}
const WALL_LOW := {"museum": Color("bfe9ff"), "house": Color("6b4fa0"), "studio": Color("ffd23a")}
const STUDIO_H := 24.0
const MUSEUM_H := 12.0
const ARENA := Rect2(110, 462, 260, 228)
const ARENA_H := 22.0
const BPM := 120.0

var track: GkcTrack
var _rng := RandomNumberGenerator.new()
var _mats := {}
var _multi := {}
var _grid := {}        # road sample index: cell -> [sample indices]
var _t := 0.0
var _next_firework := 1.5
var _next_confetti := 0.5
var _paper: Array[PaperCrowd] = []
var _wheel: Node3D
var _floats: Array = []    # [node, from, to, speed, phase]
var _tingot: Driver
var _tingot_state := {}
var _cannons: Array[Vector3] = []
var _flash_tex_cache: Texture2D


func build(t: GkcTrack) -> void:
	track = t
	_rng.seed = 20261208
	_index_road()
	_environment()
	_ground()
	_hill()
	_roads()
	_barriers()
	for hall: String in GkcTrack.HALLS:
		_hall(hall)
	_shells()
	_arena()
	_museum_decor()
	_concert()
	_garden()
	_street()
	_house()
	_yard()
	_studio()
	_boulevard()
	_finish_arch()
	_crowds()
	_flush()


# --- Helpers ---------------------------------------------------------------------------

static func mp(x: float, y: float) -> Vector2:
	return GkcTrack.m(x, y)


static func v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


func _toon(c: Color, outline := 2.0, gloss := 0.0, emission := 0.0) -> Material:
	var key := "%s|%.1f|%.1f|%.1f" % [c.to_html(), outline, gloss, emission]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline, gloss, emission)
	return _mats[key]


func _glow(c: Color, energy := 1.5) -> StandardMaterial3D:
	var key := "glow|%s|%.1f" % [c.to_html(), energy]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = energy
		_mats[key] = m
	return _mats[key]


func _glass() -> StandardMaterial3D:
	if not _mats.has("glass"):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.75, 0.92, 1.0, 0.28)
		m.roughness = 0.05
		m.metallic_specular = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["glass"] = m
	return _mats["glass"]


func _beam(c: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(c, alpha)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


var _unit_box: BoxMesh
var _unit_ball: SphereMesh
var _unit_cyl: CylinderMesh


func _box_mesh() -> BoxMesh:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
	return _unit_box


func _ball_mesh() -> SphereMesh:
	if _unit_ball == null:
		_unit_ball = SphereMesh.new()
		_unit_ball.radius = 0.5
		_unit_ball.height = 1.0
		_unit_ball.radial_segments = 16
		_unit_ball.rings = 8
	return _unit_ball


func _cyl_mesh() -> CylinderMesh:
	if _unit_cyl == null:
		_unit_cyl = CylinderMesh.new()
		_unit_cyl.top_radius = 0.5
		_unit_cyl.bottom_radius = 0.5
		_unit_cyl.height = 1.0
		_unit_cyl.radial_segments = 16
	return _unit_cyl


func _put(key: String, mesh: Mesh, mat: Material, xf: Transform3D) -> void:
	var id := "%s|%d" % [key, mat.get_instance_id()]
	if not _multi.has(id):
		_multi[id] = [mesh, mat, []]
	(_multi[id][2] as Array).append(xf)


## A box (centre, size, yaw) through the batches.
func _box(c: Vector3, size: Vector3, col: Color, yaw := 0.0, outline := 2.0) -> void:
	_put("box", _box_mesh(), _toon(col, outline), Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), c))


func _boxm(c: Vector3, size: Vector3, mat: Material, yaw := 0.0) -> void:
	_put("box", _box_mesh(), mat, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), c))


func _ball(c: Vector3, size: Vector3, col: Color, outline := 2.0) -> void:
	_put("ball", _ball_mesh(), _toon(col, outline), Transform3D(Basis().scaled(size), c))


## A cylinder standing at `base` (radius, height).
func _cyl(base: Vector3, r: float, h: float, col: Color, outline := 2.0) -> void:
	_put("cyl", _cyl_mesh(), _toon(col, outline), Transform3D(Basis().scaled(Vector3(r * 2.0, h, r * 2.0)), base + Vector3.UP * h * 0.5))


## A wall box from a to b (map-plane metres), y0..y1, `thick` metres thick,
## pushed `out` metres to its left (looking from a to b) - negative = right.
func _wall(a: Vector2, b: Vector2, y0: float, y1: float, col: Color, thick := 0.3, out := 0.0, mat: Material = null) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.05 or y1 - y0 < 0.02:
		return
	var n := Vector2(d.y, -d.x).normalized()
	var c := (a + b) * 0.5 + n * out
	var yaw := atan2(-d.y, d.x)
	var m: Material = mat if mat else _toon(col, 2.0)
	_put("box", _box_mesh(), m, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(len, y1 - y0, thick)), Vector3(c.x, (y0 + y1) * 0.5, c.y)))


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
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	_multi.clear()


func _commit(st: SurfaceTool, mat: Material, node_name: String) -> MeshInstance3D:
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)
	return mi


func _label(parent: Node3D, text: String, px: float, col: Color, xf: Transform3D, font: Font = null, size := 160) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font if font else SIGN_FONT
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 24
	l.outline_modulate = Color("1b1b40")
	l.double_sided = false
	l.transform = xf
	parent.add_child(l)
	return l


func _index_road() -> void:
	for i in track.points.size():
		var p := track.points[i]
		var key := Vector2i(floori(p.x / 20.0), floori(p.z / 20.0))
		if not _grid.has(key):
			_grid[key] = []
		(_grid[key] as Array).append(i)


## Flat distance from a point to the nearest road sample (and that sample's y).
func _road_near(p: Vector2) -> Vector2:
	var best := INF
	var y := 0.0
	var c := Vector2i(floori(p.x / 20.0), floori(p.y / 20.0))
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			for i: int in _grid.get(c + Vector2i(dx, dz), []):
				var q := track.points[i]
				var d := Vector2(q.x - p.x, q.z - p.y).length_squared()
				if d < best:
					best = d
					y = q.y
	return Vector2(sqrt(best), y)


## Sample i's point moved `lat` metres right (as you drive), `y` up.
func _at(i: int, lat: float, y := 0.0) -> Vector3:
	var k := posmod(i, track.points.size())
	return track.points[k] + track.rights[k] * lat + Vector3.UP * y


func _samples(z: String) -> Array[int]:
	var out: Array[int] = []
	for i in track.points.size():
		if track.zones[i] == z:
			out.append(i)
	return out


# --- Sky, ground ------------------------------------------------------------------------

func _environment() -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			if env == null:
				continue
			var sky := Sky.new()
			var sm := ProceduralSkyMaterial.new()
			sm.sky_top_color = Color("2b2a6e")
			sm.sky_horizon_color = Color("ff9a6a")
			sm.sky_curve = 0.12
			sm.ground_horizon_color = Color("e08a6a")
			sm.ground_bottom_color = Color("3a3060")
			sm.sun_angle_max = 18.0
			sky.sky_material = sm
			env.background_mode = Environment.BG_SKY
			env.sky = sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.85, 0.75, 0.85)
			env.ambient_light_energy = 0.55
			env.glow_enabled = true
			env.glow_intensity = 0.5
			env.glow_bloom = 0.0
			env.glow_hdr_threshold = 1.0
			env.fog_enabled = true
			env.fog_light_color = Color("e8a080")
			env.fog_density = 0.0012
			env.fog_sky_affect = 0.0
		elif n is DirectionalLight3D:
			var sun := n as DirectionalLight3D
			sun.light_color = Color(1.0, 0.82, 0.62)
			sun.light_energy = 1.05
			sun.rotation_degrees = Vector3(-24, -120, 0)
			sun.shadow_enabled = true
			sun.shadow_normal_bias = 2.0


func _ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1400, 1200)
	var c := (mp(0, 0) + mp(1000, 720)) * 0.5
	Toon.add(self, plane, _toon(Color("5fae47"), 0.0), Transform3D(Basis(), Vector3(c.x, -0.03, c.y)), "Grass")
	# Paved: the plaza and boulevard, the concert's field, the studio forecourt.
	for r: Rect2 in [Rect2(370, 600, 630, 120), Rect2(680, 380, 320, 240)]:
		var a := mp(r.position.x, r.position.y)
		var b := mp(r.end.x, r.end.y)
		_boxm(Vector3((a.x + b.x) * 0.5, -0.02, (a.y + b.y) * 0.5), Vector3(b.x - a.x, 0.02, b.y - a.y), _toon(Color("c9b9a3"), 0.0))
	var f0 := mp(45, 15)
	var f1 := mp(440, 205)
	_boxm(Vector3((f0.x + f1.x) * 0.5, -0.015, (f0.y + f1.y) * 0.5), Vector3(f1.x - f0.x, 0.02, f1.y - f0.y), _toon(Color("7a9a4a"), 0.0))
	# Distant hills round the festival.
	for k in 26:
		var a := TAU * k / 26.0
		var cc := c + Vector2.from_angle(a) * 620.0
		var s := _rng.randf_range(80, 170)
		_ball(Vector3(cc.x, -s * 0.25, cc.y), Vector3(s * 2.2, s, s * 2.2), Color("4f8a5a").lerp(Color("6a5a8a"), _rng.randf() * 0.6), 0.0)


## The street's hill up to the house (collision too).
func _hill() -> void:
	var x0 := mp(735, 0).x
	var x1 := mp(1005, 0).x
	var z0 := mp(0, -40).y
	var z1 := mp(0, 205).y
	var step := 3.0
	var nx := int((x1 - x0) / step) + 1
	var nz := int((z1 - z0) / step) + 1
	var L := GkcTrack.wall_lat("house") / GkcTrack.U
	var house := Rect2(800 - L - 2, 168 - L - 2, 162 + L * 2 + 4, 94 + L * 2 + 4)
	var hts := PackedFloat32Array()
	hts.resize(nx * nz)
	for j in nz:
		for i in nx:
			var p := Vector2(x0 + i * step, z0 + j * step)
			var map := p / GkcTrack.U + GkcTrack.ORIGIN
			var h := GkcTrack.hill_h(p)
			if house.has_point(map):
				h = minf(h, 0.0)
			hts[j * nx + i] = maxf(h - 0.06, -0.05)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for j in nz - 1:
		for i in nx - 1:
			var a := Vector3(x0 + i * step, hts[j * nx + i], z0 + j * step)
			var b := Vector3(x0 + (i + 1) * step, hts[j * nx + i + 1], z0 + j * step)
			var cc := Vector3(x0 + (i + 1) * step, hts[(j + 1) * nx + i + 1], z0 + (j + 1) * step)
			var d := Vector3(x0 + i * step, hts[(j + 1) * nx + i], z0 + (j + 1) * step)
			if a.y < 0.0 and b.y < 0.0 and cc.y < 0.0 and d.y < 0.0:
				continue
			for v in [a, cc, b, a, d, cc]:
				st.add_vertex(v)
			faces.append_array([a, cc, b, a, d, cc])
	var mi := _commit(st, _toon(Color("68b44c"), 0.0), "Hill")
	var body := StaticBody3D.new()
	body.set_meta("surface", "offroad")
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)


# --- Roads and barriers ---------------------------------------------------------------

func _roads() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := track.points.size()
	var half := track.road_width * 0.5
	var step := track.length() / n
	for i in n:
		var k := (i + 1) % n
		var z := track.zones[i]
		if not ROAD_STYLE.has(z) or track.is_gap(i) or track.is_gap(k):
			continue
		var s: Array = ROAD_STYLE[z]
		var col: Color = s[1]
		col.a = float(s[0]) / 16.0
		var a0 := track.points[i] - track.rights[i] * half + Vector3.UP * 0.045
		var a1 := track.points[i] + track.rights[i] * half + Vector3.UP * 0.045
		var b0 := track.points[k] - track.rights[k] * half + Vector3.UP * 0.045
		var b1 := track.points[k] + track.rights[k] * half + Vector3.UP * 0.045
		var ya := i * step
		var yb := ya + step
		for v: Array in [[a0, Vector2(0, ya)], [b0, Vector2(0, yb)], [b1, Vector2(1, yb)], [a0, Vector2(0, ya)], [b1, Vector2(1, yb)], [a1, Vector2(1, ya)]]:
			st.set_color(col)
			st.set_uv(v[1])
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "RoadSurface"
	mi.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = FLOOR
	mi.material_override = mat
	add_child(mi)


## Each land's barriers where the road has walls (both sides).
func _barriers() -> void:
	var n := track.points.size()
	var half := track.road_width * 0.5 + 0.25
	for i in n:
		var k := (i + 1) % n
		if track.walls[i] != 3 or track.walls[k] != 3:
			continue
		var z := track.zones[i]
		for s: float in [-1.0, 1.0]:
			var a := track.points[i] + track.rights[i] * half * s
			var b := track.points[k] + track.rights[k] * half * s
			var a2 := Vector2(a.x, a.z)
			var b2 := Vector2(b.x, b.z)
			var out := -0.25 * s   # (centred on the wall's thickness, outside the line)
			var y := minf(a.y, b.y)
			match z:
				"ice":
					_wall(a2, b2, y - 0.3, y + 1.0, Color("fbfbff"), 0.4, out)
					_wall(a2, b2, y - 0.3, y + 0.25, Color("ffd23a"), 0.45, out)
					_wall(a2, b2, y + 1.0, y + 2.6, Color.WHITE, 0.08, out, _glass())
				"concert":
					_wall(a2, b2, y - 0.3, y + 1.1, Color("2a2a34"), 0.3, out)
					if i % 4 == 0:
						_wall(a2, b2, y + 1.0, y + 1.2, Color("ff5aa8"), 0.36, out)
				"garden":
					_wall(a2, b2, y - 0.3, y + 1.2, Color("3e8f3a"), 0.9, out - 0.3 * s)
					if _rng.randf() < 0.12:
						var c := a.lerp(b, 0.5) + track.rights[i] * s * 0.7
						_ball(c + Vector3.UP * 1.3, Vector3(0.5, 0.5, 0.5), [Color("ff6b9a"), Color("ffd23a"), Color.WHITE][_rng.randi() % 3], 1.0)
				"street", "yard":
					_wall(a2, b2, y - 0.3, y + 0.2, Color("c9c4b8"), 0.5, out)
					if i % 2 == 0:
						_box(a + Vector3.UP * 0.6 - track.rights[i] * s * 0.0, Vector3(0.18, 1.0, 0.18), Color.WHITE, 0.0, 1.0)
					_wall(a2, b2, y + 0.55, y + 0.7, Color.WHITE, 0.1, out)
					_wall(a2, b2, y + 0.85, y + 1.0, Color.WHITE, 0.1, out)
				_:   # plaza, boulevard: gold and white crowd barriers
					var col := Color("ffd23a") if (i / 3) % 2 == 0 else Color("fff6e0")
					_wall(a2, b2, y - 0.3, y + 1.1, col, 0.3, out)


# --- Halls ----------------------------------------------------------------------------

## A hall's floors, inner walls (to the ceiling or low set walls), glass above
## the low walls, and the caps round its doors.
func _hall(hall: String) -> void:
	var hs: Array = GkcTrack.HALLS[hall]
	var vis: Array = VIS[hall]
	var lat := GkcTrack.wall_lat(hall)
	var l := GkcTrack.hall_side(hall, -lat)
	var r := GkcTrack.hall_side(hall, lat)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in hs.size() - 1:
		var h0 := float(hs[k][2])
		var h1 := float(hs[k + 1][2])
		var style := int(vis[k][1])
		var col: Color = FLOOR_COL.get(style, Color.GRAY)
		col.a = style / 16.0
		var a := Vector3(l[k].x, h0 + 0.05, l[k].y)
		var b := Vector3(l[k + 1].x, h1 + 0.05, l[k + 1].y)
		var c := Vector3(r[k + 1].x, h1 + 0.05, r[k + 1].y)
		var d := Vector3(r[k].x, h0 + 0.05, r[k].y)
		for v in [a, b, c, a, c, d]:
			st.set_color(col)
			st.set_uv(Vector2.ZERO)
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
		# Walls (in pieces up a slope, so they follow the floor).
		var pieces := 1 if absf(h1 - h0) < 0.05 else maxi(int(l[k].distance_to(l[k + 1]) / 2.5), 2)
		for side in 2:
			var line := l if side == 0 else r
			var top_v := float(vis[k][0][side])
			# (pushed outward, off the road: left walls out to the left)
			var out := 0.15 if side == 0 else -0.15
			for pc in pieces:
				var f0 := float(pc) / pieces
				var f1 := float(pc + 1) / pieces
				var aa := line[k].lerp(line[k + 1], f0)
				var bb := line[k].lerp(line[k + 1], f1)
				var fl := maxf(lerpf(h0, h1, f0), lerpf(h0, h1, f1))
				var lo := minf(lerpf(h0, h1, f0), lerpf(h0, h1, f1)) - 0.4
				if top_v < 0.0:
					_wall(aa, bb, lo, -top_v, WALL_IN[hall], 0.3, out)
					# A painted stripe at eye height.
					_wall(aa, bb, fl + 2.2, fl + 2.6, WALL_LOW[hall], 0.34, out)
				else:
					_wall(aa, bb, lo, fl + top_v, WALL_LOW[hall], 0.4, out)
					_wall(aa, bb, fl + top_v, fl + 2.6, Color.WHITE, 0.08, out, _glass())
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Floor_" + hall
	mi.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = FLOOR
	mi.material_override = mat
	add_child(mi)
	# Door caps: from the outdoor road's edge out to the hall's walls.
	var line0 := GkcTrack.hall_line(hall)
	for e in 2:
		var k := 0 if e == 0 else line0.size() - 1
		var d := (line0[1] - line0[0]).normalized() if e == 0 else (line0[k] - line0[k - 1]).normalized()
		var rt := Vector2(-d.y, d.x)
		var h := float(hs[k][2])
		var seg := 0 if e == 0 else vis.size() - 1
		for side in 2:
			var s := -1.0 if side == 0 else 1.0
			var top_v := float(vis[seg][0][side])
			var top := (-top_v) if top_v < 0.0 else h + top_v
			var a2 := line0[k] + rt * s * (track.road_width * 0.5 + 0.25)
			var b2 := line0[k] + rt * s * (lat + 0.65)
			_wall(a2, b2, h - 0.4, top, WALL_IN[hall].darkened(0.15), 0.5)
			if top - h > 9.0:
				# Lintel over the doorway.
				_wall(line0[k] - rt * (track.road_width * 0.5 + 0.3), line0[k] + rt * (track.road_width * 0.5 + 0.3), h + 8.0, top, WALL_IN[hall].darkened(0.15), 0.5)


## Rect (map units) -> [a, b] corners in metres.
static func _r(x0: float, y0: float, x1: float, y1: float) -> Rect2:
	var a := mp(x0, y0)
	var b := mp(x1, y1)
	return Rect2(a, b - a)


## A flat slab (roof, ceiling) over a rect (metres), top at y.
func _slab(r: Rect2, y: float, top: Color, under: Color, thick := 0.5) -> void:
	_boxm(Vector3(r.get_center().x, y - thick * 0.5, r.get_center().y), Vector3(r.size.x, thick, r.size.y), _toon(top, 2.0))
	_boxm(Vector3(r.get_center().x, y - thick - 0.03, r.get_center().y), Vector3(r.size.x - 0.2, 0.05, r.size.y - 0.2), _toon(under, 0.0))


## One outside face of a building from a to b (metres): y0..y1, with holes
## [from, to (metres along), bottom, top].
func _face(a: Vector2, b: Vector2, y0: float, y1: float, col: Color, holes := []) -> void:
	var len := a.distance_to(b)
	var d := (b - a) / len
	var cuts: Array = holes.duplicate()
	cuts.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var at := 0.0
	for hcut: Array in cuts:
		var h0 := float(hcut[0])
		var h1 := float(hcut[1])
		_wall(a + d * at, a + d * h0, y0, y1, col, 0.3, 0.5)
		_wall(a + d * h0, a + d * h1, y0, float(hcut[2]), col, 0.3, 0.5)
		_wall(a + d * h0, a + d * h1, float(hcut[3]), y1, col, 0.3, 0.5)
		at = h1
	_wall(a + d * at, b, y0, y1, col, 0.3, 0.5)


## Outer faces round a rect (metres) going round clockwise on the map (so
## "left" of each face is outside). holes: side ("n","e","s","w") -> list.
func _shell(r: Rect2, y0: float, y1: float, col: Color, holes := {}, skip := []) -> void:
	var tl := r.position
	var tr := Vector2(r.end.x, r.position.y)
	var br := r.end
	var bl := Vector2(r.position.x, r.end.y)
	# Clockwise on the map with z down = left of travel is outside... (x right,
	# z down: going tl->tr, left is -z = outside).
	for f: Array in [["n", tl, tr], ["e", tr, br], ["s", br, bl], ["w", bl, tl]]:
		if f[0] in skip:
			continue
		_face(f[1], f[2], y0, y1, col, holes.get(f[0], []))


## A hole for _shell: centred `c` metres along that face, `w` wide.
static func _hole(c: float, w: float, bottom: float, top: float) -> Array:
	return [c - w * 0.5, c + w * 0.5, bottom, top]


func _shells() -> void:
	var U := GkcTrack.U
	var Lm := GkcTrack.wall_lat("museum") / U
	var Ls := GkcTrack.wall_lat("studio") / U
	var Lh := GkcTrack.wall_lat("house") / U
	var white := Color("f4f8ff")
	# Museum: the main block, the corner block, the tunnel.
	var main := _r(80 - Lm, 262 + Lm, 300 + Lm, 410 + Lm)
	var lat_m := GkcTrack.wall_lat("museum")
	_shell(main, -0.3, MUSEUM_H, white, {"s": [_hole(lat_m, lat_m * 2.0, -1.0, 6.0)]}, ["n"])
	var corner := _r(80 - Lm, 262 - Lm, 110, 262 + Lm)
	_shell(corner, -0.3, MUSEUM_H, white, {"e": [_hole(corner.size.y * 0.5, corner.size.y, -1.0, 8.0)]}, ["s"])
	_slab(_r(80 + Lm, 262 + Lm, 300 + Lm, 410 + Lm), MUSEUM_H, Color("dfe9f5"), Color("f4f7fb"))
	_slab(_r(80 - Lm, 410 - Lm, 80 + Lm, 410 + Lm), MUSEUM_H, Color("dfe9f5"), Color("f4f7fb"))
	_slab(corner, MUSEUM_H, Color("dfe9f5"), Color("f4f7fb"))
	var sky := _r(80 - Lm, 262 + Lm, 80 + Lm, 410 - Lm)
	_boxm(Vector3(sky.get_center().x, MUSEUM_H - 0.2, sky.get_center().y), Vector3(sky.size.x, 0.1, sky.size.y), _glass())
	for k in 9:
		var z := sky.position.y + sky.size.y * k / 8.0
		_box(Vector3(sky.get_center().x, MUSEUM_H - 0.1, z), Vector3(sky.size.x, 0.4, 0.3), Color("9fb4cc"))
	# Glossy aero trim round the top.
	for rr: Rect2 in [main, corner]:
		_boxm(Vector3(rr.get_center().x, MUSEUM_H + 0.3, rr.get_center().y), Vector3(rr.size.x + 1.2, 0.6, rr.size.y + 1.2), _toon(Color("3fd0ff"), 2.0, 0.8))
	var tun := _r(300 - Lm, 410 + Lm, 300 + Lm, ARENA.position.y)
	_face(Vector2(tun.position.x, tun.end.y), tun.position, -0.3, 6.0, Color("b9c4d6"))
	_face(Vector2(tun.end.x, tun.position.y), tun.end, -0.3, 6.0, Color("b9c4d6"))
	_slab(_r(300 - Lm, 410 + Lm, 300 + Lm, 495), 6.0, Color("9aa6ba"), Color("4a5068"))
	# Roof terrace under the north end (the drive is the hall's floor).
	var ter := _r(300 - Lm, 228, 300 + Lm, 262 - Lm)
	_boxm(Vector3(ter.get_center().x, GkcTrack.ROOF_H * 0.5 - 0.1, ter.get_center().y), Vector3(ter.size.x, GkcTrack.ROOF_H, ter.size.y), _toon(white, 2.0))
	var ramp_base := _r(110, 262 - Lm, 300 + Lm, 262 + Lm)
	_face(Vector2(ramp_base.position.x, ramp_base.position.y), Vector2(ramp_base.end.x, ramp_base.position.y), -0.3, 1.0, white)
	# Studio.
	var studio := _r(760 - Ls, 440 - Ls, 975, 600 + Ls)
	var lat_s := GkcTrack.wall_lat("studio")
	_shell(studio, -0.3, STUDIO_H, Color("3a2a66"), {
		"n": [_hole(lat_s, lat_s * 2.0, -1.0, 12.0)],
		"e": [_hole(studio.size.y - lat_s, lat_s * 2.0, -1.0, 8.0)]})
	_slab(studio, STUDIO_H, Color("4a3a80"), Color("120e20"))
	var vest := _r(760 - Ls, 395, 760 + Ls, 440 - Ls)
	_slab(vest, 12.0, Color("4a3a80"), Color("1c1830"))
	_face(Vector2(vest.position.x, vest.end.y), vest.position, -0.3, 12.0, Color("3a2a66"))
	_face(Vector2(vest.end.x, vest.position.y), vest.end, -0.3, 12.0, Color("3a2a66"))
	# Marquee lights round the studio's top.
	for k in 60:
		var f := float(k) / 60.0
		var per := 2.0 * (studio.size.x + studio.size.y)
		var dd := f * per
		var p: Vector2
		if dd < studio.size.x:
			p = studio.position + Vector2(dd, -0.6)
		elif dd < studio.size.x + studio.size.y:
			p = Vector2(studio.end.x + 0.6, studio.position.y + dd - studio.size.x)
		elif dd < 2.0 * studio.size.x + studio.size.y:
			p = Vector2(studio.end.x - (dd - studio.size.x - studio.size.y), studio.end.y + 0.6)
		else:
			p = Vector2(studio.position.x - 0.6, studio.end.y - (dd - 2.0 * studio.size.x - studio.size.y))
		_boxm(Vector3(p.x, STUDIO_H - 1.5, p.y), Vector3(0.6, 0.6, 0.6), _glow(GAME_COLS[k % 6], 2.0))
	# House: basement, garage (the upper floors are in _house).
	var base := _r(800 - Lh, 168 - Lh, 962 + Lh, 262 + Lh)
	var lat_h := GkcTrack.wall_lat("house")
	var gx := mp(950, 0).x - base.position.x
	var bx := mp(962, 0).x - base.position.x
	_shell(base, -0.3, 6.0, Color("d8c8b0"), {
		"n": [[gx - lat_h, gx + lat_h, -1.0, 6.5]],
		"s": [[base.size.x - bx - lat_h, base.size.x - bx + lat_h, -1.0, 5.0]]})
	_slab(base, 6.0, Color("a08060"), Color("c9b394"))
	# Wooden joists and strip lights under the basement ceiling.
	var nj := int(base.size.x / 7.0)
	for k in nj:
		var x := base.position.x + base.size.x * (k + 0.5) / nj
		_box(Vector3(x, 5.25, base.get_center().y), Vector3(0.5, 0.5, base.size.y - 0.4), Color("8a5f3a"))
		if k % 2 == 0:
			for j in 3:
				var z := base.position.y + base.size.y * (j + 0.5) / 3.0
				_boxm(Vector3(x + 3.5, 5.45, z), Vector3(0.6, 0.12, 5.0), _glow(Color("fff1c8"), 2.0))
	var gar := _r(950 - Lh, 88, 950 + Lh, 168 - Lh)
	_shell(gar, -0.3, 15.0, Color("e8d8bc"), {"n": [_hole(gar.size.x * 0.5, lat_h * 2.0, GkcTrack.STREET_H - 0.5, GkcTrack.STREET_H + 6.0)]}, ["s"])
	_slab(gar, 15.0, Color("7a4a3a"), Color("d0c8bc"))


# --- 1 Bingit: the ice arena -----------------------------------------------------------

func _arena() -> void:
	var r := _r(ARENA.position.x, ARENA.position.y, ARENA.end.x, ARENA.end.y)
	var tun_x := mp(300, 0).x - r.position.x
	var door_z := mp(0, 650).y - r.position.y
	var lat_m := GkcTrack.wall_lat("museum")
	_shell(r, -0.3, ARENA_H, Color("e8423a"), {
		"n": [[tun_x - lat_m, tun_x + lat_m, -1.0, 6.0]],
		"e": [_hole(door_z, 17.0, -1.0, 8.0)]})
	_slab(r, ARENA_H, Color("d8d8e0"), Color("252b45"))
	# A white band and the rink's lights round the top outside.
	_boxm(Vector3(r.get_center().x, ARENA_H - 3.0, r.get_center().y), Vector3(r.size.x + 1.0, 2.0, r.size.y + 1.0), _toon(Color("fbfbff"), 2.0))
	# Rafters and lights inside.
	for k in 7:
		var x := r.position.x + r.size.x * (k + 0.5) / 7.0
		_box(Vector3(x, ARENA_H - 2.5, r.get_center().y), Vector3(0.6, 0.8, r.size.y - 2.0), Color("4a4f66"))
		for j in 4:
			var z := r.position.y + r.size.y * (j + 0.5) / 4.0
			_boxm(Vector3(x, ARENA_H - 3.2, z), Vector3(1.6, 0.4, 1.6), _glow(Color("fff6dc"), 2.5))
	var lamp := OmniLight3D.new()
	lamp.position = v3(r.get_center(), ARENA_H - 6.0)
	lamp.omni_range = 120.0
	lamp.light_energy = 1.3
	lamp.light_color = Color("f0f4ff")
	lamp.omni_attenuation = 0.6
	add_child(lamp)
	# The rink in the middle: ice, boards, lines, goals.
	var c := mp(262, 582)
	var ice := Toon.add(self, Toon.soft_box(Vector3(60, 0.1, 26), 6.0), _toon(Color("eef8ff"), 0.0, 0.6), Transform3D(Basis(), v3(c, 0.03)), "RinkIce")
	ice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x: float in [-30.0, 30.0]:
		_box(v3(c + Vector2(x, 0), 0.6), Vector3(0.3, 1.2, 26.3), Color.WHITE)
	for z: float in [-13.0, 13.0]:
		_box(v3(c + Vector2(0, z), 0.6), Vector3(60.3, 1.2, 0.3), Color.WHITE)
	_box(v3(c, 0.1), Vector3(0.6, 0.02, 26), Color("e0281e"), 0.0, 0.0)
	for x: float in [-10.0, 10.0]:
		_box(v3(c + Vector2(x, 0), 0.1), Vector3(0.5, 0.02, 26), Color("3356e0"), 0.0, 0.0)
	_put("ring", Toon.tube(0.6, 0.6, 0.02, 16), _toon(Color("3356e0"), 0.0), Transform3D(Basis(), v3(c, 0.1)))
	for s: float in [-1.0, 1.0]:
		var g := c + Vector2(s * 26.0, 0)
		_box(v3(g, 0.6), Vector3(1.2, 1.2, 0.1), Color("e0281e"))
		_box(v3(g + Vector2(s * 0.6, 0), 0.6), Vector3(0.1, 1.2, 1.8), Color("dddddd"))
	# The ice machine, parked by the benches.
	var zam := mp(330, 600)
	_box(v3(zam, 1.2), Vector3(5, 2.2, 2.6), Color("3356e0"))
	_box(v3(zam + Vector2(-1.2, 0), 2.6), Vector3(2.2, 1.0, 2.4), Color("ffd23a"))
	for s: float in [-1.0, 1.0]:
		_cyl(v3(zam + Vector2(1.6, s * 1.3), 0.0), 0.6, 0.4, Color("222222"))
	# Team benches.
	for s: float in [-1.0, 1.0]:
		_box(v3(c + Vector2(s * 12.0, 15.5), 0.5), Vector3(14, 1.0, 1.4), Color("6a3a2a"))
	# Big pennants hanging from the rafters in the games' colours.
	for k in 12:
		var p := r.position + Vector2(r.size.x * (0.1 + 0.8 * _rng.randf()), r.size.y * (0.1 + 0.8 * _rng.randf()))
		_box(v3(p, ARENA_H - 6.0), Vector3(3.0, 5.0, 0.1), GAME_COLS[k % 6], _rng.randf() * PI)


# --- 2 Echo: the museum -----------------------------------------------------------------

func _museum_decor() -> void:
	var lat := GkcTrack.wall_lat("museum")
	var line := GkcTrack.hall_line("museum")
	# Paintings along the gallery and atrium walls (both sides).
	var frames := [Color("ffd23a"), Color("c9a24a"), Color("3fd0ff")]
	for k in [1, 2]:
		var a := line[k]
		var b := line[k + 1]
		var d := (b - a).normalized()
		var rt := Vector2(-d.y, d.x)
		var len := a.distance_to(b)
		var at := 14.0
		while at < len - 10.0:
			for s: float in [-1.0, 1.0]:
				var p := a + d * at + rt * s * (lat - 0.05)
				var yaw := atan2(-d.y, d.x)
				var w := _rng.randf_range(3.5, 6.0)
				var h := _rng.randf_range(2.5, 4.0)
				_box(v3(p, 4.6), Vector3(w + 0.6, h + 0.6, 0.2), frames[_rng.randi() % 3], yaw)
				var art := Color.from_hsv(_rng.randf(), 0.55, 0.85)
				_box(v3(p - rt * s * 0.1, 4.6), Vector3(w, h, 0.2), art, yaw, 0.0)
				_ball(v3(p - rt * s * 0.25, 4.6 + _rng.randf_range(-0.6, 0.6)), Vector3(w * 0.35, h * 0.35, 0.1), art.inverted(), 0.0)
			at += _rng.randf_range(11.0, 15.0)
	# Statues on plinths in the atrium (aero glossy orbs and figures).
	var mid := (line[2] + line[3]) * 0.5
	var d2 := (line[3] - line[2]).normalized()
	var r2 := Vector2(-d2.y, d2.x)
	for k in 4:
		var p := line[2] + d2 * (25.0 + k * 22.0) + r2 * (lat - 2.2) * (1.0 if k % 2 == 0 else -1.0)
		_cyl(v3(p, 0.0), 1.1, 1.4, Color("e8eef6"))
		var orb := Toon.add(self, Toon.ball(1.1), Toon.mat(Color("3fd0ff"), 2.0, 1.0), Transform3D(Basis(), v3(p, 2.6)))
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Velvet ropes along the gallery and atrium (fans stand behind them).
	for k in [1, 2]:
		var a := line[k]
		var b := line[k + 1]
		var d := (b - a).normalized()
		var rt := Vector2(-d.y, d.x)
		var len := a.distance_to(b)
		var at := 8.0
		while at < len - 6.0:
			for s: float in [-1.0, 1.0]:
				var p := a + d * at + rt * s * (track.road_width * 0.5 + 1.0)
				_cyl(v3(p, 0.0), 0.12, 1.0, Color("e0c060"), 1.0)
				_ball(v3(p, 1.05), Vector3(0.3, 0.3, 0.3), Color("e0c060"), 1.0)
				_wall(p, p + d * 4.0, 0.75, 0.85, Color("a3121f"), 0.12)
			at += 4.0
	# The museum's name over the front of the tunnel (inside the arena).
	var tun := mp(300, 495)
	_label(self, "MUSEUM", 0.03, Color("bff2ff"), Transform3D(Basis(Vector3.UP, PI), v3(tun + Vector2(0, 0.5), 7.2)))
	# Ramp rails (the ramp climbs out into the open, up to the roof).
	var rl := GkcTrack.hall_side("museum", -lat)
	var rr := GkcTrack.hall_side("museum", lat)
	for k in [4, 5, 6]:
		var h0 := float(GkcTrack.HALLS["museum"][k][2])
		var h1 := float(GkcTrack.HALLS["museum"][k + 1][2])
		for side: PackedVector2Array in [rl, rr]:
			var n := int(side[k].distance_to(side[k + 1]) / 3.0)
			for j in n + 1:
				var f := float(j) / maxf(n, 1)
				var p := side[k].lerp(side[k + 1], f)
				_cyl(v3(p, lerpf(h0, h1, f)), 0.12, 1.4, Color("3fd0ff"), 1.0)
	# The roof's edge: a kicker strip and chevrons to aim at.
	var edge := mp(300, 228)
	_box(v3(edge + Vector2(0, 1.0), GkcTrack.ROOF_H + 0.05), Vector3(14, 0.1, 2.0), Color("ffb02e"), 0.0, 0.0)
	for k in 3:
		_box(v3(edge + Vector2(0, 4.0 + k * 3.0), GkcTrack.ROOF_H + 0.06), Vector3(8, 0.05, 0.7), Color.WHITE, 0.0, 0.0)


# --- 3 Hop: the concert ---------------------------------------------------------------

func _concert() -> void:
	var s0 := mp(70, 26)
	var s1 := mp(220, 66)
	var stage := Rect2(s0, s1 - s0)
	_boxm(Vector3(stage.get_center().x, 0.8, stage.get_center().y), Vector3(stage.size.x, 1.6, stage.size.y), _toon(Color("2a1f3a"), 2.0))
	_box(Vector3(stage.get_center().x, 1.6, stage.end.y - 0.4), Vector3(stage.size.x, 0.2, 0.8), Color("ff5aa8"))
	# Paper backdrop: a big cut-out sun and zig-zag hills, paper white edges.
	var back := stage.position.y + 1.0
	_box(Vector3(stage.get_center().x, 9.0, back), Vector3(stage.size.x - 4.0, 16.0, 0.5), Color("fff3dc"))
	_box(Vector3(stage.get_center().x, 9.0, back + 0.35), Vector3(stage.size.x - 6.0, 14.0, 0.3), Color("4a2a7a"), 0.0, 0.0)
	var sun := Toon.add(self, Toon.tube(6.0, 6.0, 0.3, 24), _toon(Color("ffd23a"), 2.0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(stage.get_center().x, 10.0, back + 0.7)))
	sun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 7:
		var x := stage.position.x + 6.0 + k * (stage.size.x - 12.0) / 6.0
		_box(Vector3(x, 4.0, back + 0.9), Vector3(7.0, 7.0, 0.3), [Color("2dd99b"), Color("ff5aa8"), Color("3a7bff")][k % 3], 0.0, 2.0)
	# Speaker stacks either side of the stage and along its front (they thump).
	for x: float in [stage.position.x - 5.0, stage.end.x + 5.0]:
		for j in 3:
			_box(Vector3(x, 2.0 + j * 4.0, stage.get_center().y), Vector3(6.0, 3.8, 5.0), Color("1a1a22"))
			_cyl(Vector3(x, 1.0 + j * 4.0, stage.get_center().y + 2.55), 1.3, 0.1, Color("555566"))
	# Lighting truss over the stage, beams of coloured light.
	for x: float in [stage.position.x + 2.0, stage.end.x - 2.0]:
		_box(Vector3(x, 9.0, stage.end.y - 1.0), Vector3(0.6, 18.0, 0.6), Color("888899"))
	_box(Vector3(stage.get_center().x, 18.0, stage.end.y - 1.0), Vector3(stage.size.x, 0.8, 0.8), Color("888899"))
	for k in 6:
		var x := stage.position.x + 8.0 + k * (stage.size.x - 16.0) / 5.0
		var beam := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.4
		cone.bottom_radius = 4.0
		cone.height = 22.0
		beam.mesh = cone
		beam.material_override = _beam(GAME_COLS[(k + 2) % 6], 0.18)
		beam.transform = Transform3D(Basis(Vector3.RIGHT, -0.6 - 0.1 * (k % 2)), Vector3(x, 17.0 - 9.0, stage.end.y - 1.0 + 6.5))
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
	# Big paper music notes on poles round the field.
	for p: Vector2 in [mp(60, 120), mp(240, 120), mp(350, 140), mp(420, 60), mp(330, 190)]:
		_cyl(v3(p, 0.0), 0.2, 8.0, Color("dddddd"), 1.0)
		_ball(v3(p + Vector2(0.8, 0), 8.0), Vector3(2.4, 1.8, 0.3), Color("ff5aa8"))
		_box(v3(p + Vector2(1.9, 0), 10.0), Vector3(0.3, 4.0, 0.3), Color("ff5aa8"))
	# Sound desk in the middle of the field.
	var fohp := mp(250, 118)
	_box(v3(fohp, 1.6), Vector3(8, 3.2, 5), Color("2a2a34"))
	_box(v3(fohp, 3.4), Vector3(9, 0.3, 6), Color("ff5aa8"))


# --- 4 Seedling: the rocket garden -------------------------------------------------------

func _garden() -> void:
	var c := mp(590, 125)
	# Launch pad.
	Toon.add(self, Toon.tube(16.0, 17.0, 0.6, 40), _toon(Color("c9b48a"), 2.0), Transform3D(Basis(), v3(c, 0.3)))
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		_box(v3(c + Vector2.from_angle(a) * 12.0, 0.65), Vector3(5, 0.1, 1.0), Color("ffd23a"), a, 0.0)
	# The Captain's rocket: white body, red nose and fins, round windows.
	var body := Toon.add(self, Toon.tube(4.2, 4.6, 30.0, 28), _toon(Color("f6f6f2"), 3.0), Transform3D(Basis(), v3(c, 16.0)))
	body.name = "Rocket"
	Toon.add(self, Toon.tube(0.2, 4.2, 9.0, 28), _toon(Color("e8423a"), 3.0), Transform3D(Basis(), v3(c, 35.5)))
	for k in 4:
		var a := TAU * k / 4.0
		var p := c + Vector2.from_angle(a) * 5.4
		_box(v3(p, 4.5), Vector3(4.5, 8.0, 0.5), Color("e8423a"), -a + PI * 0.5)
	for k in 3:
		var y := 14.0 + k * 7.0
		for a: float in [0.6, 2.2, 3.8, 5.3]:
			var p := c + Vector2.from_angle(a) * 4.45
			_ball(v3(p, y), Vector3(1.6, 1.6, 1.6), Color("7fd3ff"))
	# Service tower beside it.
	var tw := c + Vector2(-11, 4)
	for k in 9:
		_box(v3(tw, 2.0 + k * 4.0), Vector3(4.0, 0.5, 4.0), Color("e8833a"))
	for s in [Vector2(-1.8, -1.8), Vector2(1.8, -1.8), Vector2(-1.8, 1.8), Vector2(1.8, 1.8)]:
		_box(v3(tw + s, 18.0), Vector3(0.4, 36.0, 0.4), Color("e8833a"))
	_box(v3(tw + Vector2(4.5, 0), 24.0), Vector3(6.0, 0.6, 1.4), Color("e8833a"))
	# Giant garden plants, flowers and trees (kept off the road).
	var g0 := mp(448, 18)
	var g1 := mp(728, 258)
	var placed := 0
	var tries := 0
	while placed < 70 and tries < 600:
		tries += 1
		var p := Vector2(_rng.randf_range(g0.x, g1.x), _rng.randf_range(g0.y, g1.y))
		if _road_near(p).x < 13.0 or p.distance_to(c) < 22.0:
			continue
		placed += 1
		match placed % 4:
			0:
				var h := _rng.randf_range(4.0, 8.0)
				_cyl(v3(p), 0.5, h, Color("7a5a3a"))
				_ball(v3(p, h + 2.0), Vector3(7, 5.5, 7), Color("3f9a3a"))
			1:
				var h := _rng.randf_range(5.0, 11.0)
				_cyl(v3(p), 0.3, h, Color("4caa3a"), 1.0)
				var petal: Color = [Color("ff6b9a"), Color("ffd23a"), Color("b98aff"), Color("ffffff")][_rng.randi() % 4]
				for k in 6:
					var a := TAU * k / 6.0
					_ball(v3(p + Vector2.from_angle(a) * 1.4, h), Vector3(2.2, 0.5, 1.4), petal, 1.0)
				_ball(v3(p, h + 0.1), Vector3(1.4, 0.8, 1.4), Color("ffb02e"), 1.0)
			2:
				var h := _rng.randf_range(1.5, 3.0)
				_cyl(v3(p), 0.6, h, Color("f2ead8"), 1.0)
				_ball(v3(p, h), Vector3(4.0, 2.2, 4.0), Color("e8423a"), 2.0)
			_:
				var a := _rng.randf() * TAU
				_ball(v3(p, 0.6), Vector3(9.0, 1.2, 4.0), Color("5cc04a"), 2.0)
				_box(v3(p, 0.7), Vector3(8.0, 0.1, 0.2), Color("3a8a2a"), a, 0.0)
	# The creek, flowing under the road (a wooden bridge where they cross).
	var creek := PackedVector3Array()
	for k in 25:
		var t := k / 24.0
		var a := Vector2(455, 200)
		var cc := Vector2(520, 170)
		var b := Vector2(560, 245)
		var q := a.lerp(cc, t).lerp(cc.lerp(b, t), t)
		var mq := mp(q.x, q.y)
		creek.append(Vector3(mq.x, 0.0, mq.y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in creek.size() - 1:
		var d := (creek[k + 1] - creek[k]).normalized()
		var rt := d.cross(Vector3.UP) * 3.2
		var y := Vector3.UP * 0.02
		for v in [creek[k] - rt + y, creek[k + 1] - rt + y, creek[k + 1] + rt + y, creek[k] - rt + y, creek[k + 1] + rt + y, creek[k] + rt + y]:
			st.add_vertex(v)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("58c8d4")
	water.roughness = 0.1
	water.emission_enabled = true
	water.emission = Color("2a7a8a")
	water.emission_energy_multiplier = 0.3
	_commit(st, water, "Creek")
	for k in creek.size():
		var p := Vector2(creek[k].x, creek[k].z)
		var near := _road_near(p)
		if near.x < 10.0:
			var d := (creek[mini(k + 1, creek.size() - 1)] - creek[maxi(k - 1, 0)]).normalized()
			for s: float in [-1.0, 1.0]:
				var rp := p + Vector2(d.x, d.z) * 4.0 * s
				_box(v3(rp, 0.6), Vector3(0.3, 1.2, 0.3), Color("8a5a2a"))


# --- 5 Share: the street, the house, the yard -----------------------------------------------

func _street() -> void:
	# Neighbours' houses along the far side of the street, on the hill.
	var xs := [790.0, 840.0, 890.0, 940.0]
	for k in xs.size():
		var p := mp(xs[k], -8)
		var h := GkcTrack.hill_h(p)
		var col: Color = [Color("f2c4a0"), Color("a8d0e6"), Color("f6e6a0"), Color("c8e6b0")][k]
		_box(v3(p, h + 4.0), Vector3(16, 8, 12), col)
		var roof := Toon.add(self, _prism(Vector3(17.5, 5.0, 13.5)), _toon(Color("8a4a3a"), 2.0), Transform3D(Basis(), v3(p, h + 8.0)))
		roof.name = "NeighbourRoof"
		_box(v3(p + Vector2(0, 6.05), h + 1.6), Vector3(2.0, 3.2, 0.2), Color("6a3a2a"))
		for s: float in [-1.0, 1.0]:
			_box(v3(p + Vector2(s * 4.5, 6.05), h + 4.5), Vector3(3.0, 2.2, 0.2), Color("bfe9ff"))
		# Mailbox by the kerb.
		var mb := mp(xs[k] + 8, 22)
		_box(v3(mb, GkcTrack.hill_h(mb) + 0.6), Vector3(0.15, 1.2, 0.15), Color("6a4a2a"))
		_box(v3(mb, GkcTrack.hill_h(mb) + 1.3), Vector3(0.5, 0.45, 0.8), Color("3a7bff"))
	# Street lamps.
	for x in range(780, 920, 28):
		for s: float in [-1.0, 1.0]:
			var p := mp(float(x), 38.0 + s * 16.0)
			var h := GkcTrack.hill_h(p)
			_cyl(v3(p, h), 0.15, 6.0, Color("3a3a44"), 1.0)
			_boxm(v3(p, h + 6.1), Vector3(0.7, 0.4, 0.7), _glow(Color("ffe6a0"), 2.0))


## A gable roof prism (size x wide, y tall, z deep), base at 0.
static func _prism(s: Vector3) -> ArrayMesh:
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-hx, 0, -hz)
	var b := Vector3(hx, 0, -hz)
	var c := Vector3(hx, 0, hz)
	var d := Vector3(-hx, 0, hz)
	var e := Vector3(-hx, s.y, 0)
	var f := Vector3(hx, s.y, 0)
	for v in [a, e, f, a, f, b, d, c, f, d, f, e, a, d, e, b, f, c]:
		st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _house() -> void:
	var Lh := GkcTrack.wall_lat("house") / GkcTrack.U
	var base := _r(800 - Lh, 168 - Lh, 962 + Lh, 262 + Lh)
	# Upper storeys on top of the basement, a gable roof.
	var c := base.get_center()
	_box(v3(c, 6.0 + 4.0), Vector3(base.size.x, 8.0, base.size.y), Color("f2e0c4"))
	_box(v3(c, 14.0 + 4.0), Vector3(base.size.x * 0.7, 8.0, base.size.y * 0.8), Color("f2e0c4"))
	var roof := Toon.add(self, _prism(Vector3(base.size.x * 0.74, 9.0, base.size.y * 0.86)), _toon(Color("8a4a3a"), 2.0), Transform3D(Basis(), v3(c, 22.0)))
	roof.name = "HouseRoof"
	# Windows all round.
	for k in 8:
		var x := base.position.x + base.size.x * (k + 0.5) / 8.0
		for z: float in [base.position.y - 0.05, base.end.y + 0.05]:
			_box(Vector3(x, 10.0, z), Vector3(4.0, 3.0, 0.2), Color("bfe9ff"), 0.0, 1.5)
	for k in 4:
		var z := base.position.y + base.size.y * (k + 0.5) / 4.0
		for x: float in [base.position.x - 0.05, base.end.x + 0.05]:
			_box(Vector3(x, 10.0, z), Vector3(0.2, 3.0, 4.0), Color("bfe9ff"), 0.0, 1.5)
	# Basement windows (small, high up) along the south side.
	for k in 6:
		var x := base.position.x + base.size.x * (k + 0.5) / 6.0
		_box(Vector3(x, 4.6, base.end.y + 0.1), Vector3(3.0, 1.2, 0.2), Color("bfe9ff"), 0.0, 1.5)
	# The garage door (rolled up) and the driveway lights.
	var gd := mp(950, 88)
	_box(v3(gd + Vector2(0, -0.4), GkcTrack.STREET_H + 6.3), Vector3(GkcTrack.wall_lat("house") * 2.0, 0.6, 0.8), Color("c0b8a8"))
	# The basement hangout in the middle (behind the couch-back walls).
	var isl := _r(800 + Lh, 168 + Lh, 962 + Lh, 262 - Lh)
	var ic := isl.get_center()
	_boxm(Vector3(ic.x, 0.06, ic.y), Vector3(isl.size.x, 0.06, isl.size.y), _toon(Color("8a6a9a"), 0.0))
	_boxm(Vector3(ic.x, 0.1, ic.y), Vector3(isl.size.x * 0.5, 0.05, isl.size.y * 0.55), _toon(Color("d8b04a"), 0.0))
	# A couch, coffee table, the big TV, armchairs, beanbags, crates, the vending machine.
	_couch(ic + Vector2(0, isl.size.y * 0.22), 0.0, 18.0)
	_box(v3(ic, 1.1), Vector3(14, 0.4, 6), Color("8a5a2a"))
	for s in [Vector2(-6.5, -2.5), Vector2(6.5, -2.5), Vector2(-6.5, 2.5), Vector2(6.5, 2.5)]:
		_box(v3(ic + s, 0.5), Vector3(0.5, 1.0, 0.5), Color("6a4a2a"))
	_box(v3(ic + Vector2(0, -isl.size.y * 0.36), 4.5), Vector3(24, 13, 0.8), Color("1a1a22"))
	_boxm(v3(ic + Vector2(0, -isl.size.y * 0.36 + 0.45), 4.5), Vector3(22, 11.5, 0.1), _glow(Color("3fd0ff"), 1.0))
	_label(self, "GO!", 0.06, Color("ffd23a"), Transform3D(Basis(), v3(ic + Vector2(0, -isl.size.y * 0.36 + 0.55), 4.6)), UIStyle.LOGO_FONT, 200)
	for s: float in [-1.0, 1.0]:
		_couch(ic + Vector2(s * isl.size.x * 0.3, 0), s * PI * 0.5, 9.0)
	for k in 8:
		var p := ic + Vector2(_rng.randf_range(-0.45, 0.45) * isl.size.x, _rng.randf_range(-0.3, 0.3) * isl.size.y)
		if p.distance_to(ic) < 12.0:
			continue
		_ball(v3(p, 0.9), Vector3(3.2, 1.8, 3.2), GAME_COLS[k % 6])
	_box(v3(Vector2(isl.end.x - 3.0, isl.position.y + 4.0), 2.6), Vector3(3.5, 5.2, 2.6), Color("d8403a"))
	_boxm(v3(Vector2(isl.end.x - 3.0, isl.position.y + 5.4), 3.0), Vector3(2.6, 3.4, 0.1), _glow(Color("ffe6a0"), 1.2))
	for k in 6:
		_box(v3(Vector2(isl.position.x + 4.0 + k * 2.2, isl.end.y - 3.0), 0.6), Vector3(1.8, 1.2, 1.8), Color("b07a3a"))
	var bulb := OmniLight3D.new()
	bulb.position = v3(ic, 5.0)
	bulb.omni_range = 70.0
	bulb.light_energy = 1.2
	bulb.light_color = Color("ffd9a0")
	add_child(bulb)


## A couch: seat, back, arms (centre, yaw, length).
func _couch(at: Vector2, yaw: float, len: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var col := Color("6b4fa0")
	_put("box", _box_mesh(), _toon(col), Transform3D(b * Basis.from_scale(Vector3(len, 1.4, 4.0)), v3(at, 0.7)))
	_put("box", _box_mesh(), _toon(col), Transform3D(b * Basis.from_scale(Vector3(len, 2.6, 1.0)), v3(at, 1.6) + b * Vector3(0, 0, 1.8)))
	for s: float in [-1.0, 1.0]:
		_put("box", _box_mesh(), _toon(col.darkened(0.15)), Transform3D(b * Basis.from_scale(Vector3(1.0, 2.0, 4.0)), v3(at, 1.0) + b * Vector3(s * len * 0.5, 0, 0)))


func _yard() -> void:
	# Lawn, the picket fence with its gate, sprinklers, a tree, a paddling pool.
	var f0 := mp(745, 368)
	var f1 := mp(980, 368)
	var gate := mp(760, 368)
	var x := f0.x
	while x < f1.x:
		if absf(x - gate.x) > 10.0:
			_box(Vector3(x, 0.6, f0.y), Vector3(0.18, 1.2, 0.18), Color.WHITE, 0.0, 1.0)
		x += 1.2
	_wall(f0, Vector2(gate.x - 10.0, f0.y), 0.4, 0.55, Color.WHITE, 0.1)
	_wall(Vector2(gate.x + 10.0, f0.y), f1, 0.4, 0.55, Color.WHITE, 0.1)
	var tree := mp(870, 300)
	_cyl(v3(tree), 0.9, 7.0, Color("7a5a3a"))
	_ball(v3(tree, 10.0), Vector3(11, 9, 11), Color("3f9a3a"))
	var pool := mp(930, 352)
	Toon.add(self, Toon.tube(4.0, 4.0, 0.9, 32), _toon(Color("3a7bff"), 2.0), Transform3D(Basis(), v3(pool, 0.45)))
	Toon.add(self, Toon.tube(3.5, 3.5, 0.05, 32), _toon(Color("8fe0ff"), 0.0, 0.8), Transform3D(Basis(), v3(pool, 0.8)))
	for p: Vector2 in [mp(830, 318), mp(870, 360)]:
		_cyl(v3(p), 0.2, 0.4, Color("444444"), 1.0)
		var spray := CPUParticles3D.new()
		spray.position = v3(p, 0.4)
		spray.amount = 60
		spray.lifetime = 1.4
		spray.direction = Vector3(1, 2.2, 0)
		spray.spread = 25.0
		spray.initial_velocity_min = 5.0
		spray.initial_velocity_max = 6.5
		spray.gravity = Vector3(0, -9.0, 0)
		var q := SphereMesh.new()
		q.radius = 0.08
		q.height = 0.16
		q.radial_segments = 6
		q.rings = 3
		q.material = _glow(Color("bfefff"), 0.6)
		spray.mesh = q
		add_child(spray)
		_floats.append([spray, 0.0, 0.0, -1.0, _rng.randf() * TAU])   # (spins: see _process)
	# Patio under the back door.
	var pat := mp(962, 300)
	_boxm(v3(pat, 0.02), Vector3(24, 0.04, 16), _toon(Color("b8a890"), 0.0))


# --- 6 Tingot: the game show studio ---------------------------------------------------------

func _studio() -> void:
	var Ls := GkcTrack.wall_lat("studio") / GkcTrack.U
	var isl := _r(760 - Ls, 440 + Ls, 940 - Ls, 560 - Ls)
	var c := isl.get_center()
	# A stage under the wheel, the giant prize wheel (spins), its pointer.
	_boxm(Vector3(c.x, 0.6, c.y), Vector3(36, 1.2, 24), _toon(Color("3a2a66"), 2.0))
	_box(Vector3(c.x, 1.25, c.y + 12.0), Vector3(36, 0.1, 0.6), Color("ffd23a"), 0.0, 0.0)
	_wheel = Node3D.new()
	_wheel.name = "PrizeWheel"
	_wheel.position = v3(c, 12.0)
	add_child(_wheel)
	var wedges := 12
	for k in wedges:
		var a := TAU * k / wedges
		var piv := Node3D.new()
		piv.rotation.z = a
		_wheel.add_child(piv)
		Toon.add(piv, _wedge(9.0, TAU / wedges), _toon(GAME_COLS[k % 6], 2.0), Transform3D(Basis(), Vector3(0, 0, 0)))
		var dot := Toon.add(piv, Toon.ball(0.45), _glow(Color("fff6dc"), 2.0), Transform3D(Basis(), Vector3(8.6, 0, 0.6)))
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Toon.add(_wheel, Toon.tube(1.6, 1.6, 2.4, 24), _toon(Color("ffd23a"), 2.0, 0.8), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	_box(v3(c + Vector2(0, 0), 2.6), Vector3(1.5, 3.0, 1.5), Color("8a7aa0"))
	_box(v3(c, 6.5), Vector3(0.8, 10.0, 0.8), Color("8a7aa0"))
	var ptr := MeshInstance3D.new()
	ptr.mesh = _prism(Vector3(1.6, 2.6, 0.6))
	ptr.material_override = _toon(Color("e0281e"), 2.0)
	ptr.transform = Transform3D(Basis(Vector3.FORWARD, PI), Vector3(c.x, 23.2, c.y + 0.4))
	add_child(ptr)
	# "Applause" signs over the stage, lit.
	for s: float in [-1.0, 1.0]:
		var sp := v3(c + Vector2(s * 16.0, 0), 18.0)
		_box(sp, Vector3(9, 2.4, 0.6), Color("1a1a22"))
		_label(self, "APPLAUSE", 0.018, Color("ff4a4a"), Transform3D(Basis(), sp + Vector3(0, 0, 0.35)))
		_label(self, "APPLAUSE", 0.018, Color("ff4a4a"), Transform3D(Basis(Vector3.UP, PI), sp - Vector3(0, 0, 0.35)))
	# Lighting rig under the roof, coloured spot cones, two lamps.
	for k in 5:
		var x := isl.position.x + isl.size.x * (k + 0.5) / 5.0
		_box(Vector3(x, STUDIO_H - 2.0, c.y), Vector3(0.5, 0.5, isl.size.y + 30.0), Color("555566"))
		for j in 3:
			var z := c.y + (j - 1) * 22.0
			var beam := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.3
			cone.bottom_radius = 3.2
			cone.height = STUDIO_H - 3.0
			beam.mesh = cone
			beam.material_override = _beam(GAME_COLS[(k + j) % 6], 0.12)
			beam.position = Vector3(x, (STUDIO_H - 2.0) * 0.5, z)
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(beam)
	for p: Vector2 in [c + Vector2(-50, 0), c + Vector2(50, 0), c + Vector2(0, 45)]:
		var lamp := OmniLight3D.new()
		lamp.position = v3(p, 16.0)
		lamp.omni_range = 70.0
		lamp.light_energy = 1.4
		lamp.light_color = Color("ffe0f0")
		lamp.omni_attenuation = 0.7
		add_child(lamp)
	# Audience risers round the island (fans go on them: see _crowds).
	for edge: Array in _studio_edges():
		var a: Vector2 = edge[0]
		var b: Vector2 = edge[1]
		var n: Vector2 = edge[2]
		for row in 5:
			var off := 1.5 + row * 1.8
			_wall(a + n * off, b + n * off, 0.0, 0.5 + row * 0.9, Color("4a3a80").lightened(row * 0.05), 1.8, 0.0)
	# Tingot, flying over the wheel in his victory pose (cross-legged, floating).
	_tingot_up(v3(c, 19.0))


## The studio island's edges facing the road: [from, to, inward normal].
func _studio_edges() -> Array:
	var Ls := GkcTrack.wall_lat("studio") / GkcTrack.U
	var isl := _r(760 - Ls, 440 + Ls, 940 - Ls, 560 - Ls)
	return [
		[Vector2(isl.position.x + 10.0, isl.position.y), Vector2(isl.end.x, isl.position.y), Vector2(0, 1)],
		[Vector2(isl.end.x, isl.position.y + 6.0), Vector2(isl.end.x, isl.end.y - 6.0), Vector2(-1, 0)],
		[Vector2(isl.end.x, isl.end.y), Vector2(isl.position.x + 10.0, isl.end.y), Vector2(0, -1)],
	]


## A pie wedge in the XY plane (radius r, angle span), facing +Z and -Z.
static func _wedge(r: float, span: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 6
	for k in n:
		var a0 := span * k / n
		var a1 := span * (k + 1) / n
		var p0 := Vector3(cos(a0) * r, sin(a0) * r, 0.0)
		var p1 := Vector3(cos(a1) * r, sin(a1) * r, 0.0)
		for z: float in [0.35, -0.35]:
			var o := Vector3(0, 0, z)
			if z > 0.0:
				for v in [o, p0 + o, p1 + o]:
					st.add_vertex(v)
			else:
				for v in [o, p1 + o, p0 + o]:
					st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _tingot_up(at: Vector3) -> void:
	var def := Roster.find("tingot")
	if def == null or def.id != "tingot":
		return
	var k := Kart.new()
	k.setup(def)
	k.name = "TingotHost"
	k.set_physics_process(false)
	k.set_process(false)
	k.position = at
	k.rotation.y = PI
	add_child(k)
	k.remove_from_group("karts")
	for a in k.find_children("*", "AudioStreamPlayer3D", true, false):
		(a as AudioStreamPlayer3D).queue_free()
	for a in k.find_children("*", "CollisionShape3D", true, false):
		(a as CollisionShape3D).disabled = true
	for vi in k.find_children("*", "VisualInstance3D", true, false):
		if not k.driver.is_ancestor_of(vi):
			(vi as VisualInstance3D).visible = false
	k.scale = Vector3.ONE * 3.0
	_tingot = k.driver
	_tingot_state = {"steer": 0.0, "throttle": 0.0, "speed_ratio": 0.0, "drifting": false, "drift_dir": 0,
		"drift_tier": 0, "boosting": false, "airborne": false, "spinning": false, "events": [], "finished": true}


# --- 7 Celebration Boulevard and the plaza -------------------------------------------------

func _boulevard() -> void:
	# Bunting and flags along both sides, balloons, lamp posts, confetti cannons.
	var idx := _samples("blvd")
	idx.append_array(_samples("plaza"))
	for j in idx.size():
		var i: int = idx[j]
		if j % 8 != 0:
			continue
		for s: float in [-1.0, 1.0]:
			var p := _at(i, s * (track.road_width * 0.5 + 1.6))
			var pp := Vector2(p.x, p.z)
			if _road_near(pp).x < track.road_width * 0.5 + 1.0:
				continue
			_cyl(p, 0.14, 8.0, Color("f4f1e8"), 1.0)
			_box(p + Vector3.UP * 7.0 + track.rights[i] * s * 0.9, Vector3(0.05, 1.6, 1.8), GAME_COLS[(j / 8) % 6], atan2(track.rights[i].x, track.rights[i].z) + PI * 0.5, 1.0)
			if (j / 8) % 3 == 0:
				_cannons.append(p + Vector3.UP * 1.0)
				_box(p + Vector3.UP * 0.9, Vector3(1.2, 1.8, 1.2), Color("e0281e"))
				var bp := p + Vector3.UP * 11.0 + track.rights[i] * s * 1.5
				_ball(bp, Vector3(1.6, 2.0, 1.6), GAME_COLS[_rng.randi() % 6], 1.5)
				_box(bp - Vector3.UP * 2.0, Vector3(0.04, 2.6, 0.04), Color.WHITE, 0.0, 0.0)
	# Parade floats on the lane south of the boulevard (one per game), moving.
	var span := track.zone_span("blvd")
	for k in 6:
		var node := Node3D.new()
		node.name = "Float%d" % k
		add_child(node)
		_float_build(node, k)
		var from := span.x + 60.0
		var to := span.y - 10.0
		_floats.append([node, from, to, 2.5 + k * 0.15, float(k) / 6.0])


## A parade float: a decorated platform on hidden wheels and its game's
## centrepiece.
func _float_build(n: Node3D, k: int) -> void:
	var col: Color = GAME_COLS[k]
	Toon.add(n, Toon.soft_box(Vector3(5.0, 1.4, 9.0), 6.0), Toon.mat(col, 3.0), Transform3D(Basis(), Vector3(0, 1.0, 0)))
	Toon.add(n, Toon.box(Vector3(5.4, 0.3, 9.4)), Toon.mat(Color.WHITE, 2.0), Transform3D(Basis(), Vector3(0, 1.75, 0)))
	match k:
		0:   # Bingit: a giant puck and a crossed pair of sticks
			Toon.add(n, Toon.tube(2.0, 2.0, 1.0, 28), Toon.mat(Color("1a1a22"), 3.0), Transform3D(Basis(), Vector3(0, 2.4, 1.5)))
			for s: float in [-1.0, 1.0]:
				Toon.add(n, Toon.box(Vector3(0.3, 6.0, 0.3)), Toon.mat(Color("c98a4a"), 2.0), Transform3D(Basis(Vector3.FORWARD, s * 0.5), Vector3(0, 4.5, -2.0)))
		1:   # Echo: a big glossy orb with a guard's cap
			Toon.add(n, Toon.ball(2.2), Toon.mat(Color("bfefff"), 2.0, 1.0), Transform3D(Basis(), Vector3(0, 4.0, 0)))
			Toon.add(n, Toon.tube(1.5, 1.7, 0.7, 24), Toon.mat(Color("1d4fae"), 2.0, 0.6), Transform3D(Basis(), Vector3(0, 6.2, 0)))
		2:   # Hop: paper speakers and a music note
			for s: float in [-1.0, 1.0]:
				Toon.add(n, Toon.box(Vector3(1.6, 3.0, 1.6)), Toon.mat(Color("1a1a22"), 3.0), Transform3D(Basis(), Vector3(s * 1.4, 3.4, -2.5)))
			Toon.add(n, Toon.ball(1.0), Toon.mat(Color("ff5aa8"), 3.0), Transform3D(Basis().scaled(Vector3(1.3, 1.0, 0.4)), Vector3(0, 3.0, 2.0)))
			Toon.add(n, Toon.box(Vector3(0.3, 3.2, 0.3)), Toon.mat(Color("ff5aa8"), 3.0), Transform3D(Basis(), Vector3(1.1, 4.6, 2.0)))
		3:   # Seedling: a little rocket and a giant sprout
			Toon.add(n, Toon.tube(0.8, 0.9, 4.0, 20), Toon.mat(Color("f6f6f2"), 3.0), Transform3D(Basis(), Vector3(0, 4.0, -2.0)))
			Toon.add(n, Toon.tube(0.05, 0.8, 1.6, 20), Toon.mat(Color("e8423a"), 3.0), Transform3D(Basis(), Vector3(0, 6.8, -2.0)))
			Toon.add(n, Toon.ball(1.3), Toon.mat(Color("8fe04a"), 3.0), Transform3D(Basis(), Vector3(0, 3.2, 2.0)))
			Toon.add(n, Toon.ball(0.7), Toon.mat(Color("5cc04a"), 3.0), Transform3D(Basis().scaled(Vector3(1.4, 0.5, 0.8)), Vector3(0.8, 4.7, 2.0)))
		4:   # Share: a giant couch and a giant soda can
			Toon.add(n, Toon.box(Vector3(4.0, 1.2, 2.0)), Toon.mat(Color("6b4fa0"), 3.0), Transform3D(Basis(), Vector3(0, 2.5, 0)))
			Toon.add(n, Toon.box(Vector3(4.0, 1.6, 0.6)), Toon.mat(Color("6b4fa0"), 3.0), Transform3D(Basis(), Vector3(0, 3.3, 1.0)))
			Toon.add(n, Toon.tube(0.9, 0.9, 3.0, 20), Toon.mat(Color("d82a2a"), 3.0), Transform3D(Basis(), Vector3(0, 3.4, -3.0)))
		5:   # Tingot: a prize wheel and a buzzer
			Toon.add(n, Toon.tube(2.2, 2.2, 0.4, 24), Toon.mat(Color("ffd23a"), 3.0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 4.4, -1.0)))
			Toon.add(n, Toon.tube(0.9, 1.0, 0.8, 20), Toon.mat(Color("e0281e"), 3.0), Transform3D(Basis(), Vector3(0, 2.3, 2.5)))
	# Streamers.
	for s: float in [-1.0, 1.0]:
		Toon.add(n, Toon.box(Vector3(0.05, 0.8, 9.0)), Toon.mat(GAME_COLS[(k + 3) % 6], 0.0), Transform3D(Basis(), Vector3(s * 2.65, 1.0, 0)))


func _finish_arch() -> void:
	var t := track.transform_at(0.0)
	var root := Node3D.new()
	root.name = "FinishArch"
	root.transform = track.global_transform.affine_inverse() * t
	root.position.y = 0.0
	add_child(root)
	var span := track.road_width * 0.5 + 3.5
	# Six coloured pillars, three a side, stepping up to the arch.
	for s: float in [-1.0, 1.0]:
		for k in 3:
			var col: Color = GAME_COLS[k + (0 if s < 0.0 else 3)]
			var h := 10.0 + k * 3.0
			Toon.add(root, Toon.tube(0.9, 1.1, h, 16), Toon.mat(col, 3.0, 0.4), Transform3D(Basis(), Vector3(s * (span + k * 2.4), h * 0.5, 0)))
			var top := Toon.add(root, Toon.ball(1.3), Toon.mat(col, 3.0, 0.8), Transform3D(Basis(), Vector3(s * (span + k * 2.4), h + 0.8, 0)))
			top.name = "ArchTop"
	Toon.add(root, Toon.soft_box(Vector3(span * 2.0 + 4.0, 3.6, 1.0), 6.0), Toon.mat(Color("2b2a6e"), 3.0), Transform3D(Basis(), Vector3(0, 12.0, 0)))
	Toon.add(root, Toon.box(Vector3(span * 2.0 + 4.6, 0.4, 1.2)), Toon.mat(Color("ffd23a"), 2.0), Transform3D(Basis(), Vector3(0, 10.0, 0)))
	Toon.add(root, Toon.box(Vector3(span * 2.0 + 4.6, 0.4, 1.2)), Toon.mat(Color("ffd23a"), 2.0), Transform3D(Basis(), Vector3(0, 14.0, 0)))
	for z: float in [0.55, -0.55]:
		var l := _label(root, "G-Kart", 0.022, Color("ffd23f"), Transform3D(Basis(Vector3.UP, 0.0 if z > 0.0 else PI), Vector3(0, 12.0, z)), UIStyle.LOGO_FONT, 200)
		l.outline_size = 36
	# Checkered flags on top.
	for s: float in [-1.0, 1.0]:
		var fl := Node3D.new()
		fl.position = Vector3(s * 6.0, 14.2, 0)
		root.add_child(fl)
		Toon.add(fl, Toon.box(Vector3(0.15, 4.0, 0.15)), Toon.mat(Color.WHITE, 1.0), Transform3D(Basis(), Vector3(0, 2.0, 0)))
		for j in 4:
			for i2 in 3:
				var c := Color("1c1c22") if (i2 + j) % 2 == 0 else Color.WHITE
				Toon.add(fl, Toon.box(Vector3(0.6, 0.5, 0.05)), Toon.mat(c, 0.0), Transform3D(Basis(), Vector3(s * (0.4 + i2 * 0.6), 3.7 - j * 0.5, 0)))


# --- Fans -------------------------------------------------------------------------------

## Fans along a zone's samples on side s (-1 left, +1 right): rows of
## risers starting `from` metres out, `rows` deep. Spots too close to any
## road (or inside a hall that isn't theirs) are skipped.
func _side_fans(z: String, s: float, from: float, rows: int, kinds: Array, gap := 1.8, rise := 1.1, risers := true, keep := Callable()) -> Array:
	var out: Array = []
	var idx := _samples(z)
	var carry := 0.0
	for j in idx.size() - 1:
		var i: int = idx[j]
		var k: int = idx[j + 1]
		if k != i + 1:
			continue
		var seg := track.points[i].distance_to(track.points[k])
		carry += seg
		if carry < gap:
			continue
		carry = 0.0
		for row in rows:
			var lat := s * (from + row * 2.2)
			var p := _at(i, lat)
			var pp := Vector2(p.x, p.z)
			var near := _road_near(pp)
			if near.x < from - 0.8:
				continue
			if keep.is_valid() and not keep.call(pp):
				continue
			var y := track.points[i].y + 0.1 + row * rise
			if risers and _rng.randf() < 1.0:
				_box(Vector3(p.x, y * 0.5 - 0.2, p.z), Vector3(gap + 0.1, maxf(y, 0.2) + 0.4, 2.2), Color("5a4a7a").lightened(0.1 * (row % 2)), atan2(track.rights[i].x, track.rights[i].z), 0.0)
			if _rng.randf() < 0.85:
				out.append([Vector3(p.x + _rng.randf_range(-0.3, 0.3), y + 0.2, p.z), kinds[_rng.randi() % kinds.size()]])
	return out


func _outside_halls(p: Vector2) -> bool:
	for hall: String in GkcTrack.HALLS:
		var line := GkcTrack.hall_line(hall)
		var lat := GkcTrack.wall_lat(hall) + 1.0
		for k in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, line[k], line[k + 1])
			if p.distance_to(q) < lat:
				return false
	var ar := _r(ARENA.position.x, ARENA.position.y, ARENA.end.x, ARENA.end.y).grow(1.0)
	return not ar.has_point(p)


func _in_arena(p: Vector2) -> bool:
	return _r(ARENA.position.x, ARENA.position.y, ARENA.end.x, ARENA.end.y).grow(-1.5).has_point(p)


func _crowds() -> void:
	var outside := Callable(self, "_outside_halls")
	# 1 Bingit: the arena's stands, outside the ice lane, all the way round.
	var fans: Array = []
	fans.append_array(_side_fans("ice", -1.0, 9.0, 5, ["bingit"], 1.9, 1.1, true, Callable(self, "_in_arena")))
	fans.append_array(_side_fans("ice", 1.0, 9.0, 2, ["bingit"], 2.4, 1.1, true, Callable(self, "_in_arena")))
	add_child(GkcCrowd.make(fans, 0.7, 0.95, 1))
	# 2 Echo: Aero Guards behind the velvet ropes, in the gallery and atrium.
	fans = []
	var lat := GkcTrack.wall_lat("museum")
	var line := GkcTrack.hall_line("museum")
	for k in [1, 2]:
		var a := line[k]
		var b := line[k + 1]
		var d := (b - a).normalized()
		var rt := Vector2(-d.y, d.x)
		var len := a.distance_to(b)
		var at := 6.0
		while at < len - 6.0:
			for s: float in [-1.0, 1.0]:
				for row in 2:
					var p := a + d * (at + row * 0.8) + rt * s * (track.road_width * 0.5 + 1.8 + row * 1.5)
					if row == 1:
						_box(v3(p, 0.25), Vector3(1.4, 0.5, 1.4), Color("bfe9ff"), atan2(-d.y, d.x), 1.0)
					fans.append([v3(p, 0.1 + row * 0.5), "aero"])
			at += 1.7
	# More guards on the roof terrace's edge, cheering the jump.
	var rf := mp(300, 236)
	for k in 10:
		for s: float in [-1.0, 1.0]:
			fans.append([v3(rf + Vector2(s * (8.0 + k * 1.6), -1.0), GkcTrack.ROOF_H), "aero"])
	add_child(GkcCrowd.make(fans, 0.6, 0.95, 2))
	# 3 Hop: the paper crowd packed round the concert's roads (jumping on the beat).
	var spots: Array[Transform3D] = []
	var f0 := mp(48, 70)
	var f1 := mp(440, 205)
	for k in 1400:
		var p := Vector2(_rng.randf_range(f0.x, f1.x), _rng.randf_range(f0.y, f1.y))
		var near := _road_near(p)
		if near.x < 9.0 or near.x > 40.0 or not outside.call(p):
			continue
		var b := Basis(Vector3.UP, _rng.randf() * TAU)
		spots.append(Transform3D(b, v3(p, 0.0)))
	for k in 300:
		var p := mp(_rng.randf_range(230, 430), _rng.randf_range(20, 70))
		if _road_near(p).x < 9.0:
			continue
		spots.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), v3(p, 0.0)))
	var tex := PaperCrowd.texture()
	var pc := PaperCrowd.make(spots, [Color("ff5aa8"), Color("3fd0ff"), Color("ffd23a"), Color("2dd99b"), Color("8a5aff"), Color("ff7a1a")], tex, 1.8, 5)
	pc.set_hop(0.6)
	add_child(pc)
	_paper.append(pc)
	# 4 Seedling: sprouts along the garden path, both sides.
	fans = []
	fans.append_array(_side_fans("garden", -1.0, 9.5, 2, ["sprout"], 1.6, 0.0, false, outside))
	fans.append_array(_side_fans("garden", 1.0, 9.5, 2, ["sprout"], 1.6, 0.0, false, outside))
	add_child(GkcCrowd.make(fans, 0.8, 0.95, 4))
	# 5 Share: on the street's lawns, the couches in the basement, the yard.
	fans = []
	fans.append_array(_side_fans("street", -1.0, 9.5, 2, ["share"], 2.6, 0.0, false, outside))
	fans.append_array(_side_fans("street", 1.0, 9.5, 2, ["share"], 2.6, 0.0, false, outside))
	fans.append_array(_side_fans("yard", -1.0, 9.5, 2, ["share"], 2.4, 0.0, false, outside))
	fans.append_array(_side_fans("yard", 1.0, 9.5, 2, ["share"], 2.4, 0.0, false, outside))
	var Lh := GkcTrack.wall_lat("house") / GkcTrack.U
	var isl := _r(800 + Lh, 168 + Lh, 962 + Lh, 262 - Lh)
	for k in 40:
		var f := (k + 0.5) / 40.0
		fans.append([v3(Vector2(isl.position.x + 2.5, lerpf(isl.position.y + 3.0, isl.end.y - 3.0, f)), 0.8), "share"])
		fans.append([v3(Vector2(lerpf(isl.position.x + 4.0, isl.end.x - 6.0, f), isl.position.y + 2.5), 0.8), "share"])
		fans.append([v3(Vector2(lerpf(isl.position.x + 4.0, isl.end.x - 6.0, f), isl.end.y - 2.5), 0.8), "share"])
	for k in 14:
		fans.append([v3(isl.get_center() + Vector2(-8.0 + k * 1.2, isl.size.y * 0.22), 1.2), "share"])
	add_child(GkcCrowd.make(fans, 0.4, 0.95, 5))
	# 6 Tingot: the studio audience on the risers round the island, and on the divider.
	fans = []
	for edge: Array in _studio_edges():
		var a: Vector2 = edge[0]
		var b: Vector2 = edge[1]
		var n: Vector2 = edge[2]
		var len := a.distance_to(b)
		var d := (b - a) / len
		for row in 5:
			var at := 0.8
			while at < len - 0.8:
				var p := a + d * at + n * (1.5 + row * 1.8)
				fans.append([v3(p, 0.5 + row * 0.9), "contestant"])
				at += 1.5
	var Ls := GkcTrack.wall_lat("studio") / GkcTrack.U
	var div := _r(760 + Ls, 560 + Ls, 940 + Ls, 600 - Ls)
	_boxm(Vector3(div.get_center().x, 0.5, div.get_center().y), Vector3(div.size.x, 1.0, div.size.y - 0.4), _toon(Color("4a3a80"), 2.0))
	var at2 := 1.0
	while at2 < div.size.x - 1.0:
		for s: float in [-1.0, 1.0]:
			fans.append([Vector3(div.position.x + at2, 1.0, div.get_center().y + s * div.size.y * 0.25), "contestant"])
		at2 += 1.5
	add_child(GkcCrowd.make(fans, 0.75, 0.95, 6))
	# 7 The finale: every fan together, both sides of the boulevard and the plaza.
	var all := ["bingit", "sprout", "aero", "share", "contestant"]
	fans = []
	for z: String in ["blvd", "plaza"]:
		fans.append_array(_side_fans(z, 1.0, 9.0, 6, all, 1.8, 1.0, true, outside))
		fans.append_array(_side_fans(z, -1.0, 20.0, 5, all, 1.8, 1.0, true, outside))
	add_child(GkcCrowd.make(fans, 1.0, 1.0, 7))
	# And a front row of paper fans jumping on the beat along the barriers.
	spots = []
	for z: String in ["blvd", "plaza"]:
		for i in _samples(z):
			if i % 2 != 0:
				continue
			for s: float in [-1.0, 1.0]:
				var p := _at(i, s * (track.road_width * 0.5 + 1.4 + _rng.randf() * 0.6))
				if _road_near(Vector2(p.x, p.z)).x < track.road_width * 0.5 + 1.0 or not outside.call(Vector2(p.x, p.z)):
					continue
				spots.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), p))
	var gc: Array[Color] = []
	gc.assign(GAME_COLS)
	var pc2 := PaperCrowd.make(spots, gc, tex, 1.6, 8)
	pc2.set_hop(0.8)
	add_child(pc2)
	_paper.append(pc2)


# --- Live bits ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	var beat := _t * BPM / 60.0
	for c in _paper:
		c.set_beat(beat)
	if _wheel:
		_wheel.rotation.z = _t * 0.6 + sin(_t * 0.4) * 0.8
	if _tingot:
		_tingot.drive(_tingot_state, delta)
	# Floats ping-pong along the parade lane; sprinklers sweep.
	for f: Array in _floats:
		var n: Node3D = f[0]
		if float(f[3]) < 0.0:
			n.rotation.y = sin(_t * 0.8 + float(f[4])) * 1.2
			continue
		var from := float(f[1])
		var to := float(f[2])
		var len := to - from
		var u := fposmod(_t * float(f[3]) + float(f[4]) * len * 2.0, len * 2.0)
		var off := from + (u if u < len else len * 2.0 - u)
		var lane := -(track.road_width * 0.5 + 6.0)
		var p := track.point_at(off, lane)
		var q := track.point_at(off + (2.0 if u < len else -2.0), lane)
		n.position = Vector3(p.x, 0.0, p.z)
		var dir := Vector3(q.x - p.x, 0.0, q.z - p.z)
		if dir.length() > 0.01:
			n.rotation.y = atan2(dir.x, dir.z)
	_next_firework -= delta
	if _next_firework <= 0.0:
		_next_firework = _rng.randf_range(0.5, 1.3)
		_firework()
	_next_confetti -= delta
	if _next_confetti <= 0.0 and not _cannons.is_empty():
		_next_confetti = _rng.randf_range(0.3, 0.9)
		_confetti(_cannons[_rng.randi() % _cannons.size()])


func _flash_tex() -> Texture2D:
	if _flash_tex_cache:
		return _flash_tex_cache
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 1.5))
	_flash_tex_cache = ImageTexture.create_from_image(img)
	return _flash_tex_cache


func _firework() -> void:
	var span := track.zone_span("blvd")
	var off := _rng.randf_range(span.x, track.length() + 100.0)
	var c := track.point_at(off, _rng.randf_range(-60, 60))
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 80
	p.lifetime = 1.6
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 13.0
	p.initial_velocity_max = 15.0
	p.gravity = Vector3(0, -5.0, 0)
	p.damping_min = 6.0
	p.damping_max = 8.0
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = _flash_tex()
	mat.vertex_color_use_as_albedo = true
	q.material = mat
	p.mesh = q
	var col: Color = GAME_COLS[_rng.randi() % 6]
	var ramp := Gradient.new()
	ramp.set_color(0, Color(col * 2.0, 1.0))
	ramp.set_color(1, Color(col, 0.0))
	p.color_ramp = ramp
	p.position = Vector3(c.x, _rng.randf_range(40.0, 65.0), c.z)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func _confetti(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 50
	p.lifetime = 2.4
	p.direction = Vector3.UP
	p.spread = 22.0
	p.initial_velocity_min = 11.0
	p.initial_velocity_max = 15.0
	p.gravity = Vector3(0, -6.0, 0)
	p.damping_min = 2.5
	p.damping_max = 3.5
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.22)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	q.material = mat
	p.mesh = q
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	g.colors = PackedColorArray(GAME_COLS)
	p.color_initial_ramp = g
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.8).timeout.connect(p.queue_free)
