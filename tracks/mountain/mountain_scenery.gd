extends Node3D
## Mount Bingit's scenery (see MountainTrack): the snowy mountainside (a
## height field built round the road, so the road always sits in it), the
## road surfaces, snowbanks along the walls, the summit hut, the frozen lake
## with a pond hockey game on it, pine forest, the ski jump over the creek
## gully, the avalanche shed, the village and the lodge, distant peaks, lap
## gates and falling snow.

const ROAD := preload("res://tracks/mountain/mountain_road.gdshader")
const SKY := preload("res://tracks/mountain/mountain_sky.gdshader")
const CROWD_DIR := "res://tracks/rink/crowd/"
const FANS := ["bingit_greenskater.png", "bingit_pinkskater.png", "bingit_redskater.png",
	"bingit_whiteskater.png", "bingit_WillionSkater.png", "bingit_steve.png", "bingit_specialguy.png",
	"bingit_retroguy.png", "bingit_goldenguy.png", "bingit_robobingit.png", "bingit_turretguy.png"]
## The terrain grid: corner, spacing, size.
const GX0 := -680.0
const GZ0 := -200.0
const GSTEP := 8.0
const GNX := 171
const GNZ := 141
## Road index buckets (metres).
const CELL := 40.0
## Pond hockey rink on the lake (centre, half size).
const RINK_C := Vector2(-15, 207)
const RINK_H := Vector2(22, 11)
const SUN_DIR := Vector3(-0.45, 0.42, 0.78)

var track: MountainTrack
var _half := 8.0
var _mats := {}
var _multi := {}
var _cells := {}
var _hts: PackedFloat32Array = []
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _fans: Array[Texture2D] = []
var _snow: CPUParticles3D


func build(t: MountainTrack) -> void:
	track = t
	_half = t.road_width * 0.5
	_rng.seed = 2026
	_noise.seed = 11
	_noise.frequency = 0.012
	for n: String in FANS:
		_fans.append(load(CROWD_DIR + n))
	_environment()
	_index_road()
	_terrain()
	_roads()
	_lake()
	_banks()
	_summit()
	_trees()
	_jump()
	_shed()
	_village()
	_backdrop()
	_lift()
	_roadside()
	_snowfall()
	_flush()


# --- Helpers ---------------------------------------------------------------------------

func _shader(s: Shader, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


func _toon(c: Color, outline := 2.0, gloss := 0.0) -> Material:
	var key := "%s|%.1f|%.1f" % [c.to_html(), outline, gloss]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline, gloss)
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


## Sample i's point moved `lat` metres right (as you drive), `y` up.
func _at(i: int, lat: float, y := 0.0) -> Vector3:
	var k := posmod(i, track.points.size())
	return track.points[k] + track.rights[k] * lat + Vector3.UP * y


func _forward(i: int) -> Vector3:
	var r := track.rights[posmod(i, track.points.size())]
	return Vector3.UP.cross(r).normalized()


func _static_box(at: Transform3D, size: Vector3, surface := "wall") -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	body.transform = at
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _sign(parent: Node3D, text: String, px: float, col: Color, xf: Transform3D, size := 160) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIStyle.FONT
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_modulate = Color("1b1b40")
	l.outline_size = 0
	l.double_sided = false
	l.transform = xf
	parent.add_child(l)
	return l


