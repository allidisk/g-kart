class_name RainbowScenery
extends Node3D
## Rainbow Downhill's world: a tiny planet in space. The road winds down its
## mountain through a stretch of country per colour (purple crystals, green
## jungle, gray moon rocks, cyan ice, the red lava canyon under the glass
## bridges, the blue lagoon, lavender fields, yellow dunes), each painted on
## the road and its barriers. Where the road dives under itself the ground is
## cut away into an underpass; under the jumps and the glass, a chasm.

const ROAD := preload("res://tracks/rainbow/rainbow_road.gdshader")
const GLASS := preload("res://tracks/rainbow/rainbow_glass.gdshader")
const SKY := preload("res://tracks/galaxy/galaxy_sky.gdshader")
const CELL := 15.0
const GSTEP := 6.0
## The planet below the mountain (radius m).
const PLANET_R := 650.0
## How steeply the ground falls away from (or rises from) a road.
const SLOPE := 0.7
## Ground colour of each zone's country.
const LAND := {
	"purple": Color("6a4aa8"), "green": Color("3f9a4a"), "gray": Color("8d8d99"), "cyan": Color("dff4fb"),
	"red": Color("8a3a2c"), "glass": Color("7a3226"), "blue": Color("3f9c9a"), "lavender": Color("a690dc"),
	"yellow": Color("e7c46a"),
}

var track: RainbowTrack
var _half := 7.0
var _cells := {}
var _mats := {}
var _multi := {}
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _gx0 := 0.0
var _gz0 := 0.0
var _gnx := 0
var _gnz := 0
var _hts := PackedFloat32Array()
var _base_top := 0.0
var _centre := Vector2.ZERO
var _hoops: Array[Node3D] = []
var _pulse: Array[float] = []


func build(t: RainbowTrack) -> void:
	track = t
	_half = t.road_width * 0.5
	_rng.seed = 7171
	_noise.seed = 33
	_noise.frequency = 0.02
	_environment()
	_index_road()
	_terrain()
	_planet()
	_roads()
	_barriers()
	_pillars()
	_hoops_build()
	_props()
	_lava()
	_backdrop()
	_flush()


# --- Helpers ---------------------------------------------------------------------------

func _toon(c: Color, outline := 2.0, gloss := 0.0, emission := 0.0) -> Material:
	var key := "%s|%.1f|%.1f|%.1f" % [c.to_html(), outline, gloss, emission]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline, gloss, emission)
	return _mats[key]


func _glow(c: Color, energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * energy
	return m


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
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	_multi.clear()


func _at(i: int, lat: float, y := 0.0) -> Vector3:
	var k := posmod(i, track.points.size())
	return track.points[k] + track.rights[k] * lat + Vector3.UP * y


func _forward(i: int) -> Vector3:
	var r := track.rights[posmod(i, track.points.size())]
	return Vector3.UP.cross(r).normalized()


func _driven(i: int) -> bool:
	return track.zones[i] != "hidden"


func _environment() -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			env.background_mode = Environment.BG_SKY
			if env.sky == null:
				env.sky = Sky.new()
			var sm := ShaderMaterial.new()
			sm.shader = SKY
			env.sky.sky_material = sm
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.86, 0.84, 1.0)
			env.ambient_light_energy = 0.7
			env.glow_enabled = true
			env.glow_intensity = 0.4
			env.glow_hdr_threshold = 1.1
			env.fog_enabled = false
		elif n is DirectionalLight3D:
			var sun := n as DirectionalLight3D
			sun.shadow_enabled = false
			sun.light_energy = 0.95
			sun.light_color = Color(1.0, 0.95, 0.88)
			sun.rotation_degrees = Vector3(-50, 30, 0)


# --- Ground ----------------------------------------------------------------------------

func _index_road() -> void:
	for i in range(0, track.points.size(), 2):
		if not _driven(i):
			continue
		var p := track.points[i]
		var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		if not _cells.has(key):
			_cells[key] = PackedInt32Array()
		var arr: PackedInt32Array = _cells[key]
		arr.append(i)
		_cells[key] = arr


## Road samples within `reach` cells of a flat point.
func _nearby(p: Vector2, reach := 3) -> PackedInt32Array:
	var out := PackedInt32Array()
	var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	for cx in range(c.x - reach, c.x + reach + 1):
		for cz in range(c.y - reach, c.y + reach + 1):
			var key := Vector2i(cx, cz)
			if _cells.has(key):
				out.append_array(_cells[key])
	return out


