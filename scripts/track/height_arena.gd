class_name HeightArena
extends Track
## Base for battle arenas whose ground is one height field (stages, ramps,
## drops, dips): a 1 m grid from the arena's _height(x, z), one
## HeightMapShape3D body (drivable everywhere; steep steps act as walls), a
## vertex-painted mesh from _paint(x, z, h), and the hooks the battle games
## ask for (ground_y for Hot Loot drops, puck_ground for pucks, nav_blocked
## for the Battle CPUs' map). Plus the common helpers: toon materials, boxes,
## invisible boundary walls, labels, item knocks on pucks.
## Positions in metres: x across (west -, east +), z down the map (north -,
## south +), centred on the origin.

const STEEP := 1.2                    # a 1 m step this big is a wall (not drivable)
const INK := 3.0

var half := Vector2(90, 60)
var nets: Array[Transform3D] = []
## Kart Hockey's nets (built only for hockey; null otherwise).
var arena_nets: ArenaNets
var _race: Node
var _mats := {}
var _hs := PackedFloat32Array()    # the height field: 1 m grid, (2*half+1) points each way
var _gw := 0
var _gd := 0
var _ground_body: StaticBody3D
var _low := 0.0                     # lowest ground point (for the dark under-box)


## The arena's ground height at (x, z). Override.
func _height(_x: float, _z: float) -> float:
	return 0.0


## The ground's colour at (x, z), height h (sRGB). Override.
func _paint(_x: float, _z: float, _h: float) -> Color:
	return Color.GRAY


func attach(race: Node) -> void:
	_race = race


func _make_nets() -> void:
	if str(get_meta("battle_rules", "hockey")) == "hockey":
		arena_nets = ArenaNets.make(self, nets)
		arena_nets.fill_corners()


func wall_outlines() -> Array[PackedVector2Array]:
	return [PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)])]


func battle_spawn(team: int, idx: int, teams := 4) -> Transform3D:
	var t := ArenaNets.spawn(nets, team, idx, teams)
	t.origin.y += ground_y(t.origin.x, t.origin.z)
	return t


## Ground height at track-local (x, z) (Hot Loot drops ride it).
func ground_y(x: float, z: float) -> float:
	if _hs.is_empty():
		return 0.0
	var fx := clampf(x + half.x, 0.0, _gw - 1.001)
	var fz := clampf(z + half.y, 0.0, _gd - 1.001)
	var i := floori(fx)
	var j := floori(fz)
	var u := fx - i
	var v := fz - j
	var a := lerpf(_hs[j * _gw + i], _hs[j * _gw + i + 1], u)
	var b := lerpf(_hs[(j + 1) * _gw + i], _hs[(j + 1) * _gw + i + 1], u)
	return lerpf(a, b, v)


## Pucks ride the ground too (world x, z in, world height out).
func puck_ground(x: float, z: float) -> float:
	var lp := to_local(Vector3(x, 0.0, z))
	return to_global(Vector3(lp.x, ground_y(lp.x, lp.z), lp.z)).y


func puck_ignore() -> Array:
	return [_ground_body]


## For the Battle CPUs' map: a nav cell is blocked if there's a drop or a
## wall-steep step within `r` of its centre `c` (track-local).
func nav_blocked(c: Vector2, r: float) -> bool:
	r += 1.5   # (keep paths well clear of drops: CPUs scrape along deck fronts)
	var i0 := clampi(floori(c.x - r + half.x), 0, _gw - 2)
	var i1 := clampi(ceili(c.x + r + half.x), 0, _gw - 2)
	var j0 := clampi(floori(c.y - r + half.y), 0, _gd - 2)
	var j1 := clampi(ceili(c.y + r + half.y), 0, _gd - 2)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var h := _hs[j * _gw + i]
			if absf(_hs[j * _gw + i + 1] - h) > STEEP or absf(_hs[(j + 1) * _gw + i] - h) > STEEP:
				return true
	return false


# --- The ground ------------------------------------------------------------------------

func _hgt(i: int, j: int) -> float:
	return _hs[clampi(j, 0, _gd - 1) * _gw + clampi(i, 0, _gw - 1)]


