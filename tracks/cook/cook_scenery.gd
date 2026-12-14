extends Node3D
## The Cooking Show's set (see CookTrack; metres, x east, z south): the road
## with its collision, the checkered studio floor, the worktops and their
## cupboards, the tiled walls, the stove, the stock pot, the oven, the kitchen
## island, the giant studio audience, and Tingot hosting over it all. Colours
## and shapes follow Tingot Clicker's cooking show art. Everything is giant:
## the racers are toys.

const FLOOR := preload("res://tracks/cook/cook_floor.gdshader")
const H := CookTrack.H
## The road sits this far over whatever it lies on (no z-fighting).
const LIFT := 0.14
const INK := 4.0
const STYLE := {"floor": 1, "tomato": 1, "spatula": 4, "board": 3, "counter": 2, "pot": 2, "stove": 5, "oven": 6, "door": 6}
## The worktops, seen from above.
const TOPS := [Rect2(0, 2, 106, 82), Rect2(106, 2, 256, 62), Rect2(292, 64, 70, 86)]
const ISLAND := Rect2(0, 140, 234, 12)
const POT := Vector3(73, H, 69)
const POT_R := 18.0
## How much bigger than a kart-sized fan the audience is.
const CROWD_SCALE := 8.0

var track: CookTrack
var _half := 8.0
var _mats := {}
var _rng := RandomNumberGenerator.new()
var _spoon: Node3D
var _cast: Array[Driver] = []
var _performers := {}   # character id -> their node
var _sign_lights: Array[StandardMaterial3D] = []
var _applause: Label3D
var _t := 0.0
var _cast_state := {"steer": 0.0, "throttle": 0.0, "speed_ratio": 0.0, "drifting": false, "drift_dir": 0,
	"drift_tier": 0, "boosting": false, "airborne": false, "spinning": false, "events": [], "finished": true}


func build(t: CookTrack) -> void:
	track = t
	_half = t.road_width * 0.5
	_rng.seed = 1
	_environment()
	_road()
	_studio()
	_worktops()
	_spatula()
	_stove()
	_stock_pot()
	_oven()
	_food()
	_floor_props()
	_audience()
	_turn_signs()


## Tingot and Helbob leave the set while they're racing (there's only one of each).
func attach(race: Node) -> void:
	for k: Kart in race.get("karts"):
		for id: String in _performers:
			if k.driver and (k.driver.get_script() as Script).resource_path.contains(id):
				(_performers[id] as Node3D).visible = false


# --- Helpers ---------------------------------------------------------------------------

func _toon(c: Color, outline := INK, gloss := 0.0, emission := 0.0) -> Material:
	return Toon.mat(c, outline, gloss, emission)


func _surface(style: int, tint := Color.WHITE, width := 16.0) -> ShaderMaterial:
	var key := "%d|%s|%s" % [style, tint.to_html(), width]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = FLOOR
		m.set_shader_parameter("style", style)
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("width", width)
		_mats[key] = m
	return _mats[key]


static func _glow(c: Color, energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c * energy
	return m


func _solid(parent: Node3D, shape: Shape3D, surface: String, at := Transform3D.IDENTITY) -> void:
	var body := StaticBody3D.new()
	body.set_meta("surface", surface)
	body.transform = at
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)


## A box from its middle and size; `surface` makes it solid ("wall", "road", "offroad").
func _box(centre: Vector3, size: Vector3, mat: Material, surface := "", parent: Node3D = null) -> MeshInstance3D:
	var mi := Toon.add(parent if parent else self, Toon.box(size), mat, Transform3D(Basis(), centre))
	if surface != "":
		var b := BoxShape3D.new()
		b.size = size
		_solid(mi, b, surface)
	return mi


## An upright cylinder standing on `base`.
func _cyl(base: Vector3, radius: float, height: float, mat: Material, surface := "", top := -1.0) -> MeshInstance3D:
	var mi := Toon.add(self, Toon.tube(radius if top < 0.0 else top, radius, height, 28), mat, Transform3D(Basis(), base + Vector3.UP * height * 0.5))
	if surface != "":
		var c := CylinderShape3D.new()
		c.radius = radius
		c.height = height
		_solid(mi, c, surface)
	return mi


func _ball(at: Vector3, size: Vector3, mat: Material, turn := Basis()) -> MeshInstance3D:
	return Toon.add(self, Toon.ball(1.0, 10, 20), mat, Transform3D(turn * Basis.from_scale(size), at))


func _rod(a: Vector3, b: Vector3, r: float, mat: Material, r2 := -1.0) -> MeshInstance3D:
	var d := b - a
	var y := d.normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).normalized()
	return Toon.add(self, Toon.tube(r if r2 < 0.0 else r2, r, d.length(), 16), mat, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5))


## Radii for a 4-point smooth path (Toon.sweep), the same all along.
static func _even(r: float) -> Array:
	var out: Array = []
	out.resize(Toon.smooth_path(PackedVector3Array([Vector3.ZERO, Vector3.ONE, Vector3.UP, Vector3.LEFT])).size())
	out.fill(r)
	return out