## [distance to the nearest road sample, its index] for a flat point.
func _nearest(p: Vector2, reach := 2) -> Array:
	var best := INF
	var bi := -1
	for i in _nearby(p, reach):
		var q := track.points[i]
		var d2 := (q.x - p.x) * (q.x - p.x) + (q.z - p.y) * (q.z - p.y)
		if d2 < best:
			best = d2
			bi = i
	return [sqrt(best), bi]


func _planet_height(p: Vector2) -> float:
	var r2 := p.distance_squared_to(_centre)
	return _base_top - (PLANET_R - sqrt(maxf(PLANET_R * PLANET_R - r2, 0.0))) + (_noise.get_noise_2d(p.x, p.y) + 0.6) * 4.0


## The ground: never far above any road near it (it falls away to the lower
## roads, so you can always see out), and holding up the roads where it can
## (shoulders sloping away under them). Where a high road passes near a low
## one, the low one wins: the high road stands on pillars over it. Chasms
## under the jumps and the glass.
func _ground_height(p: Vector2) -> float:
	var below := _planet_height(p)   # (the ground holding the roads up)
	var above := INF                  # (the ground kept down to the roads)
	var cut := INF
	for i in _nearby(p):
		var q := track.points[i]
		var d := Vector2(q.x - p.x, q.z - p.y).length()
		var z := track.zones[i]
		var out := maxf(d - (_half + 1.8), 0.0)
		if z == "gap" or z == "glass":
			if d < _half + 6.0:
				cut = minf(cut, q.y - 26.0)
			continue
		below = maxf(below, q.y - 0.4 - out * SLOPE)
		above = minf(above, q.y - 0.4 + out * SLOPE)
	var h := minf(below, above)
	h += _noise.get_noise_2d(p.x * 3.0, p.y * 3.0) * 0.8
	return minf(h, cut)


func ground_at(x: float, z: float) -> float:
	var fx := clampf((x - _gx0) / GSTEP, 0.0, _gnx - 1.001)
	var fz := clampf((z - _gz0) / GSTEP, 0.0, _gnz - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var a := _hts[iz * _gnx + ix]
	var b := _hts[iz * _gnx + ix + 1]
	var c := _hts[(iz + 1) * _gnx + ix]
	var d := _hts[(iz + 1) * _gnx + ix + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


func _terrain() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var min_y := INF
	for i in track.points.size():
		if not _driven(i):
			continue
		var q := track.points[i]
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.z))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.z))
		min_y = minf(min_y, q.y)
	lo -= Vector2(110, 110)
	hi += Vector2(110, 110)
	_centre = (lo + hi) * 0.5
	_base_top = min_y - 8.0
	_gx0 = lo.x
	_gz0 = lo.y
	_gnx = int((hi.x - lo.x) / GSTEP) + 1
	_gnz = int((hi.y - lo.y) / GSTEP) + 1
	_hts.resize(_gnx * _gnz)
	var cols := PackedColorArray()
	cols.resize(_gnx * _gnz)
	var verts := PackedVector3Array()
	verts.resize(_gnx * _gnz)
	for iz in _gnz:
		for ix in _gnx:
			var k := iz * _gnx + ix
			var p := Vector2(_gx0 + ix * GSTEP, _gz0 + iz * GSTEP)
			_hts[k] = _ground_height(p)
			verts[k] = Vector3(p.x, _hts[k], p.y)
			var n := _nearest(p, 3)
			var land := Color("5d4a8e")
			if int(n[1]) >= 0:
				var z := track.zones[int(n[1])]
				land = land.lerp(LAND.get(z, land), 1.0 - smoothstep(30.0, 70.0, float(n[0])))
			cols[k] = land
	var norms := PackedVector3Array()
	norms.resize(_gnx * _gnz)
	for iz in _gnz:
		for ix in _gnx:
			var k := iz * _gnx + ix
			var hl := _hts[iz * _gnx + maxi(ix - 1, 0)]
			var hr := _hts[iz * _gnx + mini(ix + 1, _gnx - 1)]
			var hu := _hts[maxi(iz - 1, 0) * _gnx + ix]
			var hd := _hts[mini(iz + 1, _gnz - 1) * _gnx + ix]
			var nrm := Vector3(hl - hr, 2.0 * GSTEP, hu - hd).normalized()
			norms[k] = nrm
			var tint := 0.9 + 0.12 * _noise.get_noise_2d(verts[k].x * 4.0, verts[k].z * 4.0)
			cols[k] = (cols[k] * tint).lerp(Color("4a3a6e"), smoothstep(0.75, 0.45, nrm.y) * 0.6)
	var idx := PackedInt32Array()
	var faces := PackedVector3Array()
	for iz in _gnz - 1:
		for ix in _gnx - 1:
			var a := iz * _gnx + ix
			var b := a + 1
			var c := a + _gnx
			var d := c + 1
			idx.append_array([a, b, d, a, d, c])
			faces.append_array([verts[a], verts[b], verts[d], verts[a], verts[d], verts[c]])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Planet ground"
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)
	var body := StaticBody3D.new()
	body.set_meta("surface", "offroad")
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)