func _fan(tex: Texture2D, at: Vector3, h: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = h / float(tex.get_height())
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.double_sided = true
	s.flip_h = _rng.randf() < 0.5
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.position = at + Vector3.UP * h * 0.5
	add_child(s)
	return s


# --- Sky and light ---------------------------------------------------------------------

func _environment() -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			if env and env.sky:
				env.sky.sky_material = _shader(SKY, {"sun_dir": SUN_DIR})
			env.ambient_light_color = Color(0.72, 0.8, 0.95)
			env.ambient_light_energy = 0.45
			env.fog_enabled = true
			env.fog_light_color = Color(0.8, 0.88, 0.97)
			env.fog_density = 0.0012
			env.fog_sky_affect = 0.0
		elif n is DirectionalLight3D:
			var sun := n as DirectionalLight3D
			sun.light_color = Color(1.0, 0.95, 0.86)
			sun.light_energy = 0.95
			var b := Basis.looking_at(-SUN_DIR.normalized(), Vector3.UP)
			sun.basis = b


# --- The mountainside ------------------------------------------------------------------

func _index_road() -> void:
	for i in range(0, track.points.size(), 3):
		if track.zones[i] == "hidden":
			continue
		var p := track.points[i]
		var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		var arr: PackedInt32Array = _cells.get(key, PackedInt32Array())
		arr.append(i)
		_cells[key] = arr   # (packed arrays copy: put it back)


## [distance to the nearest road sample, that sample's index, smoothed road
## height round about] for a flat point.
func _near(p: Vector2, reach := 3) -> Array:
	var c := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	var best := INF
	var bi := -1
	var sw := 0.0
	var sh := 0.0
	for cx in range(c.x - reach, c.x + reach + 1):
		for cz in range(c.y - reach, c.y + reach + 1):
			var key := Vector2i(cx, cz)
			if not _cells.has(key):
				continue
			for i: int in _cells[key]:
				var q := track.points[i]
				var d2 := (q.x - p.x) * (q.x - p.x) + (q.z - p.y) * (q.z - p.y)
				if d2 < best:
					best = d2
					bi = i
				var w := 1.0 / (d2 + 400.0)
				sw += w
				sh += w * q.y
	return [sqrt(best), bi, sh / sw if sw > 0.0 else 0.0, sw]


## The mountain far from any road: high behind the summit (north-east),
## falling away to the south.
func _far_height(p: Vector2) -> float:
	return 150.0 - p.y * 0.14 + p.x * 0.03 + _noise.get_noise_2d(p.x * 0.5, p.y * 0.5) * 30.0


func _lake_e(p: Vector2) -> float:
	var q := (p - MountainTrack.LAKE_C) / MountainTrack.LAKE_R
	return q.length_squared()


func _terrain_height(p: Vector2) -> float:
	var n := _near(p)
	var d: float = n[0]
	var bi: int = n[1]
	var w0 := 1.0 / (160.0 * 160.0) * 2.0
	var sw: float = n[3]
	var h := (float(n[2]) * sw + _far_height(p) * w0) / (sw + w0)
	h += clampf(d - 20.0, 0.0, 200.0) * 0.05
	h += _noise.get_noise_2d(p.x * 2.0, p.y * 2.0) * 8.0 * smoothstep(16.0, 80.0, d)
	if bi >= 0:
		var hn := track.points[bi].y
		var gully := track.zones[bi] == "gap"
		var target := hn - (7.0 if gully else 0.6)
		var inner := 14.0 if gully else 13.0
		if d < inner:
			h = target
		elif d < 34.0:
			h = lerpf(target, h, smoothstep(inner, 34.0, d))
	var e := _lake_e(p)
	if e < 1.3:
		h = lerpf(MountainTrack.LAKE_Y - 0.6, h, smoothstep(1.0, 1.3, e))
	return h


func ground_at(x: float, z: float) -> float:
	var fx := clampf((x - GX0) / GSTEP, 0.0, GNX - 1.001)
	var fz := clampf((z - GZ0) / GSTEP, 0.0, GNZ - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var a := _hts[iz * GNX + ix]
	var b := _hts[iz * GNX + ix + 1]
	var c := _hts[(iz + 1) * GNX + ix]
	var d := _hts[(iz + 1) * GNX + ix + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


func _terrain() -> void:
	_hts.resize(GNX * GNZ)
	for iz in GNZ:
		for ix in GNX:
			_hts[iz * GNX + ix] = _terrain_height(Vector2(GX0 + ix * GSTEP, GZ0 + iz * GSTEP))
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(GNX * GNZ)
	norms.resize(GNX * GNZ)
	cols.resize(GNX * GNZ)
	var snow := Color("f4f8ff")
	var shade := Color("c9d8ee")
	var rock := Color("7d8494")
	for iz in GNZ:
		for ix in GNX:
			var k := iz * GNX + ix
			var x := GX0 + ix * GSTEP
			var z := GZ0 + iz * GSTEP
			verts[k] = Vector3(x, _hts[k], z)
			var hl := _hts[iz * GNX + maxi(ix - 1, 0)]
			var hr := _hts[iz * GNX + mini(ix + 1, GNX - 1)]
			var hu := _hts[maxi(iz - 1, 0) * GNX + ix]
			var hd := _hts[mini(iz + 1, GNZ - 1) * GNX + ix]
			var nrm := Vector3(hl - hr, 2.0 * GSTEP, hu - hd).normalized()
			norms[k] = nrm
			var c := snow.lerp(shade, clampf(_noise.get_noise_2d(x * 3.0, z * 3.0) * 0.8 + 0.3, 0.0, 1.0))
			c = c.lerp(rock, smoothstep(0.82, 0.7, nrm.y))
			cols[k] = c
	var idx := PackedInt32Array()
	var faces := PackedVector3Array()
	for iz in GNZ - 1:
		for ix in GNX - 1:
			var a := iz * GNX + ix
			var b := a + 1
			var c := a + GNX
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
	mi.name = "Mountainside"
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


# --- Roads -----------------------------------------------------------------------------

func _style(i: int) -> int:
	match track.zones[i]:
		"lake":
			return 1
		"shed":
			return 2
		"village", "plaza":
			return 3
		"gap", "hidden":
			return -1
		"jump":
			var off := float(i) / track.points.size() * track.length()
			return 5 if off > track.gap_from - 45.0 else 0
	return 0


func _roads() -> void:
	var m := track.points.size()
	var i := 0
	while i < m:
		var s := _style(i)
		var j := i
		while j < m and _style(j) == s:
			j += 1
		if s >= 0:
			_ribbon(i, mini(j, m - 1), s)
		i = j


func _ribbon(from: int, to: int, s: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	var n := 0
	for i in range(from, to + 1):
		if i > from:
			along += track.points[i].distance_to(track.points[i - 1])
		var p := track.points[i] + Vector3.UP * 0.03
		var r := track.rights[i]
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, along))
		st.add_vertex(p - r * _half)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, along))
		st.add_vertex(p + r * _half)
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
	mi.material_override = _shader(ROAD, {"style": s, "width": track.road_width})
	add_child(mi)


# --- Snowbanks -------------------------------------------------------------------------

## Rounded banks of ploughed snow along every walled edge (the walls' collision
## sits inside them), with red-and-white marker poles on the open mountain.
func _banks() -> void:
	var m := track.points.size()
	var lats: Array[float] = [-0.2, 0.5, 1.5, 2.8, 4.6]
	var ys: Array[float] = [0.0, 0.9, 1.3, 0.7, -2.5]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pole := Toon.tube(0.07, 0.07, 1.8, 6)
	for side: int in [1, 2]:
		var sgn := -1.0 if side == 1 else 1.0
		var i := 0
		while i < m:
			var j := i
			while j < m and _banked(j, side):
				j += 1
			if j - i >= 2:
				var rows: Array[PackedVector3Array] = []
				var k := i
				while k < j:
					var row := PackedVector3Array()
					for q in lats.size():
						row.append(_at(k, sgn * (_half + lats[q]), ys[q]))
					rows.append(row)
					var z := track.zones[k]
					if (z == "ridge" or z == "forest" or z == "jump") and k % 14 == 0:
						var pp := _at(k, sgn * (_half + 1.5), 1.3 + 0.9)
						_put("pole", pole, _toon(Color("e8423a") if (k / 14) % 2 == 0 else Color("fafafa"), 1.0), Transform3D(Basis(), pp))
					k += 2 if k + 2 < j or k == j - 1 else 1
				for r in rows.size() - 1:
					for q in lats.size() - 1:
						var a := rows[r][q]
						var b := rows[r + 1][q]
						var c := rows[r + 1][q + 1]
						var d := rows[r][q + 1]
						for v: Vector3 in [a, b, c, a, c, d]:
							st.add_vertex(v)
			i = j + 1
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Snowbanks"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("f2f6ff")
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	add_child(mi)


