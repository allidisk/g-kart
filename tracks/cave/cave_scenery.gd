extends Node3D
## Cave Circuit scenery (see CaveTrack), in Project Seedling's cave colours:
## the cave floor (one height-following sheet, no overlaps), the rock walls,
## the cliffs (causeway, ledge), the pool, the shortcut and its crystal wall,
## the Glowbuds lighting the way, the fungus grove, the Drip Bat cavern, the
## sleeping Crystal Matriarch's arena, the ore climb and the daylight at the
## mouth. Creatures are the game's own paper sprites (tracks/cave/art).

const ART := "res://tracks/cave/art/"
const FLOOR := Color(0.36, 0.33, 0.38)
const FLOOR_ALT := Color(0.3, 0.3, 0.36)
const ROCK_SIDE := Color(0.24, 0.22, 0.28)
const ROCK_TOP := Color(0.12, 0.11, 0.14)
const CELL := 3.0
const BUCKET := 20.0
const GLOW := Color(1.0, 0.9, 0.5)
## Floor sits this far under the road (no z-fighting).
const SINK := 0.12

var track: CaveTrack
var crystal: CaveCrystalWall
var race: Node
var _half := 7.5
var _rng := RandomNumberGenerator.new()
var _buckets := {}
var _sa := Vector2.ZERO
var _sb := Vector2.ZERO
var _bats: Array[Dictionary] = []
var _crabs: Array[Dictionary] = []
var _mites: Array[Dictionary] = []
var _zs: Array[Label3D] = []
var _fin: Node3D
var _t := 0.0
## Per-sample margins [left, right] (see _smooth_margins).
var _mg: Array[PackedFloat32Array] = []


func build(t: CaveTrack) -> void:
	track = t
	_half = t.road_width * 0.5
	_rng.seed = 2214
	_sa = CaveTrack.m(CaveTrack.SHORT_A.x, CaveTrack.SHORT_A.y)
	_sb = CaveTrack.m(CaveTrack.SHORT_B.x, CaveTrack.SHORT_B.y)
	for i in t.points.size():
		var key := _key(Vector2(t.points[i].x, t.points[i].z))
		var arr: PackedInt32Array = _buckets.get(key, PackedInt32Array())
		arr.append(i)
		_buckets[key] = arr   # (packed arrays are copies: put it back)
	_smooth_margins()
	_environment()
	_floor()
	_walls()
	_cliffs()
	_rails()
	_shortcut()
	_outcrop()
	_pool()
	_mouth()
	_glowbuds()
	_fungus()
	_crystals()
	_cavern()
	_arena()
	_ore()


func attach(r: Node) -> void:
	race = r
	crystal.race = r


func crystal_touch(p: Vector3, radius: float) -> bool:
	return crystal.touch(p, radius)


# --- Lookups ---------------------------------------------------------------------------

func _key(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / BUCKET), floori(p.y / BUCKET))


## Nearest road sample to a flat point (within ~40 m), or -1.
func _nearest(p: Vector2) -> int:
	var k := _key(p)
	var best := INF
	var bi := -1
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var arr: PackedInt32Array = _buckets.get(k + Vector2i(dx, dz), PackedInt32Array())
			for i in arr:
				var q := track.points[i]
				var d := Vector2(q.x - p.x, q.z - p.y).length_squared()
				if d < best:
					best = d
					bi = i
	return bi


func _flat(i: int) -> Vector2:
	return Vector2(track.points[i].x, track.points[i].z)


func _right(i: int) -> Vector2:
	return Vector2(track.rights[i].x, track.rights[i].z)


## Metres out from the road edge on side s (-1 left, 1 right) at sample i.
func _margin(i: int, s: float) -> float:
	if _mg.size() == 2:
		return _mg[0 if s < 0.0 else 1][i]
	var mg: Array = CaveTrack.MARGIN[track.zones[i]]
	return float(mg[0 if s < 0.0 else 1])


## Where one zone meets another, its margin ramps to the next one's over a
## few metres instead of stepping (a step leaves a gap in the walls and the
## floor), down to nothing beside water and the chasm (-1, left as they are).
func _smooth_margins() -> void:
	var n := track.points.size()
	var per := 0.8 * track.length() / n   # (metres of change per metre along)
	_mg = []
	for side in 2:
		var a := PackedFloat32Array()
		a.resize(n)
		for i in n:
			var mg: Array = CaveTrack.MARGIN[track.zones[i]]
			a[i] = float(mg[side])
		for pass_dir: int in [1, -1, 1, -1]:
			for k in n:
				var i := k if pass_dir > 0 else n - 1 - k
				var j := (i - pass_dir + n) % n
				if a[i] >= 0.0:   # (next to a drop, -1: close in to the road edge)
					a[i] = minf(a[i], maxf(a[j], 0.0) + per)
		_mg.append(a)


## The margin for floor and walls at `p` beside sample i: the causeway runs on
## past the ends of the water, and there it has ground beside it like
## anywhere else (not a void).
func _dry_margin(i: int, s: float, p: Vector2) -> float:
	var mg := _margin(i, s)
	if mg < 0.0 and track.zones[i] == "pool" and not _in_pool(p, 3.0):
		return 5.0
	return mg


func _in_pool(p: Vector2, grow := 0.0) -> bool:
	var c := CaveTrack.m(CaveTrack.POOL_C.x, CaveTrack.POOL_C.y)
	var r := CaveTrack.POOL_R * CaveTrack.U + Vector2(grow, grow)
	var d := (p - c) / r
	return d.length_squared() < 1.0