## The rest of the little planet, curving away under the mountain.
func _planet() -> void:
	var ball := SphereMesh.new()
	ball.radius = PLANET_R
	ball.height = PLANET_R * 2.0
	ball.radial_segments = 96
	ball.rings = 48
	Toon.add(self, ball, _toon(Color("5d4a8e"), 0.0), Transform3D(Basis(), Vector3(_centre.x, _base_top - PLANET_R - 4.0, _centre.y)), "Planet")


# --- Road ------------------------------------------------------------------------------

## The road, painted by zone (glass separately: see-through), with a thick
## deck edge under it.
func _roads() -> void:
	var m := track.points.size()
	var i := 0
	while i < m:
		var glass := track.zones[i] == "glass"
		var skip := track.is_gap(i)
		var j := i
		while j < m and (track.zones[j] == "glass") == glass and track.is_gap(j) == skip:
			j += 1
		if not skip:
			_ribbon(maxi(i - 1, 0), mini(j, m - 1), glass)
		i = j


func _ribbon(from: int, to: int, glass: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	var n := 0
	for i in range(from, to + 1):
		if i > from:
			along += track.points[i].distance_to(track.points[i - 1])
		var p := track.points[i] + Vector3.UP * 0.04
		var r := track.rights[i]
		var c: Color = RainbowTrack.PAINT.get(track.zones[i], Color.WHITE)
		for s: float in [-1.0, 1.0]:
			st.set_color(c)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.0 if s < 0.0 else 1.0, along))
			st.add_vertex(p + r * _half * s)
		n += 1
	for k in n - 1:
		var a := k * 2
		st.add_index(a)
		st.add_index(a + 2)
		st.add_index(a + 3)
		st.add_index(a)
		st.add_index(a + 3)
		st.add_index(a + 1)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.name = "GlassRoad" if glass else "Road"
	var mat := ShaderMaterial.new()
	mat.shader = GLASS if glass else ROAD
	mat.set_shader_parameter("road_width", track.road_width)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if glass:
		return
	# Deck edges and underside (a slab 1.4 m deep).
	for i in range(from, to):
		var c: Color = (RainbowTrack.PAINT.get(track.zones[i], Color.WHITE) as Color).darkened(0.45)
		var a0 := _at(i, -_half - 0.3, 0.0)
		var a1 := _at(i + 1, -_half - 0.3, 0.0)
		var b0 := _at(i, _half + 0.3, 0.0)
		var b1 := _at(i + 1, _half + 0.3, 0.0)
		var dn := Vector3.DOWN * 1.4
		for q: Array in [[a0, a1, a1 + dn, a0 + dn], [b1, b0, b0 + dn, b1 + dn], [a0 + dn, a1 + dn, b1 + dn, b0 + dn]]:
			deck.set_color(c)
			for v: Vector3 in [q[0], q[1], q[2], q[0], q[2], q[3]]:
				deck.add_vertex(v)
	deck.generate_normals()
	var dm := StandardMaterial3D.new()
	dm.vertex_color_use_as_albedo = true
	dm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	dm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dmi := MeshInstance3D.new()
	dmi.mesh = deck.commit()
	dmi.name = "Deck"
	dmi.material_override = dm
	add_child(dmi)