func _banked(i: int, side: int) -> bool:
	if track.zones[i] == "shed" or track.zones[i] == "gap" or track.zones[i] == "hidden":
		return false
	return (track.walls[i] & side) != 0


# --- The summit ------------------------------------------------------------------------

func _summit() -> void:
	# A wooden starter's hut beside the grid, flags, and the peak behind.
	var m := track.points.size()
	var hut_i := m - 30
	var at := _at(hut_i, _half + 14.0)
	at.y = ground_at(at.x, at.z)
	_cabin(at, -track.rights[hut_i], Vector3(9, 4, 7), Color("8a5a34"), "START")
	for k in 8:
		var i := m - 70 + k * 12
		for s: float in [-1.0, 1.0]:
			var p := _at(i, s * (_half + 6.0))
			p.y = ground_at(p.x, p.z)
			_flag(p, [Color("ffd23f"), Color("3a7bff"), Color("e8423a"), Color("6fe36f")][(k + int(s > 0.0)) % 4])
	# The peak itself, rising behind the start.
	_peak(Vector3(700, 120, -330), 330.0, 300.0)
	_peak(Vector3(420, 110, -380), 240.0, 220.0)


func _flag(p: Vector3, c: Color) -> void:
	_put("flagpole", Toon.tube(0.08, 0.1, 6.0, 6), _toon(Color("dcdce4"), 1.0), Transform3D(Basis(), p + Vector3.UP * 3.0))
	var cloth := Toon.box(Vector3(1.8, 1.1, 0.05))
	_put("flag", cloth, _toon(c, 1.5), Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), p + Vector3(0.9, 5.3, 0)))


func _peak(base: Vector3, radius: float, height: float) -> void:
	var rock := _toon(Color("8b93a6"), 0.0)
	var cap := _toon(Color("f6f9ff"), 0.0)
	var mi := Toon.add(self, Toon.tube(0.0, radius, height, 9), rock, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), base + Vector3.UP * height * 0.5))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ch := height * 0.45
	var mc := Toon.add(self, Toon.tube(0.0, radius * 0.45 + 2.0, ch, 9), cap, Transform3D(mi.basis, base + Vector3.UP * (height - ch * 0.5 + 0.5)))
	mc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A little wooden building with a snow-laden roof, door facing `face`.
func _cabin(at: Vector3, face: Vector3, size: Vector3, wood: Color, label := "") -> Node3D:
	var root := Node3D.new()
	face.y = 0.0
	root.transform = Transform3D(Basis.looking_at(face.normalized(), Vector3.UP), at)
	add_child(root)
	Toon.add(root, Toon.box(Vector3(size.x, size.y + 2.0, size.z)), _toon(wood, 2.5), Transform3D(Basis(), Vector3(0, size.y * 0.5 - 1.0, 0)))
	# Pitched roof: two slabs, snow on top.
	var pitch := 0.55
	var half_w := size.x * 0.5 + 0.8
	var slab := Toon.box(Vector3(half_w / cos(pitch) + 0.3, 0.35, size.z + 1.4))
	var snow := Toon.box(Vector3(half_w / cos(pitch) + 0.3, 0.45, size.z + 1.5))
	for s: float in [-1.0, 1.0]:
		var b := Basis(Vector3.BACK, -s * pitch)
		var c := Vector3(s * half_w * 0.5, size.y + tan(pitch) * half_w * 0.5, 0)
		Toon.add(root, slab, _toon(Color("5a3a24"), 2.0), Transform3D(b, c))
		Toon.add(root, snow, _toon(Color("f6f9ff"), 2.0), Transform3D(b, c + b.y * 0.38))
	# Gable ends.
	var tri := PackedVector3Array([Vector3(-size.x * 0.5, size.y, 0), Vector3(size.x * 0.5, size.y, 0), Vector3(0, size.y + tan(pitch) * size.x * 0.5, 0)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in tri:
		st.add_vertex(v)
	st.generate_normals()
	var gm := st.commit()
	for s: float in [-1.0, 1.0]:
		var g := Toon.add(root, gm, _toon(wood, 2.0), Transform3D(Basis(), Vector3(0, 0, s * size.z * 0.5)))
		var dm := StandardMaterial3D.new()
		dm.albedo_color = wood
		dm.cull_mode = BaseMaterial3D.CULL_DISABLED
		g.material_override = dm
	# Door and windows on the front (-Z).
	Toon.add(root, Toon.box(Vector3(1.4, 2.4, 0.1)), _toon(Color("4a2c18"), 1.5), Transform3D(Basis(), Vector3(0, 1.2, -size.z * 0.5 - 0.05)))
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.box(Vector3(1.2, 1.1, 0.1)), _glow(Color(1.0, 0.8, 0.45), 1.3), Transform3D(Basis(), Vector3(s * size.x * 0.3, size.y * 0.55, -size.z * 0.5 - 0.05)))
	if label != "":
		_sign(root, label, 0.012, Color("ffd23f"), Transform3D(Basis(Vector3.UP, PI), Vector3(0, size.y + 0.4, -size.z * 0.5 - 0.6)), 150)
	return root


# --- The frozen lake -------------------------------------------------------------------

func _lake() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := MountainTrack.LAKE_C
	var r := MountainTrack.LAKE_R * 1.08
	var y := MountainTrack.LAKE_Y + 0.01
	var seg := 72
	for k in seg:
		var a0 := TAU * k / seg
		var a1 := TAU * (k + 1) / seg
		for v: Vector2 in [c, c + Vector2(cos(a1), sin(a1)) * r, c + Vector2(cos(a0), sin(a0)) * r]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.5, 0.0))
			st.add_vertex(Vector3(v.x, y, v.y))
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "LakeIce"
	mi.mesh = mesh
	mi.material_override = _shader(ROAD, {"style": 4, "width": 16.0})
	add_child(mi)
	var body := StaticBody3D.new()
	body.set_meta("surface", "road")
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape() as ConcavePolygonShape3D
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)
	_pond_hockey()
	# An ice-fishing hut on the far shore side.
	var hut := Vector3(-110, MountainTrack.LAKE_Y, 128)
	_cabin(hut, Vector3(0, 0, 1), Vector3(4, 2.6, 3.5), Color("c0392b"))
	_static_box(Transform3D(Basis(), hut + Vector3.UP * 1.5), Vector3(5, 3, 4.5))


