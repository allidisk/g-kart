class_name DungeonScenery
extends Node3D
## Bingit Quest's look: every room a little rink (ice, markings, white boards
## with a yellow kick plate) inside dark stone; stone halls between them,
## square-cornered; torches on the walls; the floors stacked, each floor's
## slab the ceiling of the one below, with round shafts under the trapdoors.
## Also says where kart can go (open_at), for the CPUs' road measurements.

const FLOOR := preload("res://tracks/dungeon/dungeon_floor.gdshader")
const ART := "res://tracks/dungeon/art/"
const BOARD_H := 1.3
const BOARD_T := 0.5
const STONE := Color("3f384c")
const STONE_DARK := Color("2a2533")
const BOARD := Color("f4f2ec")
const KICK := Color("f2c94c")
const PURPLE := Color("a64ae0")

var track: DungeonTrack
## Per floor: [[Rect2, kind]] rooms, [Rect2] halls, [Rect2] purple halls.
var rooms: Array = [[], [], []]
var halls: Array = [[], [], []]
## Things in the way (per floor): [[centre, radius]] and [Rect2].
var solid_circles: Array = [[], [], []]
var solid_rects: Array = [[], [], []]
var _mats := {}
var _rng := RandomNumberGenerator.new()


func build(t: DungeonTrack) -> void:
	track = t
	_rng.seed = 4242
	_layout()
	_environment()
	for f in 3:
		var y := DungeonTrack.floor_y(f)
		for r: Array in rooms[f]:
			_room(f, r[0], str(r[1]), y)
		for h: Rect2 in halls[f]:
			_hall(f, h, y)
		_ceiling(f, y + DungeonTrack.WALL_H)
	_entry_gate()
	for f in 2:
		_trapdoor(f)
		_landing(f + 1)
	_floor_signs()


# --- Layout -------------------------------------------------------------------------------

func cell(c: int, r: int) -> Rect2:
	var cx: float = DungeonTrack.CELL_X[c]
	var cz: float = DungeonTrack.CELL_Z[r]
	return Rect2(cx - DungeonTrack.ROOM_HALF.x, cz - DungeonTrack.ROOM_HALF.y, DungeonTrack.ROOM_HALF.x * 2.0, DungeonTrack.ROOM_HALF.y * 2.0)


## The hall east of cell (c, r).
func hall_e(c: int, r: int) -> Rect2:
	var cx: float = DungeonTrack.CELL_X[c]
	var cz: float = DungeonTrack.CELL_Z[r]
	return Rect2(cx + DungeonTrack.ROOM_HALF.x, cz - DungeonTrack.HALL_HALF, 88.0 - DungeonTrack.ROOM_HALF.x * 2.0, DungeonTrack.HALL_HALF * 2.0)


## The hall south of cell (c, r).
func hall_s(c: int, r: int) -> Rect2:
	var cx: float = DungeonTrack.CELL_X[c]
	var cz: float = DungeonTrack.CELL_Z[r]
	return Rect2(cx - DungeonTrack.HALL_HALF, cz + DungeonTrack.ROOM_HALF.y, DungeonTrack.HALL_HALF * 2.0, 80.0 - DungeonTrack.ROOM_HALF.y * 2.0)


func _layout() -> void:
	# Floor 1.
	for c: Array in [[0, 0, "start"], [1, 0, "hunters"], [2, 0, "turrets"], [3, 0, "shop"], [3, 1, "pinball"],
			[2, 1, "builder"], [1, 1, "treasure"], [1, 2, "goalies"], [0, 2, "trapdoor"]]:
		rooms[0].append([cell(c[0], c[1]), c[2]])
	halls[0] = [hall_e(0, 0), hall_e(1, 0), hall_e(2, 0), hall_s(3, 0), hall_e(2, 1), hall_e(1, 1), hall_s(1, 1), hall_e(0, 2),
		Rect2(-200, -80 - DungeonTrack.HALL_HALF, 34, DungeonTrack.HALL_HALF * 2.0)]   # (the gate hall)
	# Floor 2.
	for c: Array in [[0, 2, "landing"], [0, 1, "incinerator"], [0, 0, "hunters"], [3, 1, "spring"], [3, 2, "vault"],
			[2, 2, "goalies"], [1, 2, "trapdoor"]]:
		rooms[1].append([cell(c[0], c[1]), c[2]])
	rooms[1].append([Rect2(-78, -110, 156, 140), "maze"])
	halls[1] = [hall_s(0, 1), hall_s(0, 0), hall_e(0, 0), Rect2(78, -DungeonTrack.HALL_HALF, 20, DungeonTrack.HALL_HALF * 2.0), hall_s(3, 1), hall_e(2, 2), hall_e(1, 2)]
	# Floor 3.
	for c: Array in [[1, 2, "landing"], [2, 2, "turrets"], [3, 2, "pinball"], [3, 1, "builder"], [3, 0, "treasure"],
			[2, 0, "shop"], [1, 0, "goalies"], [1, 1, "spring"]]:
		rooms[2].append([cell(c[0], c[1]), c[2]])
	rooms[2].append([Rect2(-166, -110, 68, 140), "secret"])
	halls[2] = [hall_e(1, 2), hall_e(2, 2), hall_s(3, 1), hall_s(3, 0), hall_e(2, 0), hall_e(1, 0), hall_s(1, 0), hall_e(0, 1)]