## The barriers (Track's walls are the collision): blocks in the zone's colour
## and white; see-through on the glass.
func _barriers() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gl := SurfaceTool.new()
	gl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m := track.points.size()
	var half := _half + 0.25
	for i in m:
		var k := (i + 1) % m
		if track.is_gap(i) or track.is_gap(k):
			continue
		var glass := track.zones[i] == "glass"
		var c: Color = RainbowTrack.PAINT.get(track.zones[i], Color.WHITE)
		var col := c if (i / 3) % 2 == 0 else Color("f6f3ff")
		for s: float in [-1.0, 1.0]:
			var a := track.points[i] + track.rights[i] * half * s
			var b := track.points[k] + track.rights[k] * half * s
			var ao := a + track.rights[i] * 0.5 * s
			var bo := b + track.rights[k] * 0.5 * s
			var up := Vector3.UP * (1.1 if glass else 0.95)
			var down := Vector3.DOWN * 0.4
			var tool := gl if glass else st
			for q: Array in [[a + down, b + down, b + up, a + up], [a + up, b + up, bo + up, ao + up], [ao + up, bo + up, bo + down, ao + down]]:
				tool.set_color(Color(1.0, 0.75, 0.8, 0.45) if glass else col)
				for v: Vector3 in [q[0], q[1], q[2], q[0], q[2], q[3]]:
					tool.add_vertex(v)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.name = "Barriers"
	mi.material_override = mat
	add_child(mi)
	gl.generate_normals()
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gmi := MeshInstance3D.new()
	gmi.mesh = gl.commit()
	gmi.name = "GlassRails"
	gmi.material_override = gm
	add_child(gmi)
	# A glowing strip along the top of the glass rails.
	for i in range(0, m, 2):
		if track.zones[i] != "glass":
			continue
		var f := _forward(i)
		for s: float in [-1.0, 1.0]:
			var p := _at(i, (half + 0.25) * s, 1.15)
			_put("rail glow", Toon.box(Vector3(0.18, 0.12, 3.2)), _glow(Color("ffd0dc"), 1.6),
				Transform3D(Basis.looking_at(f, Vector3.UP), p))


## Pillars under the road wherever it stands well clear of the ground
## (bridges, the spirals' upper passes); crystal struts under the glass.
func _pillars() -> void:
	var m := track.points.size()
	var last := -99
	for i in m:
		if track.is_gap(i) or i - last < 20:
			continue
		var p := track.points[i]
		var g := minf(ground_at(p.x, p.z), minf(ground_at(_at(i, -_half).x, _at(i, -_half).z), ground_at(_at(i, _half).x, _at(i, _half).z)))
		var gap := p.y - 1.4 - g
		if gap < 3.0:
			continue
		# Not standing in another road.
		var n := _nearest_other(Vector2(p.x, p.z), i)
		if n < _half + 2.0:
			continue
		last = i
		var glass := track.zones[i] == "glass"
		var col: Color = (RainbowTrack.PAINT.get(track.zones[i], Color.WHITE) as Color).darkened(0.3)
		var mat := _toon(Color("ffb0c0") if glass else col, 2.0, 0.3, 0.3 if glass else 0.0)
		var hgt := gap + 0.5
		var w := clampf(0.8 + gap * 0.012, 0.8, 1.8)
		_put("pillar", Toon.tube(0.9, 1.3, 1.0, 6), mat,
			Transform3D(Basis().scaled(Vector3(w, hgt, w)), Vector3(p.x, g + hgt * 0.5 - 0.3, p.z)))
		_put("pillar cap", Toon.tube(1.6, 0.9, 1.0, 6), mat,
			Transform3D(Basis().scaled(Vector3(w, 1.2, w)), Vector3(p.x, p.y - 1.9, p.z)))


## Distance (plan) to the nearest road sample that isn't near `i` along the road.
func _nearest_other(p: Vector2, i: int) -> float:
	var best := INF
	var m := track.points.size()
	for j in _nearby(p, 1):
		var dd := absi(j - i)
		if mini(dd, m - dd) < 30:
			continue
		var q := track.points[j]
		best = minf(best, Vector2(q.x - p.x, q.z - p.y).length())
	return best


# --- Hoops -----------------------------------------------------------------------------