func _label(text: String, height: float, col: Color, at: Vector3, yaw: float, parent: Node3D = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIStyle.num_font()
	l.font_size = 160
	l.pixel_size = height / 160.0
	l.modulate = col
	l.outline_size = 28
	l.outline_modulate = Color("1b1b40")
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	(parent if parent else self).add_child(l)
	return l


# --- Light -----------------------------------------------------------------------------

func _environment() -> void:
	var p := track.get_parent()
	if p == null:
		return
	for n in p.get_children():
		if n is WorldEnvironment:
			var env := (n as WorldEnvironment).environment
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color("120e20")
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.95, 0.9, 0.95)
			env.ambient_light_energy = 0.54
			env.fog_enabled = false
			env.glow_enabled = true
			env.glow_intensity = 0.35
			env.glow_hdr_threshold = 1.1
		elif n is DirectionalLight3D:
			# The studio lights, from up over the audience.
			var sun := n as DirectionalLight3D
			sun.light_color = Color(1.0, 0.95, 0.86)
			sun.light_energy = 0.75
			sun.rotation_degrees = Vector3(-58, 24, 0)


# --- The road --------------------------------------------------------------------------

func _road() -> void:
	var n := track.corners.size()
	var bodies := PackedVector3Array()
	var tools := {}
	var along := 0.0
	var prev := ""
	for i in n:
		var j := (i + 1) % n
		var zone := track.corner_zones[i]
		var style: int = STYLE[zone]
		if zone in ["spatula", "oven"] and zone != prev:
			along = 0.0   # (their markings are measured from where they start)
		prev = zone
		if not tools.has(style):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[style] = st
		var q: Array[Vector3] = []
		for e: Array in [[i, -_half], [i, _half], [j, _half], [j, -_half]]:
			var m := track.mitre(e[0], e[1])
			q.append(Vector3(m.x, track.heights[e[0]] + LIFT, m.y))
		# Across a mitred corner the ends slant: measure along at each edge.
		var dir := (track.corners[j] - track.corners[i]).normalized()
		var st2: SurfaceTool = tools[style]
		for k: int in [0, 2, 1, 0, 3, 2]:
			var p := q[k]
			st2.set_uv(Vector2(0.0 if k == 0 or k == 3 else 1.0, along + (Vector2(p.x, p.z) - track.corners[i]).dot(dir)))
			st2.add_vertex(p)
			bodies.append(p)
		along += track.corners[i].distance_to(track.corners[j])
	for style: int in tools:
		var st3: SurfaceTool = tools[style]
		st3.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = "Road_%d" % style
		mi.mesh = st3.commit()
		mi.material_override = _surface(style, Color.WHITE, track.road_width)
		add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(bodies)
	shape.backface_collision = true
	_solid(self, shape, "road")


# --- The studio ------------------------------------------------------------------------