## A pond hockey game beside the course: painted lines, low boards, two goals
## and a handful of Bingit skaters chasing the puck round.
func _pond_hockey() -> void:
	var y := MountainTrack.LAKE_Y + 0.02
	var root := Node3D.new()
	root.name = "PondHockey"
	root.position = Vector3(RINK_C.x, y, RINK_C.y)
	add_child(root)
	var red := _glow(Color("d9312b"), 0.9)
	var blue := _glow(Color("2a5bd7"), 0.9)
	Toon.add(root, Toon.box(Vector3(0.4, 0.01, RINK_H.y * 2.0)), red)
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.box(Vector3(0.5, 0.01, RINK_H.y * 2.0)), blue, Transform3D(Basis(), Vector3(s * RINK_H.x * 0.35, 0, 0)))
		Toon.add(root, Toon.box(Vector3(0.15, 0.01, RINK_H.y * 2.0)), red, Transform3D(Basis(), Vector3(s * (RINK_H.x - 3.0), 0, 0)))
	# Boards (knee-high wooden planks) with a gap on the course side.
	var plank := _toon(Color("b07a4a"), 1.5)
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.box(Vector3(RINK_H.x * 2.0, 0.6, 0.2)), plank, Transform3D(Basis(), Vector3(0, 0.3, s * RINK_H.y)))
		Toon.add(root, Toon.box(Vector3(0.2, 0.6, RINK_H.y * 2.0)), plank, Transform3D(Basis(), Vector3(s * RINK_H.x, 0.3, 0)))
		_static_box(Transform3D(Basis(), root.position + Vector3(0, 0.3, s * RINK_H.y)), Vector3(RINK_H.x * 2.0, 0.8, 0.3))
		_static_box(Transform3D(Basis(), root.position + Vector3(s * RINK_H.x, 0.3, 0)), Vector3(0.3, 0.8, RINK_H.y * 2.0))
		_goal(root, Vector3(s * (RINK_H.x - 3.0), 0, 0), s)
	var game := PondHockey.new()
	game.name = "PondGame"
	root.add_child(game)
	game.setup(RINK_H, RINK_H.x - 3.0, _fans, 77)
	# Spectators on the shore and a bench.
	for n in 10:
		var a := _rng.randf_range(0.2, 2.9)
		var p := MountainTrack.LAKE_C + Vector2(cos(a), sin(a)) * MountainTrack.LAKE_R * 1.12
		_fan(_fans[_rng.randi() % _fans.size()], Vector3(p.x, ground_at(p.x, p.y), p.y), 1.8)


func _goal(root: Node3D, at: Vector3, s: float) -> void:
	var frame := _toon(Color("e8423a"), 1.5)
	var net := StandardMaterial3D.new()
	net.albedo_color = Color(1, 1, 1, 0.55)
	net.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net.cull_mode = BaseMaterial3D.CULL_DISABLED
	var g := Node3D.new()
	g.position = at
	g.rotation.y = 0.0 if s > 0.0 else PI
	root.add_child(g)
	for z: float in [-0.9, 0.9]:
		Toon.add(g, Toon.tube(0.05, 0.05, 1.2, 6), frame, Transform3D(Basis(), Vector3(0, 0.6, z)))
	Toon.add(g, Toon.tube(0.05, 0.05, 1.8, 6), frame, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.2, 0)))
	Toon.add(g, Toon.box(Vector3(0.9, 1.2, 1.8)), net, Transform3D(Basis(), Vector3(0.45, 0.6, 0)))


# --- Forest ----------------------------------------------------------------------------

func _trees() -> void:
	var trunk := Toon.tube(0.25, 0.35, 2.0, 6)
	var cone := Toon.tube(0.0, 2.6, 4.0, 8)
	var cap := Toon.tube(0.0, 1.3, 1.6, 8)
	var green := _toon(Color("2f6b45"), 1.5)
	var dark := _toon(Color("244f36"), 1.5)
	var white := _toon(Color("f4f8ff"), 1.0)
	var wood := _toon(Color("6b4426"), 1.0)
	var placed := 0
	var tries := 0
	while placed < 1500 and tries < 9000:
		tries += 1
		var p := Vector2(_rng.randf_range(GX0 + 20, GX0 + GSTEP * (GNX - 3)), _rng.randf_range(GZ0 + 20, GZ0 + GSTEP * (GNZ - 3)))
		var forest := p.x < 60.0 and p.y > 190.0 and p.y < 560.0
		var keep := 0.85 if forest else 0.22
		if _rng.randf() > keep:
			continue
		if _lake_e(p) < 1.45:
			continue
		var n := _near(p, 1)
		if float(n[0]) < _half + 9.0:
			continue
		var y := ground_at(p.x, p.y)
		var sc := _rng.randf_range(0.8, 1.6)
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.9, 1.25), sc))
		var o := Vector3(p.x, y, p.y)
		_put("trunk", trunk, wood, Transform3D(b, o + b.y * 1.0))
		var mat := green if _rng.randf() < 0.6 else dark
		for t in 3:
			var f := 1.0 - t * 0.27
			var bt := b.scaled(Vector3(f, f, f))
			_put("pine", cone, mat, Transform3D(bt, o + b.y * (3.4 + t * 2.3)))
		_put("pine_snow", cap, white, Transform3D(b, o + b.y * (8.6)))
		placed += 1