## Distance from the shortcut's centre line, and how far along it (0..1).
func _short_dist(p: Vector2) -> Vector2:
	var ab := _sb - _sa
	var t := clampf((p - _sa).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return Vector2(p.distance_to(_sa + ab * t), t)


func _short_y(t: float) -> float:
	return lerpf(CaveTrack.SHORT_HA, CaveTrack.SHORT_HB, t)


## Is a flat point on (or right by) any road, main or shortcut?
func _on_road(p: Vector2, pad: float) -> bool:
	var i := _nearest(p)
	if i >= 0 and _flat(i).distance_to(p) < _half + pad and not track.is_gap(i):
		return true
	return _short_dist(p).x < _half + pad


## Floor height under a flat point, or NAN where there is no floor (water,
## the chasm, beyond the walls).
func floor_at(p: Vector2) -> float:
	var sd := _short_dist(p)
	var i := _nearest(p)
	var main_d := INF if i < 0 else _flat(i).distance_to(p)
	if sd.x < _half + 1.5 and sd.x < main_d:
		return _short_y(sd.y) - SINK
	if i < 0:
		return NAN
	var lat := (p - _flat(i)).dot(_right(i))
	var s := signf(lat) if lat != 0.0 else 1.0
	var mg := _dry_margin(i, s, p)
	# (Past the wall line by more than a grid cell: no slot to fall into.)
	var limit := _half + (mg + CELL + 1.5 if mg >= 0.0 else -1.0)
	if absf(lat) > limit or main_d > limit + 2.0:
		return NAN
	if _in_pool(p) and absf(lat) > _half - 1.0:
		return NAN
	if track.is_gap(i):
		return CaveTrack.ARENA_Y - SINK
	# Follow the road's height smoothly between its points (the nearest
	# point's height steps on slopes, and the floor poked up through the road
	# in patches), and keep well under the road itself.
	var under := SINK + (0.45 if absf(lat) < _half - 0.5 else 0.0)
	return _road_y(i, p) - under


## The road's height along its centre line nearest `p` (between point `i`
## and whichever neighbour `p` is towards).
func _road_y(i: int, p: Vector2) -> float:
	var n := track.points.size()
	var best_y := track.points[i].y
	var best_d := INF
	for j: int in [posmod(i - 1, n), posmod(i + 1, n)]:
		var a := _flat(i)
		var ab := _flat(j) - a
		if ab.length_squared() < 0.0001 or ab.length() > 20.0:
			continue
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best_d:
			best_d = d
			best_y = lerpf(track.points[i].y, track.points[j].y, t)
	return best_y


# --- Light -----------------------------------------------------------------------------

func _environment() -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.02, 0.018, 0.03)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.5, 0.46, 0.62)
			env.ambient_light_energy = 0.45
			env.glow_enabled = true
			env.glow_intensity = 0.5
			env.glow_hdr_threshold = 1.0
			env.fog_enabled = true
			env.fog_light_color = Color(0.06, 0.05, 0.09)
			env.fog_density = 0.006
		elif n is DirectionalLight3D:
			(n as DirectionalLight3D).light_energy = 0.0


func _omni(at: Vector3, col: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 0.7
	add_child(l)
	return l


func _glow_mat(c: Color, energy := 1.4) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.albedo_color = c * energy
	return mt


## One of the game's paper sprites standing at `at` (feet on the floor),
## `tall` metres tall.
func _sprite(path: String, at: Vector3, tall: float, lit := true) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = load(ART + path)
	s.pixel_size = tall / 256.0
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = lit
	s.position = at + Vector3.UP * tall * 0.47
	add_child(s)
	return s


func _anim(id: String, at: Vector3, tall: float, frames_of: Array, fps: float) -> AnimatedSprite3D:
	var sf := SpriteFrames.new()
	sf.set_animation_speed("default", fps)
	for f: String in frames_of:
		sf.add_frame("default", load(ART + id + "/" + f + ".svg"))
	var s := AnimatedSprite3D.new()
	s.sprite_frames = sf
	s.pixel_size = tall / 256.0
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.position = at + Vector3.UP * tall * 0.47
	add_child(s)
	s.play()
	return s


# --- Floor, walls, cliffs ------------------------------------------------------------

## The cave floor: one sheet over a grid, each corner at the height of the
## road nearest it; only where there is floor (see floor_at).
func _floor() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for q in track.points:
		lo = lo.min(Vector2(q.x, q.z))
		hi = hi.max(Vector2(q.x, q.z))
	lo -= Vector2(40, 40)
	hi += Vector2(40, 40)
	var nx := int((hi.x - lo.x) / CELL) + 1
	var nz := int((hi.y - lo.y) / CELL) + 1
	var ys := PackedFloat32Array()
	ys.resize(nx * nz)
	for z in nz:
		for x in nx:
			ys[z * nx + x] = floor_at(lo + Vector2(x, z) * CELL)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for z in nz - 1:
		for x in nx - 1:
			var c := [Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1)]
			var v: Array[Vector3] = []
			var ok: Array[bool] = []
			for g: Vector2i in c:
				var y := ys[g.y * nx + g.x]
				ok.append(not is_nan(y))
				var fp := lo + Vector2(g) * CELL
				v.append(Vector3(fp.x, y if not is_nan(y) else 0.0, fp.y))
			for tri: Array in [[0, 1, 2], [0, 2, 3], [0, 1, 3], [1, 2, 3]]:
				if not (ok[tri[0]] and ok[tri[1]] and ok[tri[2]]):
					continue
				# Two triangles per cell: the first pair if all four are there,
				# else whichever one triangle has all its corners.
				var all4 := ok[0] and ok[1] and ok[2] and ok[3]
				if all4 and (tri == [0, 1, 3] or tri == [1, 2, 3]):
					continue
				var a: Vector3 = v[tri[0]]
				var b: Vector3 = v[tri[1]]
				var d: Vector3 = v[tri[2]]
				if maxf(maxf(a.y, b.y), d.y) - minf(minf(a.y, b.y), d.y) > 3.0:
					continue   # (two levels meet: no sheet between them)
				for k in 3:   # (clockwise from above: faces up)
					var g: Vector2i = c[tri[k]]
					var p: Vector3 = v[tri[k]]
					# Smooth, per corner (shared by the cells round it): no flat
					# facets or squares for the Glowbuds to pick out.
					st.set_color(FLOOR.lerp(FLOOR_ALT, _mottle(Vector2(p.x, p.z))))
					st.set_normal(_floor_normal(ys, nx, nz, g))
					st.add_vertex(p)
					faces.append(p)
	var mi := MeshInstance3D.new()
	mi.name = "CaveFloor"
	mi.mesh = st.commit()
	mi.material_override = _vertex_mat()
	add_child(mi)
	_collide(mi, faces, "offroad")