func _studio() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(364, 220)
	var floor_mi := MeshInstance3D.new()
	floor_mi.mesh = plane
	floor_mi.position = Vector3(181, 0, 112)
	floor_mi.material_override = _surface(0)
	add_child(floor_mi)
	# Walls: the microgames' pastel tiles behind the worktops, the hatch's wood
	# panelling by the island, the studio's red brick where the set ends.
	# [centre x, centre z, size x, size z, style, tint]
	var peach := Color("f2d6a2")
	var pink := Color("f2cfc2")
	var mint := Color("cfe4cf")
	var yellow := Color("f5e7b2")
	var trim := _toon(Color("5a3320"))
	for w: Array in [
			[52.0, 1.0, 108.0, 2.0, 7, peach], [172.0, 1.0, 132.0, 2.0, 7, yellow], [301.0, 1.0, 126.0, 2.0, 7, pink],
			[363.0, 76.0, 2.0, 148.0, 7, mint], [363.0, 186.0, 2.0, 72.0, 8, Color.WHITE],
			[-1.0, 43.0, 2.0, 82.0, 7, peach], [-1.0, 124.0, 2.0, 80.0, 9, Color.WHITE], [-1.0, 193.0, 2.0, 58.0, 8, Color.WHITE]]:
		var along_x := float(w[2]) > 3.0
		_box(Vector3(w[0], 21.0, w[1]), Vector3(w[2], 42.0, w[3]), _surface(w[4], w[5]), "wall")
		_box(Vector3(w[0], 42.6, w[1]), Vector3(w[2], 1.2, 3.0) if along_x else Vector3(3.0, 1.2, w[3]), trim)
	# The serving hatch, with the order tickets hung over it.
	_box(Vector3(0.2, 20, 146), Vector3(0.8, 16, 34), trim)
	_box(Vector3(0.5, 20, 146), Vector3(0.8, 13, 31), _toon(Color("e9e8f0"), 2.0))
	_rod(Vector3(1.0, 33, 128), Vector3(1.0, 33, 164), 0.25, _toon(Color("9aa3b5")))
	for k in 4:
		var z := 131.5 + k * 9.7
		_box(Vector3(1.2, 29.2, z), Vector3(0.2, 7.0, 5.0), _toon(Color("fbf6e6"), 3.0))
		_ball(Vector3(1.4, 30.6, z), Vector3(0.15, 1.3, 1.3), _toon([Color("e0382a"), Color("f0b93a"), Color("e9e2d0"), Color("6f9fd0")][k], 2.0))
		for line in 2:
			_box(Vector3(1.4, 27.8 - line * 1.0, z), Vector3(0.1, 0.35, 3.2), _toon(Color("8a8494"), 0.0))
	# A painted window over the worktop, at the end of the chopping board.
	var frame := _toon(Color("fbf6e6"))
	_box(Vector3(327, 25, 2.2), Vector3(34, 20, 0.8), frame)
	_box(Vector3(327, 25, 2.5), Vector3(31, 17, 0.6), _glow(Color("8fd3f5")))
	for k in 3:
		_ball(Vector3(318 + k * 4.0, 27.5 + (k % 2) * 1.2, 2.9), Vector3(3.0, 1.8, 0.15), _glow(Color.WHITE))
	_ball(Vector3(337, 29.5, 2.9), Vector3(2.2, 2.2, 0.15), _glow(Color("ffdf5a")))
	_box(Vector3(327, 25, 3.2), Vector3(0.9, 17, 0.5), _toon(Color("fbf6e6"), 2.0))
	# The show's sign, over the stove.
	_box(Vector3(204, 29, 2.8), Vector3(92, 15, 1.6), _toon(Color("8e1f1a")))
	_label("THE COOKING SHOW", 8.6, Color("ffd24d"), Vector3(204, 29, 3.8), 0.0)
	for k in 2:
		_sign_lights.append(_glow(Color("ffe9a0")))
	for k in 24:
		for y: float in [22.4, 35.6]:
			Toon.add(self, Toon.ball(0.55, 6, 10), _sign_lights[(k + int(y)) % 2], Transform3D(Basis(), Vector3(160.5 + k * 3.8, y, 3.8)))
	# The lighting rig overhead.
	var iron := _toon(Color("2b2b38"), 2.0)
	for z: float in [58.0, 112.0, 172.0]:
		for y: float in [50.0, 53.0]:
			_box(Vector3(181, y, z), Vector3(350, 0.7, 0.7), iron).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in 9:
			var x := 22.0 + k * 40.0
			_rod(Vector3(x, 49.5, z), Vector3(x, 45.5, z - 2.5), 2.4, iron, 1.6).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Toon.add(self, Toon.tube(2.2, 2.2, 0.2, 16), _glow(Color("fff3cf"), 1.3), Transform3D(Basis(Vector3.RIGHT, 0.56), Vector3(x, 45.4, z - 2.6))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Worktops --------------------------------------------------------------------------

func _worktops() -> void:
	for r: Rect2 in TOPS:
		_counter(r, Color("8b5a38"))
	_counter(ISLAND, Color("5f6d7a"))
	var brown := Color("a8704a")
	var slate := Color("7d8c9a")
	_cupboards(108, 290, 63.0, 1.0, false, brown)
	_cupboards(66, 148, 293.0, -1.0, true, brown)
	_cupboards(56, 104, 83.0, 1.0, false, brown)
	_cupboards(2, 232, 151.0, 1.0, false, slate)
	_cupboards(14, 232, 141.0, -1.0, false, slate)


func _counter(r: Rect2, c: Color) -> void:
	var m := r.get_center()
	_box(Vector3(m.x, H - 0.6, m.y), Vector3(r.size.x, 1.2, r.size.y), _surface(10), "offroad")
	_box(Vector3(m.x, (H - 1.2) * 0.5, m.y), Vector3(r.size.x - 2.0, H - 1.2, r.size.y - 2.0), _toon(c, 2.0), "wall")


## A row of cupboard doors from a to b, on the face at `at`.
func _cupboards(a: float, b: float, at: float, facing: float, along_z: bool, c: Color) -> void:
	var n := int((b - a) / 14.0)
	var w := (b - a) / n
	for k in n:
		var m := a + (k + 0.5) * w
		var grip := m + (w * 0.32 if k % 2 == 0 else -w * 0.32)
		for part: Array in [[m, 0.1, Vector3(w - 1.4, 5.8, 0.6), c], [grip, 0.6, Vector3(0.5, 1.8, 0.5), Color("f0d9a0")]]:
			var s: Vector3 = part[2]
			var out := at + facing * (0.2 + float(part[1]))
			if along_z:
				_box(Vector3(out, 3.9, part[0]), Vector3(s.z, s.y, s.x), _toon(part[3], 2.0))
			else:
				_box(Vector3(part[0], 3.9, out), s, _toon(part[3], 2.0))


## A solid ramp from (x, za) level with the worktop to (x, zb) on the floor.
func _wedge(x: float, za: float, zb: float, width: float, mat: Material) -> void:
	var w := width * 0.5
	var v := PackedVector3Array([Vector3(x - w, H, za), Vector3(x + w, H, za), Vector3(x - w, 0, za), Vector3(x + w, 0, za),
		Vector3(x - w, 0, zb), Vector3(x + w, 0, zb)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri: Array in [[0, 1, 5], [0, 5, 4], [1, 3, 5], [0, 4, 2]]:
		for k: int in tri:
			st.add_vertex(v[k])
	st.generate_normals()
	var mi := Toon.add(self, st.commit(), mat)
	var shape := ConvexPolygonShape3D.new()
	shape.points = v
	_solid(mi, shape, "offroad")


func _spatula() -> void:
	_wedge(327, 148, 182, 18.0, _toon(Color("8d99a8"), 2.0, 0.4))
	# Its handle runs off across the floor.
	_rod(Vector3(337, 1.0, 178), Vector3(343, 1.2, 186), 0.8, _toon(Color("aeb8c6"), INK, 0.4))
	_rod(Vector3(343, 1.4, 186), Vector3(357, 1.4, 188), 1.4, _toon(Color("c0281e")))


func _stove() -> void:
	_box(Vector3(205, H + 0.04, 34), Vector3(76, 0.12, 46), _toon(Color("30323f"), 2.0))
	# Two more burners beside the road, and a kettle on one.
	for p: Vector2 in [Vector2(190, 50), Vector2(190, 18)]:
		Toon.add(self, Toon.tube(4.6, 4.6, 0.1, 24), _toon(Color("15161d"), 2.0), Transform3D(Basis(), Vector3(p.x, H + 0.15, p.y)))
	var blue := _toon(Color("3a7bd0"), INK, 0.5)
	var black := _toon(Color("1b1b24"))
	_ball(Vector3(190, H + 5.0, 15), Vector3(5.2, 5.0, 5.2), blue)
	_ball(Vector3(190, H + 10.0, 15), Vector3(0.9, 0.9, 0.9), black)
	_rod(Vector3(194, H + 5.0, 15), Vector3(198.5, H + 8.6, 15), 1.1, blue, 0.6)
	Toon.add(self, Toon.sweep(Toon.smooth_path(PackedVector3Array([Vector3(186, H + 8, 15), Vector3(186.5, H + 13, 15), Vector3(193.5, H + 13, 15), Vector3(194, H + 8, 15)])), _even(0.5)), black)
	# Knobs along the front.
	for k in 5:
		Toon.add(self, Toon.tube(1.5, 1.5, 1.2, 16), _toon(Color("e9e8f0")), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(173 + k * 16, 6.0, 64.4)))


func _stock_pot() -> void:
	var steel := _toon(Color("9aa3b5"), INK, 0.4)
	_cyl(POT, POT_R, 14.0, steel, "wall")
	var rim := TorusMesh.new()
	rim.inner_radius = POT_R - 1.0
	rim.outer_radius = POT_R + 0.9
	Toon.add(self, rim, steel, Transform3D(Basis(), POT + Vector3.UP * 14.0))
	Toon.add(self, Toon.tube(POT_R - 1.0, POT_R - 1.0, 0.3, 32), _toon(Color("e08a2e"), 0.0, 0.3), Transform3D(Basis(), POT + Vector3.UP * 14.2))
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s, 0, -s).normalized()
		var side := a.cross(Vector3.UP)
		var c := POT + Vector3.UP * 10.0
		Toon.add(self, Toon.sweep(Toon.smooth_path(PackedVector3Array([c + a * POT_R + side * 4, c + a * (POT_R + 3.5) + side * 3,
			c + a * (POT_R + 3.5) - side * 3, c + a * POT_R - side * 4])), _even(0.9)), _toon(Color("2b2b38")))
	# The giant spoon, stirring, and bits going round with it.
	_spoon = Node3D.new()
	_spoon.position = POT + Vector3.UP * 14.4
	add_child(_spoon)
	Toon.add(_spoon, Toon.tube(1.1, 0.9, 30.0, 14), _toon(Color("8a5a34")), Transform3D(Basis(Vector3.BACK, 0.42), Vector3(3.0, 12.0, 0)))
	for k in 7:
		var ang := TAU * k / 7.0 + 0.3
		var r := 6.0 + 7.0 * fmod(k * 0.37, 1.0)
		Toon.add(_spoon, Toon.box(Vector3(2.4, 1.2, 2.4)), _toon([Color("e0382a"), Color("f2822a"), Color("5aa84a")][k % 3], 2.0), Transform3D(Basis(Vector3.UP, ang), Vector3(cos(ang) * r, 0.1, sin(ang) * r)))
	var steam := CPUParticles3D.new()
	steam.amount = 14
	steam.lifetime = 3.5
	steam.preprocess = 3.5
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	steam.emission_sphere_radius = 9.0
	steam.direction = Vector3.UP
	steam.spread = 12.0
	steam.gravity = Vector3.ZERO
	steam.initial_velocity_min = 3.0
	steam.initial_velocity_max = 5.0
	steam.scale_amount_min = 2.0
	steam.scale_amount_max = 4.0
	var puff := Toon.ball(1.0, 6, 10)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(1, 1, 1, 0.16)
	puff.material = pm
	steam.mesh = puff
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steam.position = POT + Vector3.UP * 16.0
	add_child(steam)


func _oven() -> void:
	# The road runs in at the back and out down the open door. Inside is 22 m
	# wide, 11 m high.
	var red := _toon(Color("8e1f1a"), INK, 0.2)
	var dark := _toon(Color("3a1414"), 0.0)
	var hot := _glow(Color("ff7a1e"), 1.5)
	for s: float in [-1.0, 1.0]:
		_box(Vector3(38 + s * 13.0, H + 8.0, 75), Vector3(4.0, 16.0, 18.0), red, "wall")
		_box(Vector3(38 + s * 10.9, H + 5.5, 75), Vector3(0.3, 11.0, 17.6), dark)
		for k in 3:
			_box(Vector3(38 + s * 10.4, H + 2.5 + k * 3.0, 75), Vector3(0.5, 0.45, 16.0), hot)
	_box(Vector3(38, H + 13.5, 75), Vector3(22.0, 5.0, 18.0), red, "wall")
	_box(Vector3(38, H + 10.8, 75), Vector3(21.6, 0.3, 17.6), dark)
	for k in 5:
		_box(Vector3(38, H + 10.3, 68.5 + k * 3.2), Vector3(20.0, 0.5, 0.5), hot)
	# Front and back: knobs and the clock.
	for side: float in [-1.0, 1.0]:
		var z := 75.0 + side * 9.2
		for x: float in [29.0, 32.0, 44.0, 47.0]:
			Toon.add(self, Toon.tube(1.1, 1.1, 0.9, 16), _toon(Color("f0d9a0")), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, H + 13.6, z)))
		_box(Vector3(38, H + 13.6, z), Vector3(8.0, 3.2, 0.5), _toon(Color("15161d"), 2.0))
		_label("BAKE!", 2.4, Color("ffb02e"), Vector3(38, H + 13.6, z + side * 0.5), 0.0 if side > 0.0 else PI).outline_size = 0
	_wedge(38, 84, 111, 22.0, _toon(Color("7a1a16"), 2.0, 0.2))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(38, H + 8.0, 75)
	lamp.light_color = Color(1.0, 0.5, 0.15)
	lamp.light_energy = 2.2
	lamp.omni_range = 24.0
	add_child(lamp)


