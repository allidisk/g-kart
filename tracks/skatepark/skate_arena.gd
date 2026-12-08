class_name SkateArena
extends Track
## Battle arena (every battle game): Tingot's arena, a skate contest on live
## TV ("The Big Air Invitational", on Channel G Sports). An outdoor park at
## night under floodlights, ringed by ad boards, with crowd stands north and
## south, a judges' table west, the live screen east and camera cranes. The
## ground is all one height field, so every ramp is drivable and trickable:
## - the Half-Pipe (north): two curved walls up to a deck, open ends,
## - the Funbox (middle): a 3 m deck with ramps down all four sides; the
##   loot (the host's golden mic) starts on top,
## - the Bowl (west), sunk 3 m into the ground,
## - the Big Air ramp (east): a tall curved kicker up to a 6 m table, and a
##   long landing ramp down,
## - the Street Deck (south): ramps up either end, a drop off its front,
## - four kickers and two low manual pads round the edges.
## Kart Hockey's nets sit in the four corners (only for hockey); everyone
## starts in front of them.
##
## Layout approved by the user (overhead map, 2026-12-07). Positions in
## metres: x across (west -, east +), z down the map (north -, south +).

const HALF := Vector2(90, 60)
const WALL_H := 30.0          # (invisible: nobody flies out over the boards)
const BOARD_H := 1.6
const GLASS_H := 2.4
const INK := 3.0
const NAVY := Color("26386a")
const GOLD := Color("f2b632")
const PINK := Color("ff5aa8")
const CREAM := Color("efe6d4")
const PURPLE := Color("6a3fb0")

# The ramps (see _h()).
const PIPE_X := 40.0                 # the half-pipe spans x -40..40
const PIPE_R := 12.7                 # its walls' curve
const PIPE_W := 9.0                  # each wall's width (to 45 degrees)
const PIPE_N := -58.0                # north wall's top (deck behind to the boards)
const PIPE_FLAT := Vector2(-49, -41) # flat bottom (z)
const PIPE_S := -32.0                # south wall's top; deck to PIPE_BACK, then a drop
const PIPE_BACK := -31.0
const BOX_OUT := Vector2(22, 17)     # funbox: foot of its ramps
const BOX_TOP := Vector2(14, 9)      # its deck
const BOX_H := 3.0
const BOWL := Vector2(-58, 0)
const BOWL_R := Vector2(20, 15)
const BOWL_D := 3.0
const TABLE_X := [30.0, 44.0, 56.0, 80.0]   # kicker foot, lip, table end, foot of the landing
const TABLE_Z := 11.0
const TABLE_H := 6.0                  # (the big one: a 6 m launch)
const DECK_X := [42.0, 30.0]          # street deck: ramp foot, deck end (both sides)
const DECK_Z := 44.0                  # its front edge (to the south boards)
const DECK_H := 3.0
## Kickers: lip x, lip-to-foot direction (+1 = foot to the east), z centre.
const KICKERS := [[-52.0, -1.0, -45.0], [52.0, 1.0, -45.0], [-52.0, -1.0, 28.0], [52.0, 1.0, 28.0]]
const KICK_LEN := 8.0
const KICK_H := 1.8
const KICK_W := 4.0                   # half-width
const PADS := [Rect2(-24, 26, 12, 5), Rect2(12, 26, 12, 5)]
const PAD_H := 0.4
const STEEP := 1.2                    # a 1 m step this big is a wall (not drivable)

const CRANES := [Vector2(-84, -26), Vector2(84, 26), Vector2(-46, -27), Vector2(30, 35)]
const ITEM_SPOTS := [Vector3(0, 0, -45), Vector3(-30, 0, 0), Vector3(30, 0, 0), Vector3(0, 0, 23),
	Vector3(-58, -3, 0), Vector3(50, 6, 0), Vector3(0, 3, 52),
	Vector3(-65, 0, -36), Vector3(65, 0, -36), Vector3(-65, 0, 36), Vector3(65, 0, 36)]

var nets: Array[Transform3D] = []
## Kart Hockey's nets (built only for hockey; null otherwise).
var arena_nets: ArenaNets
var _race: Node
var _mats := {}
var _hs := PackedFloat32Array()    # the height field: 1 m grid, (2*HALF+1) points each way
var _gw := 0
var _gd := 0
var _ground_body: StaticBody3D
var _screen: LiveScreen


