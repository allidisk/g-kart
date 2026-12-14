extends Node3D
## Windmill Pasture's planets and everything on them. The windmill, granary,
## sails, rope bridges, lanterns, hopper and burrow are Small Round World's own
## models (its scripts/world and scripts/home), grown to kart size, in its
## look: flat soft colours, no ink (SoftToon).

const STONE := Color(0.78, 0.74, 0.7)
const WOOD := Color(0.5, 0.34, 0.24)
const PLANK := Color(0.64, 0.47, 0.31)
const CLOTH := Color(0.96, 0.9, 0.78)
const PATCH := Color(0.86, 0.48, 0.42)
const ROPE := Color(0.82, 0.74, 0.56)
const EARTH := Color(0.5, 0.35, 0.25)
const STRAW := Color(0.93, 0.82, 0.5)
const GOLD := Color(1.0, 0.82, 0.3)
const GLOWS: Array[Color] = [Color(0.35, 1.0, 0.82), Color(0.72, 0.5, 1.0), Color(1.0, 0.62, 0.35)]
const ART := "res://tracks/pasture/art/"
const MILL_AT := Vector2(112, 173)
const MILL_SIZE := 7.0
const GRANARY_AT := Vector2(286, 47)
const GRANARY_SIZE := Vector3(6.4, 2.9, 6.4)

var track: PastureTrack
var star: Node3D
var _sails: Array = []   # [node, speed]
var _decks: Array = []   # [node, sideways direction, phase]
var _hopper: Node3D
var _ear: Node3D
var _time := 0.0
## Little fixed pieces, merged: colour -> SurfaceTool.
var _batch := {}
var _spots: Array[PackedInt32Array] = []
var _rng := RandomNumberGenerator.new()


func build(t: PastureTrack) -> void:
	track = t
	_rng.seed = 12
	_environment()
	for w in PastureTrack.WORLDS.size():
		_spots.append(track.road_spots(w))
		_planet(w)
	_burrow()
	for i in track.bridges.size():
		_bridge(track.bridges[i], i)
	_ramp()
	_windmill()
	_granary()
	_sail_gate()
	_leap_star()
	_dressing()
	_put_hopper()
	_flush()


func _process(delta: float) -> void:
	_time += delta
	for s: Array in _sails:
		(s[0] as Node3D).rotate_object_local(Vector3.BACK, float(s[1]) * delta)
	for d: Array in _decks:
		(d[0] as Node3D).position = (d[1] as Vector3) * sin(_time * 1.3 + float(d[2])) * 0.16
	star.rotate_object_local(Vector3.UP, delta * 1.2)
	# The hopper: breathing, an ear wiggle, and a double hop now and then.
	var u := fmod(_time, 4.2)
	_hopper.position.y = 1.4 * absf(sin(u / 0.36 * PI)) if u < 0.72 else 0.0
	_hopper.scale.y = 1.0 + 0.03 * sin(_time * 2.0)
	_ear.rotation.z = -0.5 + 0.12 * sin(_time * 3.0)


# --- Helpers ---------------------------------------------------------------------------

## A fixed piece, merged with everything else of its colour.
func _piece(mesh: Mesh, color: Color, xf: Transform3D) -> void:
	if not _batch.has(color):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batch[color] = st
	(_batch[color] as SurfaceTool).append_from(mesh, 0, xf)


func _flush() -> void:
	for c: Color in _batch:
		Toon.add(self, (_batch[c] as SurfaceTool).commit(), SoftToon.mat(c))
	_batch.clear()


static func _spot(p: Vector3, turn := 0.0, size := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn).scaled_local(size), p)


func _solid(shape: Shape3D, xf: Transform3D, surface := "wall") -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.transform = xf
	add_child(body)


func _solid_mesh(mesh: ArrayMesh, surface: String) -> void:
	var shape := mesh.create_trimesh_shape() as ConcavePolygonShape3D
	shape.backface_collision = true
	_solid(shape, Transform3D.IDENTITY, surface)


func _patterned(color: Color, pattern: String, size: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = load(ART + pattern + ".png")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / size
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	return m


func _ground(w: int, q: Vector2) -> Vector3:
	return Vector3(q.x, track.ground_y(w, q, _spots[w]), q.y)


## How far a spot is from the nearest bit of road (m).
func _road_gap(q: Vector2) -> float:
	var best := INF
	for p in track.points:
		best = minf(best, Vector2(p.x, p.z).distance_squared_to(q))
	return sqrt(best)


## Which way the road goes at sample i, flat.
func _way(i: int) -> Vector3:
	return Vector3.UP.cross(track.rights[i])


# --- Sky -------------------------------------------------------------------------------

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
			sm.shader = preload("res://tracks/pasture/pasture_sky.gdshader")
			sm.set_shader_parameter("panorama", load(ART + "sky.png"))
			sm.set_shader_parameter("panorama_mix", 1.0)
			env.sky.sky_material = sm
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.6, 0.64, 0.86)
			env.ambient_light_energy = 0.72
			env.fog_enabled = false
		elif n is DirectionalLight3D:
			var sun := n as DirectionalLight3D
			sun.light_energy = 0.95
			sun.light_color = Color(1.0, 0.95, 0.85)
			sun.rotation_degrees = Vector3(-52, 32, 0)
	# Far-off planets.
	for s: Array in [["planet01", Vector3(620, 130, -330), 190.0], ["planet04", Vector3(-560, 210, -420), 120.0], ["planet07", Vector3(-250, 90, 690), 230.0]]:
		var far := Sprite3D.new()
		far.texture = load(ART + str(s[0]) + ".png")
		far.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		far.shaded = false
		far.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		far.pixel_size = float(s[2]) / far.texture.get_width()
		far.modulate = Color(1, 1, 1, 0.92)
		far.position = s[1]
		add_child(far)


# --- The planets -----------------------------------------------------------------------