func _hoops_build() -> void:
	for off: float in track.hoops:
		var t := track.global_transform.affine_inverse() * track.transform_at(off)
		var root := Node3D.new()
		root.name = "Hoop"
		root.transform = Transform3D(t.basis, Vector3(t.origin.x, track.point_at(off).y, t.origin.z))
		add_child(root)
		var ring := TorusMesh.new()
		ring.inner_radius = 8.2
		ring.outer_radius = 9.2
		ring.rings = 48
		ring.ring_segments = 10
		Toon.add(root, ring, _toon(Color("ffe45c"), 2.0, 0.6, 0.9), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.3, 0)))
		for s: float in [-1.0, 1.0]:
			Toon.add(root, Toon.ball(0.9), _glow(Color("fff6b0"), 1.8), Transform3D(Basis(), Vector3(s * 8.7, 0.6, 0)))
		_hoops.append(root)
		_pulse.append(0.0)


func hoop_hit(h: int) -> void:
	if h < _pulse.size():
		_pulse[h] = 0.35


func _process(delta: float) -> void:
	for h in _hoops.size():
		var t := Time.get_ticks_msec() / 1000.0
		_pulse[h] = maxf(_pulse[h] - delta, 0.0)
		var s := 1.0 + _pulse[h] * 0.7
		_hoops[h].scale = Vector3(s, s, s)
		_hoops[h].get_child(0).rotation.y = t * 0.6


# --- Countryside -----------------------------------------------------------------------

## Things beside the road, zone by zone, on the ground (never on a road or
## over a chasm).
func _props() -> void:
	var m := track.points.size()
	for i in range(0, m, 5):
		if track.is_gap(i):
			continue
		var z := track.zones[i]
		for s: float in [-1.0, 1.0]:
			if _rng.randf() < 0.25:
				continue
			var lat := s * _rng.randf_range(_half + 5.0, _half + 34.0)
			var p := _at(i, lat) + _forward(i) * _rng.randf_range(-4.0, 4.0)
			var flat := Vector2(p.x, p.z)
			var n := _nearest(flat, 2)
			if float(n[0]) < _half + 3.5:
				continue
			var g := ground_at(p.x, p.z)
			if g < track.points[i].y - 18.0 or g < _base_top - 30.0:
				continue
			_prop(z, Vector3(p.x, g, p.z))