# --- Food (the microgames') and kitchen things -------------------------------------------

func _tomato(at: Vector3, r: float, yaw := 0.0) -> void:
	_ball(at + Vector3.UP * r * 0.86, Vector3(r, r * 0.86, r), _toon(Color("e0382a"), INK, 0.4))
	for k in 5:
		var a := TAU * k / 5.0 + yaw
		_ball(at + Vector3(cos(a) * r * 0.3, r * 1.72, sin(a) * r * 0.3), Vector3(r * 0.34, r * 0.07, r * 0.13), _toon(Color("3f8a3a"), 2.0), Basis(Vector3.UP, -a))


func _carrot(at: Vector3, long: float, yaw: float) -> void:
	var d := Vector3(cos(yaw), 0, -sin(yaw))
	var r := long * 0.13
	_rod(at + Vector3.UP * r, at + d * long + Vector3.UP * r, r, _toon(Color("f2822a")), r * 0.3)
	for k in 3:
		_ball(at - d * long * 0.12 + Vector3(0, r + (k - 1) * r * 0.5, 0), Vector3(long * 0.16, r * 0.3, r * 0.35), _toon(Color("4a9a3a"), 2.0), Basis(Vector3.UP, yaw + (k - 1) * 0.4))


func _shaker(at: Vector3, c: Color, letter: String, ink: Color) -> void:
	_cyl(at, 3.4, 9.0, _toon(c), "wall", 2.8)
	_ball(at + Vector3.UP * 9.2, Vector3(2.9, 2.2, 2.9), _toon(Color("aeb8c6"), INK, 0.4))
	_label(letter, 4.5, ink, at + Vector3(0, 4.6, 3.45), 0.0).outline_size = 0