func _init() -> void:
	road_width = 30.0
	line_margin = 6.0
	# (No road here: a loop round the park so the race has a line to measure.)
	control_points = [[-70, 0, -25, 0], [70, 0, -25, 0], [70, 0, 25, 0], [-70, 0, 25, 0]]


func build() -> void:
	_sample()
	nets = ArenaNets.corners(HALF)
	_environment()
	_ground()
	_coping()
	_paint()
	_boards()
	_stands()
	_judges()
	_commentary()
	_live_screen()
	_cranes()
	_lights()
	if str(get_meta("battle_rules", "hockey")) == "hockey":
		arena_nets = ArenaNets.make(self, nets)
		arena_nets.fill_corners()


func attach(race: Node) -> void:
	_race = race
	if _screen:
		_screen.race = race


func wall_outlines() -> Array[PackedVector2Array]:
	return [PackedVector2Array([Vector2(-HALF.x, -HALF.y), Vector2(HALF.x, -HALF.y), Vector2(HALF.x, HALF.y), Vector2(-HALF.x, HALF.y)])]


func item_spots() -> Array:
	return ITEM_SPOTS.duplicate()


func battle_spawn(team: int, idx: int, teams := 4) -> Transform3D:
	return ArenaNets.spawn(nets, team, idx, teams)


func puck_spots() -> Array:
	return [Vector2(0, 23), Vector2(-32, -22), Vector2(32, -22)]


func faceoff_spots() -> Array:
	return [Vector2(0, 23), Vector2(-32, -22), Vector2(32, -22), Vector2(-34, 22), Vector2(34, 22)]


func loot_spot() -> Vector3:
	return Vector3(0, BOX_H, 0)


func loot_model() -> Node3D:
	return LootModel.golden_mic()


func loot_name() -> String:
	return "the golden mic"


func loot_title() -> String:
	return "Grab the Mic"


## Ground height at track-local (x, z) (Hot Loot drops ride it).
func ground_y(x: float, z: float) -> float:
	var fx := clampf(x + HALF.x, 0.0, _gw - 1.001)
	var fz := clampf(z + HALF.y, 0.0, _gd - 1.001)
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
	r += 1.5   # (keep paths well clear of drops: CPUs scraped along the deck fronts)
	var i0 := clampi(floori(c.x - r + HALF.x), 0, _gw - 2)
	var i1 := clampi(ceili(c.x + r + HALF.x), 0, _gw - 2)
	var j0 := clampi(floori(c.y - r + HALF.y), 0, _gd - 2)
	var j1 := clampi(ceili(c.y + r + HALF.y), 0, _gd - 2)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var h := _hs[j * _gw + i]
			if absf(_hs[j * _gw + i + 1] - h) > STEEP or absf(_hs[(j + 1) * _gw + i] - h) > STEEP:
				return true
	return false


# --- The height field ------------------------------------------------------------------

## The park's ground height at (x, z), from the ramp shapes.
static func _h(x: float, z: float) -> float:
	var h := 0.0
	# Half-pipe.
	if absf(x) <= PIPE_X:
		var top := PIPE_R - sqrt(PIPE_R * PIPE_R - PIPE_W * PIPE_W)
		if z <= PIPE_N:
			h = top
		elif z < PIPE_FLAT.x:
			h = _curve(PIPE_FLAT.x - z)
		elif z <= PIPE_FLAT.y:
			h = 0.0
		elif z < PIPE_S:
			h = _curve(z - PIPE_FLAT.y)
		elif z <= PIPE_BACK:
			h = top
	# Funbox.
	var ox := maxf(absf(x) - BOX_TOP.x, 0.0) / (BOX_OUT.x - BOX_TOP.x)
	var oz := maxf(absf(z) - BOX_TOP.y, 0.0) / (BOX_OUT.y - BOX_TOP.y)
	h = maxf(h, BOX_H * clampf(1.0 - maxf(ox, oz), 0.0, 1.0))
	# Bowl.
	var br := Vector2((x - BOWL.x) / BOWL_R.x, (z - BOWL.y) / BOWL_R.y).length()
	if br < 1.0:
		var t := clampf((br - 0.6) / 0.4, 0.0, 1.0)
		h = -BOWL_D * (1.0 - t * t)
	# Tabletop.
	if absf(z) <= TABLE_Z and x >= TABLE_X[0] and x <= TABLE_X[3]:
		if x < TABLE_X[1]:
			var u: float = (x - TABLE_X[0]) / (TABLE_X[1] - TABLE_X[0])
			h = maxf(h, TABLE_H * u * u)
		elif x <= TABLE_X[2]:
			h = maxf(h, TABLE_H)
		else:
			h = maxf(h, TABLE_H * (TABLE_X[3] - x) / (TABLE_X[3] - TABLE_X[2]))
	# Street deck.
	if z >= DECK_Z and absf(x) <= DECK_X[0]:
		h = maxf(h, DECK_H * clampf((DECK_X[0] - absf(x)) / (DECK_X[0] - DECK_X[1]), 0.0, 1.0))
	# Kickers (curved up to the lip; the back is a drop).
	for k: Array in KICKERS:
		var lip: float = k[0]
		var dir: float = k[1]
		var d: float = (x - lip) * dir      # 0 at the lip, KICK_LEN at the foot
		if absf(z - float(k[2])) <= KICK_W and d >= 0.0 and d <= KICK_LEN:
			var u := 1.0 - d / KICK_LEN
			h = maxf(h, KICK_H * u * u)
	# Manual pads.
	for r: Rect2 in PADS:
		if x >= r.position.x and x <= r.end.x and z >= r.position.y and z <= r.end.y:
			h = maxf(h, PAD_H)
	return h