func _planet(w: int) -> void:
	var info: Dictionary = PastureTrack.WORLDS[w]
	var r := PastureTrack.radius(w)
	var mid := PastureTrack.middle(w)
	var waist := PastureTrack.waist(w)
	var top_rings := int(r * PI * 0.5 / 2.2)
	var sides := int(TAU * r / 2.4)
	const UNDER := 14
	var rows := top_rings + UNDER
	var spots := PackedVector3Array()
	spots.append(Vector3(mid.x, track.ground_y(w, mid, _spots[w]), mid.y))
	for k in range(1, rows):
		for s in sides:
			var a := TAU * s / sides
			var v: Vector3
			if k <= top_rings:
				var q := mid + Vector2.from_angle(a) * r * sin(PI * 0.5 * k / top_rings)
				v = Vector3(q.x, track.ground_y(w, q, _spots[w]), q.y)
			else:
				var down := PI * 0.5 * (k - top_rings) / UNDER
				var q := mid + Vector2.from_angle(a) * r * cos(down)
				v = Vector3(q.x, waist - r * 0.8 * sin(down), q.y)
			spots.append(v)
	spots.append(Vector3(mid.x, waist - r * 0.8, mid.y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in spots:
		st.add_vertex(v)
	var last := spots.size() - 1
	for s in sides:
		var s2 := (s + 1) % sides
		_tri(st, spots, w, 0, 1 + s, 1 + s2)
		_tri(st, spots, w, last, last - sides + s2, last - sides + s)
		for k in range(1, rows - 1):
			var a := 1 + (k - 1) * sides + s
			var b := 1 + (k - 1) * sides + s2
			_tri(st, spots, w, a, a + sides, b + sides)
			_tri(st, spots, w, a, b + sides, b)
	st.generate_normals()
	var mesh := st.commit()
	Toon.add(self, mesh, _patterned(info.color, info.pattern, info.size), Transform3D.IDENTITY, str(info.name))
	_solid_mesh(mesh, "offroad")


## Is a spot in or just round one of the burrow's tunnels?
func _in_tunnel(q: Vector3, top: float) -> bool:
	for m: Array in [[track.mouth_in, 1.0], [track.mouth_out, -1.0]]:
		var i := track.sample_at(m[0])
		var inward := (q - track.points[i]).dot(_way(i)) * float(m[1])
		# (Just outside, only what would stand up in the doorway.)
		if inward < -6.5 or inward < -1.2 and top < track.points[i].y + 0.1:
			continue
		for k in 12:
			var d := q - track.points[posmod(i + k * int(m[1]), track.points.size())]
			if d.length() < PastureTrack.TUNNEL_R + (3.2 if inward < 3.0 else 1.4):   # (the arch hides more)
				return true
	return false


func _tri(st: SurfaceTool, spots: PackedVector3Array, w: int, a: int, b: int, c: int) -> void:
	# (Not across the tunnels: the hill stands over them.)
	if w == PastureTrack.WARREN and minf(spots[a].y, minf(spots[b].y, spots[c].y)) < PastureTrack.BURROW_Y + 11.0:
		var q := (spots[a] + spots[b] + spots[c]) / 3.0
		if q.y > PastureTrack.BURROW_Y - 4.0 and _in_tunnel(q, maxf(spots[a].y, maxf(spots[b].y, spots[c].y))):
			return
	for k: int in [a, b, c]:
		st.add_index(k)


# --- The burrow ------------------------------------------------------------------------

## Inside the planet: a tunnel in, a round room of packed earth with glowing
## mushrooms and the hopper's nest, and a tunnel out.
func _burrow() -> void:
	var mid2 := PastureTrack.middle(PastureTrack.WARREN)
	var mid := Vector3(mid2.x, PastureTrack.BURROW_Y, mid2.y)
	const R := PastureTrack.CAVE_R
	const H := PastureTrack.CAVE_H
	const T := PastureTrack.TUNNEL_R
	var inside := _patterned(Color(0.52, 0.36, 0.27), "stones", 9.0)
	inside.cull_mode = BaseMaterial3D.CULL_DISABLED
	# The tunnels' road samples: [from, to].
	var runs: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
	for i in track.points.size():
		if track.world_of[i] != PastureTrack.WARREN:
			continue
		var d := Vector2(track.points[i].x, track.points[i].z).distance_to(mid2)
		if d > 24.0 and d < PastureTrack.MOUTH + 3.0:
			var half_way := (track.mouth_in + track.mouth_out) * 0.5
			runs[0 if i * track.length() / track.points.size() < half_way else 1].append(i)
	# The room, open where the tunnels come in.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROWS := 30
	const SIDES := 160
	var hard := SurfaceTool.new()
	hard.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cut := PackedVector4Array()
	cut.resize(32)
	var ends := PackedVector4Array()
	var outs := PackedVector4Array()
	for r in 2:
		var e := runs[r][runs[r].size() - 1 if r == 0 else 0]
		var o := _way(e) * (-1.0 if r == 0 else 1.0)
		ends.append(Vector4(track.points[e].x, track.points[e].y, track.points[e].z, 0))
		outs.append(Vector4(o.x, o.y, o.z, 0))
		for k in 16:
			var f := runs[r][roundi(k / 15.0 * (runs[r].size() - 1))]
			cut[r * 16 + k] = Vector4(track.points[f].x, track.points[f].y, track.points[f].z, T - 0.03)
	var at := func(k: int, s: int) -> Vector3:
		var a := TAU * s / SIDES
		var up := PI * 0.5 * k / ROWS
		return mid + Vector3(cos(a) * cos(up) * R, sin(up) * H - (1.0 if k == 0 else 0.0), sin(a) * cos(up) * R)
	for k in ROWS:
		for s in SIDES:
			var quad: Array[Vector3] = [at.call(k, s), at.call(k + 1, s), at.call(k + 1, s + 1), at.call(k, s + 1)]
			var c := (quad[0] + quad[1] + quad[2] + quad[3]) * 0.25
			var open := false
			var unseen := false   # (well inside a tunnel: the shader trims only the edge)
			for r in 2:
				var from := Vector3(ends[r].x, ends[r].y, ends[r].z)
				if (c - from).dot(Vector3(outs[r].x, outs[r].y, outs[r].z)) < -0.6:
					continue
				for i in runs[r]:
					open = open or c.distance_squared_to(track.points[i]) < (T + 0.5) * (T + 0.5)
					unseen = unseen or c.distance_squared_to(track.points[i]) < (T - 1.7) * (T - 1.7)
			if unseen:
				continue
			for v: Vector3 in [quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]]:
				st.add_vertex(v)
				if not open:
					hard.add_vertex(v)
	st.index()
	st.generate_normals()
	var room := st.commit()
	var earth := ShaderMaterial.new()
	earth.shader = preload("res://tracks/pasture/pasture_cave.gdshader")
	earth.set_shader_parameter("pattern", load(ART + "stones.png"))
	earth.set_shader_parameter("floor_y", mid.y)
	earth.set_shader_parameter("tunnel", cut)
	earth.set_shader_parameter("ends", ends)
	earth.set_shader_parameter("outward", outs)
	Toon.add(self, room, earth, Transform3D.IDENTITY, "Burrow")
	_solid_mesh(hard.commit(), "wall")
	# The tunnels.
	var pipe := SurfaceTool.new()
	pipe.begin(Mesh.PRIMITIVE_TRIANGLES)
	var floor_ := SurfaceTool.new()
	floor_.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ARCH := 20
	for run in runs:
		for n in run.size() - 1:
			var i := run[n]
			var j := run[n + 1]
			for s in ARCH:
				var a0 := PI * s / ARCH
				var a1 := PI * (s + 1) / ARCH
				var q: Array[Vector3] = [_arch(i, a0), _arch(i, a1), _arch(j, a1), _arch(j, a0)]
				for v: Vector3 in [q[0], q[1], q[2], q[0], q[2], q[3]]:
					pipe.add_vertex(v)
			var low := Vector3.DOWN * 0.12
			var f: Array[Vector3] = []
			for k: int in [i, j]:
				for s: float in [-1.0, 1.0]:
					f.append(track.points[k] + track.rights[k] * (T + 0.1) * s + low)
			for v: Vector3 in [f[0], f[2], f[3], f[0], f[3], f[1]]:
				floor_.add_vertex(v)
	pipe.index()
	pipe.generate_normals()
	var pipes := pipe.commit()
	Toon.add(self, pipes, inside)
	_solid_mesh(pipes, "wall")
	# The floor.
	for s in 48:
		var a := mid + Vector3.DOWN * 0.1
		var b := a + Vector3(cos(TAU * s / 48.0), 0, sin(TAU * s / 48.0)) * (R + 0.3)
		var c := a + Vector3(cos(TAU * (s + 1) / 48.0), 0, sin(TAU * (s + 1) / 48.0)) * (R + 0.3)
		for v: Vector3 in [a, b, c]:
			floor_.add_vertex(v)
	floor_.generate_normals()
	var ground := floor_.commit()
	var dirt := _patterned(Color(0.56, 0.41, 0.31), "patches", 12.0)
	dirt.cull_mode = BaseMaterial3D.CULL_DISABLED
	Toon.add(self, ground, dirt)
	_solid_mesh(ground, "offroad")
	# Dug earth round each way in, inside and out.
	_portal(track.sample_at(track.mouth_in), -1.0)
	_portal(track.sample_at(track.mouth_out), 1.0)
	_funnel(track.sample_at(track.mouth_in), -1)
	_funnel(track.sample_at(track.mouth_out), 1)
	_funnel(runs[1][0] + 1, -1, [-1.0], 1.9)   # (inside, to the way out)
	_clods(runs[0][runs[0].size() - 1], T - 0.2, 1.0)
	_clods(runs[1][0], T - 0.2, 1.0)
	# The nest, with the hopper's straw, in the middle of the room.
	var nest := mid + Vector3(1.0, 0, 13.0)
	for k in 34:
		var a := TAU * k / 34.0
		var tilt := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, _rng.randf_range(0.5, 0.95)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.7, 0.7))
		_piece(Toon.tube(0.16, 0.16, 5.2, 6), STRAW.darkened(0.07 * (k % 3)), Transform3D(tilt, nest + Vector3(cos(a) * 4.6, 1.1, sin(a) * 4.6)))
	_piece(Toon.tube(4.8, 5.4, 0.9, 24), STRAW.darkened(0.2), _spot(nest + Vector3.UP * 0.35))
	var hump := CylinderShape3D.new()
	hump.radius = 5.6
	hump.height = 4.0
	_solid(hump, _spot(nest + Vector3.UP * 1.5))
	# Mushrooms that glow, round the walls, and a few hanging roots.
	var n := 0
	for k in 70:
		var q := mid2 + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(4.0, 30.0)
		if _road_gap(q) < 11.0 or q.distance_to(Vector2(nest.x, nest.z)) < 9.0:
			continue
		_mushroom(Vector3(q.x, mid.y - 0.1, q.y), _rng.randf_range(1.6, 5.0), n)
		n += 1
	# Little ones along the road's edges, and shelves of them up the walls.
	var first := track.sample_at(track.mouth_in) + 4
	for i in range(first, track.sample_at(track.mouth_out) - 3, 2):
		var side := 1.0 if n % 2 == 0 else -1.0
		_mushroom(track.points[i] + track.rights[i] * side * _rng.randf_range(8.7, 9.0) + Vector3.DOWN * 0.1, _rng.randf_range(0.7, 1.15), n)
		n += 1
	for k in 46:
		var a := _rng.randf() * TAU
		var up := _rng.randf_range(0.16, 0.8)
		var p := mid + Vector3(cos(a) * cos(up) * R, sin(up) * H, sin(a) * cos(up) * R) * 0.985
		var clear := true
		for run in runs:
			for i in run:
				clear = clear and p.distance_to(track.points[i]) > T + 2.5
		if clear:
			var s := _rng.randf_range(0.9, 2.4)
			Toon.add(self, Toon.ball(s, 7, 14), SoftToon.glow(GLOWS[k % 3], 1.0), _spot(p, 0.0, Vector3(1, 0.34, 1)))
	for k in 18:
		var a := _rng.randf() * TAU
		var f := _rng.randf_range(0.1, 0.72)
		var root := mid + Vector3(cos(a) * f * R, H * sqrt(1.0 - f * f) + 0.5, sin(a) * f * R)
		var long := _rng.randf_range(2.0, 4.2)
		_piece(Toon.tube(0.34, 0.05, long, 7), EARTH.darkened(0.25), Transform3D(Basis(Vector3(cos(a), 0, 0.3).normalized(), _rng.randf_range(-0.3, 0.3)), root + Vector3.DOWN * long * 0.4))
	for l: Array in [[Vector3(0, 8, -4), Color(1.0, 0.76, 0.46), 2.2, 34.0], [Vector3(20, 4, 4), Color(0.35, 1.0, 0.82), 2.4, 24.0], [Vector3(-20, 4, 4), Color(0.7, 0.45, 1.0), 2.8, 24.0]]:
		var lamp := OmniLight3D.new()
		lamp.position = mid + (l[0] as Vector3)
		lamp.light_color = l[1]
		lamp.light_energy = l[2]
		lamp.omni_range = l[3]
		lamp.shadow_enabled = false
		add_child(lamp)