## A box or carton with a coloured band and a word on it.
func _packet(at: Vector3, size: Vector3, c: Color, band: Color, word: String, yaw: float) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	add_child(root)
	_box(Vector3(0, size.y * 0.5, 0), size, _toon(c), "wall", root)
	_box(Vector3(0, size.y * 0.6, 0), Vector3(size.x + 0.15, size.y * 0.32, size.z + 0.15), _toon(band, 0.0), "", root)
	var tall := minf(size.y * 0.24, size.x * 1.5 / word.length())
	for s: float in [0.0, PI]:
		_label(word, tall, Color.WHITE, Vector3(0, size.y * 0.6, cos(s) * (size.z * 0.5 + 0.2)), s, root)


func _food() -> void:
	var y := H
	# The chopping board's slab, wider than the road, and what's been chopped.
	_box(Vector3(327, y + 0.03, 113), Vector3(34, 0.12, 72), _toon(Color("d99f62"), 3.0))
	_carrot(Vector3(301, y, 120), 13.0, PI * 0.5 + 0.15)
	var slice := _toon(Color("f2822a"), 3.0)
	for k in 6:
		_cyl(Vector3(312.5 + (k % 2) * 2.0, y + 0.1, 86 + k * 8.0), 1.5, 0.7, slice)
	for k in 5:
		_cyl(Vector3(341.5 - (k % 2) * 1.6, y + 0.1, 84 + k * 11.0), 1.4, 0.7, slice)
	_packet(Vector3(354, y, 84), Vector3(12, 22, 7), Color("e9e8f0"), Color("3a7bd0"), "FLOUR", -PI * 0.5)
	_packet(Vector3(354, y, 102), Vector3(11, 17, 7), Color("ffd24d"), Color("c0281e"), "PASTA", -PI * 0.5)
	_tomato(Vector3(353, y, 118), 4.5)
	_tomato(Vector3(351, y, 129), 4.0, 0.6)
	# The corner by the window: cheese and eggs.
	var cheese := PrismMesh.new()
	cheese.size = Vector3(13, 8, 8)
	cheese.left_to_right = 0.0
	Toon.add(self, cheese, _toon(Color("ffcf3f")), Transform3D(Basis(Vector3.UP, -0.6), Vector3(350, y + 4.0, 20)))
	for k in 3:
		_ball(Vector3(301 + k * 6.0, y + 3.0, 13.0 + (k % 2)), Vector3(2.4, 3.1, 2.4), _toon([Color("fbf0dc"), Color("e8c39a"), Color("fbf0dc")][k], INK, 0.3))
	# The sauce bottle that fell over, at the end of its spill.
	var sauce := _toon(Color("c8241a"), INK, 0.4)
	_rod(Vector3(262, y + 4.2, 11), Vector3(281, y + 4.2, 15.5), 4.2, sauce)
	_rod(Vector3(281, y + 4.2, 15.5), Vector3(287, y + 3.0, 17), 2.4, sauce, 1.2)
	_rod(Vector3(268, y + 4.2, 12.4), Vector3(276, y + 4.2, 14.3), 4.35, _toon(Color("fbf6e6"), 2.0))
	_tomato(Vector3(262, y, 54), 4.6)
	_tomato(Vector3(274, y, 57), 3.6, 0.5)
	# Past the stove: bread, shakers, a toaster, mushrooms.
	var bread := _toon(Color("d08a44"))
	for k in 4:
		Toon.add(self, Toon.soft_box(Vector3(10, 10, 2.6), 5.0), bread, Transform3D(Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, -0.12 * k), Vector3(128 + k * 1.2, y + 4.8, 8 + k * 3.2)))
	_shaker(Vector3(153, y, 14), Color("f2f2f2"), "S", Color("2b2b38"))
	_shaker(Vector3(144, y, 12), Color("3a3a46"), "P", Color.WHITE)
	Toon.add(self, Toon.soft_box(Vector3(20, 12, 11), 5.0), _toon(Color("7fc9b4"), INK, 0.4), Transform3D(Basis(), Vector3(98, y + 6.0, 12)))
	for s: float in [-1.0, 1.0]:
		Toon.add(self, Toon.soft_box(Vector3(13, 9, 2.2), 5.0), bread, Transform3D(Basis(), Vector3(98, y + 12.0, 12 + s * 2.2)))
	for k in 4:
		var m := Vector3(120 + k * 7.0, y, 55 + (k % 2) * 3.0)
		_cyl(m, 1.3, 3.4, _toon(Color("f3e6cf")))
		_ball(m + Vector3.UP * 3.6, Vector3(3.2, 2.2, 3.2), _toon(Color("b5764a")))
	# The corner round the pot: jars, and a fish on a plate.
	for k in 4:
		var jar := Vector3(12 + k * 10.0, y, 9)
		_cyl(jar, 3.8, 10.0, _toon([Color("f2d6a2"), Color("e0382a"), Color("8fc46a"), Color("f2822a")][k], INK, 0.3), "wall")
		_cyl(jar + Vector3.UP * 10.0, 3.9, 1.8, _toon(Color("5a3320")))
	_cyl(Vector3(11, y, 40), 8.0, 0.8, _toon(Color("f2f2f5")), "", 9.0)
	var fish := _toon(Color("6f9fd0"), INK, 0.3)
	_ball(Vector3(11, y + 2.2, 39), Vector3(1.8, 1.5, 5.0), fish)
	_ball(Vector3(11, y + 2.3, 44.6), Vector3(0.6, 0.5, 2.0), fish, Basis(Vector3.UP, 0.6))
	_ball(Vector3(11, y + 2.3, 44.6), Vector3(0.6, 0.5, 2.0), fish, Basis(Vector3.UP, -0.6))
	# On the island: what's going in the soup.
	for k in 4:
		_carrot(Vector3(150 + k * 2.0, y, 149.5 - k * 2.0), 10.0, 0.08 * k)
	_tomato(Vector3(60, y, 146), 3.6)
	_tomato(Vector3(68, y, 147), 3.0, 0.7)
	_cyl(Vector3(90, y, 146), 3.4, 5.5, _toon(Color("f2cfc2")), "", 5.6)
	_packet(Vector3(200, y, 146), Vector3(8, 13, 6), Color("f2f2f5"), Color("5aa8d8"), "MILK", 0.0)