static func _curve(d: float) -> float:
	return PIPE_R - sqrt(maxf(PIPE_R * PIPE_R - d * d, 0.0))


## What colour the ground is painted at (x, z).
static func _paint_col(x: float, z: float, h: float) -> Color:
	var stripe := Color("fff4d6")
	if absf(x) <= PIPE_X and z <= PIPE_BACK:
		if z <= PIPE_N or z >= PIPE_S:
			return Color("3a4f86")
		return Color("5b8fe0") if h > 0.05 else Color("7aa6ec")
	if Vector2((x - BOWL.x) / BOWL_R.x, (z - BOWL.y) / BOWL_R.y).length() < 1.0:
		return Color("3b72b8") if h > -BOWL_D + 0.05 else Color("2a5a9a")
	if absf(z) <= TABLE_Z and x >= TABLE_X[0] and x <= TABLE_X[3]:
		if h >= TABLE_H - 0.01:
			return stripe if (x < TABLE_X[1] + 0.8 or x > TABLE_X[2] - 0.8 or absf(z) > TABLE_Z - 0.8) else Color("e04a7a")
		return Color("ff7fa6")
	if z >= DECK_Z and absf(x) <= DECK_X[0]:
		if h >= DECK_H - 0.01:
			return stripe if (z < DECK_Z + 0.8 or absf(x) > DECK_X[1] - 0.8) else Color("2f9e4e")
		return Color("5fd07a")
	if absf(x) <= BOX_OUT.x and absf(z) <= BOX_OUT.y:
		if h >= BOX_H - 0.01:
			return stripe if (absf(x) > BOX_TOP.x - 0.8 or absf(z) > BOX_TOP.y - 0.8) else Color("e08a1a")
		return Color("f6b04a")
	for k: Array in KICKERS:
		var d: float = (x - float(k[0])) * float(k[1])
		if absf(z - float(k[2])) <= KICK_W and d >= 0.0 and d <= KICK_LEN:
			return Color("f4f4fa")
	for r: Rect2 in PADS:
		if x >= r.position.x and x <= r.end.x and z >= r.position.y and z <= r.end.y:
			return Color("8a6fd0")
	return Color("8f87ab")


func _hgt(i: int, j: int) -> float:
	return _hs[clampi(j, 0, _gd - 1) * _gw + clampi(i, 0, _gw - 1)]