func _arch(i: int, a: float) -> Vector3:
	var up := sin(a) * PastureTrack.TUNNEL_R - (0.6 if a < 0.01 or a > PI - 0.01 else 0.0)
	return track.points[i] + track.rights[i] * cos(a) * PastureTrack.TUNNEL_R + Vector3.UP * up


## A thick arch of dug earth round a way in (`out` +1: outside is on ahead).
func _portal(i: int, out: float) -> void:
	const T := PastureTrack.TUNNEL_R
	var p := track.points[i]
	var right := track.rights[i]
	var ahead := _way(i)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 20
	for s in N:
		var pts: Array = []
		for k: int in [s, s + 1]:
			var a := lerpf(-0.12, PI + 0.12, float(k) / N)
			var d := right * cos(a) + Vector3.UP * sin(a)
			for e: Array in [[T - 0.45, -3.2], [T - 0.45, 3.2], [T + 6.2, 2.4], [T + 6.2, -2.4]]:
				pts.append(p + d * float(e[0]) + ahead * float(e[1]))
		for e in 4:
			var e2 := (e + 1) % 4
			for v: int in [e, e2, 4 + e2, e, 4 + e2, 4 + e]:
				st.add_vertex(pts[v])
	st.generate_normals()
	var mesh := st.commit()
	var m := SoftToon.mat(EARTH.lightened(0.06)).duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	Toon.add(self, mesh, m, Transform3D.IDENTITY, "Portal")
	_solid_mesh(mesh, "wall")
	_clods(i, T + 1.2, 1.5, ahead * out * 3.0)


