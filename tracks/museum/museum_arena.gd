class_name MuseumArena
extends Track
## Battle arena (every battle game): Project Echo's museum, in Echo's glossy
## Frutiger Aero look (the shaders copied into tracks/heist/echo). Five rooms
## joined by doorways:
## - the Atrium in the middle, under a glass skylight: the loot starts on the
##   pedestal there, and four pillars hold the roof up,
## - the Painting Gallery (north): free-standing panels hung with paintings
##   to weave between,
## - the Sculpture Hall (south): statues on plinths and glass cases,
## - the Gem Vault (west): gem cases and two laser gates across the room that
##   blink on and off (touch a lit one and you spin out),
## - the Space Hall (east): a slow turntable round a meteorite that carries
##   you (and the pucks) round with it, planets hung from the ceiling.
## Kart Hockey's nets sit in the four corners (only for hockey); everyone
## starts in front of them.
##
## Layout approved by the user (overhead map, 2026-12-07); the nets went in
## the corners afterwards, and the corner glass cases moved out of their way.
## Positions in metres: x across (west -, east +), z down the map (north -,
## south +). The building is 180 x 120, square cornered.

const WALL := preload("res://tracks/heist/echo/aero_wall.gdshader")
const TILES := preload("res://tracks/heist/echo/aero_floor.gdshader")
const SURFACE := preload("res://tracks/heist/echo/aero_surface.gdshader")

const HALF := Vector2(90, 60)
const WALL_H := 16.0
const INNER_H := 9.0
const WALL_T := 2.0
const INK := 3.0
const AQUA := Color(0.25, 0.85, 0.95)
const WHITE := Color(0.96, 1.0, 1.0)
const GOLD := Color(1.0, 0.76, 0.2)
const GEMS := [Color(1.0, 0.8, 0.2), Color(0.3, 0.85, 0.45), Color(0.9, 0.15, 0.25), Color(0.55, 0.4, 0.95), Color(0.25, 0.8, 0.95)]
## The inner walls: [from, to] (gaps between them are the doorways).
const INNER_WALLS := [
	[Vector2(-35, -60), Vector2(-35, -44)], [Vector2(-35, -30), Vector2(-35, -8)], [Vector2(-35, 8), Vector2(-35, 30)], [Vector2(-35, 44), Vector2(-35, 60)],
	[Vector2(35, -60), Vector2(35, -44)], [Vector2(35, -30), Vector2(35, -8)], [Vector2(35, 8), Vector2(35, 30)], [Vector2(35, 44), Vector2(35, 60)],
	[Vector2(-35, -25), Vector2(-8, -25)], [Vector2(8, -25), Vector2(35, -25)],
	[Vector2(-35, 25), Vector2(-8, 25)], [Vector2(8, 25), Vector2(35, 25)]]
const PILLARS := [Vector2(-21, -14), Vector2(21, -14), Vector2(-21, 14), Vector2(21, 14)]
const PILLAR := 4.0
const PEDESTAL_R := 6.0
const SKYLIGHT := Rect2(-20, -15, 40, 30)
## The gallery's free-standing panels (top-left corner, size).
const PANELS := [Rect2(-26, -50, 14, 1.6), Rect2(-7, -40, 14, 1.6), Rect2(12, -50, 14, 1.6), Rect2(-26, -35, 10, 1.6), Rect2(16, -35, 10, 1.6)]
const PANEL_H := 6.0
const PLINTHS := [Vector2(-22, 36), Vector2(0, 48), Vector2(22, 36)]
const PLINTH_R := 3.0
## Glass cases: centre, size (x, z).
const CASES := [
	# (Against the walls, or well clear of them: a gap a kart can just
	# squeeze into is where CPUs got stuck.)
	# Sculpture Hall: along the south wall, two of them tucked into its corners.
	[Vector2(-12, 58), Vector2(8, 4)], [Vector2(12, 58), Vector2(8, 4)], [Vector2(-30.4, 58), Vector2(8, 4)], [Vector2(30.4, 58), Vector2(8, 4)],
	# Gem Vault
	[Vector2(-49, -57), Vector2(6, 6)], [Vector2(-49, 57), Vector2(6, 6)], [Vector2(-63, 0), Vector2(6, 6)], [Vector2(-87, -11), Vector2(6, 6)], [Vector2(-87, 11), Vector2(6, 6)],
	# Space Hall
	[Vector2(47, -57), Vector2(6, 6)], [Vector2(47, 57), Vector2(6, 6)]]