## The ground: one height-field body (drivable everywhere; too-steep steps
## act as walls) and its mesh, painted per ramp, steep faces shaded darker.
func _ground() -> void:
	_gw = int(HALF.x) * 2 + 1
	_gd = int(HALF.y) * 2 + 1
	_hs.resize(_gw * _gd)
	for j in _gd:
		for i in _gw:
			_hs[j * _gw + i] = _h(i - HALF.x, j - HALF.y)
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
	# The mesh.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in _gd - 1:
		for i in _gw - 1:
			var q := [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1)]
			for tri: Array in [[q[0], q[1], q[2]], [q[1], q[3], q[2]]]:
				_tri(st, tri)
	var mesh := st.commit()
	var m := (Toon.mat(Color.WHITE, 0.0, 0.15) as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("use_vertex_color", true)
	var mi := Toon.add(self, mesh, m, Transform3D.IDENTITY, "GroundMesh")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Under the bowl and outside the park: dark, so no gaps show.
	_box(Vector3(0, -BOWL_D - 0.6, 0), Vector3(HALF.x * 2, 1.0, HALF.y * 2), _glow(Color("1c1830")))


func _tri(st: SurfaceTool, tri: Array) -> void:
	var ps: Array[Vector3] = []
	var lo := INF
	var hi := -INF
	for c: Vector2i in tri:
		var h := _hgt(c.x, c.y)
		ps.append(Vector3(c.x - HALF.x, h, c.y - HALF.y))
		lo = minf(lo, h)
		hi = maxf(hi, h)
	var steep := hi - lo > STEEP
	var face := (ps[2] - ps[0]).cross(ps[1] - ps[0]).normalized()
	var mid := (ps[0] + ps[1] + ps[2]) / 3.0
	var side_col := _paint_col(mid.x, mid.z, hi).darkened(0.35)
	for k in 3:
		var c: Vector2i = tri[k]
		if steep:
			st.set_color(side_col.srgb_to_linear())
			st.set_normal(face)
		else:
			st.set_color(_paint_col(ps[k].x, ps[k].z, ps[k].y).srgb_to_linear())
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


# --- Helpers ---------------------------------------------------------------------------

func _toon(c: Color, outline := INK, gloss := 0.3) -> Material:
	var key := "%s|%.1f|%.2f" % [c.to_html(), outline, gloss]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline, gloss)
	return _mats[key]


func _glow(c: Color, energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * energy
	return m


## A box: centre, size; optional collision ("wall", "road").
func _box(centre: Vector3, size: Vector3, mat: Material, surface := "", parent: Node3D = null) -> MeshInstance3D:
	var mi := Toon.add(parent if parent else self, Toon.box(size), mat, Transform3D(Basis(), centre))
	if surface != "":
		var b := BoxShape3D.new()
		b.size = size
		var body := StaticBody3D.new()
		body.set_meta("surface", surface)
		var cs := CollisionShape3D.new()
		cs.shape = b
		body.add_child(cs)
		mi.add_child(body)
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


## A metal coping pipe from a to b.
func _pipe(a: Vector3, b: Vector3, r := 0.22) -> void:
	var d := b - a
	var mi := Toon.add(self, Toon.tube(r, r, d.length(), 12), _toon(Color("c9ced8"), 2.0, 0.9))
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)).orthonormalized(), (a + b) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Dressing --------------------------------------------------------------------------

func _environment() -> void:
	var p := get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.06, 0.05, 0.17)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.78, 0.76, 1.0)
			env.ambient_light_energy = 0.5
			env.glow_enabled = true
			env.glow_intensity = 0.4
			env.glow_bloom = 0.0
			env.glow_hdr_threshold = 1.1
		elif n is DirectionalLight3D:
			# The floodlights, as one steep key light (a low one grazes the
			# karts' round shapes and their shadows go blocky).
			var sun := n as DirectionalLight3D
			sun.light_color = Color(1.0, 0.97, 0.92)
			sun.light_energy = 0.7
			sun.rotation_degrees = Vector3(-62, 35, 0)


## Coping pipes along the half-pipe's lips, the street deck's front and the
## tabletop's lip; the funbox deck gets a painted edge.
func _coping() -> void:
	var top := PIPE_R - sqrt(PIPE_R * PIPE_R - PIPE_W * PIPE_W)
	_pipe(Vector3(-PIPE_X, top, PIPE_N), Vector3(PIPE_X, top, PIPE_N))
	_pipe(Vector3(-PIPE_X, top, PIPE_S), Vector3(PIPE_X, top, PIPE_S))
	_pipe(Vector3(-DECK_X[1], DECK_H, DECK_Z), Vector3(DECK_X[1], DECK_H, DECK_Z))
	_pipe(Vector3(TABLE_X[1], TABLE_H, -TABLE_Z), Vector3(TABLE_X[1], TABLE_H, TABLE_Z))
	for k: Array in KICKERS:
		_pipe(Vector3(float(k[0]), KICK_H, float(k[2]) - KICK_W), Vector3(float(k[0]), KICK_H, float(k[2]) + KICK_W), 0.15)