## The ground: one height-field body and its painted mesh (steep faces
## shaded darker).
func _ground() -> void:
	_gw = int(half.x) * 2 + 1
	_gd = int(half.y) * 2 + 1
	_hs.resize(_gw * _gd)
	_low = 0.0
	for j in _gd:
		for i in _gw:
			var h := _height(i - half.x, j - half.y)
			_hs[j * _gw + i] = h
			_low = minf(_low, h)
	var shape := HeightMapShape3D.new()
	shape.map_width = _gw
	shape.map_depth = _gd
	shape.map_data = _hs
	_ground_body = StaticBody3D.new()
	_ground_body.name = "Ground"
	_ground_body.set_meta("surface", "road")
	_ground_body.set_meta("nav_open", true)   # (BattleNav asks nav_blocked() instead)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_ground_body.add_child(cs)
	add_child(_ground_body)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in _gd - 1:
		for i in _gw - 1:
			var q := [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1)]
			for tri: Array in [[q[0], q[1], q[2]], [q[1], q[3], q[2]]]:
				_tri(st, tri)
	# (Matte: the toon gloss spot draws a hard-edged pale disc across a big floor.)
	var m := (Toon.mat(Color.WHITE, 0.0, 0.0) as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("use_vertex_color", true)
	var mi := Toon.add(self, st.commit(), m, Transform3D.IDENTITY, "GroundMesh")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_box(Vector3(0, _low - 0.6, 0), Vector3(half.x * 2 + 40, 1.0, half.y * 2 + 40), _glow(Color("161222")))


func _tri(st: SurfaceTool, tri: Array) -> void:
	var ps: Array[Vector3] = []
	var lo := INF
	var hi := -INF
	for c: Vector2i in tri:
		var h := _hgt(c.x, c.y)
		ps.append(Vector3(c.x - half.x, h, c.y - half.y))
		lo = minf(lo, h)
		hi = maxf(hi, h)
	var steep := hi - lo > STEEP
	var face := (ps[2] - ps[0]).cross(ps[1] - ps[0]).normalized()
	var mid := (ps[0] + ps[1] + ps[2]) / 3.0
	var side_col := _paint(mid.x, mid.z, hi).darkened(0.35)
	for k in 3:
		var c: Vector2i = tri[k]
		if steep:
			st.set_color(side_col.srgb_to_linear())
			st.set_normal(face)
		else:
			st.set_color(_paint(ps[k].x, ps[k].z, ps[k].y).srgb_to_linear())
			st.set_normal(_vnormal(c.x, c.y))
		st.add_vertex(ps[k])


## A smooth normal at grid point (i, j), ignoring the steep side of an edge
## (so a deck's top stays flat right up to its drop).
func _vnormal(i: int, j: int) -> Vector3:
	var h := _hgt(i, j)
	var dx := _soft(_hgt(i + 1, j) - h, h - _hgt(i - 1, j))
	var dz := _soft(_hgt(i, j + 1) - h, h - _hgt(i, j - 1))
	return Vector3(-dx, 1.0, -dz).normalized()


static func _soft(a: float, b: float) -> float:
	if absf(a) > STEEP:
		return b if absf(b) <= STEEP else 0.0
	if absf(b) > STEEP:
		return a
	return (a + b) * 0.5


## Tall invisible walls round the edge (nobody flies out).
func _boundary(height := 30.0) -> void:
	for w: Array in [[Vector3(0, 0, -half.y - 1.0), Vector3(half.x * 2 + 4, 0, 2)], [Vector3(0, 0, half.y + 1.0), Vector3(half.x * 2 + 4, 0, 2)],
			[Vector3(-half.x - 1.0, 0, 0), Vector3(2, 0, half.y * 2)], [Vector3(half.x + 1.0, 0, 0), Vector3(2, 0, half.y * 2)]]:
		var s: Vector3 = w[1]
		var body := _box((w[0] as Vector3) + Vector3.UP * height * 0.5, Vector3(s.x, height, s.z), _toon(Color.WHITE), "wall")
		body.visible = false
		(body.get_child(0) as StaticBody3D).physics_material_override = ArenaNets._bouncy(0.4)


# --- Helpers ---------------------------------------------------------------------------

func _toon(c: Color, outline := INK, gloss := 0.0) -> Material:
	var key := "%s|%.1f|%.2f" % [c.to_html(), outline, gloss]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline, gloss)
	return _mats[key]


func _glow(c: Color, energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * energy
	return m


func _clear(c: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## A box: centre, size; optional collision ("wall", "road", "offroad").
func _box(centre: Vector3, size: Vector3, mat: Material, surface := "", parent: Node3D = null) -> MeshInstance3D:
	var mi := Toon.add(parent if parent else self, Toon.box(size), mat, Transform3D(Basis(), centre))
	if surface != "":
		var b := BoxShape3D.new()
		b.size = size
		_solid(mi, b, surface)
	return mi


func _solid(mi: Node3D, shape: Shape3D, surface: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)
	return body


func _cylinder(base: Vector3, radius: float, height: float, mat: Material, surface := "", segs := 24, parent: Node3D = null) -> MeshInstance3D:
	var mi := Toon.add(parent if parent else self, Toon.tube(radius, radius, height, segs), mat, Transform3D(Basis(), base + Vector3.UP * height * 0.5))
	if surface != "":
		var c := CylinderShape3D.new()
		c.radius = radius
		c.height = height
		_solid(mi, c, surface)
	return mi


func _label(parent: Node3D, text: String, px: float, col: Color, xf: Transform3D, outline := Color("1b1b40"), size := 160) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIStyle.num_font()
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_modulate = outline
	l.outline_size = 24
	l.double_sided = false
	l.transform = xf
	parent.add_child(l)
	return l


## The karts in the race (empty before attach()).
func _karts() -> Array:
	return _race.get("karts") if _race else []


## Kart k's position in track-local space.
func _local(k: Node3D) -> Vector3:
	return to_local(k.global_position)


## A shove (track-local direction, m/s) on top of whatever the kart's doing.
func _shove(k: Kart, v: Vector3) -> void:
	k.push += global_transform.basis * v


# --- Items -----------------------------------------------------------------------------

## Passing a puck knocks it along.
func item_touch(p: Vector3) -> bool:
	if _race and _race.get("hockey"):
		_race.get("hockey").call("knock", p, 2.4, 22.0)
	return false


func item_blast(p: Vector3, radius: float) -> void:
	if _race and _race.get("hockey"):
		_race.get("hockey").call("knock", p, radius, 34.0)