## Laser gates across the Gem Vault: z, and the x span.
const LASERS := [-22.0, 22.0]
const LASER_X := Vector2(-90, -35)
const LASER_ON := 2.2
const LASER_OFF := 1.8
const LASER_WARN := 0.5        # flickers this long before it lights
const TURNTABLE := Vector2(62, 0)
const TURNTABLE_R := 17.0
const TURN_SPEED := 0.32       # radians a second (anticlockwise from above)
const METEORITE_R := 4.0
const ITEM_SPOTS := [Vector2(0, -20), Vector2(0, 20), Vector2(-27.5, 0), Vector2(27.5, 0), Vector2(0, -44.5),
	Vector2(0, 54.5), Vector2(-62.5, -32.5), Vector2(-62.5, 32.5), Vector2(61.5, -28.5), Vector2(61.5, 28.5)]

var nets: Array[Transform3D] = []
## Kart Hockey's nets (built only for hockey; null otherwise).
var arena_nets: ArenaNets
var _race: Node
var _mats := {}
var _t := 0.0
var _lasers: Array[Node3D] = []      # the beams of each gate
var _laser_lit: Array[bool] = []
var _laser_cool := {}                # Kart -> seconds
var _table: Node3D


func _init() -> void:
	road_width = 30.0
	line_margin = 6.0
	# (No road here: a loop through the doorways so the race has a line to measure.)
	control_points = [[-60, 0, -40, 0], [60, 0, -40, 0], [60, 0, 40, 0], [-60, 0, 40, 0]]


func build() -> void:
	_sample()
	_place_nets()
	_environment()
	_floors()
	_walls()
	_atrium()
	_gallery()
	_sculptures()
	_cases()
	_vault()
	_space_hall()
	_lights()
	if str(get_meta("battle_rules", "hockey")) == "hockey":
		arena_nets = ArenaNets.make(self, nets)
		arena_nets.fill_corners()


func attach(race: Node) -> void:
	_race = race


func wall_outlines() -> Array[PackedVector2Array]:
	return [PackedVector2Array([Vector2(-HALF.x, -HALF.y), Vector2(HALF.x, -HALF.y), Vector2(HALF.x, HALF.y), Vector2(-HALF.x, HALF.y)])]


func item_spots() -> Array:
	var out: Array = []
	for s: Vector2 in ITEM_SPOTS:
		out.append(Vector3(s.x, 0.0, s.y))
	return out


func battle_spawn(team: int, idx: int, teams := 4) -> Transform3D:
	return ArenaNets.spawn(nets, team, idx, teams)


func puck_spots() -> Array:
	return [Vector2.ZERO, Vector2(-50, 10), Vector2(50, -32)]


func faceoff_spots() -> Array:
	return [Vector2.ZERO, Vector2(-50, 10), Vector2(50, -32), Vector2(-50, -36), Vector2(50, 34)]


func loot_spot() -> Vector3:
	return Vector3.ZERO


func loot_model() -> Node3D:
	return LootModel.make()


func loot_name() -> String:
	return "the golden mask"


func loot_title() -> String:
	return "Grab the Mask"


func _place_nets() -> void:
	nets = ArenaNets.corners(HALF)


# --- Helpers ---------------------------------------------------------------------------

func _toon(c: Color, outline := INK, rim := 0.6) -> Material:
	var key := "%s|%.1f|%.1f" % [c.to_html(), outline, rim]
	if not _mats.has(key):
		_mats[key] = Toon.mat(c, outline, rim)
	return _mats[key]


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


func _glass(c: Color, alpha := 0.2) -> StandardMaterial3D:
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


func _cylinder(base: Vector3, radius: float, height: float, mat: Material, surface := "", segs := 24) -> MeshInstance3D:
	var mi := Toon.add(self, Toon.tube(radius, radius, height, segs), mat, Transform3D(Basis(), base + Vector3.UP * height * 0.5))
	if surface != "":
		var c := CylinderShape3D.new()
		c.radius = radius
		c.height = height
		_solid(mi, c, surface)
	return mi