# --- The ski jump ----------------------------------------------------------------------

func _jump() -> void:
	var step := track.length() / track.points.size()
	var lip := int(track.gap_from / step)
	var land := int(track.gap_to / step)
	# Timber side rails up the deck and flags at the lip.
	var rail := _toon(Color("8a5a34"), 1.5)
	var post := Toon.box(Vector3(0.3, 1.6, 0.3))
	for i in range(lip - 30, lip, 3):
		for s: float in [-1.0, 1.0]:
			_put("rail_post", post, rail, Transform3D(Basis(), _at(i, s * (_half + 0.4), 0.8)))
	for s: float in [-1.0, 1.0]:
		var p := _at(lip, s * (_half + 2.0))
		p.y = ground_at(p.x, p.z)
		_flag(p + Vector3.UP * 0.5, Color("ffd23f"))
		_flag(_at(land + 4, s * (_half + 6.0)), Color("3a7bff"))
	# Banner over the lip.
	var root := Node3D.new()
	root.transform = Transform3D(Basis.looking_at(_forward(lip - 8), Vector3.UP), _at(lip - 8, 0.0))
	add_child(root)
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.tube(0.3, 0.35, 8.0, 10), rail, Transform3D(Basis(), Vector3(s * (_half + 1.5), 4.0, 0)))
	Toon.add(root, Toon.soft_box(Vector3(track.road_width + 3.0, 1.8, 0.4), 6.0), _toon(Color("e8423a"), 2.0), Transform3D(Basis(), Vector3(0, 7.2, 0)))
	_sign(root, "JUMP!", 0.014, Color("ffffff"), Transform3D(Basis(), Vector3(0, 7.2, 0.26)), 160)
	# Snow-capped rocks down in the gully, and a frozen creek along it.
	for k in 14:
		var i := lip + _rng.randi_range(0, maxi(land - lip, 1))
		var p := _at(i, _rng.randf_range(-24.0, 24.0))
		p.y = ground_at(p.x, p.z)
		var s := _rng.randf_range(1.2, 3.0)
		_put("rock", Toon.ball(1.0, 6, 8), _toon(Color("8b93a6"), 1.5), Transform3D(Basis().scaled(Vector3(s, s * 0.7, s)), p))
	# Fans on the landing side.
	for k in 16:
		var i := land + _rng.randi_range(2, 40)
		var s := -1.0 if k % 2 == 0 else 1.0
		var p := _at(i, s * (_half + _rng.randf_range(5.5, 9.0)))
		p.y = ground_at(p.x, p.z)
		_fan(_fans[_rng.randi() % _fans.size()], p, 1.8)


# --- The avalanche shed ----------------------------------------------------------------

## A concrete gallery: a solid wall on the uphill (left) side, a roof that
## sheds the snow, and pillars on the open downhill side, lit inside.
func _shed() -> void:
	var span := track.zone_span("shed")
	if span == Vector2.ZERO:
		return
	var step := track.length() / track.points.size()
	var i0 := int(span.x / step)
	var i1 := int(span.y / step)
	var concrete := _toon(Color("9a9ca6"), 2.0)
	var dark := _toon(Color("6e7180"), 2.0)
	var lamp := _glow(Color(1.0, 0.85, 0.55), 2.0)
	var roof_y := 7.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sn := SurfaceTool.new()
	sn.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := _half + 1.0
	for i in range(i0, i1, 2):
		var k := mini(i + 2, i1)
		var a := _at(i, -w - 1.0)
		var b := _at(k, -w - 1.0)
		var c := _at(k, w + 2.5)
		var d := _at(i, w + 2.5)
		var up := Vector3.UP * roof_y
		# Roof (underside and top), and the uphill wall.
		for v: Vector3 in [a + up, b + up, c + up, a + up, c + up, d + up]:
			st.add_vertex(v)
		var wall_a := _at(i, -w)
		var wall_b := _at(k, -w)
		for v: Vector3 in [wall_a + Vector3.DOWN, wall_b + Vector3.DOWN, wall_b + up, wall_a + Vector3.DOWN, wall_b + up, wall_a + up]:
			st.add_vertex(v)
		var top := Vector3.UP * (roof_y + 0.6)
		for v: Vector3 in [a + top, b + top, c + top + Vector3.DOWN * 0.8, a + top, c + top + Vector3.DOWN * 0.8, d + top + Vector3.DOWN * 0.8]:
			sn.add_vertex(v)
		# Slab edge.
		for v: Vector3 in [d + up, c + up, c + top + Vector3.DOWN * 0.8, d + up, c + top + Vector3.DOWN * 0.8, d + top + Vector3.DOWN * 0.8]:
			st.add_vertex(v)
		if (i - i0) % 8 == 0:
			var pp := _at(i, w + 1.2)
			_put("shed_pillar", Toon.box(Vector3(0.9, roof_y + 1.0, 0.9)), dark, Transform3D(Basis(), pp + Vector3.UP * (roof_y * 0.5 - 0.5)))
			_put("shed_lamp", Toon.box(Vector3(0.4, 0.15, 2.0)), lamp, Transform3D(Basis.looking_at(_forward(i), Vector3.UP), _at(i, 0.0, roof_y - 0.1)))
	st.generate_normals()
	sn.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "AvalancheShed"
	mi.mesh = st.commit()
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color("9a9ca6")
	cm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	cm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = cm
	add_child(mi)
	var ms := MeshInstance3D.new()
	ms.name = "ShedSnow"
	ms.mesh = sn.commit()
	var sm := cm.duplicate() as StandardMaterial3D
	sm.albedo_color = Color("f4f8ff")
	ms.material_override = sm
	add_child(ms)
	# Portals at both ends with warning stripes.
	for i: int in [i0, i1 - 1]:
		var root := Node3D.new()
		root.transform = Transform3D(Basis.looking_at(_forward(i), Vector3.UP), _at(i, 0.0))
		add_child(root)
		Toon.add(root, Toon.box(Vector3(track.road_width + 5.5, 1.2, 0.8)), concrete, Transform3D(Basis(), Vector3(0.75, roof_y + 0.2, 0)))
		for n in 6:
			Toon.add(root, Toon.box(Vector3(1.0, 0.4, 0.05)), _toon(Color("ffd23f") if n % 2 == 0 else Color("1c1c22"), 0.0),
				Transform3D(Basis(Vector3.BACK, 0.6), Vector3(-6.0 + n * 2.4, roof_y + 0.2, -0.45 if i == i0 else 0.45)))