## The show's name painted on the funbox deck and the half-pipe's bottom.
func _paint() -> void:
	var flat := Basis(Vector3.RIGHT, -PI * 0.5)
	_label(self, "BIG AIR", 0.03, Color.WHITE, Transform3D(flat, Vector3(0, BOX_H + 0.06, 3.2)), NAVY, 200)
	_label(self, "CHANNEL G", 0.02, NAVY, Transform3D(flat, Vector3(0, 0.06, (PIPE_FLAT.x + PIPE_FLAT.y) * 0.5)), Color.WHITE, 200)


## The boards round the park: invisible tall walls (nobody flies out), ad
## boards in the show's colours with clear screens on top.
func _boards() -> void:
	var walls := [[Vector3(0, 0, -HALF.y), Vector3(HALF.x * 2 + 4, 0, 2), Basis()],
		[Vector3(0, 0, HALF.y), Vector3(HALF.x * 2 + 4, 0, 2), Basis(Vector3.UP, PI)],
		[Vector3(-HALF.x, 0, 0), Vector3(2, 0, HALF.y * 2), Basis(Vector3.UP, -PI * 0.5)],
		[Vector3(HALF.x, 0, 0), Vector3(2, 0, HALF.y * 2), Basis(Vector3.UP, PI * 0.5)]]
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.8, 0.9, 1.0, 0.12)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.roughness = 0.05
	var ads := [["BIG AIR INVITATIONAL", PURPLE, Color.WHITE], ["CHANNEL G SPORTS", NAVY, GOLD], ["LIVE", Color("e8242e"), Color.WHITE],
		["G-KART", GOLD, NAVY], ["BIG AIR", PINK, Color.WHITE], ["CHANNEL G", Color("2fbf71"), Color.WHITE]]
	var n := 0
	for w: Array in walls:
		var c: Vector3 = w[0]
		var s: Vector3 = w[1]
		var out := Vector3(signf(c.x), 0, signf(c.z))
		var body := _box(c + out + Vector3.UP * WALL_H * 0.5, Vector3(s.x, WALL_H, s.z), _toon(Color.WHITE), "wall")
		body.visible = false
		(body.get_child(0) as StaticBody3D).physics_material_override = ArenaNets._bouncy(0.4)
		var length := s.x if s.x > s.z else s.z
		var b: Basis = w[2]                 # (faces into the park: its +z points in)
		var along := b.x
		var count := int(length / 12.0)
		for k in count:
			var mid := c + along * ((k + 0.5) * length / count - length * 0.5) + out * 0.3
			var ad: Array = ads[n % ads.size()]
			n += 1
			var board := Toon.add(self, Toon.box(Vector3(length / count - 0.15, BOARD_H, 0.5)), _toon(ad[1], 2.0), Transform3D(b, mid + Vector3.UP * BOARD_H * 0.5))
			board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_label(self, ad[0], 0.0075, ad[2], Transform3D(b, mid + Vector3.UP * BOARD_H * 0.5 + b.z * 0.27), Color(ad[1]).darkened(0.5), 160)
		_box(c + out * 0.3 + Vector3.UP * (BOARD_H + 0.06), Vector3(s.x if s.x > s.z else 0.6, 0.12, s.z if s.z > s.x else 0.6), _toon(CREAM, 0.0))
		var g := Toon.add(self, Toon.box(Vector3(length, GLASS_H, 0.08)), glass, Transform3D(b, c + out * 0.3 + Vector3.UP * (BOARD_H + GLASS_H * 0.5 + 0.1)))
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Crowd stands behind the north and south boards: rows of seats climbing
## away, packed with fans (two MultiMeshes: bodies and heads).
func _stands() -> void:
	var fans: Array[Transform3D] = []
	var cols: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var shirt := [PINK, GOLD, Color("3a7bd5"), CREAM, Color("2fbf71"), PURPLE, Color("ff7a1a"), Color("e8242e")]
	var rows := 10
	for side: float in [-1.0, 1.0]:
		var face := Basis(Vector3.UP, 0.0 if side < 0 else PI)   # (+z looks into the park)
		for r in rows:
			var z0 := side * (HALF.y + 3.0 + r * 1.5)
			var y := 1.2 + r * 0.7
			var seat := NAVY.lightened(0.1) if r % 2 == 0 else Color("3b2f5c")
			_box(Vector3(0, y * 0.5, z0 + side * 0.75), Vector3(HALF.x * 2 - 20, y, 1.5), _toon(seat, 0.0, 0.1))
			var x := -HALF.x + 12.0
			while x < HALF.x - 12.0:
				if rng.randf() < 0.62:
					fans.append(Transform3D(face, Vector3(x + rng.randf_range(-0.3, 0.3), y, z0 + side * 0.7)))
					cols.append(shirt[rng.randi() % shirt.size()])
				x += 1.3
		# The back wall, with the show's name in lights.
		var back := side * (HALF.y + 3.0 + rows * 1.5 + 0.5)
		_box(Vector3(0, 6.5, back), Vector3(HALF.x * 2 - 20, 13.0, 1.0), _toon(Color("1c1f2e"), 0.0))
		_label(self, "THE BIG AIR INVITATIONAL", 0.05, GOLD, Transform3D(face, Vector3(0, 10.2, back - side * 0.55)), Color("1b1b40"), 160)
	_crowd(fans, cols)