## The floor's slope at grid corner `g`, from its neighbours' heights.
func _floor_normal(ys: PackedFloat32Array, nx: int, nz: int, g: Vector2i) -> Vector3:
	var h := ys[g.y * nx + g.x]
	var l := _height_or(ys, nx, nz, g + Vector2i(-1, 0), h)
	var r := _height_or(ys, nx, nz, g + Vector2i(1, 0), h)
	var u := _height_or(ys, nx, nz, g + Vector2i(0, -1), h)
	var dn := _height_or(ys, nx, nz, g + Vector2i(0, 1), h)
	return Vector3(l - r, 2.0 * CELL, u - dn).normalized()


## The height at grid corner `g`, or `h` if it's off the grid, missing, or
## another level (a ledge above or below).
func _height_or(ys: PackedFloat32Array, nx: int, nz: int, g: Vector2i, h: float) -> float:
	if g.x < 0 or g.y < 0 or g.x >= nx or g.y >= nz:
		return h
	var y := ys[g.y * nx + g.x]
	return h if is_nan(y) or absf(y - h) > 3.0 else y


## 0..1, a soft blotchy pattern across the floor.
func _mottle(p: Vector2) -> float:
	var n := sin(p.x * 0.21 + sin(p.y * 0.13) * 1.7) * 0.5 + sin(p.y * 0.17 + sin(p.x * 0.11) * 2.1) * 0.5
	return clampf(n * 0.5 + 0.5, 0.0, 1.0)


func _vertex_mat() -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mt.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mt


func _collide(mi: Node3D, faces: PackedVector3Array, surface: String) -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)


## Where the rock wall stands beside sample i on side s, or INF if none
## (water, chasm, the jump, the shortcut's mouth, or it would poke into
## another bit of road).
func wall_point(i: int, s: float) -> Vector3:
	var mg := _dry_margin(i, s, _flat(i) + _right(i) * s * (_half + 5.0))
	if mg < 0.0 or track.is_gap(i):
		return Vector3.INF
	var p := _flat(i) + _right(i) * s * (_half + mg + 0.6)
	if _in_pool(p, 4.0) or _short_dist(p).x < _half + 3.0:
		return Vector3.INF
	var j := _nearest(p)
	if j >= 0 and j != i and _flat(j).distance_to(p) < _half + 1.5:
		return Vector3.INF
	return Vector3(p.x, track.points[i].y, p.y)


func _walls() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var n := track.points.size()
	for s: float in [-1.0, 1.0]:
		var prev := Vector3.INF
		var prev_top := 0.0
		for i in n + 1:
			var k := i % n
			var w := wall_point(k, s)
			var top := 8.0 + 4.0 * absf(sin(k * 0.7)) + 2.0 * absf(sin(k * 2.3))
			if w != Vector3.INF and prev != Vector3.INF and w.distance_to(prev) < 8.0:
				var quad := [prev + Vector3.DOWN * 2.0, w + Vector3.DOWN * 2.0, w + Vector3.UP * top, prev + Vector3.UP * prev_top]
				for idx: int in ([0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]):   # (facing the road)
					var q: Vector3 = quad[idx]
					st.set_color(ROCK_TOP if idx in [2, 3] and q.y > w.y + 7.0 else ROCK_SIDE)
					st.add_vertex(q)
					faces.append(q)
			prev = w
			prev_top = top
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "RockWalls"
	mi.mesh = st.commit()
	mi.material_override = _vertex_mat()
	add_child(mi)
	_collide(mi, faces, "wall")


## Sheer rock under the road where there is nothing beside it: the
## causeway's sides, the chasm side of the ledge, the end of the ledge.
func _cliffs() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := track.points.size()
	var depth := {"pool": 8.0, "ledge": 45.0}
	for s: float in [-1.0, 1.0]:
		for i in n:
			var k := (i + 1) % n
			if track.is_gap(i) or track.is_gap(k):
				continue
			var near_pool := _in_pool(_flat(i), 2.0) or _in_pool(_flat(k), 2.0)
			if not (_margin(i, s) < 0.0 or near_pool):
				continue
			var dd: float = depth.get(track.zones[i], 8.0)
			var a := track.points[i] + track.rights[i] * s * _half
			var b := track.points[k] + track.rights[k] * s * _half
			if s > 0.0:   # (facing outwards)
				_quad(st, a, b, b + Vector3.DOWN * dd, a + Vector3.DOWN * dd, ROCK_SIDE)
			else:
				_quad(st, b, a, a + Vector3.DOWN * dd, b + Vector3.DOWN * dd, ROCK_SIDE)
	# The end of the ledge, over the jump.
	var e := int(track.gap_from / track.length() * n) - 1
	var p := track.points[e]
	var r := track.rights[e] * _half
	_quad(st, p - r, p + r, p + r + Vector3.DOWN * 9.0, p - r + Vector3.DOWN * 9.0, ROCK_SIDE)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Cliffs"
	mi.mesh = st.commit()
	mi.material_override = _vertex_mat()
	add_child(mi)