static func _v(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


# --- The building ----------------------------------------------------------------------

func _environment() -> void:
	var p := get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.03, 0.16, 0.3)
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.78, 0.88, 1.0)
			env.ambient_light_energy = 0.7
			env.glow_enabled = true
			env.glow_intensity = 0.35
			env.glow_bloom = 0.0
			env.glow_hdr_threshold = 1.2
		elif n is DirectionalLight3D:
			# Daylight through the atrium's skylight (kept steep: a low light
			# grazes the karts' round shapes and their shadows go blocky).
			var sun := n as DirectionalLight3D
			sun.light_color = Color(1.0, 0.97, 0.9)
			sun.light_energy = 0.35
			sun.rotation_degrees = Vector3(-65, 30, 0)


## One flat floor body everywhere (it's all drivable), and each room's own
## floor on top: tiles in the Atrium, wood in the Gallery, stone in the
## Sculpture Hall, steel plate in the Vault, starry carpet in the Space Hall.
func _floors() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.set_meta("surface", "road")
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(cs)
	add_child(floor_body)
	_box(Vector3(0, -0.5, 0), Vector3(HALF.x * 2 + WALL_T * 2, 1.0, HALF.y * 2 + WALL_T * 2), _toon(Color(0.2, 0.3, 0.4), 0.0))
	for r: Array in [[Rect2(-35, -25, 70, 50), -1, Color.WHITE],
			[Rect2(-35, -60, 70, 35), 1, Color(0.78, 0.56, 0.36)],
			[Rect2(-35, 25, 70, 35), 5, Color(0.82, 0.8, 0.74)],
			[Rect2(-90, -60, 55, 120), 4, Color(0.55, 0.66, 0.78)],
			[Rect2(35, -60, 55, 120), 2, Color(0.34, 0.26, 0.56)]]:
		var rect: Rect2 = r[0]
		var mat: Material
		if int(r[1]) < 0:
			mat = _shader(TILES)
		else:
			mat = _shader(SURFACE, {"base": r[2], "pattern": int(r[1]), "rect": Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y)})
		_box(_v(rect.get_center(), 0.01), Vector3(rect.size.x, 0.02, rect.size.y), mat)