## Can a kart be at track-local (x, z) on floor f? (Inside a room or hall,
## clear of the boards and of anything solid.)
func open_at(f: int, p: Vector2) -> bool:
	var inside := false
	for r: Array in rooms[f]:
		if (r[0] as Rect2).grow(-BOARD_T - 0.3).has_point(p):
			inside = true
			break
	if not inside:
		for h: Rect2 in halls[f]:
			# (Run on into the rooms at each end, so the doorway has no seam.)
			var long_x := _runs_x(h)
			var inner := h.grow_individual(2.0, -0.4, 2.0, -0.4) if long_x else h.grow_individual(-0.4, 2.0, -0.4, 2.0)
			if inner.has_point(p):
				inside = true
				break
	if not inside:
		return false
	for c: Array in solid_circles[f]:
		if p.distance_to(c[0]) < float(c[1]) + 0.6:
			return false
	for r: Rect2 in solid_rects[f]:
		if r.grow(0.6).has_point(p):
			return false
	return true


func add_solid_circle(f: int, c: Vector2, r: float) -> void:
	solid_circles[f].append([c, r])


func add_solid_rect(f: int, r: Rect2) -> void:
	solid_rects[f].append(r)


# --- Rooms and halls ----------------------------------------------------------------------

func _room(f: int, r: Rect2, kind: String, y: float) -> void:
	var centre := r.get_center()
	var floor_m := ShaderMaterial.new()
	floor_m.shader = FLOOR
	floor_m.set_shader_parameter("style", 2 if kind == "secret" else 0)
	floor_m.set_shader_parameter("room_half", r.size * 0.5)
	var hole := Vector2.INF
	if kind == "trapdoor":
		hole = DungeonTrack.HOLES[f] * DungeonTrack.M
	var mesh := _floor_mesh(r, centre, hole, DungeonTrack.HOLE_R)
	var mi := Toon.add(self, mesh, floor_m, Transform3D(Basis(), Vector3(0, y, 0)), "Room_%d_%s" % [f, kind])
	_trimesh(mi, mesh, "road")
	_room_walls(f, r, y)
	_torches(f, r, y)


## Boards round a room's edge (with gaps where the halls come in), stone
## behind them up to the ceiling.
func _room_walls(f: int, r: Rect2, y: float) -> void:
	var edges := [
		[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(0, -1)],
		[Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(1, 0)],
		[Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y), Vector2(0, 1)],
		[Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.position.y), Vector2(-1, 0)],
	]
	for e: Array in edges:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var out: Vector2 = e[2]
		var dir := (b - a).normalized()
		var length := a.distance_to(b)
		# Openings: halls crossing this edge, as [from, to] along it.
		var gaps: Array = []
		for h: Rect2 in halls[f]:
			var probe := Rect2(h.position - Vector2(0.5, 0.5), h.size + Vector2(1, 1))
			var on_edge := false
			if absf(out.y) > 0.5:
				on_edge = probe.has_point(Vector2(h.get_center().x, a.y + out.y * 0.5)) and h.position.x > minf(a.x, b.x) - 1.0 and h.end.x < maxf(a.x, b.x) + 1.0
			else:
				on_edge = probe.has_point(Vector2(a.x + out.x * 0.5, h.get_center().y)) and h.position.y > minf(a.y, b.y) - 1.0 and h.end.y < maxf(a.y, b.y) + 1.0
			if not on_edge:
				continue
			var s0: float
			var s1: float
			if absf(out.y) > 0.5:
				s0 = (h.position.x - a.x) * dir.x
				s1 = (h.end.x - a.x) * dir.x
			else:
				s0 = (h.position.y - a.y) * dir.y
				s1 = (h.end.y - a.y) * dir.y
			gaps.append([minf(s0, s1), maxf(s0, s1)])
		gaps.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		# (Runs reaching a corner: the stone runs on round it; the boards along
		# z stop short of the ones along x, so no two overlap.)
		var cuts: Array = [0.0]
		for g: Array in gaps:
			cuts.append(float(g[0]))
			cuts.append(float(g[1]))
		cuts.append(length)
		for k in range(0, cuts.size(), 2):
			_wall_run(a, dir, out, cuts[k], cuts[k + 1], y, true, k == 0, k + 2 == cuts.size())