## Low stone rails wherever the road runs along the pool (the causeway, the
## bend down onto it) or the chasm (the ledge, up to the jump): you bump
## along them instead of dropping in.
func _rails() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var n := track.points.size()
	var top_col := Color(0.46, 0.42, 0.5)
	var up := Vector3.UP * 0.9
	var dn := Vector3.DOWN * 0.6
	for s: float in [-1.0, 1.0]:
		var prev: Array = []
		for i in n + 1:
			var k := i % n
			var cur: Array = []
			var mid := _flat(k) + _right(k) * s * (_half + 0.3)
			# (Wherever there's a drop beside the road and no rock wall: by the pool, the wall
			# leaves off a few metres short of the water, see wall_point.)
			var over_drop := (track.zones[k] in ["pool", "ledge"] and _margin(k, s) < 0.0) or (wall_point(k, s) == Vector3.INF and _in_pool(_flat(k) + _right(k) * s * (_half + maxf(_margin(k, s), 0.0) + 0.6), 4.5))
			# (Open only where the shortcut actually joins, not past its end.)
			var along := (mid - _sa).dot(_sb - _sa) / (_sb - _sa).length_squared()
			var at_merge := _short_dist(mid).x < _half - 0.5 and along < 1.0
			if over_drop and not at_merge and not track.is_gap(k):
				var r: Vector3 = track.rights[k] * s
				var base: Vector3 = track.points[k]
				cur = [base + r * (_half - 0.1), base + r * (_half + 0.7)]
			if not cur.is_empty() and not prev.is_empty():
				var a_in: Vector3 = prev[0]
				var a_out: Vector3 = prev[1]
				var b_in: Vector3 = cur[0]
				var b_out: Vector3 = cur[1]
				var quads := [
					[a_in + up, b_in + up, b_out + up, a_out + up, top_col],
					[a_in + dn, b_in + dn, b_in + up, a_in + up, ROCK_SIDE],
					[a_out + up, b_out + up, b_out + dn, a_out + dn, ROCK_SIDE],
				]
				for q: Array in quads:
					_quad(st, q[0], q[1], q[2], q[3], q[4])
					for p: Vector3 in [q[0], q[1], q[2], q[0], q[2], q[3]]:
						faces.append(p)
			prev = cur
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Rails"
	mi.mesh = st.commit()
	mi.material_override = _vertex_mat()
	add_child(mi)
	_collide(mi, faces, "wall")


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for p: Vector3 in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(p)


# --- The shortcut and the crystal wall ---------------------------------------------------