func _walls() -> void:
	var wall := _shader(WALL, {"wall_scale": 2.7})
	var skirt := _toon(WHITE, 0.0)
	var aqua := _glow(AQUA, 1.5)
	# The outside walls (square corners), glossy Echo swooshes.
	for w: Array in [[Vector3(0, WALL_H * 0.5, -HALF.y - WALL_T * 0.5), Vector3(HALF.x * 2 + WALL_T * 2, WALL_H, WALL_T)],
			[Vector3(0, WALL_H * 0.5, HALF.y + WALL_T * 0.5), Vector3(HALF.x * 2 + WALL_T * 2, WALL_H, WALL_T)],
			[Vector3(-HALF.x - WALL_T * 0.5, WALL_H * 0.5, 0), Vector3(WALL_T, WALL_H, HALF.y * 2)],
			[Vector3(HALF.x + WALL_T * 0.5, WALL_H * 0.5, 0), Vector3(WALL_T, WALL_H, HALF.y * 2)]]:
		var mi := _box(w[0], w[1], wall, "wall")
		(mi.get_child(0) as StaticBody3D).physics_material_override = ArenaNets._bouncy(0.4)
	for w: Array in [[Vector3(0, 0.3, -HALF.y + 0.15), Vector3(HALF.x * 2, 0.6, 0.3)], [Vector3(0, 0.3, HALF.y - 0.15), Vector3(HALF.x * 2, 0.6, 0.3)],
			[Vector3(-HALF.x + 0.15, 0.3, 0), Vector3(0.3, 0.6, HALF.y * 2)], [Vector3(HALF.x - 0.15, 0.3, 0), Vector3(0.3, 0.6, HALF.y * 2)]]:
		_box(w[0], w[1], skirt)
		var g: Vector3 = w[1]
		_box((w[0] as Vector3) + Vector3.UP * 0.35, Vector3(maxf(g.x, 0.32), 0.1, maxf(g.z, 0.32)), aqua)
	# The inner walls between the rooms, with a glowing cornice on top.
	for seg: Array in INNER_WALLS:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var c := (a + b) * 0.5
		var size := Vector3(absf(b.x - a.x) + 1.2, INNER_H, absf(b.y - a.y) + 1.2)
		var mi := _box(_v(c, INNER_H * 0.5), size, wall, "wall")
		(mi.get_child(0) as StaticBody3D).physics_material_override = ArenaNets._bouncy(0.4)
		_box(_v(c, INNER_H + 0.15), size + Vector3(0.3, 0.3, 0.3), _toon(WHITE, 2.0))
		_box(_v(c, 0.3), size + Vector3(0.2, -INNER_H + 0.6, 0.2), skirt)
	# The ceiling: glossy white, with the skylight's hole over the atrium.
	var ceil_mat := StandardMaterial3D.new()
	ceil_mat.albedo_color = Color(0.8, 0.93, 1.0)
	ceil_mat.roughness = 0.15
	var y := WALL_H + 0.5
	var full := Rect2(-HALF.x - 2, -HALF.y - 2, HALF.x * 2 + 4, HALF.y * 2 + 4)
	for r: Rect2 in [Rect2(full.position.x, full.position.y, full.size.x, SKYLIGHT.position.y - full.position.y),
			Rect2(full.position.x, SKYLIGHT.end.y, full.size.x, full.end.y - SKYLIGHT.end.y),
			Rect2(full.position.x, SKYLIGHT.position.y, SKYLIGHT.position.x - full.position.x, SKYLIGHT.size.y),
			Rect2(SKYLIGHT.end.x, SKYLIGHT.position.y, full.end.x - SKYLIGHT.end.x, SKYLIGHT.size.y)]:
		var mi := _box(_v(r.get_center(), y), Vector3(r.size.x, 1.0, r.size.y), ceil_mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The skylight: bright sky through glass panes on a white frame.
	var sky := _box(_v(SKYLIGHT.get_center(), y + 3.0), Vector3(SKYLIGHT.size.x, 0.2, SKYLIGHT.size.y), _glow(Color(0.72, 0.92, 1.0), 1.35))
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 5:
		var x := SKYLIGHT.position.x + SKYLIGHT.size.x * k / 4.0
		var bar := _box(Vector3(x, y + 1.0, 0), Vector3(0.6, 0.6, SKYLIGHT.size.y), _toon(WHITE, 0.0))
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 4:
		var z := SKYLIGHT.position.y + SKYLIGHT.size.y * k / 3.0
		var bar := _box(Vector3(0, y + 1.0, z), Vector3(SKYLIGHT.size.x, 0.6, 0.6), _toon(WHITE, 0.0))
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _lights() -> void:
	var lamp := _glow(Color(0.85, 0.97, 1.0), 1.3)
	var ring := _glow(AQUA, 1.2)
	for p: Vector2 in [Vector2(-62, -40), Vector2(-62, 40), Vector2(62, -40), Vector2(62, 40), Vector2(0, -42), Vector2(0, 42), Vector2(-62, 0), Vector2(0, 0)]:
		var at := _v(p, WALL_H - 0.05)
		if not SKYLIGHT.has_point(p):
			var disc := Toon.add(self, Toon.tube(1.6, 1.6, 0.05, 24), lamp, Transform3D(Basis(), at))
			disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var rim := Toon.add(self, Toon.tube(1.9, 1.9, 0.04, 24), ring, Transform3D(Basis(), at + Vector3.UP * 0.02))
			rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var l := OmniLight3D.new()
		l.position = at + Vector3.DOWN * 2.0
		l.light_color = Color(0.92, 0.98, 1.0)
		l.light_energy = 1.1
		l.omni_range = 42.0
		l.omni_attenuation = 0.8
		add_child(l)
	# Daylight pouring down through the skylight.
	var sun := SpotLight3D.new()
	sun.position = Vector3(0, WALL_H + 2.0, 0)
	sun.rotation_degrees = Vector3(-90, 0, 0)
	sun.spot_range = 30.0
	sun.spot_angle = 48.0
	sun.light_energy = 3.0
	sun.light_color = Color(1.0, 0.97, 0.88)
	add_child(sun)


# --- Rooms -----------------------------------------------------------------------------

## The atrium: the golden pedestal the loot starts on (a flat dais you drive
## over), four white pillars, and a planter under each.
func _atrium() -> void:
	_cylinder(Vector3(0, 0.0, 0), PEDESTAL_R + 0.6, 0.06, _toon(WHITE, 0.0))
	_cylinder(Vector3(0, 0.0, 0), PEDESTAL_R, 0.1, _toon(GOLD, 0.0, 0.9))
	_cylinder(Vector3(0, 0.0, 0), 2.0, 0.12, _toon(Color(0.88, 0.62, 0.05), 0.0, 0.9))
	for p: Vector2 in PILLARS:
		var mi := _box(_v(p, WALL_H * 0.5), Vector3(PILLAR, WALL_H, PILLAR), _toon(WHITE, 2.0, 0.8), "wall")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_box(_v(p, 0.5), Vector3(PILLAR + 0.8, 1.0, PILLAR + 0.8), _toon(Color(0.78, 0.9, 1.0), 2.0))
		_box(_v(p, 0.9), Vector3(PILLAR + 0.9, 0.12, PILLAR + 0.9), _glow(AQUA, 1.4))
		_box(_v(p, WALL_H - 0.6), Vector3(PILLAR + 1.0, 1.2, PILLAR + 1.0), _toon(Color(0.78, 0.9, 1.0), 2.0))


## The painting gallery: free-standing panels, a painting on each face.
func _gallery() -> void:
	var panel := _toon(Color(0.98, 0.96, 0.92), 2.5)
	var frame := _toon(GOLD, 2.0, 0.7)
	var n := 0
	for r: Rect2 in PANELS:
		_box(_v(r.get_center(), PANEL_H * 0.5), Vector3(r.size.x, PANEL_H, r.size.y), panel, "wall")
		_box(_v(r.get_center(), PANEL_H + 0.1), Vector3(r.size.x + 0.4, 0.2, r.size.y + 0.4), _glow(AQUA, 1.3))
		for s: float in [-1.0, 1.0]:
			var count := maxi(1, floori(r.size.x / 6.0))
			for k in count:
				var x := r.position.x + r.size.x * (k + 0.5) / count
				var z := r.get_center().y + s * (r.size.y * 0.5 + 0.06)
				var basis := Basis.looking_at(Vector3(0, 0, s), Vector3.UP)
				var at := Vector3(x, 3.2, z)
				Toon.add(self, Toon.box(Vector3(4.4, 3.0, 0.12)), frame, Transform3D(basis, at))
				_painting(Transform3D(basis, at + Vector3(0, 0, s) * 0.08), n)
				n += 1
	# Big paintings on the gallery's north wall too.
	for x: float in [-24.0, 0.0, 24.0]:
		var basis := Basis.looking_at(Vector3(0, 0, 1), Vector3.UP)
		var at := Vector3(x, 6.0, -HALF.y + 0.1)
		Toon.add(self, Toon.box(Vector3(9.0, 6.0, 0.12)), frame, Transform3D(basis, at))
		_painting(Transform3D(basis.scaled(Vector3(2.1, 2.1, 1.0)), at + Vector3(0, 0, 0.08)), n)
		n += 1


## A simple bright painting: sky, hills and a sun (or a moon at night).
func _painting(xf: Transform3D, n: int) -> void:
	var sky := _toon([Color(0.35, 0.7, 1.0), Color(1.0, 0.6, 0.4), Color(0.12, 0.2, 0.45), Color(0.55, 0.85, 0.75)][n % 4], 0.0)
	var hill := _toon([Color(0.35, 0.78, 0.2), Color(0.3, 0.55, 0.3), Color(0.2, 0.75, 0.6), Color(0.9, 0.75, 0.35)][n % 4], 0.0)
	var dot := _toon([Color(1.0, 0.9, 0.4), Color(1.0, 1.0, 1.0), Color(0.95, 0.4, 0.5), Color(1.0, 0.55, 0.2)][n % 4], 0.0)
	Toon.add(self, Toon.box(Vector3(3.8, 2.4, 0.04)), sky, xf)
	Toon.add(self, Toon.ball(1.4, 8, 16), hill, xf * Transform3D(Basis().scaled(Vector3(1.3, 0.45, 0.02)), Vector3(-0.6, -1.0, 0.03)))
	Toon.add(self, Toon.ball(0.35, 8, 12), dot, xf * Transform3D(Basis().scaled(Vector3(1, 1, 0.05)), Vector3(1.1, 0.5, 0.04)))


## The sculpture hall: three statues on round plinths.
func _sculptures() -> void:
	var stone := _toon(Color(0.95, 0.93, 0.88), 2.5)
	for i in PLINTHS.size():
		var p: Vector2 = PLINTHS[i]
		_cylinder(_v(p), PLINTH_R, 1.6, _toon(WHITE, 2.0), "wall")
		_cylinder(_v(p, 1.6), PLINTH_R + 0.2, 0.12, _glow(AQUA, 1.4))
		var top := _v(p, 1.72)
		match i:
			0:   # a big round head
				Toon.add(self, Toon.tube(1.0, 1.4, 1.2, 16), stone, Transform3D(Basis(), top + Vector3.UP * 0.6))
				Toon.add(self, Toon.ball(1.6, 12, 18), stone, Transform3D(Basis(), top + Vector3.UP * 2.6))
			1:   # a twisty abstract column of rings
				for k in 4:
					Toon.add(self, Toon.tube(1.3 - k * 0.2, 1.3 - k * 0.2, 0.7, 16), stone, Transform3D(Basis(Vector3.UP, k * 0.5).rotated(Vector3.RIGHT, 0.25 * (1 if k % 2 == 0 else -1)), top + Vector3.UP * (0.4 + k * 0.85)))
			_:   # a balancing egg on a cube
				Toon.add(self, Toon.box(Vector3(2.0, 2.0, 2.0)), stone, Transform3D(Basis(Vector3.UP, 0.6), top + Vector3.UP * 1.0))
				Toon.add(self, Toon.ball(1.0, 12, 18), _toon(GOLD, 2.0, 0.9), Transform3D(Basis().scaled(Vector3(1, 1.35, 1)), top + Vector3.UP * 3.3))


## Glass cases on white stands (solid), each with a treasure inside.
func _cases() -> void:
	var stand := _toon(WHITE, 2.0, 0.6)
	var glass := _glass(Color(0.75, 0.97, 1.0), 0.16)
	var n := 0
	for c: Array in CASES:
		var p: Vector2 = c[0]
		var s: Vector2 = c[1]
		_box(_v(p, 0.6), Vector3(s.x, 1.2, s.y), stand)
		var solid := _box(_v(p, 2.0), Vector3(s.x, 4.0, s.y), stand, "wall")   # (stand and glass: one solid block)
		solid.visible = false
		_box(_v(p, 1.25), Vector3(s.x + 0.1, 0.1, s.y + 0.1), _glow(AQUA, 1.4))
		var g := _box(_v(p, 2.6), Vector3(s.x - 0.3, 2.6, s.y - 0.3), glass)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var col: Color = GEMS[n % GEMS.size()]
		var gem := Toon.ball(0.8, 3, 6)
		for k in maxi(1, floori(s.x / 3.0)):
			var x := p.x - s.x * 0.5 + s.x * (k + 0.5) / maxf(1.0, floorf(s.x / 3.0))
			Toon.add(self, gem, _toon(col, 2.0, 1.0), Transform3D(Basis().scaled(Vector3(1, 1.3, 1)), Vector3(x, 2.3, p.y)))
		n += 1


## The gem vault's laser gates: an emitter post at each end and three red
## beams, lit in turn.
func _vault() -> void:
	var post := _toon(Color(0.2, 0.25, 0.32), 2.0)
	var red := _glow(Color(1.0, 0.12, 0.25), 2.2)
	for z: float in LASERS:
		for x: float in [LASER_X.x + 0.8, LASER_X.y - 0.8]:
			_box(Vector3(x, 1.8, z), Vector3(1.2, 3.6, 1.2), post)
			_box(Vector3(x, 3.7, z), Vector3(1.4, 0.2, 1.4), red)
		var beams := Node3D.new()
		beams.name = "Laser"
		add_child(beams)
		var length := LASER_X.y - LASER_X.x - 2.0
		for h: float in [0.6, 1.5, 2.4]:
			var b := Toon.add(beams, Toon.box(Vector3(length, 0.12, 0.12)), red, Transform3D(Basis(), Vector3((LASER_X.x + LASER_X.y) * 0.5, h, z)))
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# A dashed line on the floor shows where the gate is, lit or not.
		var dash := _toon(Color(0.9, 0.25, 0.3), 0.0)
		var x0 := LASER_X.x + 2.0
		while x0 < LASER_X.y - 2.0:
			_box(Vector3(x0 + 1.0, 0.03, z), Vector3(2.0, 0.02, 0.5), dash)
			x0 += 3.5
		_lasers.append(beams)
		_laser_lit.append(false)
	# A big vault door painted on the west wall, and a gem mosaic.
	var door := _cylinder(Vector3(-HALF.x + 0.3, 8.0, 0), 6.0, 0.3, _toon(Color(0.62, 0.7, 0.78), 2.0))
	door.rotation.z = PI * 0.5
	var wheel := _cylinder(Vector3(-HALF.x + 0.5, 8.0, 0), 1.6, 0.4, _toon(GOLD, 2.0, 0.9))
	wheel.rotation.z = PI * 0.5


## The space hall: the turntable round the meteorite, and planets hung up
## by the ceiling.
func _space_hall() -> void:
	_table = Node3D.new()
	_table.name = "Turntable"
	_table.position = _v(TURNTABLE)
	add_child(_table)
	Toon.add(_table, Toon.tube(TURNTABLE_R, TURNTABLE_R, 0.08, 48), _toon(Color(0.79, 0.72, 0.94), 0.0), Transform3D(Basis(), Vector3(0, 0.04, 0)))
	Toon.add(_table, Toon.tube(TURNTABLE_R + 0.5, TURNTABLE_R + 0.5, 0.05, 48), _toon(Color(0.42, 0.32, 0.69), 0.0), Transform3D(Basis(), Vector3(0, 0.025, 0)))
	# Stripes so you can see it turn.
	var stripe := _toon(Color(0.6, 0.5, 0.88), 0.0)
	for k in 8:
		var a := TAU * k / 8.0
		var mid := Vector3(cos(a), 0, sin(a)) * (TURNTABLE_R * 0.55 + 2.0)
		Toon.add(_table, Toon.box(Vector3(TURNTABLE_R * 0.8, 0.02, 0.6)), stripe, Transform3D(Basis(Vector3.UP, -a), mid + Vector3.UP * 0.09))
	# The meteorite: a lumpy dark rock with glowing cracks (solid).
	var rock := _cylinder(_v(TURNTABLE), METEORITE_R, 3.0, _toon(Color(0.29, 0.27, 0.35), 0.0), "wall", 10)
	rock.visible = false
	Toon.add(self, Toon.ball(METEORITE_R + 0.4, 6, 9), _toon(Color(0.29, 0.27, 0.35), 3.0), Transform3D(Basis().scaled(Vector3(1, 0.85, 1)), _v(TURNTABLE, 2.4)))
	Toon.add(self, Toon.ball(1.4, 5, 7), _toon(Color(0.36, 0.32, 0.44), 3.0), Transform3D(Basis(), _v(TURNTABLE + Vector2(2.6, 1.6), 4.8)))
	for k in 5:
		var a := TAU * k / 5.0 + 0.4
		Toon.add(self, Toon.box(Vector3(0.3, 2.6, 0.3)), _glow(Color(1.0, 0.5, 0.2), 1.8), Transform3D(Basis(Vector3.UP, a).rotated(Vector3(cos(a), 0, sin(a)), 0.3), _v(TURNTABLE + Vector2(cos(a), sin(a)) * (METEORITE_R + 0.1), 2.4)))
	# Planets on wires.
	var wire := _toon(Color(0.2, 0.2, 0.25), 0.0)
	for pl: Array in [[Vector2(48, -30), 3.0, Color(1.0, 0.55, 0.25)], [Vector2(78, -34), 2.2, Color(0.35, 0.7, 1.0)], [Vector2(50, 32), 3.6, Color(0.95, 0.8, 0.45)],
			[Vector2(80, 30), 1.8, Color(0.85, 0.35, 0.4)], [Vector2(62, -50), 2.0, Color(0.55, 0.9, 0.6)]]:
		var at := _v(pl[0] as Vector2, 10.5)
		var r: float = pl[1]
		Toon.add(self, Toon.ball(r, 12, 18), _toon(pl[2], 2.5, 0.8), Transform3D(Basis(), at))
		Toon.add(self, Toon.box(Vector3(0.08, WALL_H - at.y - r, 0.08)), wire, Transform3D(Basis(), at + Vector3.UP * (r + (WALL_H - at.y - r) * 0.5)))
		if r > 3.0:
			Toon.add(self, Toon.tube(r * 1.7, r * 1.7, 0.08, 32), _toon(Color(1.0, 0.92, 0.7), 0.0), Transform3D(Basis(Vector3.RIGHT, 0.35), at))
	# Stars on the walls.
	var star := _glow(Color(1.0, 0.95, 0.75), 1.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 40:
		var on_north := k % 2 == 0
		var along := rng.randf_range(38.0, 88.0)
		var h := rng.randf_range(4.0, WALL_H - 1.0)
		var at := Vector3(along, h, -HALF.y + 0.08) if on_north else Vector3(HALF.x - 0.08, h, rng.randf_range(-58.0, 58.0))
		Toon.add(self, Toon.ball(rng.randf_range(0.12, 0.3), 4, 6), star, Transform3D(Basis(), at))


# --- Moving parts ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_t += delta
	if _table:
		_table.rotation.y += TURN_SPEED * delta
	# The laser gates take turns: one lights as the other goes dark.
	var cycle := LASER_ON + LASER_OFF
	for i in _lasers.size():
		var ph := fmod(_t + i * cycle * 0.5, cycle)
		var lit := ph < LASER_ON
		var warn := not lit and ph > cycle - LASER_WARN
		_laser_lit[i] = lit
		_lasers[i].visible = lit or (warn and fmod(_t, 0.16) < 0.08)
	if _race == null:
		return
	var karts: Array = _race.get("karts")
	for k: Kart in karts:
		_laser_cool[k] = maxf(float(_laser_cool.get(k, 0.0)) - delta, 0.0)
		if k.rescue_time > 0.0:
			continue
		var lp := to_local(k.global_position)
		var flat := Vector2(lp.x, lp.z)
		# A lit laser gate: spin out.
		for i in _lasers.size():
			if _laser_lit[i] and absf(flat.y - float(LASERS[i])) < 1.1 and flat.x > LASER_X.x and flat.x < LASER_X.y and lp.y < 3.0 and float(_laser_cool[k]) <= 0.0:
				_laser_cool[k] = 1.6
				k.spin_out(1.0)
				Sfx.at(k, "hit")
				if k.driver:
					k.driver.express("shocked", 1.0)
		# The turntable carries you round.
		var off := flat - TURNTABLE
		if off.length() < TURNTABLE_R and lp.y < 1.5:
			# (Held at the floor speed: the kart lets its push fade 16 m/s a second.)
			var tv := global_transform.basis * _spin_vel(off)
			k.push = k.push.move_toward(tv + tv.normalized() * 16.0 * delta, 60.0 * delta)
	var hockey: Node = _race.get("hockey")
	if hockey:
		for pk: HockeyPuck in hockey.get("pucks"):
			if not pk.visible:
				continue
			var pl := to_local(pk.global_position)
			var off := Vector2(pl.x, pl.z) - TURNTABLE
			if off.length() < TURNTABLE_R:
				pk.shove(pk.linear_velocity.lerp(global_transform.basis * _spin_vel(off) + Vector3.UP * pk.linear_velocity.y, minf(delta * 2.0, 1.0)))


## The turntable's floor speed at `off` from its middle (track-local, flat).
func _spin_vel(off: Vector2) -> Vector3:
	# rotation.y grows: anticlockwise seen from above, so a point at +x moves to -z.
	return Vector3(off.y, 0.0, -off.x) * TURN_SPEED


# --- Items -----------------------------------------------------------------------------

## Passing a puck knocks it along.
func item_touch(p: Vector3) -> bool:
	if _race and _race.get("hockey"):
		_race.get("hockey").call("knock", p, 2.4, 22.0)
	return false


func item_blast(p: Vector3, radius: float) -> void:
	if _race and _race.get("hockey"):
		_race.get("hockey").call("knock", p, radius, 34.0)