func _crowd(at: Array[Transform3D], cols: Array[Color]) -> void:
	var body := CapsuleMesh.new()
	body.radius = 0.28
	body.height = 0.95
	var head := SphereMesh.new()
	head.radius = 0.22
	head.height = 0.44
	var skin := [Color("f2c9a0"), Color("c68a5c"), Color("8d5a3b"), Color("ffd9b8"), Color("a86f48")]
	var rng := RandomNumberGenerator.new()
	rng.seed = at.size()
	for part in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = body if part == 0 else head
		mm.instance_count = at.size()
		for k in at.size():
			var bob := Vector3.UP * (0.55 if part == 0 else 1.2)
			mm.set_instance_transform(k, Transform3D(at[k].basis, at[k].origin + bob))
			mm.set_instance_color(k, cols[k] if part == 0 else skin[rng.randi() % skin.size()])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Fans" + ("Bodies" if part == 0 else "Heads")
		mmi.multimesh = mm
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


## The judges' table on a riser behind the west boards: three judges holding
## up score cards.
func _judges() -> void:
	var x := -HALF.x - 5.0
	var face := Basis(Vector3.UP, -PI * 0.5)    # (looking east, into the park)
	_box(Vector3(x - 1.0, 1.5, 0), Vector3(8.0, 3.0, 22.0), _toon(Color("3b2f5c"), 2.0))
	_box(Vector3(x + 1.6, 3.9, 0), Vector3(1.4, 1.8, 20.0), _toon(PURPLE, 2.0))
	_label(self, "JUDGES", 0.012, GOLD, Transform3D(face, Vector3(x + 2.32, 3.9, 0)), Color("1b1b40"), 160)
	var fans: Array[Transform3D] = []
	var cols: Array[Color] = []
	for k in 3:
		var z := (k - 1) * 5.0
		fans.append(Transform3D(face, Vector3(x - 0.2, 3.0, z)))
		cols.append(CREAM)
		var card := Toon.add(self, Toon.box(Vector3(0.06, 1.0, 1.4)), _toon(Color.WHITE, 2.0), Transform3D(Basis(), Vector3(x + 0.8, 5.6, z)))
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_label(self, ["9.5", "9.0", "10"][k], 0.009, NAVY, Transform3D(face, Vector3(x + 0.84, 5.6, z)), Color.WHITE, 120)
	_crowd_small(fans, cols)


## A few people (judges, commentators): bigger than the crowd fans.
func _crowd_small(at: Array[Transform3D], cols: Array[Color]) -> void:
	for k in at.size():
		var p := at[k]
		Toon.add(self, Toon.capsule(0.45, 1.5), _toon(cols[k], 2.0), Transform3D(p.basis, p.origin + Vector3.UP * 0.75))
		Toon.add(self, Toon.ball(0.36, 10, 14), _toon(Color("f2c9a0"), 2.0), Transform3D(p.basis, p.origin + Vector3.UP * 1.85))