func _shortcut() -> void:
	var dir := (_sb - _sa).normalized()
	var right := Vector2(-dir.y, dir.x)
	var total := _sa.distance_to(_sb)
	var steps := int(total / 2.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	for k in steps + 1:
		var f := float(k) / steps
		var c := _sa.lerp(_sb, f)
		var y := _short_y(f) + 0.05
		for s: float in [-1.0, 1.0]:
			var e := c + right * s * _half
			# Where it overlaps the main road, tuck it just under it (no edge to
			# catch your wheels on).
			var j := _nearest(e)
			var ey := y
			if j >= 0 and _flat(j).distance_to(e) < _half + 1.0:
				ey = minf(y, track.points[j].y - 0.06)
			verts.append(Vector3(e.x, ey, e.y))
			uvs.append(Vector2(0.0 if s < 0.0 else 1.0, f * total))
	for k in steps:
		var a := k * 2
		for idx: int in [a, a + 2, a + 3, a, a + 3, a + 1]:
			st.set_normal(Vector3.UP)
			st.set_uv(uvs[idx])
			st.add_vertex(verts[idx])
			faces.append(verts[idx])
	var mi := MeshInstance3D.new()
	mi.name = "Shortcut"
	mi.mesh = st.commit()
	mi.material_override = track.road_material()
	add_child(mi)
	_collide(mi, faces, "road")
	# Its walls, where they don't cut across the main road.
	var ws := SurfaceTool.new()
	ws.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wf := PackedVector3Array()
	# (Only on the far side from the main loop: the rock outcrop the loop goes
	# round is the wall on the near side, see _outcrop.)
	var loop_mid := CaveTrack.m(240, 45)
	var near_side := signf((loop_mid - (_sa + _sb) * 0.5).dot(right))
	for s: float in [-near_side]:
		for k in steps:
			var f0 := float(k) / steps
			var f1 := float(k + 1) / steps
			var p0 := _sa.lerp(_sb, f0) + right * s * (_half + 0.8)
			var p1 := _sa.lerp(_sb, f1) + right * s * (_half + 0.8)
			var skip := false
			for q: Vector2 in [p0, p1]:
				var j := _nearest(q)
				if j >= 0 and _flat(j).distance_to(q) < _half - 0.5:   # (inside the main road: open)
					skip = true
			if skip:
				continue
			var y0 := _short_y(f0)
			var y1 := _short_y(f1)
			var quad := [Vector3(p0.x, y0 - 2, p0.y), Vector3(p1.x, y1 - 2, p1.y), Vector3(p1.x, y1 + 9, p1.y), Vector3(p0.x, y0 + 9, p0.y)]
			for idx: int in ([0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]):   # (facing the road)
				ws.set_color(ROCK_SIDE)
				ws.add_vertex(quad[idx])
				wf.append(quad[idx])
	ws.generate_normals()
	var wm := MeshInstance3D.new()
	wm.name = "ShortcutWalls"
	wm.mesh = ws.commit()
	wm.material_override = _vertex_mat()
	add_child(wm)
	_collide(wm, wf, "wall")
	# The crystal wall: right at the fork, its near face just clear of the
	# main road (no dead-end pocket in front of it to get lost in).
	var along := 0.0
	while along < total * 0.5:
		var c := _sa + dir * (along - CaveCrystalWall.DEPTH * 0.5 - 0.2)
		var clear := true
		for s: float in [-1.0, 0.0, 1.0]:
			var q := c + right * s * (_half + 3.0)   # (its ends: road_width + 6 wide)
			var j := _nearest(q)
			if j >= 0 and _flat(j).distance_to(q) < _half + 0.3:
				clear = false
		if clear:
			break
		along += 0.5
	var at := _sa + dir * along
	crystal = CaveCrystalWall.new()
	crystal.name = "CrystalWall"
	add_child(crystal)
	crystal.transform = Transform3D(Basis.looking_at(Vector3(dir.x, 0, dir.y)), Vector3(at.x, _short_y(along / total), at.y))
	crystal.build(track.road_width + 6.0)
	# A Shardling beside it, looking pleased with the crack it made.
	var sh := at + right * (_half + 1.5) - dir * 2.2
	for cand: Vector2 in [sh, at - right * (_half + 1.5) - dir * 2.2, at + right * (_half + 4.5)]:
		if not _on_road(cand, 0.8):
			sh = cand
			break
	_sprite("shardling/sprout_idle.svg", Vector3(sh.x, _short_y(along / total), sh.y), 2.4)


# --- Places ------------------------------------------------------------------------------

func _pool() -> void:
	var c := CaveTrack.m(CaveTrack.POOL_C.x, CaveTrack.POOL_C.y)
	var r := CaveTrack.POOL_R * CaveTrack.U
	var water := MeshInstance3D.new()
	water.name = "Pool"
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.1
	disc.radial_segments = 48
	water.mesh = disc
	water.transform = Transform3D(Basis().scaled(Vector3(r.x + 3.0, 1, r.y + 3.0)), Vector3(c.x, -11.8, c.y))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.2, 0.45, 0.9, 0.78)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.emission_enabled = true
	wm.emission = Color(0.08, 0.2, 0.45)
	wm.roughness = 0.1
	water.material_override = wm
	add_child(water)
	# The bottom (you're rescued long before you'd notice it).
	var bottom := StaticBody3D.new()
	bottom.set_meta("surface", "offroad")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(r.x * 2.0 + 10.0, 1.0, r.y * 2.0 + 10.0)
	cs.shape = box
	bottom.add_child(cs)
	bottom.position = Vector3(c.x, -18.0, c.y)
	add_child(bottom)
	# Rocks round the rim.
	for k in 40:
		var a := TAU * k / 40.0
		var p := c + Vector2(cos(a) * (r.x + 5.0), sin(a) * (r.y + 5.0))
		if _on_road(p, 3.0):
			continue
		var y := floor_at(p)
		if is_nan(y):
			y = -11.0
		var rad := _rng.randf_range(2.0, 4.0)
		Toon.add(self, Toon.ball(rad, 6, 8), Toon.mat(ROCK_SIDE, 3.0), Transform3D(Basis().scaled(Vector3(1, 0.7, 1)), Vector3(p.x, y, p.y)))
	_omni(Vector3(c.x, -6.0, c.y), Color(0.4, 0.65, 1.0), 2.5, 55.0)
	# A Sonarfin swimming laps.
	_fin = _sprite("sonarfin/sprout_walk_1.svg", Vector3(c.x, -12.6, c.y + 12.0), 2.6)
	_fin.set_meta("centre", c)


func _mouth() -> void:
	# A hole in the roof over the start: daylight pours in.
	var c := Vector3(0, 0, 14.0)
	var hole := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 20.0
	disc.bottom_radius = 20.0
	disc.height = 0.2
	hole.mesh = disc
	hole.position = c + Vector3.UP * 40.0
	hole.material_override = _glow_mat(Color(0.75, 0.9, 1.0), 1.6)
	add_child(hole)
	var sun := SpotLight3D.new()
	sun.position = c + Vector3.UP * 38.0
	sun.rotation_degrees = Vector3(-90, 0, 0)
	sun.spot_range = 60.0
	sun.spot_angle = 32.0
	sun.light_energy = 6.0
	sun.light_color = Color(1.0, 0.97, 0.88)
	add_child(sun)
	_omni(c + Vector3.UP * 10.0, Color(0.85, 0.92, 1.0), 2.0, 45.0)
	# Grass and flowers where the light falls.
	for k in 50:
		var p := Vector2(c.x, c.z) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 20.0)
		if _on_road(p, 0.5):
			continue
		var y := floor_at(p)
		if is_nan(y):
			continue
		var tuft := Toon.tube(0.0, 0.35, _rng.randf_range(0.6, 1.4), 5)
		Toon.add(self, tuft, Toon.mat(Color(0.42, 0.72, 0.29), 2.0), Transform3D(Basis(), Vector3(p.x, y + 0.4, p.y)))
	# The rock arch you drive under into the dark, with Seedling's glowing
	# "way out" rim on the inside.
	var arch := track.transform_at(24.0)
	var local := track.global_transform.affine_inverse() * arch
	var rock := Toon.mat(ROCK_SIDE, 4.0)
	# (Its legs stand against the cave walls, not out on the open floor where
	# you'd run into them.)
	var span := _half + float(CaveTrack.MARGIN["mouth"][0]) + 1.0
	for s: float in [-1.0, 1.0]:
		var leg := Toon.add(self, Toon.box(Vector3(3.0, 11.0, 4.0)), rock, Transform3D(local.basis, local.origin + local.basis.x * s * span + Vector3.UP * 5.2))
		var body := StaticBody3D.new()
		body.set_meta("surface", "wall")
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.0, 11.0, 4.0)
		cs.shape = box
		body.add_child(cs)
		leg.add_child(body)
	Toon.add(self, Toon.box(Vector3(span * 2.0 + 3.0, 3.0, 4.0)), rock, Transform3D(local.basis, local.origin + Vector3.UP * 11.5))
	Toon.add(self, Toon.box(Vector3(span * 2.0 - 3.0, 0.4, 0.4)), _glow_mat(Color(0.6, 1.0, 0.7), 1.5), Transform3D(local.basis, local.origin + Vector3.UP * 9.9 + local.basis.z * -2.1))