# --- Village and lodge -----------------------------------------------------------------

func _village() -> void:
	var step := track.length() / track.points.size()
	var span := track.zone_span("village")
	var woods := [Color("8a5a34"), Color("b0703c"), Color("c0392b"), Color("4a7fc1"), Color("6b8e4e")]
	if span != Vector2.ZERO:
		var i := int(span.x / step) + 8
		var i1 := int(track.open_end / step) - 20
		var n := 0
		while i < i1:
			for s: float in [-1.0, 1.0]:
				var at := _at(i, s * (_half + 13.0 + _rng.randf_range(0.0, 3.0)))
				at.y = ground_at(at.x, at.z)
				var sz := Vector3(_rng.randf_range(8, 11), _rng.randf_range(4, 6), _rng.randf_range(7, 9))
				_cabin(at, track.rights[i] * -s, sz, woods[n % woods.size()])
				n += 1
				# Lamps and fans between the houses.
				var lp := _at(i + 8, s * (_half + 5.0))
				lp.y = ground_at(lp.x, lp.z)
				_put("lamp_post", Toon.tube(0.1, 0.14, 4.5, 6), _toon(Color("2c2c34"), 1.0), Transform3D(Basis(), lp + Vector3.UP * 2.25))
				_put("lamp", Toon.ball(0.35, 6, 8), _glow(Color(1.0, 0.85, 0.55), 1.8), Transform3D(Basis(), lp + Vector3.UP * 4.6))
				for f in 2:
					var fp := _at(i + 4 + f * 6, s * (_half + _rng.randf_range(5.0, 8.0)))
					fp.y = ground_at(fp.x, fp.z)
					_fan(_fans[_rng.randi() % _fans.size()], fp, 1.8)
			i += 18
	# The lodge, straight ahead at the end of the run-out, and a big bank of
	# snow in front of it to stop in.
	var end_i := int(track.open_end / step)
	var at := _at(end_i, 0.0)
	var fwd := _forward(end_i)
	var stop := Transform3D(Basis.looking_at(fwd, Vector3.UP), at - fwd * 3.0 + Vector3.UP * 1.0)
	_static_box(stop, Vector3(track.road_width + 8.0, 4.0, 3.0))
	Toon.add(self, Toon.soft_box(Vector3(track.road_width + 10.0, 3.2, 4.5), 3.0), _toon(Color("f2f6ff"), 2.0), stop)
	var lodge_at := at + fwd * 22.0
	lodge_at.y = at.y - 0.5
	var lodge := _cabin(lodge_at, -fwd, Vector3(34, 10, 18), Color("7a4a2a"))
	_sign(lodge, "BINGIT LODGE", 0.03, Color("ffd23f"), Transform3D(Basis(Vector3.UP, PI), Vector3(0, 12.5, -10.2)), 160)


## A lap gate (or the finish): log posts, a banner with its call-out, and on
## the finish a chequered line across the road.
func gate(off: float, text: String, finish: bool) -> void:
	var t := track.transform_at(off)
	var root := Node3D.new()
	root.name = "Gate_" + text.replace(" ", "_")
	root.transform = track.global_transform.affine_inverse() * t
	root.position.y = track.point_at(off).y + 0.04
	add_child(root)
	var log_mat := _toon(Color("8a5a34"), 2.0)
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.tube(0.4, 0.45, 8.5, 10), log_mat, Transform3D(Basis(), Vector3(s * (_half + 1.6), 4.25, 0)))
		Toon.add(root, Toon.tube(0.0, 0.6, 1.0, 10), _toon(Color("f4f8ff"), 1.5), Transform3D(Basis(), Vector3(s * (_half + 1.6), 8.9, 0)))
	var col := Color("1c1c22") if finish else (Color("e8423a") if text == "FINAL LAP" else Color("3a7bff"))
	Toon.add(root, Toon.soft_box(Vector3(track.road_width + 3.4, 2.0, 0.5), 6.0), _toon(col, 2.5), Transform3D(Basis(), Vector3(0, 7.4, 0)))
	for z: float in [0.28, -0.28]:
		var l := _sign(root, text, 0.016, Color("ffd23f") if not finish else Color.WHITE,
			Transform3D(Basis(Vector3.UP, 0.0 if z > 0.0 else PI), Vector3(0, 7.4, z)), 170)
		l.outline_size = 0
	if finish:
		var black := Toon.mat(Color("1c1c22"), 0.0)
		var whitem := Toon.mat(Color("fafafa"), 0.0)
		var cells := 16
		var cw := track.road_width / cells
		for row in 2:
			for i in cells:
				Toon.add(root, Toon.box(Vector3(cw, 0.02, cw)), black if (i + row) % 2 == 0 else whitem,
					Transform3D(Basis(), Vector3(-_half + cw * (i + 0.5), 0, (row - 0.5) * cw)))


# --- Distant peaks ---------------------------------------------------------------------

func _backdrop() -> void:
	for k in 26:
		var a := TAU * k / 26.0 + _rng.randf_range(-0.08, 0.08)
		var dist := _rng.randf_range(1250.0, 1600.0)
		var base := Vector3(cos(a) * dist, 0.0, 340.0 + sin(a) * dist)
		_peak(base + Vector3.UP * _rng.randf_range(-20.0, 30.0), _rng.randf_range(260.0, 420.0), _rng.randf_range(260.0, 520.0))
	# A low skirt of snow under everything, past the terrain's edge.
	var plane := PlaneMesh.new()
	plane.size = Vector2(5000, 5000)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("e6eefa")
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = mat
	mi.position = Vector3(0, 10.0, 340)
	add_child(mi)