## A straight run of wall from `s0` to `s1` metres along an edge: boards
## (rooms) and the stone behind.
## corner0/1: that end is a room corner (the stone carries on 1.2 m round it).
func _wall_run(a: Vector2, dir: Vector2, out: Vector2, s0: float, s1: float, y: float, boards: bool,
		corner0 := false, corner1 := false) -> void:
	if s1 - s0 < 0.2:
		return
	var along_x := absf(dir.x) > 0.5
	if boards:
		var b0 := s0 + (BOARD_T if corner0 and not along_x else 0.0)
		var b1 := s1 - (BOARD_T if corner1 and not along_x else 0.0)
		var bmid := a + dir * (b0 + b1) * 0.5
		var blen := b1 - b0
		var c := bmid + out * (-BOARD_T * 0.5)
		var size := Vector3(blen if along_x else BOARD_T, BOARD_H, BOARD_T if along_x else blen)
		var bm := Toon.add(self, Toon.box(size), _mat(BOARD, 2.5), Transform3D(Basis(), Vector3(c.x, y + BOARD_H * 0.5, c.y)))
		_box_body(bm, size, "wall")
		# The kick plate, just proud of the board (taller on the z runs, so
		# where two meet in a corner their tops don't share a plane).
		var kick := Vector3(size.x + 0.02, 0.3, size.z + 0.04) if along_x else Vector3(size.x + 0.04, 0.34, size.z)
		Toon.add(self, Toon.box(kick), _mat(KICK, 0.0), Transform3D(Basis(), Vector3(c.x, y + kick.y * 0.5, c.y)))
	var e0 := 1.2 if corner0 else 0.0
	var e1 := 1.2 if corner1 else 0.0
	var smid := a + dir * (s0 - e0 + s1 + e1) * 0.5
	var slen := s1 + e1 - (s0 - e0)
	var sc := smid + out * 0.6
	var ssize := Vector3(slen if along_x else 1.2, DungeonTrack.WALL_H, 1.2 if along_x else slen)
	var st := Toon.add(self, Toon.box(ssize), _mat(STONE, 0.0), Transform3D(Basis(), Vector3(sc.x, y + DungeonTrack.WALL_H * 0.5, sc.y)))
	_box_body(st, ssize, "wall")
	# Mortar courses: a darker band every couple of metres, so it reads as
	# blocks (only along this run's own face).
	var band := Vector3(s1 - s0 if along_x else 0.03, 0.12, 0.03 if along_x else s1 - s0)
	var bc := a + dir * (s0 + s1) * 0.5 - out * 0.015
	for k in range(1, 6):
		Toon.add(self, Toon.box(band), _mat(STONE_DARK, 0.0), Transform3D(Basis(), Vector3(bc.x, y + BOARD_H + k * 2.0, bc.y)))