# --- On the studio floor ------------------------------------------------------------------

func _floor_props() -> void:
	# Baguettes and rolling pins end to end, between the start straight and the
	# lane home.
	var b := BoxShape3D.new()
	b.size = Vector3(267, 6, 4.6)
	_solid(self, b, "wall", Transform3D(Basis(), Vector3(184.5, 3, 184)))
	for k in 6:
		var x := 51.0 + k * 44.5
		if k % 2 == 0:
			Toon.add(self, Toon.capsule(2.6, 43.5), _toon(Color("d08a44")), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x + 22, 2.5, 184)))
			for s in 6:
				_ball(Vector3(x + 7 + s * 6, 4.7, 184), Vector3(2.4, 0.5, 0.8), _toon(Color("f3d9a4"), 0.0), Basis(Vector3.UP, 0.6))
		else:
			_rod(Vector3(x + 7, 2.5, 184), Vector3(x + 37, 2.5, 184), 2.5, _toon(Color("e0b070")))
			for s: float in [-1.0, 1.0]:
				_rod(Vector3(x + 22 + s * 15, 2.5, 184), Vector3(x + 22 + s * 21, 2.5, 184), 1.1, _toon(Color("c0281e")), 1.4)
	# The fridge at the end of the start straight.
	_box(Vector3(357, 19, 206), Vector3(10, 38, 30), _toon(Color("cfe0ea"), INK, 0.3), "wall")
	_box(Vector3(351.9, 11, 206), Vector3(0.6, 20, 28), _toon(Color("e4eff5"), 3.0))
	_box(Vector3(351.9, 30, 206), Vector3(0.6, 14, 28), _toon(Color("e4eff5"), 3.0))
	for y: float in [15.0, 27.0]:
		_rod(Vector3(351, y - 3, 195), Vector3(351, y + 3, 195), 0.6, _toon(Color("9aa3b5"), 3.0))
	for k in 4:
		_ball(Vector3(351.4, 30.0 + [2.0, -1.0, 3.0, -3.0][k], 201 + k * 4.0), Vector3(0.4, 1.3, 1.3), _toon([Color("e0382a"), Color("ffd24d"), Color("5aa84a"), Color("3a7bd0")][k], 2.0))
	_camera(Vector3(350, 0, 162), 1.3)
	_camera(Vector3(12, 0, 184), -1.2)
	_stall()
	# Tingot, floating over the island, hosting.
	_performer(Roster.find("tingot"), Vector3(118, 13, 146), PI, 9.0)