# --- Falling snow ----------------------------------------------------------------------

func _snowfall() -> void:
	_snow = CPUParticles3D.new()
	_snow.name = "Snow"
	_snow.amount = 1400
	_snow.lifetime = 7.0
	_snow.preprocess = 7.0
	_snow.local_coords = false
	_snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_snow.emission_box_extents = Vector3(45, 1, 45)
	_snow.direction = Vector3(0.2, -1, 0.1)
	_snow.spread = 15.0
	_snow.gravity = Vector3(0, -1.2, 0)
	_snow.initial_velocity_min = 1.5
	_snow.initial_velocity_max = 3.0
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1, 1, 1, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	_snow.mesh = q
	_snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_snow)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and _snow:
		_snow.global_position = cam.global_position + Vector3.UP * 14.0 - cam.global_basis.z * 15.0

# --- Ski lift --------------------------------------------------------------------------

## A chairlift running down the mountain across the switchbacks: towers off
## the road, two cables, chairs going round (some with riders).
const LIFT_X := -250.0
const LIFT_Z := [150.0, 560.0]
const LIFT_H := 15.0
var _lift_path := PackedVector3Array()   # up-line then back down (a loop)
var _lift_len := 0.0
var _chairs: Array[Node3D] = []


func _lift() -> void:
	var steel := _toon(Color("5d6170"), 1.5)
	var tops: Array[Vector3] = []
	var z: float = LIFT_Z[0]
	while z <= LIFT_Z[1]:
		var zz := z
		for nudge: float in [0.0, 12.0, -12.0, 24.0, -24.0]:
			if float(_near(Vector2(LIFT_X, z + nudge), 1)[0]) > _half + 7.0:
				zz = z + nudge
				break
		var g := ground_at(LIFT_X, zz)
		tops.append(Vector3(LIFT_X, g + LIFT_H, zz))
		Toon.add(self, Toon.tube(0.45, 0.6, LIFT_H, 8), steel, Transform3D(Basis(), Vector3(LIFT_X, g + LIFT_H * 0.5, zz)))
		Toon.add(self, Toon.box(Vector3(5.0, 0.5, 0.6)), steel, Transform3D(Basis(), Vector3(LIFT_X, g + LIFT_H, zz)))
		z += 58.0
	# Stations at both ends.
	for e: Vector3 in [tops[0], tops[tops.size() - 1]]:
		var g := ground_at(e.x, e.z)
		_cabin(Vector3(e.x + 6.0, g, e.z), Vector3(-1, 0, 0), Vector3(8, 4, 8), Color("c0392b"))
	# The loop: down one side (x - 2), back up the other (x + 2).
	for t in tops:
		_lift_path.append(t + Vector3(-2.2, -0.3, 0))
	for k in range(tops.size() - 1, -1, -1):
		_lift_path.append(tops[k] + Vector3(2.2, -0.3, 0))
	_lift_path.append(_lift_path[0])
	for k in _lift_path.size() - 1:
		var a := _lift_path[k]
		var b := _lift_path[k + 1]
		_lift_len += a.distance_to(b)
		var mid := (a + b) * 0.5
		var d := b - a
		if d.length() < 0.1:
			continue
		var basis := Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT)
		Toon.add(self, Toon.box(Vector3(0.06, 0.06, d.length())), _toon(Color("2c2c34"), 0.0), Transform3D(basis, mid))
	var seat := _toon(Color("3a7bff"), 1.5)
	var bar := _toon(Color("2c2c34"), 1.0)
	var n := int(_lift_len / 24.0)
	for k in n:
		var c := Node3D.new()
		add_child(c)
		Toon.add(c, Toon.box(Vector3(0.08, 2.2, 0.08)), bar, Transform3D(Basis(), Vector3(0, -1.1, 0)))
		Toon.add(c, Toon.box(Vector3(1.8, 0.2, 0.8)), seat, Transform3D(Basis(), Vector3(0, -2.2, 0)))
		Toon.add(c, Toon.box(Vector3(1.8, 0.9, 0.15)), seat, Transform3D(Basis(), Vector3(0, -1.8, 0.35)))
		if _rng.randf() < 0.55:
			var s := Sprite3D.new()
			var tex := _fans[_rng.randi() % _fans.size()]
			s.texture = tex
			s.pixel_size = 1.4 / float(tex.get_height())
			s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			s.shaded = false
			s.position = Vector3(0, -1.5, 0)
			c.add_child(s)
		c.set_meta("s", _lift_len * k / n)
		_chairs.append(c)


func _lift_point(s: float) -> Vector3:
	var d := fposmod(s, _lift_len)
	for k in _lift_path.size() - 1:
		var seg := _lift_path[k].distance_to(_lift_path[k + 1])
		if d <= seg:
			return _lift_path[k].lerp(_lift_path[k + 1], d / maxf(seg, 0.01))
		d -= seg
	return _lift_path[0]


# --- Along the road --------------------------------------------------------------------