func _hall(f: int, h: Rect2, y: float) -> void:
	var purple := f == 2 and h == hall_e(0, 1)
	var m := ShaderMaterial.new()
	m.shader = FLOOR
	m.set_shader_parameter("style", 2 if purple else 1)
	m.set_shader_parameter("markings", false)
	m.set_shader_parameter("room_half", h.size * 0.5)
	var mesh := _floor_mesh(h, h.get_center(), Vector2.INF, 0.0)
	var mi := Toon.add(self, mesh, m, Transform3D(Basis(), Vector3(0, y + 0.002, 0)), "Hall")
	_trimesh(mi, mesh, "road")
	var long_x := _runs_x(h)
	if long_x:
		_wall_run(Vector2(h.position.x, h.position.y), Vector2(1, 0), Vector2(0, -1), 1.2, h.size.x - 1.2, y, false)
		_wall_run(Vector2(h.position.x, h.end.y), Vector2(1, 0), Vector2(0, 1), 1.2, h.size.x - 1.2, y, false)
	else:
		_wall_run(Vector2(h.position.x, h.position.y), Vector2(0, 1), Vector2(-1, 0), 1.2, h.size.y - 1.2, y, false)
		_wall_run(Vector2(h.end.x, h.position.y), Vector2(0, 1), Vector2(1, 0), 1.2, h.size.y - 1.2, y, false)
	# The doorway: a wooden Bingit Quest door frame at each end (purple for the secret room).
	var frame := _mat(PURPLE if purple else Color("7a5a2e"), 2.5)
	for end in 2:
		var at := h.position + (Vector2(h.size.x * end, h.size.y * 0.5) if long_x else Vector2(h.size.x * 0.5, h.size.y * end))
		at += (Vector2(1, 0) if long_x else Vector2(0, 1)) * (end * 2 - 1) * 0.3
		var across := Vector2(0, 1) if long_x else Vector2(1, 0)
		var w := h.size.y if long_x else h.size.x
		for s: float in [-1.0, 1.0]:
			var p := at + across * (w * 0.5 + 0.2) * s
			Toon.add(self, Toon.box(Vector3(1.0, 7.0, 1.0)), frame, Transform3D(Basis(), Vector3(p.x, y + 3.5, p.y)))
		var lintel := Vector3(1.0 if long_x else w + 1.4, 1.2, w + 1.4 if long_x else 1.0)
		Toon.add(self, Toon.box(lintel), frame, Transform3D(Basis(), Vector3(at.x, y + 7.4, at.y)))
	if purple:
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(0.75, 0.4, 1.0) * 1.6
		var c := h.get_center()
		for s: float in [-1.0, 1.0]:
			Toon.add(self, Toon.box(Vector3(h.size.x, 0.25, 0.25)), glow, Transform3D(Basis(), Vector3(c.x, y + 0.2, c.y + s * (h.size.y * 0.5 - 0.3))))