func _prop(z: String, at: Vector3) -> void:
	var yaw := Basis(Vector3.UP, _rng.randf() * TAU)
	var sc := _rng.randf_range(0.7, 1.4)
	match z:
		"purple":
			var col := Color("b07cff") if _rng.randf() < 0.6 else Color("ff8ad8")
			var h := _rng.randf_range(4.0, 11.0) * sc
			_put("crystal", Toon.tube(0.0, 1.0, 1.0, 6), _toon(col, 2.0, 0.6, 0.35),
				Transform3D(yaw.scaled(Vector3(1.4 * sc, h, 1.4 * sc)) * Basis(Vector3.FORWARD, _rng.randf_range(-0.25, 0.25)), at + Vector3.UP * h * 0.45))
		"green":
			if _rng.randf() < 0.6:
				var h := _rng.randf_range(5.0, 10.0) * sc
				_put("bulb trunk", Toon.tube(0.45, 0.7, 1.0, 8), _toon(Color("7a5a3a")), Transform3D(yaw.scaled(Vector3(1, h, 1)), at + Vector3.UP * h * 0.5))
				_put("bulb top", Toon.ball(1.0, 8, 12), _toon(Color("3ed27a") if _rng.randf() < 0.5 else Color("2fb6a0"), 2.0, 0.2),
					Transform3D(Basis().scaled(Vector3(3.2, 2.6, 3.2) * sc), at + Vector3.UP * (h + 1.2)))
			else:
				_put("shroom stem", Toon.tube(0.35, 0.5, 1.0, 8), _toon(Color("f2ecd8")), Transform3D(Basis().scaled(Vector3(sc, 2.0 * sc, sc)), at + Vector3.UP * sc))
				_put("shroom cap", Toon.ball(1.0, 8, 12), _toon(Color("ff6b9a"), 2.0, 0.2, 0.15),
					Transform3D(Basis().scaled(Vector3(2.0, 0.9, 2.0) * sc), at + Vector3.UP * 2.1 * sc))
		"gray":
			if _rng.randf() < 0.55:
				_put("boulder", Toon.ball(1.0, 6, 8), _toon(Color("a3a3ae")),
					Transform3D(yaw.scaled(Vector3(2.2, 1.5, 1.8) * sc * 1.4), at + Vector3.UP * 0.6 * sc))
			else:
				var ring := TorusMesh.new()
				ring.inner_radius = 2.4
				ring.outer_radius = 4.0
				ring.rings = 16
				ring.ring_segments = 6
				_put("crater", ring, _toon(Color("7e7e8a")), Transform3D(Basis().scaled(Vector3(sc * 1.3, 0.35, sc * 1.3)), at + Vector3.UP * 0.1))
		"cyan":
			var h := _rng.randf_range(3.0, 9.0) * sc
			_put("ice spike", Toon.tube(0.0, 1.0, 1.0, 5), _toon(Color("aef0ff"), 2.0, 0.8, 0.2),
				Transform3D(yaw.scaled(Vector3(1.2 * sc, h, 1.2 * sc)), at + Vector3.UP * h * 0.45))
			if _rng.randf() < 0.4:
				_put("snow mound", Toon.ball(1.0, 6, 10), _toon(Color("ffffff")), Transform3D(Basis().scaled(Vector3(3, 1.1, 3) * sc), at))
		"red", "glass":
			var h := _rng.randf_range(3.0, 10.0) * sc
			_put("basalt", Toon.tube(1.0, 1.0, 1.0, 6), _toon(Color("5a2a24")),
				Transform3D(yaw.scaled(Vector3(1.3 * sc, h, 1.3 * sc)), at + Vector3.UP * h * 0.5))
			if _rng.randf() < 0.3:
				_put("ember", Toon.ball(0.5, 6, 8), _glow(Color("ff7a2a"), 1.8), Transform3D(Basis(), at + Vector3.UP * (h + 0.6)))
		"blue":
			if _rng.randf() < 0.5:
				var h := _rng.randf_range(4.0, 9.0) * sc
				_put("kelp", Toon.tube(0.25, 0.45, 1.0, 6), _toon(Color("3a5fe0"), 2.0, 0.2, 0.25),
					Transform3D(yaw.scaled(Vector3(1, h, 1)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.2, 0.2)), at + Vector3.UP * h * 0.5))
				_put("kelp bulb", Toon.ball(0.8, 6, 8), _glow(Color("7fe0ff"), 1.4), Transform3D(Basis(), at + Vector3.UP * (h + 0.4)))
			else:
				_put("coral", Toon.ball(1.0, 6, 10), _toon(Color("ff8f6b") if _rng.randf() < 0.5 else Color("ffb3e0"), 2.0, 0.3),
					Transform3D(yaw.scaled(Vector3(1.8, 1.2, 1.4) * sc), at + Vector3.UP * 0.6))
		"lavender":
			for b in 3:
				var o := Vector3(_rng.randf_range(-2.5, 2.5), 0, _rng.randf_range(-2.5, 2.5))
				_put("lavender", Toon.ball(1.0, 6, 8), _toon(Color("9a6fe0") if b % 2 == 0 else Color("c9a8ff"), 1.5),
					Transform3D(Basis().scaled(Vector3(0.9, 1.5, 0.9) * sc), at + o + Vector3.UP * 1.1 * sc))
			if _rng.randf() < 0.25:
				_put("cloud puff", Toon.ball(1.0, 8, 12), _toon(Color("fff4ff"), 1.5),
					Transform3D(Basis().scaled(Vector3(4, 2.4, 3.4) * sc), at + Vector3.UP * (9.0 + _rng.randf() * 6.0)))
		"yellow":
			if _rng.randf() < 0.5 and float(_nearest(Vector2(at.x, at.z), 2)[0]) > _half + 12.0:
				_put("dune", Toon.ball(1.0, 8, 12), _toon(Color("f0cf73")), Transform3D(yaw.scaled(Vector3(7, 2.2, 4.5) * sc), at - Vector3.UP * 0.6))
			else:
				var h := _rng.randf_range(3.0, 6.0) * sc
				var cac := _toon(Color("55b05a"))
				_put("cactus", Toon.capsule(0.7, 1.0), cac, Transform3D(yaw.scaled(Vector3(1, h, 1)), at + Vector3.UP * h * 0.5))
				_put("cactus", Toon.capsule(0.7, 1.0), cac, Transform3D(yaw * Basis(Vector3.FORWARD, 0.0).scaled(Vector3(0.7, h * 0.45, 0.7)), at + yaw * Vector3(1.4, h * 0.6, 0)))