## A giant studio camera on its stand.
func _camera(at: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	add_child(root)
	var grey := _toon(Color("3a3d4c"))
	var lying := Basis(Vector3.RIGHT, PI * 0.5)
	var c := CylinderShape3D.new()
	c.radius = 5.0
	c.height = 12.0
	_solid(root, c, "wall", Transform3D(Basis(), Vector3(0, 6, 0)))
	Toon.add(root, Toon.tube(5.0, 5.4, 1.6, 20), grey, Transform3D(Basis(), Vector3(0, 0.9, 0)))
	Toon.add(root, Toon.tube(1.2, 1.6, 12, 14), _toon(Color("8d99a8")), Transform3D(Basis(), Vector3(0, 7, 0)))
	_box(Vector3(0, 16, 0), Vector3(6, 7, 11), grey, "", root)
	Toon.add(root, Toon.tube(2.3, 2.0, 5, 18), _toon(Color("1b1b24")), Transform3D(lying, Vector3(0, 16, -7.5)))
	Toon.add(root, Toon.tube(1.8, 1.8, 0.2, 18), _toon(Color("7fc9e8"), 0.0, 0.6), Transform3D(lying, Vector3(0, 16, -10.1)))
	Toon.add(root, Toon.ball(0.6), _glow(Color("ff2a2a"), 1.6), Transform3D(Basis(), Vector3(2, 20, -5)))


## Helbob's grocery stall (he's Grocer Gus on this show), past the lane's
## far corner.
func _stall() -> void:
	var at := Vector3(286, 0, 145)
	_box(at + Vector3(0, 3.5, 0), Vector3(9, 7, 26), _toon(Color("a8704a")), "wall")
	_box(at + Vector3(-0.5, 7.3, 0), Vector3(11, 0.8, 28), _toon(Color("e0b070")))
	for s: float in [-1.0, 1.0]:
		_rod(at + Vector3(3, 0, s * 13), at + Vector3(3, 19, s * 13), 0.5, _toon(Color("5a3320")))
	for k in 7:
		Toon.add(self, Toon.box(Vector3(13, 0.6, 4.1)), _toon(Color("3f9a5a") if k % 2 == 0 else Color("fbf6e6"), 2.0),
			Transform3D(Basis(Vector3.BACK, 0.28), at + Vector3(-1, 19, (k - 3) * 4.1)))
	for k in 3:
		_tomato(at + Vector3(-2, 7.7, -10 + k * 3.0), 1.5, k)
		_ball(at + Vector3(-2, 8.7, 6.5 + k * 2.6), Vector3(1.2, 1.1, 1.2), _toon([Color("8fc46a"), Color("ffcf3f"), Color("8fc46a")][k], 3.0))
	var gus: CharacterDef = Roster.find("helbob").duplicate()
	gus.driver_script = load("res://tracks/cook/grocer_gus.gd")
	_performer(gus, at + Vector3(2.5, 4.0, 0), PI * 0.5, 9.0)


## A driver out of their kart, giant, doing their victory pose.
func _performer(def: CharacterDef, at: Vector3, yaw: float, size: float) -> void:
	var k := Kart.new()
	k.setup(def)
	k.name = "Cast_" + def.id
	k.process_mode = Node.PROCESS_MODE_DISABLED
	k.position = at
	k.rotation.y = yaw
	add_child(k)
	k.remove_from_group("karts")
	for a in k.find_children("*", "AudioStreamPlayer3D", true, false):
		a.queue_free()
	for a in k.find_children("*", "CollisionShape3D", true, false):
		(a as CollisionShape3D).disabled = true
	for vi in k.find_children("*", "VisualInstance3D", true, false):
		if not k.driver.is_ancestor_of(vi):
			(vi as VisualInstance3D).visible = false
	k.scale = Vector3.ONE * size
	_cast.append(k.driver)
	_performers[def.id] = k


# --- The studio audience -------------------------------------------------------------------

func _audience() -> void:
	var fans: Array = []
	var dark := _toon(Color("2b2f55"), 2.0)
	_box(Vector3(181, 3.0, 223), Vector3(366, 6.0, 2.0), _toon(Color("c0281e"), 3.0), "wall")
	_box(Vector3(181, 6.3, 223), Vector3(366, 0.7, 3.0), _toon(Color("ffd24d"), 3.0))
	for row in 4:
		var z := 232.0 + row * 12.0
		var y := 2.0 + row * 6.5
		_box(Vector3(181, y * 0.5, z + 3), Vector3(366, y, 12), dark)
		for k in 40:
			var x := 4.0 + k * 9.1 + (4.5 if row % 2 == 1 else 0.0)
			var kind: String = ["contestant", "contestant", "contestant", "share", "bingit", "sprout", "aero"][_rng.randi() % 7]
			fans.append([Vector3(x + _rng.randf_range(-1.0, 1.0), y - 0.3, z) / CROWD_SCALE, kind])
	var crowd := GkcCrowd.make(fans, 0.6, 0.85, 3)
	crowd.scale = Vector3.ONE * CROWD_SCALE
	add_child(crowd)
	_box(Vector3(181, 30, 278), Vector3(400, 70, 2), _toon(Color("1a1730"), 0.0))
	_box(Vector3(181, 46, 275), Vector3(70, 13, 2), _toon(Color("1b1b24")))
	_applause = _label("APPLAUSE", 9.5, Color("ff5a4a"), Vector3(181, 46, 273.5), PI)


# --- Which way -----------------------------------------------------------------------------

## A flat chevron in the XY plane pointing +X, 1 m across.
static func _chevron() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in [[Vector2(-0.5, 0.5), Vector2(-0.1, 0.5), Vector2(0.4, 0.0), Vector2(0.0, 0.0)],
			[Vector2(0.0, 0.0), Vector2(0.4, 0.0), Vector2(-0.1, -0.5), Vector2(-0.5, -0.5)]]:
		for k: int in [0, 1, 2, 0, 2, 3]:
			var p: Vector2 = q[k]
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(p.x, p.y, 0.0))
	return st.commit()