## A floor: the rect `r` (track-local metres), UVs in metres from `centre`,
## with a round hole at `hole` (INF: none). Built as a fan from the hole's
## centre out to the edge (any point inside a rectangle sees all of it).
func _floor_mesh(r: Rect2, centre: Vector2, hole: Vector2, hole_r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	if hole == Vector2.INF:
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for idx: int in [0, 1, 2, 0, 2, 3]:
			var c: Vector2 = corners[idx]
			st.set_uv(c - centre)
			st.add_vertex(Vector3(c.x, 0, c.y))
		return st.commit()
	var n := 64
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var i0 := hole + Vector2.from_angle(a0) * hole_r
		var i1 := hole + Vector2.from_angle(a1) * hole_r
		var o0 := _to_edge(r, hole, Vector2.from_angle(a0))
		var o1 := _to_edge(r, hole, Vector2.from_angle(a1))
		for c: Vector2 in [i0, o0, o1, i0, o1, i1]:   # (clockwise from above: front faces up)
			st.set_uv(c - centre)
			st.add_vertex(Vector3(c.x, 0, c.y))
	# The rect's corners (the fan's straight edges cut them off): fill them.
	var corners2 := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for k in n:
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		var o0 := _to_edge(r, hole, Vector2.from_angle(a0))
		var o1 := _to_edge(r, hole, Vector2.from_angle(a1))
		for c: Vector2 in corners2:
			var ca := (c - hole).angle()
			if angle_difference(a0, ca) > 0.0 and angle_difference(ca, a1) > 0.0:
				for v: Vector2 in [o0, c, o1]:
					st.set_uv(v - centre)
					st.add_vertex(Vector3(v.x, 0, v.y))
	return st.commit()


static func _to_edge(r: Rect2, from: Vector2, dir: Vector2) -> Vector2:
	var t := INF
	if absf(dir.x) > 1e-5:
		t = minf(t, ((r.end.x if dir.x > 0.0 else r.position.x) - from.x) / dir.x)
	if absf(dir.y) > 1e-5:
		t = minf(t, ((r.end.y if dir.y > 0.0 else r.position.y) - from.y) / dir.y)
	return from + dir * t


## The ceiling over floor f: dark stone, with a hole where the trapdoor
## above comes through (the shaft down from it).
func _ceiling(f: int, y: float) -> void:
	var r := Rect2(-215, -125, 405, 250)
	var hole := Vector2.INF
	if f >= 1:
		hole = DungeonTrack.HOLES[f - 1] * DungeonTrack.M
	var mesh := _floor_mesh(r, Vector2.ZERO, hole, DungeonTrack.HOLE_R)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("1d1925")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := Toon.add(self, mesh, m, Transform3D(Basis(), Vector3(0, y, 0)), "Ceiling")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if hole != Vector2.INF:
		# The shaft: up through the slab to the trapdoor.
		var tube := Toon.tube(DungeonTrack.HOLE_R + 0.05, DungeonTrack.HOLE_R + 0.05, DungeonTrack.FLOOR_H - DungeonTrack.WALL_H, 48)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color("2d2737")
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		sm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		tube.cap_top = false
		tube.cap_bottom = false
		Toon.add(self, tube, sm, Transform3D(Basis(), Vector3(hole.x, y + (DungeonTrack.FLOOR_H - DungeonTrack.WALL_H) * 0.5, hole.y)), "Shaft")


# --- Torches, signs, gate ---------------------------------------------------------------

func _torches(f: int, r: Rect2, y: float) -> void:
	var flame := ShaderMaterial.new()
	flame.shader = _flame_shader()
	var bracket := _mat(Color("2b2b30"), 2.0)
	var spots: Array = []
	var nx := maxi(int(r.size.x / 34.0), 1)
	for i in nx:
		var x := r.position.x + r.size.x * (i + 0.5) / nx
		spots.append([Vector2(x, r.position.y), Vector2(0, 1)])
		spots.append([Vector2(x, r.end.y), Vector2(0, -1)])
	var nz := maxi(int(r.size.y / 34.0), 1)
	for i in nz:
		var z := r.position.y + r.size.y * (i + 0.5) / nz
		spots.append([Vector2(r.position.x, z), Vector2(1, 0)])
		spots.append([Vector2(r.end.x, z), Vector2(-1, 0)])
	for s: Array in spots:
		var p: Vector2 = s[0]
		if not _on_wall(f, p):
			continue
		var inward: Vector2 = s[1]
		var at := Vector3(p.x + inward.x * 0.6, y + 4.2, p.y + inward.y * 0.6)
		Toon.add(self, Toon.tube(0.18, 0.1, 1.0, 8), bracket, Transform3D(Basis(), at))
		var fm := Toon.add(self, Toon.tube(0.0, 0.3, 0.9, 8), flame, Transform3D(Basis(), at + Vector3.UP * 0.85))
		fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Is this edge point solid wall (not a doorway)?
func _on_wall(f: int, p: Vector2) -> bool:
	for h: Rect2 in halls[f]:
		if h.grow(3.0).has_point(p):
			return false
	return true


static var _flame: Shader


static func _flame_shader() -> Shader:
	if _flame == null:
		_flame = Shader.new()
		_flame.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
void vertex() {
	float t = TIME * 9.0 + NODE_POSITION_WORLD.x * 3.1;
	VERTEX.x += sin(t + VERTEX.y * 4.0) * 0.06 * (VERTEX.y + 0.45);
	VERTEX.y *= 1.0 + sin(t * 1.3) * 0.12;
}
void fragment() {
	float h = clamp(UV.y, 0.0, 1.0);
	ALBEDO = mix(vec3(1.0, 0.95, 0.5), vec3(1.0, 0.45, 0.1), h) * 2.2;
}
"""
	return _flame


func _floor_signs() -> void:
	# On each floor's first room, a sign on the wall facing you as you come in.
	for s: Array in [[0, Vector2(-132, -109.3), 0.0, "FLOOR 1"], [1, Vector2(-132, 109.3), PI, "FLOOR 2"], [2, Vector2(-44, 109.3), PI, "FLOOR 3"]]:
		var p: Vector2 = s[1]
		var l := Label3D.new()
		l.text = str(s[3])
		l.font = UIStyle.num_font()
		l.font_size = 200
		l.pixel_size = 0.03
		l.modulate = Color("ffd23a")
		l.outline_modulate = Color("1b1b40")
		l.outline_size = 30
		l.double_sided = false
		l.position = Vector3(p.x, DungeonTrack.floor_y(int(s[0])) + 6.5, p.y)
		l.rotation.y = float(s[2])
		add_child(l)


## The dungeon gate at the back of the grid: a raised portcullis.
func _entry_gate() -> void:
	var y := 0.0
	var x := -199.0
	var iron := _mat(Color("2b2b30"), 2.0)
	var wall := Toon.add(self, Toon.box(Vector3(2.4, DungeonTrack.WALL_H, DungeonTrack.HALL_HALF * 2.0 + 2.4)), _mat(STONE, 0.0), Transform3D(Basis(), Vector3(x, y + DungeonTrack.WALL_H * 0.5, -80)))
	_box_body(wall, Vector3(2.4, DungeonTrack.WALL_H, DungeonTrack.HALL_HALF * 2.0 + 2.4), "wall")
	for k in 7:
		Toon.add(self, Toon.box(Vector3(0.25, 3.2, 0.25)), iron, Transform3D(Basis(), Vector3(x + 1.5, y + 8.6, -86.0 + k * 2.0)))
	Toon.add(self, Toon.box(Vector3(0.3, 0.3, 14.0)), iron, Transform3D(Basis(), Vector3(x + 1.5, y + 7.1, -80)))


# --- Trapdoors, landings, finish -------------------------------------------------------------

func _trapdoor(f: int) -> void:
	var h: Vector2 = DungeonTrack.HOLES[f] * DungeonTrack.M
	var y := DungeonTrack.floor_y(f)
	var wood := _mat(Color("7f5f2d"), 3.0)
	var dark := _mat(Color("4a3518"), 0.0)
	# A rim of planks round the hole (a flat ring: the hole stays open; the
	# shaft below lines it).
	var ring := TorusMesh.new()
	ring.inner_radius = DungeonTrack.HOLE_R
	ring.outer_radius = DungeonTrack.HOLE_R + 1.2
	ring.rings = 48
	var rm := MeshInstance3D.new()
	rm.mesh = ring
	rm.material_override = wood
	rm.scale = Vector3(1, 0.12, 1)
	rm.position = Vector3(h.x, y + 0.02, h.y)
	add_child(rm)
	# The lid, swung open and standing up on its hinge at the far side.
	var lid := Node3D.new()
	var back := Vector2(-1, 0) if f == 0 else Vector2(-1, 0)
	lid.position = Vector3(h.x + back.x * (DungeonTrack.HOLE_R + 0.6), y, h.y + back.y * (DungeonTrack.HOLE_R + 0.6))
	add_child(lid)
	var disc2 := Toon.tube(DungeonTrack.HOLE_R * 0.85, DungeonTrack.HOLE_R * 0.85, 0.4, 32)
	var l := Toon.add(lid, disc2, wood, Transform3D(Basis(Vector3.FORWARD, PI * 0.5).rotated(Vector3.UP, 0.0), Vector3(-0.3, DungeonTrack.HOLE_R * 0.85, 0)))
	l.rotation = Vector3(0, 0, PI * 0.5 - 0.25)
	for k in range(-2, 3):
		Toon.add(lid, Toon.box(Vector3(0.45, DungeonTrack.HOLE_R * 1.5, 0.25)), dark, Transform3D(Basis(Vector3.BACK, -0.25), Vector3(0.05, DungeonTrack.HOLE_R * 0.85, k * 2.6)))
	# Its rim stops the rim disc being a floor: the rim is visual only (the
	# floor mesh already has the hole), so drop its body if any.
	# Coins scattered about the room (scenery).
	var tex: Texture2D = load(ART + "coin.png")
	for k in 9:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(DungeonTrack.HOLE_R + 6.0, 26.0)
		var p := h + Vector2.from_angle(a) * d
		if absf(p.y - h.y) < 9.0 and p.x > h.x:
			continue   # (not on the road in)
		_sprite(tex, Vector3(p.x, y, p.y), 1.4, true)


## Floor f's landing room: a ring painted where karts come down.
func _landing(f: int) -> void:
	var h: Vector2 = DungeonTrack.HOLES[f - 1] * DungeonTrack.M
	var y := DungeonTrack.floor_y(f)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.6, 0.9, 0.35)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ring := TorusMesh.new()
	ring.inner_radius = DungeonTrack.HOLE_R - 0.6
	ring.outer_radius = DungeonTrack.HOLE_R
	ring.rings = 48
	var mi := MeshInstance3D.new()
	mi.mesh = ring
	mi.material_override = m
	mi.scale = Vector3(1, 0.05, 1)
	mi.position = Vector3(h.x, y + 0.03, h.y)
	add_child(mi)


func landing_puff(f: int) -> void:
	var h: Vector2 = DungeonTrack.HOLES[f - 1] * DungeonTrack.M
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 28
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -6, 0)
	var q := SphereMesh.new()
	q.radius = 0.35
	q.height = 0.7
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.92, 0.95, 1.0)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = m
	p.position = Vector3(h.x, DungeonTrack.floor_y(f) + 0.4, h.y)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


## The finish: a chequered line across the secret room and a purple arch.
func finish_line(offset: float) -> void:
	var t := track.transform_at(offset)
	var root := Node3D.new()
	root.name = "Finish"
	add_child(root)
	root.global_transform = t
	root.position.y = DungeonTrack.floor_y(2) + 0.03
	var w := 64.0
	var cells := 32
	var cw := w / cells
	for row in 2:
		for i in cells:
			Toon.add(root, Toon.box(Vector3(cw, 0.02, cw)), _mat(Color("1c1c22") if (i + row) % 2 == 0 else Color("fafafa"), 0.0),
				Transform3D(Basis(), Vector3(-w * 0.5 + cw * (i + 0.5), 0, (row - 0.5) * cw)))
	var post := _mat(PURPLE, 3.0)
	for s: float in [-1.0, 1.0]:
		Toon.add(root, Toon.box(Vector3(1.2, 8.0, 1.2)), post, Transform3D(Basis(), Vector3(s * 12.0, 4.0, 0)))
	Toon.add(root, Toon.box(Vector3(25.2, 1.8, 0.5)), _mat(Color("2a1d40"), 3.0), Transform3D(Basis(), Vector3(0, 7.4, 0)))
	for side in 2:
		var l := Label3D.new()
		l.text = "FINISH"
		l.font = UIStyle.num_font()
		l.font_size = 160
		l.pixel_size = 0.012
		l.modulate = Color("ffd23a")
		l.outline_modulate = Color("1b1b40")
		l.outline_size = 26
		l.double_sided = false
		l.position = Vector3(0, 7.4, 0.3 if side == 0 else -0.3)
		l.rotation.y = 0.0 if side == 0 else PI
		root.add_child(l)


# --- Light ----------------------------------------------------------------------------------

func _environment() -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.03, 0.025, 0.045)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.86, 0.84, 0.95)
			env.ambient_light_energy = 0.5
			env.glow_enabled = true
			env.glow_intensity = 0.35
			env.glow_hdr_threshold = 1.2
			env.fog_enabled = true
			env.fog_light_color = Color(0.08, 0.07, 0.11)
			env.fog_density = 0.0035
		elif n is DirectionalLight3D:
			# (No shadows: every floor's under another's slab.)
			var sun := n as DirectionalLight3D
			sun.shadow_enabled = false
			sun.light_energy = 0.55
			sun.rotation_degrees = Vector3(-70, -30, 0)


# --- Helpers ----------------------------------------------------------------------------------

func _mat(c: Color, outline := 3.0) -> Material:
	var key := "%s|%.1f" % [c.to_html(), outline]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline, 0.0)
	return _mats[key]


func _box_body(mi: Node3D, size: Vector3, surface: String) -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	body.add_child(cs)
	mi.add_child(body)


func _trimesh(mi: MeshInstance3D, mesh: Mesh, surface: String) -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape() as ConcavePolygonShape3D
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)


## A flat hand-drawn sprite standing at `at`, `h` metres tall, turning to face
## the camera round its upright.
func _sprite(tex: Texture2D, at: Vector3, h: float, spin := false) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = h / float(tex.get_height())
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if not spin else BaseMaterial3D.BILLBOARD_DISABLED
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.double_sided = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.position = at + Vector3.UP * (h * 0.5 + 0.1)
	add_child(s)
	if spin:
		var tw := s.create_tween().set_loops()
		tw.tween_property(s, "rotation:y", TAU, 2.0 + _rng.randf()).from(0.0)
	return s


## Does hall `h` run east-west? (Its width across is always 2 x HALL_HALF;
## a short hall can be wider than it is long.)
static func _runs_x(h: Rect2) -> bool:
	return absf(h.size.y - DungeonTrack.HALL_HALF * 2.0) < 0.1