## The commentary box: a glass-fronted booth over the middle of the south
## stand, two commentators in headsets.
func _commentary() -> void:
	var z := HALF.y + 8.0
	var y := 8.5
	var face := Basis(Vector3.UP, PI)
	_box(Vector3(0, y, z + 1.0), Vector3(22.0, 5.0, 8.0), _toon(CREAM, 2.0))
	_box(Vector3(0, y + 0.4, z - 3.02), Vector3(19.0, 2.6, 0.1), _glow(Color(0.55, 0.75, 1.0), 0.9))
	_box(Vector3(0, y + 2.9, z + 1.0), Vector3(23.0, 0.6, 9.0), _toon(PURPLE, 2.0))
	_label(self, "CHANNEL G SPORTS", 0.014, GOLD, Transform3D(face.rotated(Vector3.UP, PI), Vector3(0, y - 1.8, z - 3.1)), Color("1b1b40"), 160)
	var who: Array[Transform3D] = [Transform3D(face, Vector3(-3.5, y - 1.6, z - 1.5)), Transform3D(face, Vector3(3.5, y - 1.6, z - 1.5))]
	_crowd_small(who, [Color("2f6bd8"), PINK])


## The live screen on the east side: a big frame on legs, showing the TV
## feed (whoever's got the most air, or the action).
func _live_screen() -> void:
	_screen = LiveScreen.new()
	_screen.name = "LiveScreen"
	_screen.position = Vector3(HALF.x + 6.0, 10.0, 0)
	_screen.rotation.y = -PI * 0.5
	add_child(_screen)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(HALF.x + 6.5, 4.0, s * 10.0), Vector3(1.0, 8.0, 1.0), _toon(Color("2a2a32"), 2.0))


## TV camera cranes: a weighted base (solid), a post and a long arm swung
## out over the park with a camera on the end.
func _cranes() -> void:
	var dark := _toon(Color("2a2a32"), 2.0, 0.4)
	for i in CRANES.size():
		var p: Vector2 = CRANES[i]
		var root := Node3D.new()
		root.name = "Crane%d" % i
		root.position = Vector3(p.x, 0, p.y)
		var look := -Vector2(p.x, p.y).normalized()
		root.rotation.y = atan2(-look.x, -look.y)   # (-z of the root points at the middle)
		add_child(root)
		_box(Vector3(0, 0.6, 0), Vector3(2.4, 1.2, 2.4), _toon(Color("3b2f5c"), 2.0), "wall", root)
		_box(Vector3(0, 3.6, 0), Vector3(0.5, 5.0, 0.5), dark, "", root)
		var arm := Node3D.new()
		arm.position = Vector3(0, 6.2, 0)
		arm.rotation.x = 0.28
		root.add_child(arm)
		_box(Vector3(0, 0, -3.0), Vector3(0.35, 0.35, 12.0), dark, "", arm)
		_box(Vector3(0, 0, 3.4), Vector3(1.0, 1.0, 1.4), _toon(PINK, 2.0), "", arm)   # (counterweight)
		_box(Vector3(0, -0.5, -9.3), Vector3(0.7, 0.8, 1.2), dark, "", arm)
		_box(Vector3(0, -0.02, -9.0), Vector3(0.3, 0.2, 0.05), _glow(Color(1.0, 0.15, 0.2), 1.6), "", arm)


## Floodlight towers at the four corners (outside the boards), and lamps
## along the stands.
func _lights() -> void:
	var dark := _toon(Color("2a2a32"), 2.0)
	var lamp := _glow(Color(1.0, 0.97, 0.85), 1.6)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at := Vector3(c.x * (HALF.x + 8.0), 0, c.y * (HALF.y + 8.0))
		_box(at + Vector3.UP * 14.0, Vector3(1.2, 28.0, 1.2), dark)
		var head := Node3D.new()
		head.position = at + Vector3.UP * 28.5
		head.rotation.y = atan2(c.x, c.y)
		add_child(head)
		_box(Vector3.ZERO, Vector3(8.0, 4.0, 0.8), dark, "", head)
		for k in 6:
			_box(Vector3(-3.0 + (k % 3) * 3.0, 1.0 - floorf(k / 3.0) * 2.0, -0.45), Vector3(1.0, 1.0, 0.2), lamp, "", head)
	for p: Vector2 in [Vector2(-50, 0), Vector2(0, -40), Vector2(50, 0), Vector2(0, 40), Vector2(0, 0)]:
		var o := OmniLight3D.new()
		o.position = Vector3(p.x, 14.0, p.y)
		o.light_energy = 0.35
		o.omni_range = 45.0
		o.omni_attenuation = 0.9
		o.light_color = Color(0.95, 0.9, 1.0)
		add_child(o)


# --- Moving parts ----------------------------------------------------------------------