## Chevron boards round the hairpins, snow cannons misting the legs,
## snowmen on the banks, a parked snowcat, and fans dotted all the way down.
func _roadside() -> void:
	var yellow := _toon(Color("ffd23f"), 1.5)
	var black := _toon(Color("1c1c22"), 0.0)
	var post := _toon(Color("5d6170"), 1.0)
	for c: Vector2 in [Vector2(-515, 240), Vector2(-515, 316), Vector2(-10, 316), Vector2(-10, 396), Vector2(-515, 396), Vector2(-515, 476)]:
		var n: Array = _near(c, 1)
		var q := track.points[int(n[1])]
		var out := Vector2(c.x - q.x, c.y - q.z).normalized()
		var side := out.orthogonal()
		for k in range(-2, 3):
			var p := c + out * 4.0 + side * k * 5.0
			var at := Vector3(p.x, ground_at(p.x, p.y), p.y)
			var face := Basis.looking_at(Vector3(-out.x, 0, -out.y), Vector3.UP)
			var root := Node3D.new()
			root.transform = Transform3D(face, at)
			add_child(root)
			Toon.add(root, Toon.box(Vector3(0.15, 2.2, 0.15)), post, Transform3D(Basis(), Vector3(0, 1.1, 0.1)))
			Toon.add(root, Toon.box(Vector3(2.2, 1.4, 0.12)), yellow, Transform3D(Basis(), Vector3(0, 2.2, 0)))
			var dir := 1.0 if k * side.dot(Vector2(q.x - c.x, q.z - c.y)) >= 0.0 else -1.0
			for s: float in [-1.0, 1.0]:
				Toon.add(root, Toon.box(Vector3(0.9, 0.18, 0.05)), black,
					Transform3D(Basis(Vector3.BACK, s * 0.75 * dir), Vector3(s * 0.0 + 0.0, 2.2 + s * 0.28, -0.08)))
		for f in 6:
			var p := c + out * _rng.randf_range(8.0, 14.0) + side * _rng.randf_range(-12.0, 12.0)
			_fan(_fans[_rng.randi() % _fans.size()], Vector3(p.x, ground_at(p.x, p.y), p.y), 1.8)
	# Snow cannons, snowmen, fans along the long legs.
	var m := track.points.size()
	for i in range(0, m, 9):
		var z := track.zones[i]
		if z != "ridge" and z != "forest" and z != "jump":
			continue
		var r := _rng.randf()
		var s := -1.0 if _rng.randf() < 0.5 else 1.0
		var p := _at(i, s * (_half + _rng.randf_range(6.5, 10.0)))
		p.y = ground_at(p.x, p.z)
		if r < 0.05:
			_cannon(p, _at(i + 10, 0.0))
		elif r < 0.12:
			_snowman(p, _at(i, 0.0))
		elif r < 0.25:
			_fan(_fans[_rng.randi() % _fans.size()], p, 1.8)
	_snowcat(Vector2(-60, 425))


func _cannon(at: Vector3, aim: Vector3) -> void:
	var root := Node3D.new()
	var look := aim - at
	look.y = 0.0
	root.transform = Transform3D(Basis.looking_at(look.normalized(), Vector3.UP), at)
	add_child(root)
	Toon.add(root, Toon.tube(0.15, 0.2, 4.0, 8), _toon(Color("5d6170"), 1.0), Transform3D(Basis(), Vector3(0, 2.0, 0)))
	var barrel := Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 4.2, -0.6))
	Toon.add(root, Toon.tube(0.45, 0.6, 1.6, 12), _toon(Color("ffd23f"), 1.5), Transform3D(barrel.basis * Basis(Vector3.RIGHT, PI * 0.5), barrel.origin))
	var p := CPUParticles3D.new()
	p.amount = 90
	p.lifetime = 2.2
	p.direction = Vector3(0, 0.45, -1)
	p.spread = 12.0
	p.initial_velocity_min = 9.0
	p.initial_velocity_max = 13.0
	p.gravity = Vector3(0, -3.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mm.albedo_color = Color(1, 1, 1, 0.5)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = mm
	p.mesh = q
	p.position = Vector3(0, 4.6, -1.4)
	root.add_child(p)


func _snowman(at: Vector3, road: Vector3) -> void:
	var look := road - at
	look.y = 0.0
	var root := Node3D.new()
	root.transform = Transform3D(Basis.looking_at(look.normalized(), Vector3.UP), at)
	add_child(root)
	var snow := _toon(Color("f6f9ff"), 2.0)
	Toon.add(root, Toon.ball(0.9), snow, Transform3D(Basis(), Vector3(0, 0.75, 0)))
	Toon.add(root, Toon.ball(0.65), snow, Transform3D(Basis(), Vector3(0, 1.9, 0)))
	Toon.add(root, Toon.ball(0.45), snow, Transform3D(Basis(), Vector3(0, 2.8, 0)))
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.ball(0.07), _toon(Color("1c1c22"), 0.0), Transform3D(Basis(), Vector3(s * 0.15, 2.92, -0.4)))
	Toon.add(root, Toon.tube(0.0, 0.08, 0.5, 8), _toon(Color("ff8c12"), 1.0), Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 2.8, -0.65)))
	Toon.add(root, Toon.tube(0.5, 0.55, 0.22, 16), _toon(Color("e8423a"), 1.5), Transform3D(Basis(), Vector3(0, 2.4, 0)))


func _snowcat(p: Vector2) -> void:
	var at := Vector3(p.x, ground_at(p.x, p.y), p.y)
	var root := Node3D.new()
	root.transform = Transform3D(Basis(Vector3.UP, 0.4), at)
	add_child(root)
	Toon.add(root, Toon.soft_box(Vector3(3.2, 2.0, 5.0), 5.0), _toon(Color("e8423a"), 2.0), Transform3D(Basis(), Vector3(0, 1.9, 0)))
	Toon.add(root, Toon.soft_box(Vector3(2.8, 1.4, 2.2), 5.0), _toon(Color("bfe6ff"), 2.0), Transform3D(Basis(), Vector3(0, 3.4, -0.6)))
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.soft_box(Vector3(1.0, 1.1, 5.6), 3.0), _toon(Color("2c2c34"), 2.0), Transform3D(Basis(), Vector3(s * 1.8, 0.55, 0)))
	Toon.add(root, Toon.box(Vector3(4.6, 1.0, 0.3)), _toon(Color("dcdce4"), 1.5), Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(0, 0.6, -3.2)))


func _physics_process(delta: float) -> void:
	for c in _chairs:
		var s := float(c.get_meta("s")) + delta * 3.5
		c.set_meta("s", s)
		var p := _lift_point(s)
		var ahead := _lift_point(s + 1.0)
		c.global_position = p
		var d := ahead - p
		d.y = 0.0
		if d.length() > 0.01:
			c.global_basis = Basis.looking_at(d.normalized(), Vector3.UP)