## Glowbuds standing beside the road all the way round, each lighting its
## patch: the only light down here.
func _glowbuds() -> void:
	var n := track.points.size()
	var step := int(46.0 / track.length() * n)
	var side := 1.0
	var i := step
	while i < n:
		var z := track.zones[i]
		side = -side
		if z in ["gap", "pool"] or (z == "ledge" and side > 0.0):
			i += step
			continue
		var p := _flat(i) + _right(i) * side * (_half + 1.6)
		var y := floor_at(p)
		if is_nan(y) or _on_road(p, 0.8) and _nearest(p) != i:
			i += step
			continue
		var bud := Vector3(p.x, y, p.y)
		_sprite("glowbud/sprout_idle.svg", bud, 2.0, false)
		_omni(bud + Vector3.UP * 2.4, GLOW, 2.2, 26.0)
		i += step


func _fungus() -> void:
	var caps := [Color(0.36, 0.86, 0.72), Color(1.0, 0.5, 0.75), Color(0.65, 0.55, 1.0)]
	var n := track.points.size()
	var placed := 0
	var tries := 0
	while placed < 46 and tries < 600:
		tries += 1
		var i := _rng.randi_range(0, n - 1)
		if track.zones[i] != "fungus":
			continue
		var s := 1.0 if _rng.randf() < 0.5 else -1.0
		var p := _flat(i) + _right(i) * s * (_half + _rng.randf_range(2.0, 11.0))
		var y := floor_at(p)
		if is_nan(y) or _on_road(p, 1.2):
			continue
		var h := _rng.randf_range(1.0, 5.5)
		var r := h * _rng.randf_range(0.35, 0.6)
		var cap: Color = caps[placed % caps.size()]
		Toon.add(self, Toon.tube(r * 0.18, r * 0.22, h, 10), Toon.mat(Color(0.92, 0.88, 0.8), 3.0), Transform3D(Basis(), Vector3(p.x, y + h * 0.5, p.y)))
		Toon.add(self, Toon.ball(r, 10, 16), Toon.mat(cap, 3.0, 0.0, 0.7), Transform3D(Basis().scaled(Vector3(1, 0.5, 1)), Vector3(p.x, y + h, p.y)))
		placed += 1
	for q: Vector2 in [Vector2(80, 250), Vector2(150, 200), Vector2(90, 175)]:
		var mp := CaveTrack.m(q.x, q.y)
		_omni(Vector3(mp.x, -2.0, mp.y), Color(0.4, 1.0, 0.85), 1.6, 30.0)
	# Mosslings and an Echoling watching the race.
	for q: Array in [[Vector2(78, 262), "mossling"], [Vector2(152, 232), "mossling"], [Vector2(85, 160), "echoling"], [Vector2(148, 175), "shardling"]]:
		var mp := CaveTrack.m((q[0] as Vector2).x, (q[0] as Vector2).y)
		var y := floor_at(mp)
		if not is_nan(y) and not _on_road(mp, 1.0):
			_sprite(str(q[1]) + "/sprout_idle.svg", Vector3(mp.x, y, mp.y), 2.2)


## Glow crystals growing out of the walls all the way round.
func _crystals() -> void:
	var tones := [Color(0.62, 0.45, 1.0), Color(0.45, 0.85, 1.0), Color(1.0, 0.55, 0.85)]
	var n := track.points.size()
	var i := 0
	while i < n:
		var s := 1.0 if _rng.randf() < 0.5 else -1.0
		var w := wall_point(i, s)
		if w != Vector3.INF:
			var inward := Vector3(-track.rights[i].x * s, 0, -track.rights[i].z * s)
			var tone: Color = tones[_rng.randi_range(0, 2)]
			var mat := Toon.mat(tone, 3.0, 0.6, 0.55)
			for k in _rng.randi_range(2, 4):
				var h := _rng.randf_range(1.5, 4.5)
				var tilt := Basis(inward.cross(Vector3.UP).normalized(), _rng.randf_range(-0.5, -0.1))
				Toon.add(self, Toon.tube(0.05, h * 0.22, h, 6), mat, Transform3D(tilt, w + inward * 0.4 + Vector3(_rng.randf_range(-1, 1), h * 0.4, _rng.randf_range(-1, 1))))
		i += _rng.randi_range(12, 22)