## Passing a puck knocks it along.
func item_touch(p: Vector3) -> bool:
	if _race and _race.get("hockey"):
		_race.get("hockey").call("knock", p, 2.4, 22.0)
	return false


func item_blast(p: Vector3, radius: float) -> void:
	if _race and _race.get("hockey"):
		_race.get("hockey").call("knock", p, radius, 34.0)


## The big screen: a live TV feed (its own camera) of whoever has been in the
## air longest right now, else it cuts round the karts every few seconds.
class LiveScreen extends Node3D:
	const SCREEN := Vector2(24.0, 13.5)
	const RES := Vector2i(480, 270)
	var race: Node
	var _vp: SubViewport
	var _cam: Camera3D
	var _caption: Label
	var _target: Node3D
	var _air := {}
	var _hold := 0.0
	var _next := 0
	var _cam_pos := Vector3.ZERO
	var _snap := true

	func _ready() -> void:
		_vp = SubViewport.new()
		_vp.size = RES
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_vp)
		_cam = Camera3D.new()
		_cam.fov = 50.0
		_cam.current = true
		_vp.add_child(_cam)
		var bar := ColorRect.new()
		bar.color = Color(0.1, 0.05, 0.25, 0.85)
		bar.position = Vector2(0, RES.y - 48)
		bar.size = Vector2(RES.x, 48)
		_vp.add_child(bar)
		_caption = Label.new()
		_caption.position = Vector2(14, RES.y - 44)
		_caption.add_theme_font_size_override("font_size", 28)
		_caption.add_theme_color_override("font_color", Color("ffd23f"))
		_vp.add_child(_caption)
		var live := Label.new()
		live.text = "● LIVE"
		live.position = Vector2(12, 8)
		live.add_theme_font_size_override("font_size", 20)
		live.add_theme_color_override("font_color", Color("ff4a4a"))
		_vp.add_child(live)
		var screen_mat := StandardMaterial3D.new()
		screen_mat.albedo_texture = _vp.get_texture()
		screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var frame := Toon.mat(Color("1c1f2e"), 3.0, 0.3)
		Toon.add(self, Toon.box(Vector3(SCREEN.x + 1.2, SCREEN.y + 1.2, 0.8)), frame, Transform3D(Basis(), Vector3(0, 0, -0.45)))
		Toon.add(self, Toon.box(Vector3(SCREEN.x + 1.6, 0.5, 1.0)), Toon.mat(Color("ffd23f"), 2.0, 0.4, 0.6), Transform3D(Basis(), Vector3(0, SCREEN.y * 0.5 + 0.85, -0.45)))
		var q := QuadMesh.new()
		q.size = SCREEN
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = screen_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	func _process(delta: float) -> void:
		if race == null:
			return
		var karts: Array = race.get("karts")
		if karts.is_empty():
			return
		# Who's flying, and for how long.
		var best: Kart = null
		var best_air := 0.45
		for k: Kart in karts:
			_air[k] = float(_air.get(k, 0.0)) + delta if k.airborne else 0.0
			if float(_air[k]) > best_air:
				best_air = float(_air[k])
				best = k
		_hold -= delta
		if best and best != _target:
			_cut(best)
			_hold = 2.0
		elif _hold <= 0.0 or _target == null:
			_next = (_next + 1) % karts.size()
			_cut(karts[_next])
			_hold = 4.0
		var k := _target as Kart
		var name_text := ""
		if k and k.driver and race.has_method("player_name"):
			name_text = str(race.call("player_name", k))
		if name_text == "" and k and k.has_meta("def"):
			name_text = (k.get_meta("def") as CharacterDef).display_name
		_caption.text = ("BIG AIR!  " if best_air > 0.45 and best == k else "") + name_text.to_upper()
		# The camera: beside and a little ahead, looking back at them.
		var fwd := -_target.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
		var want := _target.global_position + fwd * 6.0 + fwd.cross(Vector3.UP) * 2.5 + Vector3.UP * 2.2
		_cam_pos = want if _snap else _cam_pos.lerp(want, minf(delta * 4.0, 1.0))
		_snap = false
		_cam.global_position = _cam_pos
		if _cam_pos.distance_to(_target.global_position) > 0.5:
			_cam.look_at(_target.global_position + Vector3.UP * 0.9, Vector3.UP)

	func _cut(t: Node3D) -> void:
		_target = t
		_snap = true