## Log rails either side of a way in, narrowing to it: nobody catches a wheel
## on the arch. (`out`: which way along the road is outside.)
func _funnel(i: int, out: int, sides := [-1.0, 1.0], widen := 0.75) -> void:
	for side: float in sides:
		var last := Vector3.INF
		for k in 5:
			var j := posmod(i + out * (2 + k * 2), track.points.size())
			var p := track.points[j] + track.rights[j] * side * (8.75 + widen * k)
			_piece(Toon.box(Vector3(0.5, 3.0, 0.5)), WOOD, _spot(p + Vector3.UP * 0.6))
			if last != Vector3.INF:
				for h: float in [0.7, 1.5]:
					_beam(last + Vector3.UP * h, p + Vector3.UP * h, 0.42, PLANK)
				var box := BoxShape3D.new()
				box.size = Vector3(0.5, 3.4, last.distance_to(p) + 0.3)
				_solid(box, Transform3D(Basis.looking_at(p - last), (p + last) * 0.5 + Vector3.UP * 0.9))
			last = p


func _clods(i: int, r: float, size: float, shift := Vector3.ZERO) -> void:
	for k in 19:
		var a := PI * k / 18.0
		var s := size * _rng.randf_range(0.75, 1.15)
		_piece(Toon.ball(s, 6, 10), EARTH.darkened(0.08 * (k % 3)), _spot(track.points[i] + shift + track.rights[i] * cos(a) * r + Vector3.UP * sin(a) * r, 0.0, Vector3(1, 0.85, 1)))


func _mushroom(p: Vector3, size: float, n: int) -> void:
	var tint := GLOWS[n % 3]
	_piece(Toon.tube(0.13 * size, 0.2 * size, size, 10), Color(0.95, 0.9, 0.82), _spot(p + Vector3.UP * size * 0.5))
	var cap := Toon.ball(0.62 * size, 8, 16)
	Toon.add(self, cap, SoftToon.glow(tint, 1.1), _spot(p + Vector3.UP * size, 0.0, Vector3(1, 0.62, 1)))


# --- Bridges and the ramp --------------------------------------------------------------