## At every square corner: an order ticket with red chevrons standing past it,
## and arrows painted on the road before it.
func _turn_signs() -> void:
	var chev := _chevron()
	var paint := _glow(Color("ffd24d"), 0.95)
	var red := _glow(Color("d8281e"))
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	var n := track.corners.size()
	for i in n:
		var b := track.corners[i]
		var d1 := (b - track.corners[(i - 1 + n) % n]).normalized()
		var d2 := (track.corners[(i + 1) % n] - b).normalized()
		if absf(d1.angle_to(d2)) < 0.5:
			continue
		var y := track.heights[i]
		var turn := signf(CookTrack._right(d1).dot(d2))
		for back: float in [11.0, 22.0]:
			var p := b - d1 * back
			if absf(track.lane_height(p) - y) > 0.05 or absf(track.lane_height(p - d1 * 4.0) - y) > 0.05:
				continue
			Toon.add(self, chev, paint, Transform3D(Basis(Vector3.UP, atan2(-d2.y, d2.x)) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(6, 6, 1)), Vector3(p.x, y + LIFT + 0.04, p.y)))
		var at := b + d1 * (_half + 4.5)
		var root := Node3D.new()
		root.name = "TurnSign"
		root.transform = Transform3D(Basis.looking_at(Vector3(d1.x, 0, d1.y)), Vector3(at.x, y, at.y))
		add_child(root)
		_box(Vector3(0, 5.6, 0), Vector3(16, 7, 0.6), _toon(Color("fbf6e6")), "wall", root)
		_box(Vector3(0, 9.2, 0), Vector3(17, 1.0, 1.2), _toon(Color("9aa3b5"), 3.0, 0.4), "", root)
		for s: float in [-1.0, 1.0]:
			_box(Vector3(s * 6, 1.1, 0), Vector3(0.8, 2.2, 0.8), _toon(Color("5a3320"), 3.0), "wall", root)
		for k in 3:
			Toon.add(root, chev, red, Transform3D(Basis.from_scale(Vector3(4.6 * turn, 5.0, 1)), Vector3((k - 1) * 4.6, 5.5, 0.36)))


func _process(delta: float) -> void:
	_t += delta
	_spoon.rotation.y = -_t * 0.9
	for d in _cast:
		_cast_state["finished"] = d.name != &"helbob"   # (Gus just minds his counter)
		d.drive(_cast_state, delta)
	var on := int(_t * 3.0) % 2
	for k in 2:
		_sign_lights[k].albedo_color = Color("ffe9a0") if k == on else Color("8a5a20")
	_applause.modulate = Color("ff5a4a") if fmod(_t, 4.0) < 3.0 or int(_t * 8.0) % 2 == 0 else Color("5a1a1a")