func _cavern() -> void:
	var n := track.points.size()
	var rock := Toon.mat(ROCK_SIDE, 3.0)
	for i in range(0, n, 3):
		if track.zones[i] != "cavern":
			continue
		for k in 2:
			var s := 1.0 if _rng.randf() < 0.5 else -1.0
			var p := _flat(i) + _right(i) * s * _rng.randf_range(0.0, _half + 14.0)
			var base_y := track.points[i].y
			# Stalactites hang high over everything.
			var h := _rng.randf_range(5.0, 11.0)
			Toon.add(self, Toon.tube(1.6, 0.0, h, 6), rock, Transform3D(Basis(), Vector3(p.x, base_y + 24.0 - h * 0.5, p.y)))
			# Stalagmites stand on the floor, off the road.
			var q := _flat(i) + _right(i) * s * _rng.randf_range(_half + 2.5, _half + 13.0)
			var y := floor_at(q)
			if not is_nan(y) and not _on_road(q, 2.0):
				var g := _rng.randf_range(2.0, 6.0)
				Toon.add(self, Toon.tube(0.0, 1.3, g, 6), rock, Transform3D(Basis(), Vector3(q.x, y + g * 0.5, q.y)))
	# Drip Bats looping overhead, swooping down now and then.
	for k in 5:
		var i := _rng.randi_range(0, n - 1)
		while track.zones[i] != "cavern":
			i = (i + 7) % n
		var c := track.points[i]
		var bat := _anim("dripbat", Vector3.ZERO, 3.2, ["walk_1", "walk_2"], 6.0)
		_bats.append({"node": bat, "centre": c, "r": _rng.randf_range(6.0, 14.0), "phase": _rng.randf() * TAU, "speed": _rng.randf_range(0.5, 0.9)})
	var mid := CaveTrack.m(510, 90)
	_omni(Vector3(mid.x, -2.0, mid.y), Color(0.55, 0.5, 0.8), 1.5, 50.0)
	var e := CaveTrack.m(470, 66)
	var ey := floor_at(e)
	if not is_nan(ey):
		_sprite("echoling/sprout_idle.svg", Vector3(e.x, ey, e.y), 2.2)


func _arena() -> void:
	var c2 := CaveTrack.m(CaveTrack.ARENA_C.x, CaveTrack.ARENA_C.y)
	var c := Vector3(c2.x, CaveTrack.ARENA_Y, c2.y)
	# The Matriarch's mound of crystal and rock, and her, fast asleep.
	var mound := Toon.add(self, Toon.tube(CaveTrack.MOUND_R * 0.55, CaveTrack.MOUND_R, 5.0, 24), Toon.mat(ROCK_SIDE, 4.0), Transform3D(Basis(), c + Vector3.UP * 2.4))
	var body := StaticBody3D.new()
	body.set_meta("surface", "wall")
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = CaveTrack.MOUND_R
	cyl.height = 8.0
	cs.shape = cyl
	body.add_child(cs)
	mound.add_child(body)
	var tones := [Color(0.62, 0.45, 1.0), Color(0.45, 0.85, 1.0)]
	for k in 14:
		var a := TAU * k / 14.0 + _rng.randf_range(-0.2, 0.2)
		var p := c + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(8.0, CaveTrack.MOUND_R - 2.0)
		var h := _rng.randf_range(3.0, 8.0)
		Toon.add(self, Toon.tube(0.1, h * 0.2, h, 6), Toon.mat(tones[k % 2], 3.0, 0.6, 0.6),
			Transform3D(Basis(Vector3(sin(a), 0, -cos(a)), _rng.randf_range(-0.4, 0.4)), p + Vector3.UP * (4.0 + h * 0.4)))
	_sprite("matriarch/idle.svg", c + Vector3.UP * 4.6, 13.0)
	_omni(c + Vector3.UP * 16.0, Color(0.7, 0.55, 1.0), 3.0, 75.0)
	for k in 3:
		var z := Label3D.new()
		z.text = "Z"
		z.font = UIStyle.num_font()
		z.font_size = 160
		z.pixel_size = 0.02
		z.modulate = Color(0.85, 0.8, 1.0)
		z.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		z.position = c + Vector3(3.0, 18.0 + k * 2.5, 0)
		add_child(z)
		_zs.append(z)
	# Crystal Crabs pacing the arena's outer edge.
	var n := track.points.size()
	for k in 3:
		var i := _rng.randi_range(0, n - 1)
		while track.zones[i] != "arena":
			i = (i + 5) % n
		var crab := _anim("crystalcrab", Vector3.ZERO, 3.4, ["walk_1", "walk_2"], 5.0)
		_crabs.append({"node": crab, "i": float(i), "dir": 1.0 if k % 2 == 0 else -1.0, "lat": _half + _rng.randf_range(7.0, 15.0)})
	# A Glowbud someone left behind, and the Lightmites at it.
	var lp := CaveTrack.m(548, 330)
	var ly := floor_at(lp)
	if is_nan(ly):
		ly = CaveTrack.ARENA_Y
	var bud := Vector3(lp.x, ly, lp.y)
	_sprite("glowbud/sprout_idle.svg", bud, 2.0, false)
	_omni(bud + Vector3.UP * 2.0, GLOW, 2.0, 20.0)
	for k in 7:
		var mite := _anim("lightmite", Vector3.ZERO, 1.2, ["walk_1", "walk_2"], 8.0)
		_mites.append({"node": mite, "centre": bud, "phase": TAU * k / 7.0, "r": _rng.randf_range(1.6, 2.8)})