## Glowing lava at the bottom of the canyon under the glass bridges.
func _lava() -> void:
	var m := track.points.size()
	var lava := _glow(Color("ff5a1f"), 1.6)
	for i in range(0, m, 3):
		if track.zones[i] != "glass":
			continue
		var p := track.points[i]
		var g := ground_at(p.x, p.z)
		_put("lava", Toon.box(Vector3(_half * 2.0 + 10.0, 0.2, 5.0)), lava,
			Transform3D(Basis.looking_at(_forward(i), Vector3.UP), Vector3(p.x, g + 1.0, p.z)))


## The sky: a ringed planet and its moon, floating rocks.
func _backdrop() -> void:
	var big := Toon.add(self, Toon.ball(260.0, 32, 64), _toon(Color("ff9e6b"), 0.0, 0.0, 0.25),
		Transform3D(Basis(), Vector3(_centre.x - 900.0, 420.0, _centre.y - 1500.0)), "Gas giant")
	var ring := TorusMesh.new()
	ring.inner_radius = 330.0
	ring.outer_radius = 470.0
	ring.rings = 96
	ring.ring_segments = 4
	var rm := _toon(Color("ffd9a8"), 0.0, 0.0, 0.2)
	Toon.add(big, ring, rm, Transform3D(Basis().scaled(Vector3(1, 0.02, 1)).rotated(Vector3.RIGHT, 0.35), Vector3.ZERO), "Rings")
	Toon.add(self, Toon.ball(90.0, 24, 48), _toon(Color("7fd4ff"), 0.0, 0.0, 0.2),
		Transform3D(Basis(), Vector3(_centre.x + 1300.0, 260.0, _centre.y + 700.0)), "Moon")
	for k in 40:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(700.0, 1100.0)
		var at := Vector3(_centre.x + cos(a) * r, _base_top + _rng.randf_range(-60.0, 260.0), _centre.y + sin(a) * r)
		_put("asteroid", Toon.ball(1.0, 6, 8), _toon(Color("8a7a9e"), 1.5),
			Transform3D(Basis(Vector3(_rng.randf(), _rng.randf(), _rng.randf()).normalized(), _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(6.0, 24.0)), at))


## A gate across the road (the finish).
func gate(off: float, text: String, finish: bool) -> void:
	var t := track.transform_at(off)
	var root := Node3D.new()
	root.name = "Gate_" + text.replace(" ", "_")
	root.transform = track.global_transform.affine_inverse() * t
	root.position.y = track.point_at(off).y + 0.05
	add_child(root)
	var post := _toon(Color("ffd23f"), 2.0, 0.5)
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.tube(0.4, 0.5, 8.5, 10), post, Transform3D(Basis(), Vector3(s * (_half + 1.4), 4.25, 0)))
		Toon.add(root, Toon.tube(0.0, 1.2, 2.4, 6), _toon(Color("b07cff"), 2.0, 0.6, 0.35), Transform3D(Basis(), Vector3(s * (_half + 1.4), 9.6, 0)))
	Toon.add(root, Toon.soft_box(Vector3(track.road_width + 3.4, 2.0, 0.5), 6.0), _toon(Color("1c1c22"), 2.5), Transform3D(Basis(), Vector3(0, 7.4, 0)))
	for zz: float in [0.28, -0.28]:
		var l := Label3D.new()
		l.text = text
		l.font = UIStyle.LOGO_FONT
		l.font_size = 170
		l.pixel_size = 0.016
		l.outline_size = 0
		l.double_sided = false
		l.modulate = Color.WHITE
		l.position = Vector3(0, 7.4, zz)
		l.rotation.y = 0.0 if zz > 0.0 else PI
		root.add_child(l)
	if finish:
		var black := Toon.mat(Color("1c1c22"), 0.0)
		var whitem := Toon.mat(Color("fafafa"), 0.0)
		var cells := 16
		var cw := track.road_width / cells
		for row in 2:
			for i in cells:
				Toon.add(root, Toon.box(Vector3(cw, 0.02, cw)), black if (i + row) % 2 == 0 else whitem,
					Transform3D(Basis(), Vector3(-_half + cw * (i + 0.5), 0, (row - 0.5) * cw)))