## A plank deck along samples `a`..`b`, as one swaying piece. Missing planks
## where the track says so.
func _deck(a: int, b: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var step := track.length() / track.points.size()
	var spots: Array[Transform3D] = []
	var tones := PackedFloat32Array()
	var off := (a - 1) * step
	var half := track.road_width * 0.5
	while off < (b + 1) * step:
		var i := track.sample_at(off)
		var p := track.curve.sample_baked(fposmod(off, track.length()))
		var q := track.curve.sample_baked(fposmod(off + 0.6, track.length()))
		var z := (p - q).normalized()
		var x := track.rights[i]
		var up := z.cross(x).normalized()
		x = up.cross(z).normalized()
		var from := -half - 0.25
		var to := half + 0.25
		if track.holes.has(i):
			if float(track.holes[i]) < 0.0:
				from = 0.1
			else:
				to = -0.1
		var wide := to - from
		var turn := Basis(up, _rng.randf_range(-0.012, 0.012))
		spots.append(Transform3D(turn * Basis(x, up, z) * Basis.from_scale(Vector3(wide * _rng.randf_range(0.985, 1.02), 1, 1)), p + x * (from + to) * 0.5 + up * -0.12))
		tones.append(_rng.randf_range(0.0, 0.2))
		off += 1.06
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Toon.box(Vector3(1, 0.2, 0.94))
	mm.instance_count = spots.size()
	for k in spots.size():
		mm.set_instance_transform(k, spots[k])
		mm.set_instance_color(k, PLANK.lightened(0.12).darkened(tones[k]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mmi.material_override = m
	root.add_child(mmi)
	return root


func _bridge(span: Vector2i, n: int) -> void:
	var root := _deck(span.x - 1, span.y + 1)
	_decks.append([root, track.rights[(span.x + span.y) / 2 % track.points.size()], n * 1.7])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ropes := SurfaceTool.new()
	ropes.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := track.road_width * 0.5 + 0.55
	for side: float in [-1.0, 1.0]:
		var last := Vector3.INF
		var i := span.x - 1
		while i <= span.y + 1:
			var p := track.edge(i % track.points.size(), side, half)
			var end := i == span.x - 1 or i + 4 > span.y + 1
			var tall := 2.6 if end else 1.5
			st.append_from(Toon.tube(0.16, 0.2, tall + 0.8, 8), 0, _spot(p + Vector3.UP * (tall * 0.5 - 0.4)))
			var top := p + Vector3.UP * (tall - 0.15)
			if last != Vector3.INF:
				for low: float in [0.0, 0.7]:
					_rope(ropes, last + Vector3.DOWN * low, top + Vector3.DOWN * low)
			last = top
			i += 4
	Toon.add(root, st.commit(), SoftToon.mat(PLANK.darkened(0.25)))
	Toon.add(root, ropes.commit(), SoftToon.mat(ROPE))


## A rope between two points, hanging a little.
static func _rope(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	const N := 4
	for k in N:
		var f0 := float(k) / N
		var f1 := float(k + 1) / N
		var p := a.lerp(b, f0) + Vector3.DOWN * 0.35 * 4.0 * f0 * (1.0 - f0)
		var q := a.lerp(b, f1) + Vector3.DOWN * 0.35 * 4.0 * f1 * (1.0 - f1)
		st.append_from(Toon.box(Vector3(0.11, 0.11, p.distance_to(q) + 0.04)), 0, Transform3D(Basis.looking_at(q - p), (p + q) * 0.5))


## The wooden ramp winding up round the granary: boards on trestles, with a
## solid rail each side.
func _ramp() -> void:
	var a := track.sample_at(track.off_near(PastureTrack.RAMP_AT))
	var b := track.sample_at(track.lip_off)
	_deck(a, b - 1)
	_funnel(a + 3, -1, [-1.0], 1.9)
	var half := track.road_width * 0.5 + 0.3
	for side: float in [-1.0, 1.0]:
		var rail := SurfaceTool.new()
		rail.begin(Mesh.PRIMITIVE_TRIANGLES)
		var wall := SurfaceTool.new()
		wall.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(a + 2, b):
			var p := track.edge(i, side, half)
			var q := track.edge(i + 1, side, half)
			for h: Array in [[0.55, 0.28], [1.15, 0.34]]:
				rail.append_from(Toon.box(Vector3(0.2, h[1], p.distance_to(q) + 0.12)), 0, Transform3D(Basis.looking_at(q - p), (p + q) * 0.5 + Vector3.UP * float(h[0])))
			for v: Vector3 in [p + Vector3.DOWN, q + Vector3.DOWN, q + Vector3.UP * 1.4, p + Vector3.DOWN, q + Vector3.UP * 1.4, p + Vector3.UP * 1.4]:
				wall.add_vertex(v)
			if (i - a) % 3 == 2:
				_piece(Toon.box(Vector3(0.36, 1.9, 0.36)), WOOD, _spot(p + Vector3.UP * 0.45))
		Toon.add(self, rail.commit(), SoftToon.mat(WOOD.lightened(0.08)))
		_solid_mesh(wall.commit(), "wall")
	# Trestles down to the ground (or, past the planet's edge, a brace back to it).
	var w := 3
	for i in range(a + 4, b + 1, 7):
		var p := track.points[i]
		_piece(Toon.box(Vector3(17.0, 0.5, 0.6)), WOOD, Transform3D(Basis(track.rights[i], Vector3.UP, -_way(i)), p + Vector3.DOWN * 0.5))
		for side: float in [-1.0, 1.0]:
			var top := p + track.rights[i] * side * 7.2 + Vector3.DOWN * 0.4
			var foot := p + track.rights[i] * side * 8.6
			var q := Vector2(foot.x, foot.z)
			var out := q - PastureTrack.middle(w)
			if out.length() > PastureTrack.radius(w) * 0.93:
				q = PastureTrack.middle(w) + out.normalized() * PastureTrack.radius(w) * 0.9
			foot = _ground(w, q) + Vector3.DOWN * 0.8
			if top.y - foot.y < 1.0:
				continue
			_beam(top, foot, 0.5, WOOD)
		if i + 7 <= b:
			var c := track.points[i + 7]
			for side: float in [-1.0, 1.0]:
				_beam(p + track.rights[i] * side * 7.3 + Vector3.DOWN * 0.7, c + track.rights[i + 7] * side * 7.3 + Vector3.DOWN * 0.7, 0.35, WOOD.darkened(0.1))


func _beam(a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	var up := Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT
	_piece(Toon.box(Vector3(thick, thick, a.distance_to(b))), color, Transform3D(Basis.looking_at(b - a, up), (a + b) * 0.5))


# --- The landmarks ---------------------------------------------------------------------

func _windmill() -> void:
	var q := PastureTrack.at(MILL_AT)
	var root := Node3D.new()
	root.position = _ground(0, q) + Vector3.DOWN * 2.0
	# Its sails toward the starting grid.
	var start := track.point_at(-25.0)
	root.rotation.y = atan2(-(start.x - q.x), -(start.z - q.y))
	root.scale = Vector3.ONE * MILL_SIZE
	add_child(root)
	Toon.add(root, Toon.tube(1.15, 1.8, 5.6, 32), _patterned(STONE, "stones", 9.0), Transform3D(Basis(), Vector3(0, 2.6, 0)))
	SoftToon.part(root, Toon.tube(0.1, 1.5, 1.5, 32), PATCH, Vector3(0, 6.1, 0))
	SoftToon.part(root, Toon.ball(0.16), WOOD, Vector3(0, 6.9, 0))
	SoftToon.part(root, Toon.box(Vector3(0.9, 1.5, 0.3)), WOOD, Vector3(0, 0.95, -1.62))
	SoftToon.part(root, Toon.ball(0.06), Color(0.95, 0.8, 0.4), Vector3(0.28, 0.95, -1.8))
	for y: float in [2.6, 4.2]:
		Toon.add(root, Toon.box(Vector3(0.45, 0.6, 0.2)), SoftToon.glow(Color(1.0, 0.8, 0.45), 0.8), Transform3D(Basis(), Vector3(0, y, -1.72 + 0.115 * y)))
	var sails := _sail_cross()
	sails.position = Vector3(0, 5.2, -1.6)
	root.add_child(sails)
	_sails.append([sails, -0.5])
	var shape := CylinderShape3D.new()
	shape.radius = 1.75 * MILL_SIZE
	shape.height = 6.0 * MILL_SIZE
	_solid(shape, _spot(root.position + Vector3.UP * 3.0 * MILL_SIZE))


## Four patched sails, turning in the xy plane; about 3.4 long.
func _sail_cross() -> Node3D:
	var sails := Node3D.new()
	SoftToon.part(sails, Toon.ball(0.25), WOOD, Vector3.ZERO)
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = TAU * i / 4.0
		sails.add_child(arm)
		SoftToon.part(arm, Toon.box(Vector3(0.12, 3.4, 0.1)), WOOD, Vector3(0, 1.7, 0))
		SoftToon.part(arm, Toon.box(Vector3(0.85, 2.5, 0.05)), CLOTH, Vector3(0.45, 2.0, 0))
		for y: float in [0.9, 1.75, 2.6]:
			SoftToon.part(arm, Toon.box(Vector3(0.9, 0.06, 0.08)), WOOD, Vector3(0.43, y, 0))
		if i % 2 == 0:
			SoftToon.part(arm, Toon.box(Vector3(0.4, 0.4, 0.07)), PATCH, Vector3(0.5, 2.15, 0)).rotation.z = 0.2
	return sails


func _granary() -> void:
	var q := PastureTrack.at(GRANARY_AT)
	var p := _ground(3, q) + Vector3.DOWN * 2.0
	var s := GRANARY_SIZE
	var xf := func(y: float) -> Transform3D:
		return Transform3D(Basis.from_scale(s), p + Vector3.UP * y * s.y)
	Toon.add(self, Toon.tube(1.9, 2.15, 17.0, 36), _patterned(STONE, "stones", 9.0), xf.call(7.5))
	for y: float in [3.4, 7.8, 12.0]:
		_piece(Toon.tube(2.06, 2.08, 0.5, 36), WOOD, xf.call(y))
	# A thatched hat with a wide brim, so it reads as a granary from far off.
	_piece(Toon.tube(0.12, 2.5, 4.4, 36), STRAW.darkened(0.06), xf.call(18.0))
	_piece(Toon.tube(2.5, 2.62, 0.35, 36), STRAW.darkened(0.2), xf.call(15.7))
	_piece(Toon.ball(0.2), WOOD, Transform3D(Basis.from_scale(Vector3.ONE * 5.0), p + Vector3.UP * 20.3 * s.y))
	for k in 6:
		var a := TAU * k / 6.0
		_piece(Toon.box(Vector3(2.4, 3.2, 0.8)), Color(1.0, 0.82, 0.5), Transform3D(Basis(Vector3.UP, PI * 0.5 - a), p + Vector3(cos(a) * 13.0, 10.5 * s.y, sin(a) * 13.0)))
	var shape := CylinderShape3D.new()
	shape.radius = 13.8
	shape.height = 50.0
	_solid(shape, _spot(p + Vector3.UP * 25.0))
	# Sacks of grain at its foot.
	for k in 14:
		var a := TAU * k / 14.0 + 0.2
		var at := q + Vector2.from_angle(a) * _rng.randf_range(15.2, 17.5)
		if _road_gap(at) < 11.0:
			continue
		_piece(Toon.ball(1.5, 8, 14), Color(0.86, 0.74, 0.52).darkened(0.06 * (k % 3)), _spot(_ground(3, at) + Vector3.UP * 0.8, a, Vector3(1, 0.85, 1)))


## The two big sails either side of the leap off the granary's ramp.
func _sail_gate() -> void:
	var a := track.sample_at(track.lip_off)
	var lip := track.points[a]
	var land := track.points[track.sample_at(track.lip_land)]
	var way := Vector3(land.x - lip.x, 0, land.z - lip.z).normalized()
	var right := way.cross(Vector3.UP)
	for side: float in [-1.0, 1.0]:
		var mid := lip.lerp(land, 0.42) + right * side * 28.0 + Vector3.UP * 1.0
		var wheel := _sail_cross()
		wheel.transform = Transform3D(Basis.looking_at(way.rotated(Vector3.UP, side * 0.35)).scaled(Vector3.ONE * 5.4), mid)
		add_child(wheel)
		wheel.rotate_object_local(Vector3.BACK, 0.4 * side)
		_sails.append([wheel, 0.8 * side])


## The Leap Star, hanging over the end of the sandy world, and the trail of
## lights it flings you along.
func _leap_star() -> void:
	var i := track.sample_at(track.star_off)
	star = Node3D.new()
	star.position = track.points[i] + _way(i) * 1.5 + Vector3.UP * 7.4
	add_child(star)
	var gold := SoftToon.glow(GOLD, 1.5)
	for turn: float in [0.0, PI * 0.5]:
		Toon.add(star, SoftToon.star(4.3, 2.05, 1.5), gold, Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)).set_meta("fly_through", true)
	# Its glowing ring on the ground: drive through it.
	var ring := TorusMesh.new()
	ring.inner_radius = 6.6
	ring.outer_radius = 7.5
	ring.rings = 40
	Toon.add(self, ring, gold, Transform3D(Basis.from_scale(Vector3(1, 0.12, 1)), track.points[i - 4] + Vector3.UP * 0.05))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Toon.ball(0.34, 6, 10)
	var dots: Array[Vector3] = []
	for hop: Array in [[track.star_off, track.star_land], [track.lip_off, track.lip_land]]:
		var a := track.points[track.sample_at(hop[0])]
		var b := track.points[track.sample_at(hop[1])]
		var t := Vector2(b.x - a.x, b.z - a.z).length() / 31.0
		var up := (b.y - a.y) / t + 0.5 * PastureTrack.FLOAT_G * t
		for k in range(1, 20):
			var f := k / 20.0 * t
			var p := a.lerp(b, k / 20.0)
			p.y = a.y + up * f - 0.5 * PastureTrack.FLOAT_G * f * f + 1.0
			dots.append(p)
	mm.instance_count = dots.size()
	for k in dots.size():
		mm.set_instance_transform(k, Transform3D(Basis(), dots[k]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = SoftToon.glow(GOLD, 1.0)
	mmi.set_meta("fly_through", true)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## The hopper: a stubby moon-rabbit with one floppy ear, sitting by its burrow.
func _put_hopper() -> void:
	const FUR := Color(0.78, 0.76, 0.9)
	var i := track.sample_at(track.mouth_in)
	var at := track.points[i] + track.rights[i] * -17.0 - _way(i) * 4.5
	var root := Node3D.new()
	root.position = _ground(5, Vector2(at.x, at.z)) + Vector3.UP * 0.1
	# Watching the karts come over the bridge.
	var look := track.points[(i - 26) % track.points.size()] - root.position
	root.rotation.y = atan2(-look.x, -look.z)
	root.scale = Vector3.ONE * 5.0
	add_child(root)
	var h := Node3D.new()
	root.add_child(h)
	_hopper = h
	SoftToon.part(h, Toon.ball(0.27), FUR, Vector3(0, 0.3, 0.05)).scale = Vector3(1.0, 0.95, 1.15)
	SoftToon.part(h, Toon.ball(0.2), FUR, Vector3(0, 0.55, -0.2))
	SoftToon.part(h, Toon.ball(0.06), Color(1.0, 0.7, 0.8), Vector3(0, 0.52, -0.39))
	for s: float in [-1.0, 1.0]:
		SoftToon.part(h, Toon.ball(0.04), Color(0.08, 0.06, 0.1), Vector3(s * 0.09, 0.6, -0.36))
		SoftToon.part(h, Toon.ball(0.014), Color.WHITE, Vector3(s * 0.09 + 0.015, 0.616, -0.388))
		SoftToon.part(h, Toon.ball(0.08), FUR.darkened(0.1), Vector3(s * 0.13, 0.05, 0.05)).scale = Vector3(0.8, 0.5, 1.6)
	SoftToon.part(h, Toon.ball(0.09), Color.WHITE, Vector3(0, 0.36, 0.33))
	SoftToon.part(h, Toon.ball(0.07), FUR.lightened(0.1), Vector3(-0.08, 0.86, -0.16)).scale = Vector3(0.7, 3.0, 0.5)
	_ear = Node3D.new()
	_ear.position = Vector3(0.09, 0.72, -0.16)
	h.add_child(_ear)
	SoftToon.part(_ear, Toon.ball(0.07), FUR.lightened(0.1), Vector3(0.14, 0.05, 0)).scale = Vector3(3.0, 0.7, 0.5)


# --- Trees, grass, fences, lanterns, signs -----------------------------------------------

func _dressing() -> void:
	for b in track.bridges:
		for i: int in [b.x - 2, b.y + 2]:
			for side: float in [-1.0, 1.0]:
				_lantern(i, side)
	for m: float in [track.star_land + 3.0, track.lip_land + 3.0]:
		for side: float in [-1.0, 1.0]:
			_lantern(track.sample_at(m), side)
	# Fences round the outside of the long bends.
	_fence(Vector2(52, 146), Vector2(62, 198), -1.0 if _turns_right(Vector2(40, 172)) else 1.0)
	_fence(Vector2(322, 174), Vector2(352, 128), -1.0 if _turns_right(Vector2(346, 162)) else 1.0)
	for s: Vector2 in [Vector2(58, 196.6), Vector2(336, 170), Vector2(353, 128), Vector2(244, 192), Vector2(60, 106)]:
		_sign(s)
	# Trees and long grass, off the road.
	var tufts: Array[Transform3D] = []
	for w: int in [0, 1, 2, 3, 4, 5]:
		var r := PastureTrack.radius(w)
		var mid := PastureTrack.middle(w)
		var green: Color = (PastureTrack.WORLDS[w].color as Color)
		for k in int(r * 0.45):
			var q := mid + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * r * 0.9
			if _road_gap(q) < 15.0 or q.distance_to(PastureTrack.at(MILL_AT)) < 17.0 or q.distance_to(PastureTrack.at(GRANARY_AT)) < 20.0:
				continue
			var p := _ground(w, q)
			if w == 2 or w == 4:
				if k % 2 == 0:
					_thistle(p, _rng.randf_range(3.0, 4.6)) if w == 2 else _boulder(p, _rng.randf_range(1.5, 3.4))
				continue
			_tree(p, _rng.randf_range(3.4, 5.6), green.darkened(0.25))
		if w == 2 or w == 4:
			continue
		for k in int(r * 5.0):
			var q := mid + Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * r * 0.95
			if _road_gap(q) < 9.6 or q.distance_to(PastureTrack.at(MILL_AT)) < 13.0:
				continue
			tufts.append(_spot(_ground(w, q) + Vector3.DOWN * 0.1, _rng.randf() * TAU, Vector3.ONE * _rng.randf_range(1.2, 2.1)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = grass_tuft()
	mm.instance_count = tufts.size()
	for k in tufts.size():
		mm.set_instance_transform(k, tufts[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = SoftToon.mat(Color(0.42, 0.7, 0.36))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## A tuft of long grass, about 1 m tall.
static func grass_tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 6:
		var h := 0.8 + 0.07 * ((b * 3) % 6)
		var lean := Basis(Vector3.UP, b * 2.4) * Basis(Vector3.RIGHT, 0.12 + 0.06 * (b % 4))
		st.append_from(Toon.tube(0.0, 0.09, h, 5), 0, Transform3D(lean, lean * Vector3(0, h * 0.5, 0)))
	return st.commit()


func _turns_right(p: Vector2) -> bool:
	var i := track.sample_at(track.off_near(p))
	var n := track.points.size()
	return _way(posmod(i - 8, n)).cross(_way((i + 8) % n)).y < 0.0


func _tree(p: Vector3, s: float, green: Color) -> void:
	_piece(Toon.tube(0.12 * s, 0.18 * s, 1.2 * s, 10), Color(0.45, 0.3, 0.2), _spot(p + Vector3.UP * 0.55 * s))
	_piece(Toon.ball(0.6 * s, 10, 18), green, _spot(p + Vector3.UP * 1.45 * s))
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.25 * s
	trunk.height = 2.0 * s
	_solid(trunk, _spot(p + Vector3.UP * s))


func _boulder(p: Vector3, s: float) -> void:
	_piece(Toon.ball(s, 7, 11), Color(0.55, 0.53, 0.68).darkened(_rng.randf_range(0.0, 0.15)), _spot(p, _rng.randf() * TAU, Vector3(1.2, 0.75, 1)))
	var b := SphereShape3D.new()
	b.radius = s * 0.8
	_solid(b, _spot(p))


func _thistle(p: Vector3, s: float) -> void:
	_piece(Toon.tube(0.05 * s, 0.07 * s, 0.6 * s, 8), Color(0.35, 0.55, 0.3), _spot(p + Vector3.UP * 0.2 * s))
	_piece(Toon.ball(0.32 * s, 8, 14), Color(0.62, 0.35, 0.75), _spot(p + Vector3.UP * 0.6 * s))
	for i in 14:
		var y := 1.0 - 2.0 * (i + 0.5) / 14.0
		var ring := sqrt(1.0 - y * y)
		var out := Vector3(cos(i * 2.39996) * ring, y, sin(i * 2.39996) * ring)
		_piece(Toon.tube(0.0, 0.07 * s, 0.3 * s, 6), Color(0.8, 0.55, 0.9), Transform3D(Basis(Quaternion(Vector3.UP, out)), p + Vector3.UP * 0.6 * s + out * 0.4 * s))


## Kip's checkpoint lantern, lit, at the road's edge.
func _lantern(i: int, side: float) -> void:
	i = posmod(i, track.points.size())
	const S := 3.4
	var p := track.points[i] + track.rights[i] * side * (track.road_width * 0.5 + 1.5) + Vector3.DOWN * 0.2
	var xf := Transform3D(Basis(-track.rights[i] * side, Vector3.UP, _way(i) * side).orthonormalized().scaled(Vector3.ONE * S), p)
	_piece(Toon.tube(0.06, 0.08, 1.7, 8), WOOD, xf.translated_local(Vector3(0, 0.85, 0)))
	_piece(Toon.box(Vector3(0.55, 0.08, 0.08)), WOOD, xf.translated_local(Vector3(0.22, 1.66, 0)))
	_piece(Toon.ball(0.07, 6, 10), WOOD.darkened(0.2), xf.translated_local(Vector3(0, 1.72, 0)))
	var hang := xf.translated_local(Vector3(0.45, 1.58, 0))
	var iron := Color(0.22, 0.2, 0.28)
	_piece(Toon.tube(0.03, 0.16, 0.12, 10), iron, hang.translated_local(Vector3(0, -0.12, 0)))
	_piece(Toon.tube(0.12, 0.08, 0.06, 10), iron, hang.translated_local(Vector3(0, -0.46, 0)))
	Toon.add(self, Toon.tube(0.13, 0.11, 0.26, 12), SoftToon.glow(Color(1.0, 0.7, 0.34), 1.8), hang.translated_local(Vector3(0, -0.3, 0)))


## A wooden fence along the road's edge between two map points on it.
func _fence(from: Vector2, to: Vector2, side: float) -> void:
	const H := 2.0
	var a := track.sample_at(track.off_near(from))
	var b := track.sample_at(track.off_near(to))
	var last := Vector3.INF
	for i in range(a, b + 1, 3):
		var flat := track.edge(i, side, track.road_width * 0.5 + 4.0)
		var w := track.world_of[i]
		var p := _ground(w, Vector2(flat.x, flat.z))
		_piece(Toon.box(Vector3(0.34, H + 0.9, 0.34)), PLANK.darkened(0.12), _spot(p + Vector3.UP * (H * 0.5 - 0.2)))
		if last != Vector3.INF:
			for h: float in [0.75, 1.65]:
				_beam(last + Vector3.UP * h, p + Vector3.UP * h, 0.24, PLANK)
			var box := BoxShape3D.new()
			box.size = Vector3(0.4, H + 1.6, last.distance_to(p) + 0.1)
			_solid(box, Transform3D(Basis.looking_at(p - last), (p + last) * 0.5 + Vector3.UP * H * 0.5))
		last = p


## A wooden board with arrows, on the outside of a bend, facing who's coming.
func _sign(p: Vector2) -> void:
	var i := track.sample_at(track.off_near(p))
	var n := track.points.size()
	var right := _turns_right(p)
	var side := -1.0 if right else 1.0
	var at := track.points[i] + track.rights[i] * side * (track.road_width * 0.5 + 2.6)
	var w := track.world_of[i]
	if w >= 0 and track.zones[i] == "ground":
		at.y = _ground(w, Vector2(at.x, at.z)).y
	var back := _way(posmod(i - 10, n))
	var xf := Transform3D(Basis.looking_at(back), at)
	for s: float in [-2.2, 2.2]:
		_piece(Toon.box(Vector3(0.4, 4.6, 0.4)), WOOD, xf.translated_local(Vector3(s, 1.9, -0.2)))
	_piece(Toon.box(Vector3(6.6, 2.3, 0.3)), PLANK.lightened(0.2), xf.translated_local(Vector3(0, 3.1, 0.1)))
	var d := 1.0 if right else -1.0
	for k: float in [-2.0, 0.0, 2.0]:
		for s: float in [-1.0, 1.0]:
			_piece(Toon.box(Vector3(1.25, 0.36, 0.12)), PATCH, xf.translated_local(Vector3(k, 3.1 + s * 0.38, 0.3)) * Transform3D(Basis(Vector3.BACK, -s * d * 0.72), Vector3.ZERO))