## Ore veins and glow-crystal piles up the climb.
func _ore() -> void:
	var n := track.points.size()
	var ore := Toon.mat(Color(0.5, 0.36, 0.26), 3.0)
	var fleck := _glow_mat(Color(1.0, 0.6, 0.2), 1.3)
	for i in range(0, n, 9):
		if track.zones[i] != "climb":
			continue
		var s := 1.0 if (i / 9) % 2 == 0 else -1.0
		var p := _flat(i) + _right(i) * s * (_half + 3.0)
		var y := floor_at(p)
		if is_nan(y) or _on_road(p, 1.0):
			continue
		var r := _rng.randf_range(1.2, 2.2)
		var lump := Toon.add(self, Toon.ball(r, 6, 8), ore, Transform3D(Basis().scaled(Vector3(1.2, 0.8, 1.0)), Vector3(p.x, y + r * 0.5, p.y)))
		for k in 4:
			Toon.add(lump, Toon.box(Vector3(0.3, 0.3, 0.3)), fleck, Transform3D(Basis(), Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(0.0, 0.7), _rng.randf_range(-0.7, 0.7)) * r))


# --- Moving things -------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	for b: Dictionary in _bats:
		var ph: float = b.phase + _t * float(b.speed)
		var c: Vector3 = b.centre
		var swoop := maxf(sin(ph * 0.5), 0.0)
		swoop = swoop * swoop * swoop * swoop
		(b.node as Node3D).position = c + Vector3(cos(ph) * float(b.r), lerpf(17.0, 6.0, swoop), sin(ph) * float(b.r))
	var n := track.points.size()
	for cr: Dictionary in _crabs:
		var i: float = cr.i + float(cr.dir) * delta * 1.2
		var ii := int(i) % n
		if track.zones[ii] != "arena":
			cr.dir = -float(cr.dir)
			i = cr.i
			ii = int(i) % n
		cr.i = i
		var p := _flat(ii) + _right(ii) * float(cr.lat)
		var y := floor_at(p)
		var node := cr.node as AnimatedSprite3D
		node.position = Vector3(p.x, (CaveTrack.ARENA_Y if is_nan(y) else y) + 1.6, p.y)
		node.flip_h = float(cr.dir) < 0.0
	for mt: Dictionary in _mites:
		var a: float = mt.phase + _t * 2.2
		(mt.node as Node3D).position = (mt.centre as Vector3) + Vector3(cos(a) * float(mt.r), 0.6 + 0.25 * sin(_t * 9.0 + a), sin(a) * float(mt.r))
	for k in _zs.size():
		var z := _zs[k]
		var f := fposmod(_t * 0.35 + k / 3.0, 1.0)
		z.position.y = CaveTrack.ARENA_Y + 17.0 + f * 7.0
		z.modulate.a = 1.0 - f
	if _fin:
		var c: Vector2 = _fin.get_meta("centre")
		var a := _t * 0.4
		_fin.position = Vector3(c.x + cos(a) * 26.0, -11.4 + 0.2 * sin(_t * 3.0), c.y + sin(a) * 13.0)


## The rock outcrop the main way loops round: solid from the loop's inner
## edge to the shortcut's edge, so the only ways past the crystal wall are
## round the loop or through the wall. Its outline runs along both road
## edges, meeting them exactly where the roads split and rejoin (no gaps).
func _outcrop() -> void:
	var ia := _nearest(_sa)
	var ib := _nearest(_sb)
	if ia < 0 or ib <= ia:
		return
	var dir := (_sb - _sa).normalized()
	var right := Vector2(-dir.y, dir.x)
	var mid := (ia + ib) / 2
	var inner := signf(((_sa + _sb) * 0.5 - _flat(mid)).dot(_right(mid)))
	var outline: Array[Vector3] = []
	# Along the loop's inner edge...
	for i in range(ia, ib + 1):
		var p := _flat(i) + _right(i) * inner * (_half + 0.2)
		# (Blunt at the merge end: no thin wedge tip to get pinned behind.)
		if _short_dist(p).x > _half + 0.2 and not (i > mid and _short_dist(p).x < _half + 5.0):
			outline.append(Vector3(p.x, track.points[i].y, p.y))
	# ...then back along the shortcut's edge on the loop's side.
	var side := signf((_flat(mid) - (_sa + _sb) * 0.5).dot(right))
	var total := _sa.distance_to(_sb)
	var steps := int(total / 2.0)
	for k in range(steps, -1, -1):
		var f := float(k) / steps
		var p := _sa.lerp(_sb, f) + right * side * (_half + 0.2)
		var j := _nearest(p)
		if j >= 0 and _flat(j).distance_to(p) > _half + 0.2 and not (f > 0.5 and _flat(j).distance_to(p) < _half + 5.0):
			outline.append(Vector3(p.x, _short_y(f), p.y))
	if outline.size() < 3:
		return
	var flat := PackedVector2Array()
	for q in outline:
		flat.append(Vector2(q.x, q.z))
	var tris := Geometry2D.triangulate_polygon(flat)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var rise := 9.0
	for t in range(0, tris.size(), 3):
		for idx: int in [tris[t], tris[t + 2], tris[t + 1]]:
			st.set_color(ROCK_TOP)
			st.add_vertex(outline[idx] + Vector3.UP * rise)
	var n := outline.size()
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var quad := [a + Vector3.DOWN * 2.0, b + Vector3.DOWN * 2.0, b + Vector3.UP * rise, a + Vector3.UP * rise]
		for idx: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(ROCK_SIDE)
			st.add_vertex(quad[idx])
			faces.append(quad[idx])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Outcrop"
	mi.mesh = st.commit()
	mi.material_override = _vertex_mat()
	add_child(mi)
	_collide(mi, faces, "wall")
